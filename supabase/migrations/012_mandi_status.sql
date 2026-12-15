-- MandiMitra Module 7: live mandi status (crowd reports) + mandi posts.
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001..011.
--
-- mandi_reports  : "how it is now" reports. Written ONLY by submit_mandi_report (reporter
--                  within 2 km of a verified mandi, rate-limited). Nobody but the service
--                  role reads user_id / reporter GPS / distance.
-- report_votes   : "Is this still right?" from other people near the mandi (RPC only).
--                  Votes received move the reporter's trust (0.3..2.0).
-- mandi_posts    : short tips per mandi (RPC only; 3 per user per day; bad-word filter).
-- post_flags     : 3 flags hide a post.
-- mandi_activity : one tiny row per mandi, bumped on every change above. Realtime is on
--                  THIS table (never on the report/post tables, whose rows carry user_id),
--                  so open screens get a ping and re-read the RPCs below.
--
-- Read RPCs (no reporter identity, no GPS): mandi_status, mandi_status_many,
-- mandi_reports_recent, mandi_posts_recent.
-- Refusals are raised as 'code: detail' (errcode P0001) like the pooling rules:
--   not_signed_in, mandi_unverified, no_location, too_far, too_soon, daily_limit,
--   bad_value, bad_words, own_report, report_expired, post_limit, own_post, not_found
-- Limits live in private.community_config (one row; change with UPDATE in the SQL Editor),
-- the word list in private.blocked_words.

create schema if not exists private;
grant usage on schema private to authenticated;

-- ------------------------------------------------------------ config
create table if not exists private.community_config (
  id                     boolean primary key default true check (id),
  max_distance_m         integer not null default 2000 check (max_distance_m between 100 and 50000),
  report_cooldown_min    integer not null default 20 check (report_cooldown_min between 0 and 1440),
  reports_per_day        integer not null default 10 check (reports_per_day between 1 and 1000),
  posts_per_day          integer not null default 3 check (posts_per_day between 1 and 1000),
  flags_to_hide          integer not null default 3 check (flags_to_hide between 1 and 100),
  window_hours           integer not null default 4 check (window_hours between 1 and 48),
  busy_wait_min          integer not null default 120 check (busy_wait_min between 15 and 720),
  trust_up               numeric not null default 0.1,
  trust_down             numeric not null default 0.2,
  trust_min              numeric not null default 0.3,
  trust_max              numeric not null default 2.0
);
insert into private.community_config (id) values (true) on conflict (id) do nothing;

-- Lower-case words. whole_word: match only as a separate word (English, avoids
-- "Scunthorpe" hits); otherwise anywhere in the text (Telugu stems take suffixes).
create table if not exists private.blocked_words (
  word        text primary key check (word = lower(word) and length(word) between 2 and 40),
  lang        text not null check (lang in ('en', 'te')),
  whole_word  boolean not null default true
);
insert into private.blocked_words (word, lang, whole_word) values
  ('fuck', 'en', false), ('shit', 'en', true), ('bitch', 'en', true), ('bastard', 'en', true),
  ('asshole', 'en', true), ('dick', 'en', true), ('cunt', 'en', true), ('whore', 'en', true),
  ('slut', 'en', true), ('motherfucker', 'en', false), ('chutiya', 'en', true),
  ('madarchod', 'en', false), ('behenchod', 'en', false),
  -- romanised Telugu
  ('lanja', 'en', false), ('dengu', 'en', true), ('dengey', 'en', true), ('modda', 'en', true),
  ('puku', 'en', true), ('neeyamma', 'en', true),
  -- Telugu script
  ('లంజ', 'te', false), ('దెంగ', 'te', false), ('మొడ్డ', 'te', false), ('పూకు', 'te', false),
  ('నీయమ్మ', 'te', false)
on conflict (word) do nothing;

revoke all on private.community_config, private.blocked_words from public, anon, authenticated;

create or replace function private.cfg()
returns private.community_config language sql stable security definer set search_path = '' as $$
  select coalesce((select c from private.community_config c where c.id),
                  row(true, 2000, 20, 10, 3, 3, 4, 120, 0.1, 0.2, 0.3, 2.0)::private.community_config)
