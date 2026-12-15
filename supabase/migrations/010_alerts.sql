-- MandiMitra Module 9: alerts & notifications.
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001..009.
--
-- device_tokens      : FCM tokens per phone (owner-only; register via RPC so a phone
--                      that changes account moves its token to the new user)
-- alert_rules        : price rules, max 10 per user (owner-only; offline upsert on id,
--                      last-write-wins on updated_at like sales)
-- notification_prefs : per-type on/off + quiet hours (owner-only)
-- notifications      : inbox. Inserted by the service role (daily job) or by the pooling
--                      triggers below; the owner can only read and set read_at.
--
-- Pushes: the pooling triggers insert notifications rows, then ask the send-push Edge
-- Function to deliver them with pg_net (async HTTP: queued, sent after COMMIT, never
-- blocks). Any failure there is swallowed: a trip request never fails because of a push.
-- The function URL and the shared secret come from Supabase Vault:
--   select vault.create_secret('https://<ref>.supabase.co/functions/v1/send-push', 'send_push_url');
--   select vault.create_secret('<random secret>', 'push_webhook_secret');
-- Without them (or without pg_net) rows still land in the inbox; only the push is skipped.

create schema if not exists private;
grant usage on schema private to authenticated;

do $$
begin
  if not exists (select 1 from pg_extension where extname = 'pg_net') then
    begin
      create extension pg_net;
    exception when others then
      raise notice 'pg_net not available (%): pooling pushes disabled, inbox still works', sqlerrm;
    end;
  end if;
end $$;

-- ------------------------------------------------------------ device_tokens
create table if not exists public.device_tokens (
  id           bigint generated always as identity primary key,
  user_id      uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  token        text not null unique check (length(token) between 20 and 4096),
  platform     text not null default 'android' check (platform in ('android', 'ios', 'web')),
  app_version  text check (app_version is null or length(app_version) <= 40),
  updated_at   timestamptz not null default now()
);
create index if not exists device_tokens_user_idx on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;
drop policy if exists "tokens select own" on public.device_tokens;
create policy "tokens select own" on public.device_tokens for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "tokens insert own" on public.device_tokens;
create policy "tokens insert own" on public.device_tokens for insert to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "tokens update own" on public.device_tokens;
create policy "tokens update own" on public.device_tokens for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "tokens delete own" on public.device_tokens;
create policy "tokens delete own" on public.device_tokens for delete to authenticated
  using (user_id = (select auth.uid()));

