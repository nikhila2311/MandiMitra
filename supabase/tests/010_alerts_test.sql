-- Module 9 alerts tests. Paste the whole file into the Supabase SQL Editor and Run
-- (after 010_alerts.sql). ONE transaction ending in ROLLBACK: the test users, mandi,
-- trip, rules and notifications are never saved, and pg_net requests queued here are
-- dropped by the rollback (no push is sent). Success = last row 'ALL ALERT TESTS PASSED'.
--
--   RLS: rules / prefs / tokens / notifications are owner-only; the owner may only set
--        notifications.read_at; nobody but the service role inserts notifications
--   max 10 alert rules per user; offline last-write-wins on rules
--   unique (user_id, dedupe_key)
--   pooling triggers: request -> owner, accept/reject -> requester, trip cancelled ->
--        pending + accepted requesters (no extra "rejected" message), push requested

begin;

-- A = trip owner, B = requester (accepted), C = requester (rejected), D = pending at cancel
insert into auth.users (id, aud, role, email) values
  ('9a000000-0000-4000-8000-00000000009a', 'authenticated', 'authenticated', 'alert-test-a@example.invalid'),
  ('9b000000-0000-4000-8000-00000000009b', 'authenticated', 'authenticated', 'alert-test-b@example.invalid'),
  ('9c000000-0000-4000-8000-00000000009c', 'authenticated', 'authenticated', 'alert-test-c@example.invalid'),
  ('9d000000-0000-4000-8000-00000000009d', 'authenticated', 'authenticated', 'alert-test-d@example.invalid');
insert into public.profiles (id, full_name, village, state, crops, language) values
  ('9a000000-0000-4000-8000-00000000009a', 'Alert A', 'Pedakakani', 'Andhra Pradesh', '{red_chilli}', 'te'),
  ('9b000000-0000-4000-8000-00000000009b', 'Alert B', 'Tenali', 'Andhra Pradesh', '{red_chilli}', 'en'),
  ('9c000000-0000-4000-8000-00000000009c', 'Alert C', 'Ponnur', 'Andhra Pradesh', '{red_chilli}', 'en'),
  ('9d000000-0000-4000-8000-00000000009d', 'Alert D', 'Tadikonda', 'Andhra Pradesh', '{red_chilli}', 'te');
