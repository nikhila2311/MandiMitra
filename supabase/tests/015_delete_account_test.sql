-- Module 11 "Delete my account" tests. Paste the whole file into the Supabase SQL Editor
-- and Run (after 015_delete_account.sql). ONE transaction ending in ROLLBACK: nothing is
-- saved, and any push queued by pg_net here is dropped.
-- Success = last row 'ALL DELETE ACCOUNT TESTS PASSED'.
--
--   D (deleted) owns an open trip with member M1 (accepted) and M2 (pending), and has an
--   accepted request on O's trip. D also has sales, an alert rule, a device token, a
--   notification, notification prefs, a mandi report and a mandi post.
--   After D deletes the account: every D row is gone, M1 + M2 were told the trip is
--   cancelled, O's trip has D's space back, nobody else's data is touched, anon
--   cannot call it, and a signed-out call is refused.

begin;

create function pg_temp.u(n int) returns uuid language sql immutable as $$
  select ('de1e0000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;
-- 1 = D (deletes), 2 = M1, 3 = M2, 4 = O (other trip owner)
insert into auth.users (id, aud, role, email)
select pg_temp.u(n), 'authenticated', 'authenticated', 'delete-test-' || n || '@example.invalid'
  from generate_series(1, 4) n;
insert into public.profiles (id, full_name, village, state, crops, language)
select pg_temp.u(n), 'Delete ' || n, 'Pedakakani', 'Andhra Pradesh', '{red_chilli}', 'te'
  from generate_series(1, 4) n;
insert into public.mandis (name, district, state, lat, lng, geocode_status)
values ('Del Test Mandi', 'Del Test District', 'Andhra Pradesh', 16.30, 80.44, 'ok');

create function pg_temp.m() returns bigint language sql stable as $$
  select id from public.mandis where name = 'Del Test Mandi' and district = 'Del Test District'
$$;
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
grant execute on function pg_temp.u(int), pg_temp.m(), pg_temp.check(boolean, text),
  pg_temp.as_user(uuid), pg_temp.as_admin() to authenticated;

-- ------------------------------------------------------------ setup
-- D's trip, M1 + M2 ask to join
select pg_temp.as_user(pg_temp.u(1));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end,
                          pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(), current_date + 2, '06:00', '09:00', 'Del Trip D', 'lorry', 100);
insert into public.trip_contacts (trip_id, user_id, phone)
values ((select id from public.trips where pickup_village = 'Del Trip D'), pg_temp.u(1), '9000000101');
select pg_temp.as_user(pg_temp.u(2));
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
values ((select id from public.trips where pickup_village = 'Del Trip D'), 10, 'M1 village');
select pg_temp.as_user(pg_temp.u(3));
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
values ((select id from public.trips where pickup_village = 'Del Trip D'), 5, 'M2 village');
select pg_temp.as_user(pg_temp.u(1));
update public.trip_requests set status = 'accepted' where requester_id = pg_temp.u(2);

-- O's trip, D joins and is accepted
select pg_temp.as_user(pg_temp.u(4));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end,
                          pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(), current_date + 3, '06:00', '09:00', 'Del Trip O', 'lorry', 100);
select pg_temp.as_user(pg_temp.u(1));
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
values ((select id from public.trips where pickup_village = 'Del Trip O'), 30, 'D village');
select pg_temp.as_user(pg_temp.u(4));
update public.trip_requests set status = 'accepted' where requester_id = pg_temp.u(1);

-- D's other data
select pg_temp.as_user(pg_temp.u(1));
insert into public.sales (crop, quantity_q) values ('red_chilli', 12), ('cotton', 4);
insert into public.alert_rules (type, crop, mandi_id, threshold) values ('price_above', 'red_chilli', pg_temp.m(), 30000);
insert into public.device_tokens (token) values ('delete-test-token-0000000000000001');
select pg_temp.as_admin();
insert into public.notification_prefs (user_id) values (pg_temp.u(1)) on conflict do nothing;
insert into public.notifications (user_id, type, title, body, dedupe_key)
values (pg_temp.u(1), 'digest', 't', 'b', 'delete-test:1');
insert into public.mandi_reports (mandi_id, user_id, crowd_level, market_open, reporter_lat, reporter_lng, distance_m)
values (pg_temp.m(), pg_temp.u(1), 'high', true, 16.30, 80.44, 10);
insert into public.mandi_posts (mandi_id, user_id, text) values (pg_temp.m(), pg_temp.u(1), 'Delete test post text');
-- a sale of someone else: must survive
select pg_temp.as_user(pg_temp.u(4));
insert into public.sales (crop, quantity_q) values ('onion', 7);