-- Save/refresh this phone's token for the signed-in user. A token is one phone: if it
-- was saved under another account (that account didn't sign out cleanly), it moves here.
create or replace function public.register_device_token(
  p_token text, p_platform text default 'android', p_app_version text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_allowed: sign in first' using errcode = 'P0001'; end if;
  insert into public.device_tokens (user_id, token, platform, app_version, updated_at)
  values (uid, p_token, coalesce(p_platform, 'android'), p_app_version, now())
  on conflict (token) do update
     set user_id = excluded.user_id, platform = excluded.platform,
         app_version = excluded.app_version, updated_at = now();
end;
$$;
revoke all on function public.register_device_token(text, text, text) from public, anon;
grant execute on function public.register_device_token(text, text, text) to authenticated;

-- ------------------------------------------------------------ alert_rules
create table if not exists public.alert_rules (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  type        text not null check (type in ('price_above', 'price_below', 'price_change_pct')),
  crop        text not null
              check (crop in ('red_chilli','cotton','paddy','groundnut','tomato','onion')),
  variety     text check (variety is null or length(variety) between 1 and 80),
  mandi_id    bigint references public.mandis (id) on delete cascade,
  radius_km   integer check (radius_km is null or radius_km between 5 and 300),
  threshold   numeric(10,2) not null check (threshold > 0),
  active      boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  -- one mandi, or "any verified mandi within radius_km of my village"
  constraint alert_rules_target check (mandi_id is not null or radius_km is not null),
  constraint alert_rules_pct_range check (type <> 'price_change_pct' or threshold <= 100),
  constraint alert_rules_price_range check (type = 'price_change_pct' or threshold <= 1000000)
);
create index if not exists alert_rules_user_idx on public.alert_rules (user_id);
create index if not exists alert_rules_active_idx on public.alert_rules (crop) where active;

create or replace function private.alert_rules_before_write()
returns trigger language plpgsql set search_path = '' as $$
declare n integer;
begin
  if tg_op = 'INSERT' then
    -- serialise concurrent inserts of one user so the limit can't be raced past
    perform pg_advisory_xact_lock(hashtextextended('alert_rules:' || new.user_id::text, 0));
    select count(*) into n from public.alert_rules where user_id = new.user_id;
    if n >= 10 then
      raise exception 'rule_limit: at most 10 alert rules' using errcode = 'P0001';
    end if;
    new.created_at := least(coalesce(new.created_at, now()), now());
    new.updated_at := least(coalesce(new.updated_at, now()), now());
    return new;
  end if;
  new.user_id := old.user_id;
  new.created_at := old.created_at;
  if new.updated_at is null or new.updated_at = old.updated_at then
    new.updated_at := now();
  else
    new.updated_at := least(new.updated_at, now());
  end if;
  if new.updated_at < old.updated_at then
    return null;   -- older offline edit: keep the newer stored rule
  end if;
  return new;
end;
$$;
revoke all on function private.alert_rules_before_write() from public, anon, authenticated;

drop trigger if exists alert_rules_before_write on public.alert_rules;
create trigger alert_rules_before_write before insert or update on public.alert_rules
  for each row execute function private.alert_rules_before_write();

alter table public.alert_rules enable row level security;
drop policy if exists "rules select own" on public.alert_rules;
create policy "rules select own" on public.alert_rules for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "rules insert own" on public.alert_rules;
create policy "rules insert own" on public.alert_rules for insert to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "rules update own" on public.alert_rules;
create policy "rules update own" on public.alert_rules for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "rules delete own" on public.alert_rules;
create policy "rules delete own" on public.alert_rules for delete to authenticated
  using (user_id = (select auth.uid()));

-- ------------------------------------------------------------ notification_prefs
create table if not exists public.notification_prefs (
  user_id            uuid primary key default auth.uid() references public.profiles (id) on delete cascade,
  price_alerts       boolean not null default true,
  best_mandi_digest  boolean not null default false,
  forecast_alerts    boolean not null default false,
  pooling            boolean not null default true,
  payments           boolean not null default true,
  quiet_start        time not null default '21:00',
  quiet_end          time not null default '07:00',
  updated_at         timestamptz not null default now()
);

drop trigger if exists notification_prefs_set_updated_at on public.notification_prefs;
create trigger notification_prefs_set_updated_at before update on public.notification_prefs
  for each row execute function public.set_updated_at();

alter table public.notification_prefs enable row level security;
drop policy if exists "prefs select own" on public.notification_prefs;
create policy "prefs select own" on public.notification_prefs for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "prefs insert own" on public.notification_prefs;
create policy "prefs insert own" on public.notification_prefs for insert to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "prefs update own" on public.notification_prefs;
create policy "prefs update own" on public.notification_prefs for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- ------------------------------------------------------------ notifications
-- type -> preference: price_alert/price_summary -> price_alerts; digest -> best_mandi_digest;
-- forecast -> forecast_alerts; trip_* / request_* -> pooling; payment_* -> payments.
-- push_status: pending (not processed yet) | sent | inbox_only (type switched off, or
-- over the daily cap) | quiet (quiet hours) | no_token | failed
create table if not exists public.notifications (
  id           bigint generated always as identity primary key,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  type         text not null check (type in (
                 'price_alert', 'price_summary', 'digest', 'forecast',
                 'payment_due', 'payment_overdue',
                 'trip_request', 'request_accepted', 'request_rejected', 'trip_cancelled')),
  title        text not null default '',
  body         text not null default '',
  data         jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  dedupe_key   text not null check (length(dedupe_key) between 1 and 200),
  created_at   timestamptz not null default now(),
  read_at      timestamptz,
  push_status  text not null default 'pending'
               check (push_status in ('pending', 'sent', 'inbox_only', 'quiet', 'no_token', 'failed')),
  unique (user_id, dedupe_key)
);
create index if not exists notifications_user_created_idx on public.notifications (user_id, created_at desc);
create index if not exists notifications_pending_idx on public.notifications (created_at) where push_status = 'pending';

alter table public.notifications enable row level security;
drop policy if exists "notifications select own" on public.notifications;
create policy "notifications select own" on public.notifications for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "notifications update own" on public.notifications;
create policy "notifications update own" on public.notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- ------------------------------------------------------------ grants
revoke all on public.device_tokens, public.alert_rules, public.notification_prefs,
              public.notifications from public, anon, authenticated;
grant select, insert, update, delete on public.device_tokens to authenticated;
grant select, insert, update, delete on public.alert_rules to authenticated;
grant select, insert, update on public.notification_prefs to authenticated;
grant select on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;   -- nothing else
grant all on public.device_tokens, public.alert_rules, public.notification_prefs,
             public.notifications to service_role;

-- ------------------------------------------------------------ push via pg_net
create or replace function private.vault_secret(p_name text)
returns text language plpgsql stable security definer set search_path = '' as $$
declare v text;
begin
  if to_regclass('vault.decrypted_secrets') is null then return null; end if;
  execute 'select decrypted_secret from vault.decrypted_secrets where name = $1 limit 1'
    into v using p_name;
  return nullif(btrim(v), '');
end;
$$;
revoke all on function private.vault_secret(text) from public, anon, authenticated;

-- Ask send-push to deliver these rows. Async (pg_net queues the request and sends it
-- after commit; a rollback drops it). Never raises.
create or replace function private.request_push(p_ids bigint[])
returns void language plpgsql security definer set search_path = '' as $$
declare url text; secret text;
begin
  if p_ids is null or cardinality(p_ids) = 0 then return; end if;
  if to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then return; end if;
  url := private.vault_secret('send_push_url');
  secret := private.vault_secret('push_webhook_secret');
  if url is null or secret is null then return; end if;
  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 5000)'
    using url, jsonb_build_object('notification_ids', to_jsonb(p_ids)),
          jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', secret);
exception when others then
  raise warning 'request_push skipped: %', sqlerrm;
end;
$$;
revoke all on function private.request_push(bigint[]) from public, anon, authenticated;

-- Insert one inbox row (deduped) and return its id (null if it already existed).
create or replace function private.add_notification(
  p_user uuid, p_type text, p_data jsonb, p_dedupe text)
returns bigint language plpgsql security definer set search_path = '' as $$
declare nid bigint;
begin
  insert into public.notifications (user_id, type, data, dedupe_key)
  values (p_user, p_type, p_data, p_dedupe)
  on conflict (user_id, dedupe_key) do nothing
  returning id into nid;
  return nid;
end;
$$;
revoke all on function private.add_notification(uuid, text, jsonb, text) from public, anon, authenticated;

create or replace function private.trip_notify_data(t public.trips, r public.trip_requests)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'route', '/pooling/trip/' || t.id,
    'trip_id', t.id,
    'request_id', r.id,
    'crop', t.crop,
    'mandi_id', t.mandi_id,
    'mandi_name', (select m.name from public.mandis m where m.id = t.mandi_id),
    'travel_date', t.travel_date,
    'quantity_q', r.quantity_q,
    'owner_name', t.owner_name,
    'requester_name', r.requester_name)
