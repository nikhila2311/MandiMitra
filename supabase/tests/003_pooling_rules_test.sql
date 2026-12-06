-- Module 8 database-rule tests. Paste the whole file into the Supabase SQL Editor and Run.
-- Everything happens inside ONE transaction that ends in ROLLBACK: the five test
-- users, profiles, trips, requests and phones below are never saved.
-- Success = the last result row says 'ALL POOLING RULE TESTS PASSED'.
-- Any failed check raises an error ('FAIL ...') and the whole run is rolled back.
--
--   (a) a non-member (and a pending requester) can't read other people's phones
--   (b) a non-owner can't accept a request (stranger, or the requester themself)
--   (c) accepting beyond vehicle capacity is refused
--   (+) can't request your own trip; requester can cancel only their own request

begin;

-- ------------------------------------------------------------ setup (as postgres)
-- A = owner, B = requester, C = stranger, D/E = more requesters
insert into auth.users (id, aud, role, email) values
  ('0a000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', 'pool-test-a@example.invalid'),
  ('0b000000-0000-4000-8000-00000000000b', 'authenticated', 'authenticated', 'pool-test-b@example.invalid'),
  ('0c000000-0000-4000-8000-00000000000c', 'authenticated', 'authenticated', 'pool-test-c@example.invalid'),
  ('0d000000-0000-4000-8000-00000000000d', 'authenticated', 'authenticated', 'pool-test-d@example.invalid'),
  ('0e000000-0000-4000-8000-00000000000e', 'authenticated', 'authenticated', 'pool-test-e@example.invalid');
insert into public.profiles (id, full_name, village, district, state, crops) values
  ('0a000000-0000-4000-8000-00000000000a', 'Test Owner A', 'Pedakakani', 'Guntur', 'Andhra Pradesh', '{red_chilli}'),
  ('0b000000-0000-4000-8000-00000000000b', 'Test B', 'Tenali', 'Guntur', 'Andhra Pradesh', '{red_chilli}'),
  ('0c000000-0000-4000-8000-00000000000c', 'Test C', 'Mangalagiri', 'Guntur', 'Andhra Pradesh', '{red_chilli}'),
  ('0d000000-0000-4000-8000-00000000000d', 'Test D', 'Tadikonda', 'Guntur', 'Andhra Pradesh', '{red_chilli}'),
  ('0e000000-0000-4000-8000-00000000000e', 'Test E', 'Ponnur', 'Guntur', 'Andhra Pradesh', '{red_chilli}');