insert into public.mandis (name, district, state, lat, lng, geocode_status)
values ('Alert Test Mandi', 'Alert Test District', 'Andhra Pradesh', 16.30, 80.44, 'ok');

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;
create function pg_temp.as_user(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.as_admin() returns void language plpgsql as $$
begin
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', '', true);
end $$;
create function pg_temp.mandi() returns bigint language sql as $$
  select id from public.mandis where name = 'Alert Test Mandi' and district = 'Alert Test District'
$$;
-- pg_net queue size (null when pg_net is not installed)
create function pg_temp.net_queue() returns bigint language plpgsql as $$
declare n bigint;
begin
  if to_regclass('net.http_request_queue') is null then return null; end if;
  execute 'select count(*) from net.http_request_queue' into n;
  return n;
end $$;
create function pg_temp.push_configured() returns boolean language plpgsql as $$
declare n int;
begin
  if to_regclass('vault.decrypted_secrets') is null or pg_temp.net_queue() is null then return false; end if;
  execute $q$select count(*) from vault.decrypted_secrets
             where name in ('send_push_url', 'push_webhook_secret')
               and coalesce(btrim(decrypted_secret), '') <> ''$q$ into n;
  return n = 2;
end $$;
grant execute on function pg_temp.check(boolean, text) to authenticated;
grant execute on function pg_temp.as_user(uuid) to authenticated;
grant execute on function pg_temp.as_admin() to authenticated;
grant execute on function pg_temp.mandi() to authenticated;

-- ------------------------------------------------------------ A: rules, prefs, token
select pg_temp.as_user('9a000000-0000-4000-8000-00000000009a');
do $$
declare n int; r public.alert_rules;
begin
  insert into public.alert_rules (id, type, crop, variety, mandi_id, threshold)
  values ('9a9a0000-0000-4000-8000-000000000001', 'price_above', 'red_chilli', 'Teja', pg_temp.mandi(), 26000);
  insert into public.alert_rules (type, crop, radius_km, threshold)
  values ('price_change_pct', 'red_chilli', 50, 5);
  select count(*) into n from public.alert_rules;
  perform pg_temp.check(n = 2, 'A sees own 2 rules');

  -- target required: neither mandi nor radius
  begin
    insert into public.alert_rules (type, crop, threshold) values ('price_below', 'onion', 1000);
    raise exception 'FAIL: rule without mandi or radius accepted';
  exception when check_violation then null;
  end;
  -- percent over 100
  begin
    insert into public.alert_rules (type, crop, radius_km, threshold) values ('price_change_pct', 'onion', 50, 150);
    raise exception 'FAIL: 150%% change rule accepted';
  exception when check_violation then null;
  end;

  -- offline sync: an older edit is ignored, a newer one wins
  update public.alert_rules set threshold = 25000, updated_at = now() - interval '1 day'
   where id = '9a9a0000-0000-4000-8000-000000000001';
  select * into r from public.alert_rules where id = '9a9a0000-0000-4000-8000-000000000001';
  perform pg_temp.check(r.threshold = 26000, 'older offline rule edit ignored');
  update public.alert_rules set threshold = 27000, active = false
   where id = '9a9a0000-0000-4000-8000-000000000001';
  select * into r from public.alert_rules where id = '9a9a0000-0000-4000-8000-000000000001';
  perform pg_temp.check(r.threshold = 27000 and not r.active, 'newer rule edit applied');

  insert into public.notification_prefs (quiet_start, quiet_end, forecast_alerts)
  values ('22:00', '06:00', true);
  perform public.register_device_token('token-of-phone-one-aaaaaaaaaaaaaaaaaaaaaaa', 'android', '1.0.0');
end $$;

-- ------------------------------------------------------------ 10-rule limit
do $$
declare n int;
begin
  for i in 1..8 loop
    insert into public.alert_rules (type, crop, radius_km, threshold) values ('price_below', 'onion', 50, 1000 + i);
  end loop;
  select count(*) into n from public.alert_rules;
  perform pg_temp.check(n = 10, 'A has 10 rules');
  begin
    insert into public.alert_rules (type, crop, radius_km, threshold) values ('price_below', 'onion', 50, 999);
    raise exception 'FAIL: 11th rule accepted';
  exception when raise_exception then
    if sqlerrm not like 'rule_limit:%' then raise; end if;
  end;
  -- deleting one frees a slot
  delete from public.alert_rules where threshold = 1001;
  insert into public.alert_rules (type, crop, radius_km, threshold) values ('price_below', 'onion', 50, 998);
end $$;

-- ------------------------------------------------------------ B: sees / changes nothing of A's
select pg_temp.as_user('9b000000-0000-4000-8000-00000000009b');
do $$
declare n int;
begin
  select count(*) into n from public.alert_rules;
  perform pg_temp.check(n = 0, 'B sees no rules of A');
  select count(*) into n from public.notification_prefs;
  perform pg_temp.check(n = 0, 'B sees no prefs of A');
  select count(*) into n from public.device_tokens;
  perform pg_temp.check(n = 0, 'B sees no tokens of A');

  update public.alert_rules set threshold = 1 where id = '9a9a0000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 0, 'B cannot update A''s rule');
  delete from public.alert_rules where user_id = '9a000000-0000-4000-8000-00000000009a';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 0, 'B cannot delete A''s rules');
  update public.notification_prefs set pooling = false;
  get diagnostics n = row_count;
  perform pg_temp.check(n = 0, 'B cannot change A''s prefs');

  begin
    insert into public.alert_rules (user_id, type, crop, radius_km, threshold)
    values ('9a000000-0000-4000-8000-00000000009a', 'price_below', 'onion', 50, 1);
    raise exception 'FAIL: B inserted a rule as A';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.notifications (user_id, type, dedupe_key)
    values ('9b000000-0000-4000-8000-00000000009b', 'digest', 'self-made');
    raise exception 'FAIL: user inserted a notification';
  exception when insufficient_privilege then null;
  end;

  -- the same phone signs in as B: the token moves to B
  perform public.register_device_token('token-of-phone-one-aaaaaaaaaaaaaaaaaaaaaaa', 'android', '1.0.0');
  select count(*) into n from public.device_tokens;
  perform pg_temp.check(n = 1, 'token re-registered under B');