$$;
revoke all on function private.cfg() from public, anon, authenticated;

create or replace function private.has_blocked_word(p_text text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.blocked_words b
     where case when b.whole_word
                then ' ' || regexp_replace(lower(coalesce(p_text, '')), '[^a-z0-9]+', ' ', 'g') || ' '
                     like '% ' || b.word || ' %'
                else lower(coalesce(p_text, '')) like '%' || b.word || '%'
                  -- also catch "f.u.c.k" / "f u c k"
                  or regexp_replace(lower(coalesce(p_text, '')), '[^a-z0-9]+', '', 'g')
                     like '%' || regexp_replace(b.word, '[^a-z0-9]+', '', 'g') || '%'
                     and b.word ~ '^[a-z ]+$'
           end)
$$;
revoke all on function private.has_blocked_word(text) from public, anon, authenticated;

-- ------------------------------------------------------------ tables
create table if not exists public.mandi_reports (
  id                bigint generated always as identity primary key,
  mandi_id          bigint not null references public.mandis (id) on delete cascade,
  user_id           uuid not null references public.profiles (id) on delete cascade,
  created_at        timestamptz not null default now(),
  vehicles_waiting  integer check (vehicles_waiting is null or vehicles_waiting between 0 and 500),
  unload_wait_min   integer check (unload_wait_min is null or unload_wait_min between 0 and 720),
  crowd_level       text not null check (crowd_level in ('low', 'medium', 'high', 'very_high')),
  buyers_active     integer check (buyers_active is null or buyers_active between 0 and 200),
  market_open       boolean not null,
  note              text check (note is null or length(note) between 1 and 140),
  reporter_lat      double precision not null check (reporter_lat between -90 and 90),
  reporter_lng      double precision not null check (reporter_lng between -180 and 180),
  distance_m        integer not null check (distance_m >= 0),
  hidden            boolean not null default false
);
create index if not exists mandi_reports_mandi_created_idx on public.mandi_reports (mandi_id, created_at desc);
create index if not exists mandi_reports_user_created_idx on public.mandi_reports (user_id, created_at desc);