-- helper: become a signed-in user for the following statements
create function pg_temp.as_user(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.as_admin() returns void language plpgsql as $$
begin
  perform set_config('role', 'none', true);   -- = RESET ROLE (back to the SQL Editor's role)
  perform set_config('request.jwt.claims', '', true);
end $$;
grant execute on function pg_temp.as_user(uuid) to authenticated;
grant execute on function pg_temp.as_admin() to authenticated;

-- ------------------------------------------------------------ A posts a trip: 50 q own, capacity 100
select pg_temp.as_user('0a000000-0000-4000-8000-00000000000a');
do $$
declare tid bigint;
begin
  insert into public.trips (owner_id, crop, quantity_q, mandi_id, travel_date, window_start, window_end,
                            pickup_village, pickup_lat, pickup_lng, vehicle_type, vehicle_capacity_q, vehicle_cost_rs)
  values ('0a000000-0000-4000-8000-00000000000a', 'red_chilli', 50,
          (select id from public.mandis where name = 'Guntur' and district = 'Guntur' limit 1),
          current_date + 1, '06:00', '12:00', 'Pedakakani', 16.343, 80.490, 'lorry', 100, 9000)
  returning id into tid;
  insert into public.trip_contacts (trip_id, user_id, phone)
  values (tid, '0a000000-0000-4000-8000-00000000000a', '9000000001');
  perform set_config('test.trip', tid::text, true);

  -- (+) own trip
  begin
    insert into public.trip_requests (trip_id, requester_id, quantity_q, pickup_village)
    values (tid, '0a000000-0000-4000-8000-00000000000a', 10, 'Pedakakani');
    raise exception 'FAIL (+): owner could request own trip';
  exception when others then
    if sqlerrm not like 'own_trip%' then raise; end if;
  end;
end $$;

-- ------------------------------------------------------------ B, D, E request; all add phones
select pg_temp.as_user('0b000000-0000-4000-8000-00000000000b');
do $$ begin
  insert into public.trip_requests (trip_id, requester_id, quantity_q, pickup_village)
  values (current_setting('test.trip')::bigint, '0b000000-0000-4000-8000-00000000000b', 30, 'Tenali');
  insert into public.trip_contacts (trip_id, user_id, phone)
  values (current_setting('test.trip')::bigint, '0b000000-0000-4000-8000-00000000000b', '9000000002');
end $$;
select pg_temp.as_user('0d000000-0000-4000-8000-00000000000d');
do $$ begin
  insert into public.trip_requests (trip_id, requester_id, quantity_q, pickup_village)
  values (current_setting('test.trip')::bigint, '0d000000-0000-4000-8000-00000000000d', 15, 'Tadikonda');
  insert into public.trip_contacts (trip_id, user_id, phone)
  values (current_setting('test.trip')::bigint, '0d000000-0000-4000-8000-00000000000d', '9000000004');
end $$;
select pg_temp.as_user('0e000000-0000-4000-8000-00000000000e');
do $$ begin
  insert into public.trip_requests (trip_id, requester_id, quantity_q, pickup_village)
  values (current_setting('test.trip')::bigint, '0e000000-0000-4000-8000-00000000000e', 10, 'Ponnur');
end $$;

-- ------------------------------------------------------------ (a) phones before acceptance
select pg_temp.as_user('0c000000-0000-4000-8000-00000000000c');   -- stranger C
do $$
declare n int;
begin
  select count(*) into n from public.trips where id = current_setting('test.trip')::bigint;
  if n <> 1 then raise exception 'FAIL (a): stranger should see the open trip, saw %', n; end if;
  select count(*) into n from public.trip_contacts where trip_id = current_setting('test.trip')::bigint;
  if n <> 0 then raise exception 'FAIL (a): stranger read % phone rows', n; end if;
  select count(*) into n from public.trip_requests where trip_id = current_setting('test.trip')::bigint;
  if n <> 0 then raise exception 'FAIL (a): stranger read % request rows', n; end if;
end $$;

select pg_temp.as_user('0b000000-0000-4000-8000-00000000000b');   -- pending requester B
do $$
declare n int;
begin
  select count(*) into n from public.trip_contacts
   where trip_id = current_setting('test.trip')::bigint and user_id <> '0b000000-0000-4000-8000-00000000000b';
  if n <> 0 then raise exception 'FAIL (a): pending requester read % other phones', n; end if;
end $$;

select pg_temp.as_user('0a000000-0000-4000-8000-00000000000a');   -- owner A, nobody accepted yet
do $$
declare n int;
begin
  select count(*) into n from public.trip_contacts
   where trip_id = current_setting('test.trip')::bigint and user_id <> '0a000000-0000-4000-8000-00000000000a';
  if n <> 0 then raise exception 'FAIL (a): owner read % phones of pending requesters', n; end if;
end $$;

-- ------------------------------------------------------------ (b) non-owner can't accept
select pg_temp.as_user('0c000000-0000-4000-8000-00000000000c');   -- stranger tries
do $$
declare n int;
begin
  update public.trip_requests set status = 'accepted'
   where trip_id = current_setting('test.trip')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL (b): stranger updated % requests', n; end if;
end $$;

select pg_temp.as_user('0b000000-0000-4000-8000-00000000000b');   -- requester tries to accept self
do $$
begin
  begin
    update public.trip_requests set status = 'accepted'
     where trip_id = current_setting('test.trip')::bigint
       and requester_id = '0b000000-0000-4000-8000-00000000000b';
    raise exception 'FAIL (b): requester accepted own request';
  exception when others then
    if sqlerrm not like 'not_allowed%' then raise; end if;
  end;
  -- requester can't cancel someone else's request either (invisible -> 0 rows)
  update public.trip_requests set status = 'cancelled'
   where trip_id = current_setting('test.trip')::bigint
     and requester_id = '0d000000-0000-4000-8000-00000000000d';
  if found then raise exception 'FAIL (b): B cancelled D''s request'; end if;
end $$;

select pg_temp.as_admin();
do $$
declare n int;
begin
  select count(*) into n from public.trip_requests
   where trip_id = current_setting('test.trip')::bigint and status <> 'pending';
  if n <> 0 then raise exception 'FAIL (b): % requests changed status', n; end if;
end $$;

-- ------------------------------------------------------------ owner accepts B (30) and D (15): 50+30+15 = 95
select pg_temp.as_user('0a000000-0000-4000-8000-00000000000a');
do $$ begin
  update public.trip_requests set status = 'accepted'
   where trip_id = current_setting('test.trip')::bigint
     and requester_id in ('0b000000-0000-4000-8000-00000000000b', '0d000000-0000-4000-8000-00000000000d');
  if (select accepted_q from public.trips where id = current_setting('test.trip')::bigint) <> 45 then
    raise exception 'FAIL: accepted_q not maintained';
  end if;
end $$;

-- ------------------------------------------------------------ (c) E (10 q) would make 105 > 100
do $$
begin
  begin
    update public.trip_requests set status = 'accepted'
     where trip_id = current_setting('test.trip')::bigint
       and requester_id = '0e000000-0000-4000-8000-00000000000e';
    raise exception 'FAIL (c): acceptance beyond capacity was allowed';
  exception when others then
    if sqlerrm not like 'over_capacity%' then raise; end if;
  end;
  -- and the vehicle can't be shrunk below what is booked
  begin
    update public.trips set vehicle_capacity_q = 90 where id = current_setting('test.trip')::bigint;
    raise exception 'FAIL (c): capacity reduced below booked quantity';
  exception when others then
    if sqlerrm not like 'over_capacity%' then raise; end if;
  end;
end $$;

-- ------------------------------------------------------------ (a) phones after acceptance
select pg_temp.as_user('0b000000-0000-4000-8000-00000000000b');   -- accepted B sees A, D and self
do $$
declare n int;
begin
  select count(*) into n from public.trip_contacts where trip_id = current_setting('test.trip')::bigint;
  if n <> 3 then raise exception 'FAIL (a): accepted member should see 3 phones (A, B, D), saw %', n; end if;
end $$;

select pg_temp.as_user('0e000000-0000-4000-8000-00000000000e');   -- E still pending, no phone stored
do $$
declare n int;
begin
  select count(*) into n from public.trip_contacts where trip_id = current_setting('test.trip')::bigint;
  if n <> 0 then raise exception 'FAIL (a): pending requester E read % phones', n; end if;
end $$;

select pg_temp.as_user('0c000000-0000-4000-8000-00000000000c');   -- stranger still nothing
do $$
declare n int;
begin
  select count(*) into n from public.trip_contacts where trip_id = current_setting('test.trip')::bigint;
  if n <> 0 then raise exception 'FAIL (a): stranger read % phones after acceptance', n; end if;
end $$;

-- ------------------------------------------------------------ requester cancels own accepted request
select pg_temp.as_user('0d000000-0000-4000-8000-00000000000d');
do $$
begin
  update public.trip_requests set status = 'cancelled'
   where trip_id = current_setting('test.trip')::bigint
     and requester_id = '0d000000-0000-4000-8000-00000000000d';
  if not found then raise exception 'FAIL: D could not cancel own request'; end if;
end $$;
select pg_temp.as_admin();
do $$ begin
  if (select accepted_q from public.trips where id = current_setting('test.trip')::bigint) <> 30 then
    raise exception 'FAIL: accepted_q not reduced after cancel';
  end if;
end $$;

select 'ALL POOLING RULE TESTS PASSED' as result;
rollback;