end $$;

select pg_temp.as_admin();
do $$
declare n int;
begin
  select count(*) into n from public.device_tokens
   where token = 'token-of-phone-one-aaaaaaaaaaaaaaaaaaaaaaa' and user_id = '9b000000-0000-4000-8000-00000000009b';
  perform pg_temp.check(n = 1, 'one row per token, now owned by B');

  -- dedupe: same key twice for one user fails, same key for another user is fine
  insert into public.notifications (user_id, type, dedupe_key, title)
  values ('9a000000-0000-4000-8000-00000000009a', 'price_alert', 'rule:x:2026-12-07', 'A only');
  begin
    insert into public.notifications (user_id, type, dedupe_key)
    values ('9a000000-0000-4000-8000-00000000009a', 'price_alert', 'rule:x:2026-12-07');
    raise exception 'FAIL: duplicate dedupe_key accepted';
  exception when unique_violation then null;
  end;
  insert into public.notifications (user_id, type, dedupe_key)
  values ('9b000000-0000-4000-8000-00000000009b', 'price_alert', 'rule:x:2026-12-07');
  insert into public.notifications (user_id, type, dedupe_key)
  values ('9a000000-0000-4000-8000-00000000009a', 'price_alert', 'rule:x:2026-12-07')
  on conflict (user_id, dedupe_key) do nothing;
  select count(*) into n from public.notifications where dedupe_key = 'rule:x:2026-12-07';
  perform pg_temp.check(n = 2, 'one row per user per dedupe_key');
end $$;

-- ------------------------------------------------------------ notifications: read + read_at only
select pg_temp.as_user('9b000000-0000-4000-8000-00000000009b');
do $$
declare n int;
begin
  select count(*) into n from public.notifications where title = 'A only';
  perform pg_temp.check(n = 0, 'B cannot read A''s notification');
  update public.notifications set read_at = now() where title = 'A only';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 0, 'B cannot mark A''s notification read');
end $$;

select pg_temp.as_user('9a000000-0000-4000-8000-00000000009a');
do $$
declare n int;
begin
  update public.notifications set read_at = now() where title = 'A only';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 1, 'A marks own notification read');
  begin
    update public.notifications set title = 'changed' where title = 'A only';
    raise exception 'FAIL: owner changed a notification title';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from public.notifications;
    raise exception 'FAIL: owner deleted notifications';
  exception when insufficient_privilege then null;
  end;
end $$;

-- ------------------------------------------------------------ pooling triggers
-- A posts a trip (20 q own, capacity 100)
select pg_temp.as_user('9a000000-0000-4000-8000-00000000009a');
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end,
                          pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.mandi(), current_date + 2, '06:00', '09:00', 'Pedakakani', 'lorry', 100);

select pg_temp.as_admin();
create temp table q0 as select pg_temp.net_queue() as queued;
grant select on q0 to authenticated;

-- B, C, D request it
select pg_temp.as_user('9b000000-0000-4000-8000-00000000009b');
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
select id, 10, 'Tenali' from public.trips where pickup_village = 'Pedakakani' and owner_id = '9a000000-0000-4000-8000-00000000009a';
select pg_temp.as_user('9c000000-0000-4000-8000-00000000009c');
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
select id, 10, 'Ponnur' from public.trips where pickup_village = 'Pedakakani' and owner_id = '9a000000-0000-4000-8000-00000000009a';
select pg_temp.as_user('9d000000-0000-4000-8000-00000000009d');
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
select id, 10, 'Tadikonda' from public.trips where pickup_village = 'Pedakakani' and owner_id = '9a000000-0000-4000-8000-00000000009a';

select pg_temp.as_user('9a000000-0000-4000-8000-00000000009a');
do $$
declare n int; d jsonb;
begin
  select count(*) into n from public.notifications where type = 'trip_request';
  perform pg_temp.check(n = 3, 'owner A got 3 trip_request notifications');
  select data into d from public.notifications where type = 'trip_request' order by id limit 1;
  perform pg_temp.check(d->>'route' like '/pooling/trip/%' and (d->>'trip_id') is not null
                        and d->>'requester_name' = 'Alert B' and d->>'mandi_name' = 'Alert Test Mandi',
                        'trip_request data has route, trip id, names');
  -- accept B, reject C
  update public.trip_requests set status = 'accepted'
   where requester_id = '9b000000-0000-4000-8000-00000000009b';
  update public.trip_requests set status = 'rejected'
   where requester_id = '9c000000-0000-4000-8000-00000000009c';
