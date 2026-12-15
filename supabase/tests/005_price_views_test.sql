-- Module 3 price-view tests. Paste the whole file into the Supabase SQL Editor and Run
-- (after 005_price_views.sql). Everything happens inside ONE transaction that ends in
-- ROLLBACK: the test crop, mandis, prices and user below are never saved.
-- Success = the last result row says 'ALL PRICE VIEW TESTS PASSED'.
-- Any failed check raises an error ('FAIL ...') and the whole run is rolled back.
--
-- Uses its own crop 'zz_test_crop' so real prices never affect the results.
-- Test point P = (17.0, 80.0). Mandis (distance from P):
--   A ok        (17.0, 80.0)    0 km     B ok      (17.5, 80.0)  ~55.6 km
--   C ok        (19.0, 80.0) ~222 km     F manual  (17.2, 80.0)  ~22.2 km
--   D needs_review, no coords            E needs_review (17.1, 80.0) - not verified
-- Dates are relative to India today (T).

begin;

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;

-- ------------------------------------------------------------ setup (as postgres)
insert into public.crops (canonical_name, agmarknet_names) values ('zz_test_crop', '{}');

create temp table t_m (k text primary key, id bigint);
with ins as (
  insert into public.mandis (name, district, state, lat, lng, geocode_status) values
    ('ZZ Test A', 'ZZ Dist', 'Andhra Pradesh', 17.0, 80.0, 'ok'),
    ('ZZ Test B', 'ZZ Dist', 'Andhra Pradesh', 17.5, 80.0, 'ok'),
    ('ZZ Test C', 'ZZ Dist', 'Andhra Pradesh', 19.0, 80.0, 'ok'),
    ('ZZ Test D', 'ZZ Dist', 'Telangana',      null, null, 'needs_review'),
    ('ZZ Test E', 'ZZ Dist', 'Telangana',      17.1, 80.0, 'needs_review'),
    ('ZZ Test F', 'ZZ Dist', 'Telangana',      17.2, 80.0, 'manual')
  returning id, name)
insert into t_m select right(name, 1), id from ins;
grant select on t_m to authenticated;

create function pg_temp.m(k text) returns bigint language sql stable as
  $$ select id from t_m where t_m.k = m.k $$;

-- (mandi, variety, grade, days ago, min, max, modal)
insert into public.prices (mandi_id, crop_id, variety, grade, arrival_date,
                           min_price, max_price, modal_price, source)
select pg_temp.m(v.mk), (select id from public.crops where canonical_name = 'zz_test_crop'),
       v.variety, v.grade, public.ist_today() - v.ago, v.mn, v.mx, v.modal, 'test'
  from (values
    ('A', 'Red',   'FAQ',      1, 27000, 28000, 27500),   -- latest Red/FAQ at A
    ('A', 'Red',   'FAQ',      3, 25000, 26500, 26000),   -- older, must not be chosen
    ('A', 'Red',   'Grade A',  1, 28000, 29000, 28500),   -- same day, other grade
    ('A', 'Red',   'Non-FAQ', 20, 20000, 21000, 20500),   -- outside 14 days
    ('A', 'Red',   'FAQ',     29, 24000, 25000, 24500),   -- in 30-day history
    ('A', 'Red',   'FAQ',     30, 23000, 24000, 23500),   -- outside 30-day history
    ('A', 'White', 'FAQ',      0, 15000, 16000, 15500),
    ('A', 'Old',   'FAQ',     14, 10000, 11000, 10500),   -- exactly 14 days: kept
    ('A', 'Older', 'FAQ',     15, 10000, 11000, 10500),   -- 15 days: dropped
    ('A', 'Ancient','FAQ',    31, 10000, 11000, 10500),   -- not in crop_varieties
    ('B', 'Red',   'FAQ',      0, 27500, 28500, 28000),
    ('C', 'Red',   'FAQ',      0, 29000, 31000, 30000),   -- outside 150 km
    ('C', 'Far',   'FAQ',      0, 29000, 31000, 30000),   -- variety only seen far away
    ('D', 'Red',   'FAQ',      2, 24000, 26000, 25000),
    ('E', 'White', 'Local',    5, 15000, 15500, 15200),
    ('F', 'White', 'FAQ',      8, 15500, 16500, 16000)
  ) v(mk, variety, grade, ago, mn, mx, modal);