$$;
revoke all on function private.trip_notify_data(public.trips, public.trip_requests) from public, anon, authenticated;

-- trip_requests: new / re-sent request -> owner; accepted / rejected -> requester.
-- Rejections done by cancelling the trip are covered by the trip_cancelled message.
create or replace function private.trip_requests_notify()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
  nid bigint;
  stamp text := to_char(new.updated_at at time zone 'UTC', 'YYYYMMDDHH24MISSUS');
begin
  begin
    select * into t from public.trips where id = new.trip_id;
    if not found or t.status = 'cancelled' then return null; end if;
    if tg_op = 'INSERT' or (old.status = 'cancelled' and new.status = 'pending') then
      nid := private.add_notification(t.owner_id, 'trip_request',
               private.trip_notify_data(t, new), 'trip_request:' || new.id || ':' || stamp);
    elsif new.status in ('accepted', 'rejected') and old.status is distinct from new.status then
      nid := private.add_notification(new.requester_id, 'request_' || new.status,
               private.trip_notify_data(t, new), 'request_' || new.status || ':' || new.id || ':' || stamp);
    end if;
    if nid is not null then perform private.request_push(array[nid]); end if;
  exception when others then
    raise warning 'trip_requests_notify skipped: %', sqlerrm;
  end;
  return null;
end;
$$;
revoke all on function private.trip_requests_notify() from public, anon, authenticated;

drop trigger if exists trip_requests_notify on public.trip_requests;
create trigger trip_requests_notify after insert or update of status on public.trip_requests
  for each row execute function private.trip_requests_notify();

-- Replaces 003's version: tell pending + accepted requesters first, then reject pending.
create or replace function private.trips_after_cancel()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  r public.trip_requests;
  nid bigint;
  ids bigint[] := '{}';
begin
  begin
    for r in select * from public.trip_requests
              where trip_id = new.id and status in ('pending', 'accepted') loop
      nid := private.add_notification(r.requester_id, 'trip_cancelled',
               private.trip_notify_data(new, r), 'trip_cancelled:' || new.id);
      if nid is not null then ids := ids || nid; end if;
    end loop;
    perform private.request_push(ids);
  exception when others then
    raise warning 'trip cancel notify skipped: %', sqlerrm;
  end;
  update public.trip_requests set status = 'rejected'
   where trip_id = new.id and status = 'pending';
  return null;
end;
$$;
revoke all on function private.trips_after_cancel() from public, anon, authenticated;

-- ------------------------------------------------------------ realtime (inbox badge)
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public'
                       and tablename = 'notifications') then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;

notify pgrst, 'reload schema';