create table if not exists public.report_votes (
  report_id   bigint not null references public.mandi_reports (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  still_true  boolean not null,
  created_at  timestamptz not null default now(),
  primary key (report_id, user_id)
);
create index if not exists report_votes_user_idx on public.report_votes (user_id);

create table if not exists public.mandi_posts (
  id             bigint generated always as identity primary key,
  mandi_id       bigint not null references public.mandis (id) on delete cascade,
  user_id        uuid not null references public.profiles (id) on delete cascade,
  created_at     timestamptz not null default now(),
  text           text not null check (length(btrim(text)) between 5 and 500),
  crop           text check (crop is null or crop in ('red_chilli','cotton','paddy','groundnut','tomato','onion')),
  hidden         boolean not null default false,
  hidden_reason  text check (hidden_reason is null or hidden_reason in ('flags', 'author', 'admin'))
);
create index if not exists mandi_posts_mandi_created_idx on public.mandi_posts (mandi_id, created_at desc);
create index if not exists mandi_posts_user_created_idx on public.mandi_posts (user_id, created_at desc);

create table if not exists public.post_flags (
  post_id     bigint not null references public.mandi_posts (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  reason      text not null check (reason in ('wrong_info', 'abusive', 'spam', 'other')),
  created_at  timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table if not exists public.mandi_activity (
  mandi_id    bigint primary key references public.mandis (id) on delete cascade,
  reports_at  timestamptz not null default now(),
  posts_at    timestamptz not null default now()
);

-- ------------------------------------------------------------ RLS + grants
alter table public.mandi_reports  enable row level security;
alter table public.report_votes   enable row level security;
alter table public.mandi_posts    enable row level security;
alter table public.post_flags     enable row level security;
alter table public.mandi_activity enable row level security;

drop policy if exists "reports select visible" on public.mandi_reports;
create policy "reports select visible" on public.mandi_reports for select to authenticated
  using (not hidden);
drop policy if exists "posts select visible" on public.mandi_posts;
create policy "posts select visible" on public.mandi_posts for select to authenticated
  using (not hidden);
drop policy if exists "activity select" on public.mandi_activity;
create policy "activity select" on public.mandi_activity for select to authenticated
  using (true);
-- report_votes / post_flags: no policies -> invisible to clients (RPCs only).

revoke all on public.mandi_reports, public.report_votes, public.mandi_posts,
              public.post_flags, public.mandi_activity from public, anon, authenticated;
-- Column grants: user_id, reporter GPS, distance and the hidden flag are never readable.
grant select (id, mandi_id, created_at, vehicles_waiting, unload_wait_min, crowd_level,
              buyers_active, market_open, note) on public.mandi_reports to authenticated;
grant select (id, mandi_id, created_at, text, crop) on public.mandi_posts to authenticated;
grant select on public.mandi_activity to authenticated;
grant all on public.mandi_reports, public.report_votes, public.mandi_posts,
             public.post_flags, public.mandi_activity to service_role;

-- ------------------------------------------------------------ activity pings
create or replace function private.bump_activity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare m bigint; is_post boolean := tg_table_name in ('mandi_posts', 'post_flags');
begin
  if tg_table_name in ('mandi_reports', 'mandi_posts') then
    m := coalesce(new.mandi_id, old.mandi_id);
  elsif tg_table_name = 'report_votes' then
    select mandi_id into m from public.mandi_reports where id = coalesce(new.report_id, old.report_id);
  else
    select mandi_id into m from public.mandi_posts where id = coalesce(new.post_id, old.post_id);
  end if;
  -- gone (e.g. the mandi itself is being deleted): nothing to ping
  if m is null or not exists (select 1 from public.mandis where id = m) then return null; end if;
  insert into public.mandi_activity as a (mandi_id, reports_at, posts_at)
  values (m, now(), now())
  on conflict (mandi_id) do update
     set reports_at = case when is_post then a.reports_at else clock_timestamp() end,
         posts_at   = case when is_post then clock_timestamp() else a.posts_at end;
  return null;
end;
$$;
revoke all on function private.bump_activity() from public, anon, authenticated;

drop trigger if exists mandi_reports_activity on public.mandi_reports;
create trigger mandi_reports_activity after insert or update or delete on public.mandi_reports
  for each row execute function private.bump_activity();
drop trigger if exists report_votes_activity on public.report_votes;
create trigger report_votes_activity after insert or update or delete on public.report_votes
  for each row execute function private.bump_activity();
drop trigger if exists mandi_posts_activity on public.mandi_posts;
create trigger mandi_posts_activity after insert or update or delete on public.mandi_posts
  for each row execute function private.bump_activity();
drop trigger if exists post_flags_activity on public.post_flags;
create trigger post_flags_activity after insert or update or delete on public.post_flags
  for each row execute function private.bump_activity();

-- ------------------------------------------------------------ aggregation
-- Weighted median of non-null values (weights > 0). An exact 50/50 split averages the
-- two middle values. Null when there are no values.
create or replace function private.weighted_median(p_vals integer[], p_weights double precision[])
returns integer language sql immutable set search_path = '' as $$
  with t as (
    select v, w from unnest(p_vals, p_weights) as u(v, w) where v is not null and w > 0
  ), c as (
    select v, sum(w) over (order by v rows unbounded preceding) as cw, sum(w) over () as tw from t
  )
  select round(((select min(v) from c where cw >= tw / 2 - 1e-9)
              + (select min(v) from c where cw > tw / 2 + 1e-9)) / 2.0)::integer
$$;
revoke all on function private.weighted_median(integer[], double precision[]) from public, anon, authenticated;

-- Trust of each reporter from the votes their reports received (all time):
-- 1.0 + 0.1 per "still true" - 0.2 per "not true", clamped 0.3..2.0.
create or replace function private.reporter_trust(p_users uuid[])
returns table (user_id uuid, trust double precision)
language sql stable security definer set search_path = '' as $$
  select u.id,
         greatest(c.trust_min, least(c.trust_max,
           1.0 + c.trust_up * count(*) filter (where v.still_true)
               - c.trust_down * count(*) filter (where v.still_true = false)))::double precision
    from unnest(p_users) as u(id)
    cross join private.cfg() c
    left join public.mandi_reports r on r.user_id = u.id
    left join public.report_votes v on v.report_id = r.id
   group by u.id, c.trust_min, c.trust_max, c.trust_up, c.trust_down
$$;
revoke all on function private.reporter_trust(uuid[]) from public, anon, authenticated;

-- Non-hidden reports younger than window_hours, each weighted by
-- recency (1 now -> 0 at window_hours, linear) x reporter trust.
create or replace function private.weighted_reports(p_mandi_ids bigint[])
returns table (id bigint, mandi_id bigint, user_id uuid, created_at timestamptz,
               vehicles_waiting integer, unload_wait_min integer, crowd_level text,
               buyers_active integer, market_open boolean, weight double precision)
language sql stable security definer set search_path = '' as $$
  with c as (select * from private.cfg()),
  r as (
    select mr.* from public.mandi_reports mr, c
     where mr.mandi_id = any (p_mandi_ids)
       and not mr.hidden
       and mr.created_at > now() - make_interval(hours => c.window_hours)
  ),
  t as (select * from private.reporter_trust(array(select distinct r.user_id from r)))
  select r.id, r.mandi_id, r.user_id, r.created_at, r.vehicles_waiting, r.unload_wait_min,
         r.crowd_level, r.buyers_active, r.market_open,
         greatest(0, least(1, 1 - extract(epoch from (now() - r.created_at))
                                   / (c.window_hours * 3600.0)))
           * coalesce(t.trust, 1.0)
    from r cross join c left join t on t.user_id = r.user_id
$$;
revoke all on function private.weighted_reports(bigint[]) from public, anon, authenticated;

-- status: 'live' | 'no_recent_reports'. Crowd level / open: the value with the most
-- weight (ties -> the newest report's value). busy: unload wait >= busy_wait_min.
create or replace function private.status_for(p_mandi_ids bigint[])
returns table (mandi_id bigint, status text, report_count integer, newest_at timestamptz,
               newest_age_min integer, unload_wait_min integer, vehicles_waiting integer,
               buyers_active integer, crowd_level text, market_open boolean, busy boolean)
language sql stable security definer set search_path = '' as $$
  with w as (select * from private.weighted_reports(p_mandi_ids) where weight > 0),
  agg as (
    select m.id as mandi_id,
           count(w.id)::integer as n,
           max(w.created_at) as newest_at,
           private.weighted_median(array_agg(w.unload_wait_min), array_agg(w.weight)) as wait,
           private.weighted_median(array_agg(w.vehicles_waiting), array_agg(w.weight)) as vehicles,
           private.weighted_median(array_agg(w.buyers_active), array_agg(w.weight)) as buyers
      from (select distinct x.id from unnest(p_mandi_ids) as x(id) where x.id is not null) m
      left join w on w.mandi_id = m.id
     group by m.id
  )
  select a.mandi_id,
         case when a.n > 0 then 'live' else 'no_recent_reports' end,
         a.n,
         a.newest_at,
         case when a.n > 0
              then greatest(0, floor(extract(epoch from (now() - a.newest_at)) / 60))::integer end,
         a.wait, a.vehicles, a.buyers,
         (select w.crowd_level from w where w.mandi_id = a.mandi_id
           group by w.crowd_level order by sum(w.weight) desc, max(w.created_at) desc limit 1),
         (select w.market_open from w where w.mandi_id = a.mandi_id
           group by w.market_open order by sum(w.weight) desc, max(w.created_at) desc limit 1),
         coalesce(a.wait >= (select busy_wait_min from private.cfg()), false)
    from agg a
$$;
revoke all on function private.status_for(bigint[]) from public, anon, authenticated;

create or replace function public.mandi_status(p_mandi_id bigint)
returns table (mandi_id bigint, status text, report_count integer, newest_at timestamptz,
               newest_age_min integer, unload_wait_min integer, vehicles_waiting integer,
               buyers_active integer, crowd_level text, market_open boolean, busy boolean)
language sql stable security definer set search_path = '' as $$
  select * from private.status_for(array[p_mandi_id]) where auth.uid() is not null
$$;

-- For lists (Compare / Mandis / Pooling). At most 500 ids; only mandis WITH a live status
-- are returned (the rest have no recent reports).
create or replace function public.mandi_status_many(p_mandi_ids bigint[])
returns table (mandi_id bigint, status text, report_count integer, newest_at timestamptz,
               newest_age_min integer, unload_wait_min integer, vehicles_waiting integer,
               buyers_active integer, crowd_level text, market_open boolean, busy boolean)
language sql stable security definer set search_path = '' as $$
  select s.* from private.status_for(p_mandi_ids[1:500]) s
   where auth.uid() is not null and s.status = 'live'
$$;

-- Recent individual reports: time + values only, plus vote counts and the caller's own
-- relation to each (is_mine, my_vote). Never who reported or from where.
create or replace function public.mandi_reports_recent(p_mandi_id bigint, p_limit integer default 20)
returns table (id bigint, created_at timestamptz, vehicles_waiting integer, unload_wait_min integer,
               crowd_level text, buyers_active integer, market_open boolean, note text,
               still_true_votes integer, not_true_votes integer, is_mine boolean, my_vote boolean)
language sql stable security definer set search_path = '' as $$
  select r.id, r.created_at, r.vehicles_waiting, r.unload_wait_min, r.crowd_level,
         r.buyers_active, r.market_open, r.note,
         (select count(*) from public.report_votes v where v.report_id = r.id and v.still_true)::integer,
         (select count(*) from public.report_votes v where v.report_id = r.id and not v.still_true)::integer,
         r.user_id = auth.uid(),
         (select v.still_true from public.report_votes v where v.report_id = r.id and v.user_id = auth.uid())
    from public.mandi_reports r
   where auth.uid() is not null
     and r.mandi_id = p_mandi_id and not r.hidden
     and r.created_at > now() - make_interval(hours => (select window_hours from private.cfg()))
   order by r.created_at desc, r.id desc
   limit greatest(1, least(coalesce(p_limit, 20), 50))
$$;

create or replace function public.mandi_posts_recent(p_mandi_id bigint, p_limit integer default 50)
returns table (id bigint, created_at timestamptz, text text, crop text, is_mine boolean,
               flagged_by_me boolean)
language sql stable security definer set search_path = '' as $$
  select p.id, p.created_at, p.text, p.crop, p.user_id = auth.uid(),
         exists (select 1 from public.post_flags f where f.post_id = p.id and f.user_id = auth.uid())
    from public.mandi_posts p
   where auth.uid() is not null and p.mandi_id = p_mandi_id and not p.hidden
   order by p.created_at desc, p.id desc
   limit greatest(1, least(coalesce(p_limit, 50), 100))
$$;

-- ------------------------------------------------------------ write RPCs
-- Distance (m) from the caller to a VERIFIED mandi; raises the refusal codes.
create or replace function private.require_near(p_mandi_id bigint, p_lat double precision,
                                                p_lng double precision)
returns integer language plpgsql stable security definer set search_path = '' as $$
declare m public.mandis; d integer; maxd integer := (select max_distance_m from private.cfg());
begin
  select * into m from public.mandis where id = p_mandi_id;
  if not found then raise exception 'not_found: mandi %', p_mandi_id using errcode = 'P0001'; end if;
  if m.geocode_status not in ('ok', 'manual') or m.lat is null or m.lng is null then
    raise exception 'mandi_unverified: this mandi''s location is not confirmed yet' using errcode = 'P0001';
  end if;
  if p_lat is null or p_lng is null or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'no_location: your location is needed' using errcode = 'P0001';
  end if;
  d := round(public.haversine_km(p_lat, p_lng, m.lat, m.lng) * 1000);
  if d > maxd then
    raise exception 'too_far: % m away, limit % m', d, maxd using errcode = 'P0001';
  end if;
  return d;
end;
$$;
revoke all on function private.require_near(bigint, double precision, double precision) from public, anon, authenticated;

create or replace function private.notify_mandi_busy(p_mandi_id bigint, p_reporter uuid)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  s record;
  u record;
  nid bigint;
  ids bigint[] := '{}';
  today date := public.ist_today();
  mname text;
begin
  select * into s from private.status_for(array[p_mandi_id]);
  if s.status <> 'live' or not s.busy then return 0; end if;
  select name into mname from public.mandis where id = p_mandi_id;
  for u in
    select distinct on (x.user_id) x.user_id, x.trip_id, x.travel_date
      from (select t.owner_id as user_id, t.id as trip_id, t.travel_date
              from public.trips t
             where t.mandi_id = p_mandi_id and t.status in ('open', 'full')
               and t.travel_date between today and today + 1
            union all
            select r.requester_id, t.id, t.travel_date
              from public.trip_requests r join public.trips t on t.id = r.trip_id
             where t.mandi_id = p_mandi_id and t.status in ('open', 'full')
               and r.status = 'accepted'
               and t.travel_date between today and today + 1) x
     where x.user_id is distinct from p_reporter
       -- someone who reported from this mandi recently is there and already knows
       and not exists (select 1 from public.mandi_reports mr
                        where mr.mandi_id = p_mandi_id and mr.user_id = x.user_id
                          and mr.created_at > now() - make_interval(hours => (select window_hours from private.cfg())))
     order by x.user_id, x.travel_date, x.trip_id
  loop
    nid := private.add_notification(u.user_id, 'mandi_busy',
             jsonb_build_object(
               'route', '/mandis/mandi/' || p_mandi_id,
               'mandi_id', p_mandi_id,
               'mandi_name', mname,
               'unload_wait_min', s.unload_wait_min,
               'vehicles_waiting', s.vehicles_waiting,
               'crowd_level', s.crowd_level,
               'report_count', s.report_count,
               'trip_id', u.trip_id,
               'travel_date', u.travel_date),
             'mandi_busy:' || p_mandi_id || ':' || today);
    if nid is not null then ids := ids || nid; end if;
  end loop;
  perform private.request_push(ids);
  return cardinality(ids);
end;
$$;
revoke all on function private.notify_mandi_busy(bigint, uuid) from public, anon, authenticated;

create or replace function public.submit_mandi_report(
  p_mandi_id          bigint,
  p_lat               double precision,
  p_lng               double precision,
  p_crowd_level       text,
  p_market_open       boolean,
  p_vehicles_waiting  integer default null,
  p_unload_wait_min   integer default null,
  p_buyers_active     integer default null,
  p_note              text default null)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  c private.community_config := private.cfg();
  d integer;
  last_at timestamptz;
  n integer;
  rid bigint;
  note text := nullif(btrim(p_note), '');
begin
  if uid is null or not exists (select 1 from public.profiles where id = uid) then
    raise exception 'not_signed_in: sign in first' using errcode = 'P0001';
  end if;
  d := private.require_near(p_mandi_id, p_lat, p_lng);
  if p_crowd_level is null or p_crowd_level not in ('low', 'medium', 'high', 'very_high')
     or p_market_open is null
     or (p_vehicles_waiting is not null and p_vehicles_waiting not between 0 and 500)
     or (p_unload_wait_min is not null and p_unload_wait_min not between 0 and 720)
     or (p_buyers_active is not null and p_buyers_active not between 0 and 200)
     or length(note) > 140 then
    raise exception 'bad_value: check the values' using errcode = 'P0001';
  end if;
  if private.has_blocked_word(note) then
    raise exception 'bad_words: please write politely' using errcode = 'P0001';
  end if;

  -- one user at a time, so two quick taps can't both pass the limits
  perform pg_advisory_xact_lock(hashtextextended('mandi_report:' || uid::text, 0));
  select max(created_at) into last_at from public.mandi_reports
   where user_id = uid and mandi_id = p_mandi_id;
  if last_at > now() - make_interval(mins => c.report_cooldown_min) then
    raise exception 'too_soon: wait % min',
      greatest(1, ceil(extract(epoch from (last_at + make_interval(mins => c.report_cooldown_min) - now())) / 60))::integer
      using errcode = 'P0001';
  end if;
  select count(*) into n from public.mandi_reports
   where user_id = uid and (created_at at time zone 'Asia/Kolkata')::date = public.ist_today();
  if n >= c.reports_per_day then
    raise exception 'daily_limit: at most % reports a day', c.reports_per_day using errcode = 'P0001';
  end if;

  insert into public.mandi_reports (mandi_id, user_id, vehicles_waiting, unload_wait_min,
                                    crowd_level, buyers_active, market_open, note,
                                    reporter_lat, reporter_lng, distance_m)
  values (p_mandi_id, uid, p_vehicles_waiting, p_unload_wait_min, p_crowd_level,
          p_buyers_active, p_market_open, note, p_lat, p_lng, d)
  returning id into rid;

  begin
    perform private.notify_mandi_busy(p_mandi_id, uid);
  exception when others then
    raise warning 'mandi busy notify skipped: %', sqlerrm;   -- never lose the report
  end;
  return jsonb_build_object('report_id', rid, 'distance_m', d);
end;
$$;

create or replace function public.vote_mandi_report(
  p_report_id bigint, p_still_true boolean, p_lat double precision, p_lng double precision)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := auth.uid(); r public.mandi_reports;
begin
  if uid is null or not exists (select 1 from public.profiles where id = uid) then
    raise exception 'not_signed_in: sign in first' using errcode = 'P0001';
  end if;
  if p_still_true is null then raise exception 'bad_value: vote missing' using errcode = 'P0001'; end if;
  select * into r from public.mandi_reports where id = p_report_id;
  if not found or r.hidden then raise exception 'not_found: report' using errcode = 'P0001'; end if;
  if r.user_id = uid then
    raise exception 'own_report: you cannot vote on your own report' using errcode = 'P0001';
  end if;
  if r.created_at <= now() - make_interval(hours => (select window_hours from private.cfg())) then
    raise exception 'report_expired: this report is too old' using errcode = 'P0001';
  end if;
  perform private.require_near(r.mandi_id, p_lat, p_lng);
  insert into public.report_votes (report_id, user_id, still_true)
  values (p_report_id, uid, p_still_true)
  on conflict (report_id, user_id) do update
     set still_true = excluded.still_true, created_at = now();
end;
$$;

create or replace function public.create_mandi_post(p_mandi_id bigint, p_text text, p_crop text default null)
returns bigint language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := auth.uid(); t text := btrim(coalesce(p_text, '')); n integer; pid bigint;
begin
  if uid is null or not exists (select 1 from public.profiles where id = uid) then
    raise exception 'not_signed_in: sign in first' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.mandis where id = p_mandi_id) then
    raise exception 'not_found: mandi %', p_mandi_id using errcode = 'P0001';
  end if;
  if length(t) < 5 or length(t) > 500
     or (p_crop is not null and p_crop not in ('red_chilli','cotton','paddy','groundnut','tomato','onion')) then
    raise exception 'bad_value: a tip is 5 to 500 letters' using errcode = 'P0001';
  end if;
  if private.has_blocked_word(t) then
    raise exception 'bad_words: please write politely' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('mandi_post:' || uid::text, 0));
  select count(*) into n from public.mandi_posts
   where user_id = uid and (created_at at time zone 'Asia/Kolkata')::date = public.ist_today();
  if n >= (select posts_per_day from private.cfg()) then
    raise exception 'post_limit: at most % tips a day', (select posts_per_day from private.cfg())
      using errcode = 'P0001';
  end if;
  insert into public.mandi_posts (mandi_id, user_id, text, crop)
  values (p_mandi_id, uid, t, p_crop) returning id into pid;
  return pid;
end;
$$;

-- The author removes their own post (kept hidden, so the daily limit still counts it).
create or replace function public.delete_mandi_post(p_post_id bigint)
returns void language plpgsql volatile security definer set search_path = '' as $$
begin
  update public.mandi_posts set hidden = true, hidden_reason = 'author'
   where id = p_post_id and user_id = auth.uid() and auth.uid() is not null;
  if not found then raise exception 'not_found: post' using errcode = 'P0001'; end if;
end;
$$;

-- Flag a post; at flags_to_hide flags it is hidden. Returns true when it got hidden.
create or replace function public.flag_mandi_post(p_post_id bigint, p_reason text)
returns boolean language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := auth.uid(); p public.mandi_posts; n integer;
begin
  if uid is null or not exists (select 1 from public.profiles where id = uid) then
    raise exception 'not_signed_in: sign in first' using errcode = 'P0001';
  end if;
  if p_reason is null or p_reason not in ('wrong_info', 'abusive', 'spam', 'other') then
    raise exception 'bad_value: reason' using errcode = 'P0001';
  end if;
  select * into p from public.mandi_posts where id = p_post_id for update;
  if not found or p.hidden then raise exception 'not_found: post' using errcode = 'P0001'; end if;
  if p.user_id = uid then raise exception 'own_post: you cannot flag your own tip' using errcode = 'P0001'; end if;
  insert into public.post_flags (post_id, user_id, reason) values (p_post_id, uid, p_reason)
  on conflict (post_id, user_id) do update set reason = excluded.reason;
  select count(*) into n from public.post_flags where post_id = p_post_id;
  if n >= (select flags_to_hide from private.cfg()) then
    update public.mandi_posts set hidden = true, hidden_reason = 'flags' where id = p_post_id;
    return true;
  end if;
  return false;
end;
$$;

revoke all on function public.mandi_status(bigint) from public, anon;
revoke all on function public.mandi_status_many(bigint[]) from public, anon;
revoke all on function public.mandi_reports_recent(bigint, integer) from public, anon;
revoke all on function public.mandi_posts_recent(bigint, integer) from public, anon;
revoke all on function public.submit_mandi_report(bigint, double precision, double precision, text, boolean,
                                                  integer, integer, integer, text) from public, anon;
revoke all on function public.vote_mandi_report(bigint, boolean, double precision, double precision) from public, anon;
revoke all on function public.create_mandi_post(bigint, text, text) from public, anon;
revoke all on function public.delete_mandi_post(bigint) from public, anon;
revoke all on function public.flag_mandi_post(bigint, text) from public, anon;
grant execute on function public.mandi_status(bigint) to authenticated, service_role;
grant execute on function public.mandi_status_many(bigint[]) to authenticated, service_role;
grant execute on function public.mandi_reports_recent(bigint, integer) to authenticated;
grant execute on function public.mandi_posts_recent(bigint, integer) to authenticated;
grant execute on function public.submit_mandi_report(bigint, double precision, double precision, text, boolean,
                                                     integer, integer, integer, text) to authenticated;
grant execute on function public.vote_mandi_report(bigint, boolean, double precision, double precision) to authenticated;
grant execute on function public.create_mandi_post(bigint, text, text) to authenticated;
grant execute on function public.delete_mandi_post(bigint) to authenticated;
grant execute on function public.flag_mandi_post(bigint, text) to authenticated;

-- ------------------------------------------------------------ notifications (Module 9)
alter table public.notification_prefs add column if not exists mandi_busy boolean not null default true;

alter table public.notifications drop constraint if exists notifications_type_check;
alter table public.notifications add constraint notifications_type_check check (type in (
  'price_alert', 'price_summary', 'digest', 'forecast',
  'payment_due', 'payment_overdue',
  'trip_request', 'request_accepted', 'request_rejected', 'trip_cancelled',
  'mandi_busy'));

-- ------------------------------------------------------------ realtime
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public'
                       and tablename = 'mandi_activity') then
    alter publication supabase_realtime add table public.mandi_activity;
  end if;
end $$;

notify pgrst, 'reload schema';