end $$;

select pg_temp.as_user('9b000000-0000-4000-8000-00000000009b');
do $$
declare n int;
begin
  select count(*) into n from public.notifications where type = 'request_accepted';
  perform pg_temp.check(n = 1, 'B got request_accepted');
  select count(*) into n from public.notifications where type <> 'price_alert';
  perform pg_temp.check(n = 1, 'B got nothing else from pooling');
end $$;

select pg_temp.as_user('9c000000-0000-4000-8000-00000000009c');
do $$
declare n int;
begin
  select count(*) into n from public.notifications where type = 'request_rejected';
  perform pg_temp.check(n = 1, 'C got request_rejected');
end $$;

-- A cancels the trip: B (accepted) + D (pending) are told; D gets no separate "rejected";
-- C (already rejected) is not told
select pg_temp.as_user('9a000000-0000-4000-8000-00000000009a');
update public.trips set status = 'cancelled' where owner_id = '9a000000-0000-4000-8000-00000000009a';

select pg_temp.as_admin();
do $$
declare n int; q bigint;
begin
  select count(*) into n from public.notifications
   where type = 'trip_cancelled' and user_id in ('9b000000-0000-4000-8000-00000000009b',
                                                 '9d000000-0000-4000-8000-00000000009d');
  perform pg_temp.check(n = 2, 'B and D got trip_cancelled');
  select count(*) into n from public.notifications
   where type = 'trip_cancelled' and user_id = '9c000000-0000-4000-8000-00000000009c';
  perform pg_temp.check(n = 0, 'C (already rejected) not told');
  select count(*) into n from public.notifications
   where type = 'request_rejected' and user_id = '9d000000-0000-4000-8000-00000000009d';
  perform pg_temp.check(n = 0, 'D got no extra request_rejected on trip cancel');
  select count(*) into n from public.trip_requests r join public.trips t on t.id = r.trip_id
   where t.owner_id = '9a000000-0000-4000-8000-00000000009a'
     and r.requester_id = '9d000000-0000-4000-8000-00000000009d' and r.status = 'rejected';
  perform pg_temp.check(n = 1, 'pending request still rejected on cancel');
  select count(*) into n from public.notifications
   where user_id in ('9a000000-0000-4000-8000-00000000009a', '9b000000-0000-4000-8000-00000000009b',
                     '9c000000-0000-4000-8000-00000000009c', '9d000000-0000-4000-8000-00000000009d')
     and type <> 'price_alert' and (push_status <> 'pending' or title <> '');
  perform pg_temp.check(n = 0, 'trigger rows wait for send-push (pending, text composed there)');

  -- one pg_net request per new notification (3 requests + accept + reject + 1 cancel batch)
  if pg_temp.push_configured() then
    select pg_temp.net_queue() - (select queued from q0) into q;
    perform pg_temp.check(q = 6, format('6 push requests queued (got %s)', q));
  else
    raise notice 'vault secrets / pg_net not set up: push request check skipped';
  end if;
end $$;

-- a trip request never fails because of notifications: break the notifier, request again
create or replace function private.add_notification(p_user uuid, p_type text, p_data jsonb, p_dedupe text)
returns bigint language plpgsql security definer set search_path = '' as $f$
begin raise exception 'simulated notifier failure'; end $f$;
select pg_temp.as_user('9a000000-0000-4000-8000-00000000009a');
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end,
                          pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.mandi(), current_date + 3, '06:00', '09:00', 'Second Trip', 'lorry', 100);
select pg_temp.as_user('9b000000-0000-4000-8000-00000000009b');
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
select id, 10, 'Tenali' from public.trips where pickup_village = 'Second Trip';
select pg_temp.as_admin();
do $$
declare n int;
begin
  select count(*) into n from public.trip_requests r join public.trips t on t.id = r.trip_id
   where t.pickup_village = 'Second Trip' and r.status = 'pending';
  perform pg_temp.check(n = 1, 'request saved although the notifier failed');
end $$;

select 'ALL ALERT TESTS PASSED' as result;

rollback;