-- a signed-in test user (for access + profile checks)
insert into auth.users (id, aud, role, email) values
  ('05000000-0000-4000-8000-000000000005', 'authenticated', 'authenticated', 'price-test@example.invalid');
insert into public.profiles (id, full_name, village, district, state, crops) values
  ('05000000-0000-4000-8000-000000000005', 'Price Test', 'Pedakakani', 'Guntur', 'Andhra Pradesh', '{red_chilli}');

-- ------------------------------------------------------------ run the rest as that user
select set_config('request.jwt.claims',
  json_build_object('sub', '05000000-0000-4000-8000-000000000005', 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare
  r record;
  n int;
  names text;
  seen_null boolean := false;
begin
  -- 1. latest row chosen correctly
  select * into r from public.latest_prices
   where mandi_id = pg_temp.m('A') and variety = 'Red' and grade = 'FAQ';
  perform pg_temp.check(r.modal_price = 27500 and r.days_old = 1
                        and r.arrival_date = public.ist_today() - 1, 'latest row for A Red/FAQ is T-1 27500');
  perform pg_temp.check(r.mandi_name = 'ZZ Test A' and r.district = 'ZZ Dist' and r.lat = 17.0
                        and r.geocode_status = 'ok' and r.location_verified, 'latest_prices carries mandi columns');
  select count(*) into n from public.latest_prices where mandi_id = pg_temp.m('A') and variety = 'Red';
  perform pg_temp.check(n = 2, 'A Red has one latest row per grade (FAQ, Grade A), got ' || n);

  -- 2. 14-day cutoff
  perform pg_temp.check(not exists (select 1 from public.latest_prices
                         where mandi_id = pg_temp.m('A') and grade = 'Non-FAQ'), '20-day-old grade excluded');
  perform pg_temp.check(exists (select 1 from public.latest_prices
                         where mandi_id = pg_temp.m('A') and variety = 'Old' and days_old = 14), '14-day-old row kept');
  perform pg_temp.check(not exists (select 1 from public.latest_prices
                         where mandi_id = pg_temp.m('A') and variety = 'Older'), '15-day-old row excluded');

  -- 3. radius filter + distance sort + null-location mandis last
  select string_agg(distinct_name, ',' order by first_pos) into names from (
    select right(mandi_name, 1) as distinct_name, min(ord) as first_pos
      from (select x.*, row_number() over () as ord
              from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop') x) q
     group by mandi_name) z;
  perform pg_temp.check(names = 'A,F,B,D,E', 'mandi order nearest first, unverified last: got ' || coalesce(names, 'none'));

  perform pg_temp.check(not exists (select 1 from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop')
                                     where mandi_id = pg_temp.m('C')), 'mandi C (222 km) outside 150 km radius');
  perform pg_temp.check(exists (select 1 from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop', null, 300)
                                 where mandi_id = pg_temp.m('C')), 'mandi C inside 300 km radius');

  for r in select * from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop') loop
    if r.distance_km is null then seen_null := true;
    elsif seen_null then perform pg_temp.check(false, 'a located row came after a null-distance row');
    end if;
  end loop;
  perform pg_temp.check(seen_null, 'null-location mandis are returned');

  select * into r from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop') where mandi_id = pg_temp.m('B') limit 1;
  perform pg_temp.check(r.distance_km between 55 and 56.2, 'B distance ~55.6 km, got ' || r.distance_km);
  select * into r from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop') where mandi_id = pg_temp.m('E') limit 1;
  perform pg_temp.check(r.distance_km is null and not r.location_verified, 'needs_review coords -> distance null');

  -- 4. variety filter
  select count(*), string_agg(distinct right(mandi_name, 1), ',' order by right(mandi_name, 1)) into n, names
    from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop', 'Red');
  perform pg_temp.check(names = 'A,B,D' and n = 4, 'Red rows at A(2 grades),B,D: got ' || n || ' ' || coalesce(names, ''));
  perform pg_temp.check(not exists (select 1 from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop', 'Red')
                                     where variety <> 'Red'), 'variety filter returns only Red');

  -- 5. p_limit counts mandis and keeps all rows of an included mandi
  select count(distinct mandi_id) into n from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop', null, 150, 2);
  perform pg_temp.check(n = 2, 'limit 2 -> 2 mandis, got ' || n);
  select count(*) into n from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop', null, 150, 2)
   where mandi_id = pg_temp.m('A');
  perform pg_temp.check(n = 4, 'all 4 latest rows of A kept under limit (Red FAQ, Red Grade A, White, Old), got ' || n);

  -- 6. crop_varieties: last 30 days, nearby (+ unverified mandis), most common first
  select string_agg(variety || ':' || row_count, ',' order by ord) into names
    from (select v.*, row_number() over () as ord
            from public.crop_varieties('zz_test_crop', 17.0, 80.0, 150) v) q;
  -- Red: A(T-1 FAQ, T-1 Grade A, T-3, T-20, T-29) + B + D = 7; White: A, E, F = 3;
  -- Old, Older = 1 each (name order); Ancient (T-31) and Far (only at C) excluded.
  perform pg_temp.check(names = 'Red:7,White:3,Old:1,Older:1', 'crop_varieties order/counts: got ' || coalesce(names, 'none'));

  -- 7. price_history: one row per day, 30-day window, one grade per day (011)
  select count(*) into n from public.price_history(pg_temp.m('A'), 'zz_test_crop', 'Red');
  perform pg_temp.check(n = 4, '30-day Red history at A has 4 days (T-29, T-20, T-3, T-1), got ' || n);
  select count(*) into n from public.price_history(pg_temp.m('A'), 'zz_test_crop', 'Red', 7);
  perform pg_temp.check(n = 2, '7-day history has 2 days, got ' || n);
  select * into r from public.price_history(pg_temp.m('A'), 'zz_test_crop', 'Red')
   where arrival_date = public.ist_today() - 1;
  -- since 011: the FAQ grade when reported that day (same rule as the forecast)
  perform pg_temp.check(r.min_price = 27000 and r.max_price = 28000 and r.modal_price = 27500 and r.grades = 1
                        and r.grade = 'FAQ', 'T-1 uses the FAQ grade only: 27000-28000, modal 27500');
  select string_agg(arrival_date::text, ',' order by ord) into names
    from (select h.arrival_date, row_number() over () as ord
            from public.price_history(pg_temp.m('A'), 'zz_test_crop', 'Red') h) q;
  perform pg_temp.check(names = (select string_agg((public.ist_today() - d)::text, ',' order by d desc)
                                   from unnest(array[29, 20, 3, 1]) d), 'history sorted oldest first');

  -- 8. profiles.crop_varieties: default {}, own row writable, must be an object
  select count(*) into n from public.profiles
   where id = '05000000-0000-4000-8000-000000000005' and crop_varieties = '{}'::jsonb;
  perform pg_temp.check(n = 1, 'crop_varieties defaults to {}');
  update public.profiles set crop_varieties = '{"red_chilli": "Red", "cotton": null}'
   where id = '05000000-0000-4000-8000-000000000005';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 1, 'user can save own crop_varieties');
  begin
    update public.profiles set crop_varieties = '["Red"]' where id = '05000000-0000-4000-8000-000000000005';
    perform pg_temp.check(false, 'crop_varieties array must be rejected');
  exception when check_violation then null;
  end;
end $$;

-- ------------------------------------------------------------ anon is refused
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
set local role anon;
do $$
begin
  begin
    perform * from public.nearby_latest_prices(17.0, 80.0, 'zz_test_crop');
    raise exception 'FAIL: anon could call nearby_latest_prices';
  exception when insufficient_privilege then null;
  end;
  begin
    perform * from public.latest_prices limit 1;
    raise exception 'FAIL: anon could read latest_prices';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
select 'ALL PRICE VIEW TESTS PASSED' as result;
rollback;