do $$
begin
  perform pg_temp.check((select accepted_q from public.trips where pickup_village = 'Del Trip O') = 30,
    'setup: D booked 30 q on O''s trip');
end $$;

-- ------------------------------------------------------------ refused
select pg_temp.as_admin();
set local role anon;
do $$
begin
  perform public.delete_my_account();
  raise exception 'FAIL: anon could call delete_my_account';
exception when insufficient_privilege then null;
end $$;
reset role;

select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
set local role authenticated;
do $$
begin
  perform public.delete_my_account();
  raise exception 'FAIL: call without a user was accepted';
exception when raise_exception then
  if sqlerrm not like 'not_signed_in:%' then raise exception 'FAIL: wrong error "%"', sqlerrm; end if;
end $$;
reset role;

-- ------------------------------------------------------------ D deletes the account
select pg_temp.as_user(pg_temp.u(1));
select public.delete_my_account();
select pg_temp.as_admin();

do $$
declare d uuid := pg_temp.u(1);
begin
  perform pg_temp.check(not exists (select 1 from auth.users where id = d), 'auth user deleted');
  perform pg_temp.check(not exists (select 1 from public.profiles where id = d), 'profile deleted');
  perform pg_temp.check(not exists (select 1 from public.sales where user_id = d), 'sales deleted');
  perform pg_temp.check(not exists (select 1 from public.trips where owner_id = d), 'trips deleted');
  perform pg_temp.check(not exists (select 1 from public.trip_requests where requester_id = d), 'requests deleted');
  perform pg_temp.check(not exists (select 1 from public.trip_contacts where user_id = d), 'phone numbers deleted');
  perform pg_temp.check(not exists (select 1 from public.alert_rules where user_id = d), 'alert rules deleted');
  perform pg_temp.check(not exists (select 1 from public.device_tokens where user_id = d), 'device tokens deleted');
  perform pg_temp.check(not exists (select 1 from public.notifications where user_id = d), 'notifications deleted');
  perform pg_temp.check(not exists (select 1 from public.notification_prefs where user_id = d), 'prefs deleted');
  perform pg_temp.check(not exists (select 1 from public.mandi_reports where user_id = d), 'reports deleted');
  perform pg_temp.check(not exists (select 1 from public.mandi_posts where user_id = d), 'posts deleted');

  -- members of D's trip were told it is cancelled
  perform pg_temp.check(exists (select 1 from public.notifications
                                 where user_id = pg_temp.u(2) and type = 'trip_cancelled'), 'M1 (accepted) notified');
  perform pg_temp.check(exists (select 1 from public.notifications
                                 where user_id = pg_temp.u(3) and type = 'trip_cancelled'), 'M2 (pending) notified');
  perform pg_temp.check(not exists (select 1 from public.notifications n
                                     where n.user_id in (pg_temp.u(2), pg_temp.u(3))
                                       and n.body like '%9000000101%'), 'D''s phone not in any notification');

  -- O's trip got D's 30 q back, O's data untouched
  perform pg_temp.check((select accepted_q from public.trips where pickup_village = 'Del Trip O') = 0,
    'D''s space on O''s trip freed');
  perform pg_temp.check((select status from public.trips where pickup_village = 'Del Trip O') = 'open', 'O''s trip still open');
  perform pg_temp.check(exists (select 1 from public.sales where user_id = pg_temp.u(4)), 'other user''s sales kept');
  perform pg_temp.check((select count(*) from public.profiles where id in (pg_temp.u(2), pg_temp.u(3), pg_temp.u(4))) = 3,
    'other profiles kept');
end $$;

select 'ALL DELETE ACCOUNT TESTS PASSED' as result;
rollback;
