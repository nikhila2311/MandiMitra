-- Module 4 compare tests. Paste the whole file into the Supabase SQL Editor and Run
-- (after 006_compare.sql). ONE transaction ending in ROLLBACK: nothing is saved.
-- Success = last row says 'ALL COMPARE TESTS PASSED'; any failure raises 'FAIL ...'.
--
-- Own crop 'zz_cmp_crop', so real prices never interfere. Point P = (17.0, 80.0).
-- M1..M8 lie due north, M_i at 17.0 + 0.1*i (~11.1 km per step), all verified.
-- Red/FAQ modal: M1 10000, M2 10100 (newest row, Non-FAQ), M3 10200, M4 10300,
-- M5 10400, M6 9000, M7 12000, M8 11000.
--   nearest 5 = M1..M5, top price 5 = M7, M8, M5, M4, M3  ->  7 mandis (M6 out).
-- Extras that must NOT be candidates: U (unverified, 20000), S (verified, only a
-- 15-day-old price), F (~278 km away, 50000), and M6's White variety (99999).

begin;

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;

insert into public.crops (canonical_name, agmarknet_names) values ('zz_cmp_crop', '{}');

create temp table t_m (k text primary key, id bigint);
with ins as (
  insert into public.mandis (name, district, state, lat, lng, geocode_status)
  select 'ZZ Cmp ' || k, 'ZZ Dist', 'Andhra Pradesh', lat, 80.0, st
    from (values ('M1', 17.1, 'ok'), ('M2', 17.2, 'ok'), ('M3', 17.3, 'manual'), ('M4', 17.4, 'ok'),
                 ('M5', 17.5, 'ok'), ('M6', 17.6, 'ok'), ('M7', 17.7, 'ok'), ('M8', 17.8, 'ok'),
                 ('U', 17.05, 'needs_review'), ('S', 17.02, 'ok'), ('F', 19.5, 'ok')) v(k, lat, st)
  returning id, name)
insert into t_m select replace(name, 'ZZ Cmp ', ''), id from ins;
grant select on t_m to authenticated;
create function pg_temp.m(k text) returns bigint language sql stable as $$ select id from t_m where t_m.k = m.k $$;

insert into public.prices (mandi_id, crop_id, variety, grade, arrival_date, min_price, max_price, modal_price, source)
select pg_temp.m(v.mk), (select id from public.crops where canonical_name = 'zz_cmp_crop'),
       v.variety, v.grade, public.ist_today() - v.ago, v.modal - 500, v.modal + 500, v.modal, 'test'
  from (values
    ('M1', 'Red',   'FAQ',      1, 10000),
    ('M1', 'Red',   'Grade A',  1, 15000),   -- same day: FAQ preferred
    ('M2', 'Red',   'FAQ',      5,  8000),   -- older
    ('M2', 'Red',   'Non-FAQ',  1, 10100),   -- newest wins
    ('M3', 'Red',   'FAQ',      2, 10200),
    ('M4', 'Red',   'FAQ',      2, 10300),
    ('M5', 'Red',   'FAQ',      0, 10400),
    ('M6', 'Red',   'FAQ',      3,  9000),
    ('M6', 'White', 'FAQ',      3, 99999),
    ('M7', 'Red',   'FAQ',      4, 12000),
    ('M8', 'Red',   'FAQ',      6, 11000),
    ('U',  'Red',   'FAQ',      1, 20000),
    ('S',  'Red',   'FAQ',     15, 30000),
    ('F',  'Red',   'FAQ',      1, 50000)
  ) v(mk, variety, grade, ago, modal);

-- a cached road distance for M2 from P's cell, and one from another cell
insert into public.road_distances (origin_cell, mandi_id, distance_km, duration_min, provider) values
  (public.origin_cell(17.0, 80.0), pg_temp.m('M2'), 27.4, 41, 'ors'),
  ('9999:9999',                    pg_temp.m('M3'), 99.0, 99, 'ors');

insert into auth.users (id, aud, role, email) values
  ('06000000-0000-4000-8000-000000000006', 'authenticated', 'authenticated', 'cmp-test@example.invalid');
insert into public.profiles (id, full_name, village, district, state, crops) values
  ('06000000-0000-4000-8000-000000000006', 'Cmp Test', 'Pedakakani', 'Guntur', 'Andhra Pradesh', '{red_chilli}');

-- ------------------------------------------------------------ as a signed-in user
select set_config('request.jwt.claims',
  json_build_object('sub', '06000000-0000-4000-8000-000000000006', 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare
  names text;
  r record;
  n int;
begin
  -- origin cell (~1 km grid), same formula as the Edge Function
  perform pg_temp.check(public.origin_cell(16.305, 80.449) = '1630:8044', 'origin_cell 16.305,80.449');
  perform pg_temp.check(public.origin_cell(17.0, 80.0) = '1700:8000', 'origin_cell 17,80');

  -- 1. nearest 5 + top-price 5, deduplicated, sorted by distance
  select string_agg(replace(mandi_name, 'ZZ Cmp ', ''), ',' order by ord) into names
    from (select c.*, row_number() over () ord
            from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red') c) q;
  perform pg_temp.check(names = 'M1,M2,M3,M4,M5,M7,M8', 'candidates: got ' || coalesce(names, 'none'));

  select string_agg(replace(mandi_name, 'ZZ Cmp ', '') || '=' || pick_reason, ',' order by straight_km) into names
    from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red');
  perform pg_temp.check(names = 'M1=nearest,M2=nearest,M3=nearest+price,M4=nearest+price,M5=nearest+price,M7=price,M8=price',
                        'pick reasons: got ' || names);

  -- 2. one price per mandi: newest date, then FAQ, then highest modal
  select * into r from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red') where mandi_id = pg_temp.m('M1');
  perform pg_temp.check(r.modal_price = 10000 and r.grade = 'FAQ', 'M1 uses FAQ 10000, not Grade A');
  select * into r from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red') where mandi_id = pg_temp.m('M2');
  perform pg_temp.check(r.modal_price = 10100 and r.days_old = 1, 'M2 uses the newest row (10100, 1 day)');
  perform pg_temp.check(r.min_price = 9600 and r.max_price = 10600, 'M2 min/max carried');
  perform pg_temp.check(r.straight_km between 22.0 and 22.5, 'M2 straight km ~22.2, got ' || r.straight_km);

  -- 3. cached road distance only from the same origin cell
  perform pg_temp.check(r.road_km = 27.4 and r.road_minutes = 41, 'M2 road distance from cache');
  select * into r from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red') where mandi_id = pg_temp.m('M3');
  perform pg_temp.check(r.road_km is null, 'M3 cache is for another cell -> null');
  select * into r from public.compare_candidates(17.004, 80.006, 'zz_cmp_crop', 'Red') where mandi_id = pg_temp.m('M2');
  perform pg_temp.check(r.road_km = 27.4, 'a point in the same ~1 km cell reuses the cache');

  -- 4. exclusions: unverified location, 14-day cutoff, radius
  perform pg_temp.check(not exists (select 1 from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red')
                                     where mandi_id in (pg_temp.m('U'), pg_temp.m('S'), pg_temp.m('F'))),
                        'unverified / stale / far mandis excluded');
  perform pg_temp.check(exists (select 1 from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red', 400)
                                 where mandi_id = pg_temp.m('F') and pick_reason = 'price'),
                        'far mandi included with a 400 km radius');

  -- 5. variety filter: White (99999 at M6) only without a variety
  perform pg_temp.check(not exists (select 1 from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red')
                                     where variety <> 'Red'), 'Red filter returns only Red');
  select * into r from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', null) where mandi_id = pg_temp.m('M6');
  perform pg_temp.check(r.modal_price = 99999 and r.pick_reason = 'price', 'any variety: M6 White is the top price');

  -- 6. p_max caps the list (nearest first)
  select count(*) into n from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red', 200, 3);
  perform pg_temp.check(n = 3, 'p_max 3 -> 3 rows, got ' || n);

  -- 7. "no recent price": S traded in the last 90 days but not in 14
  select string_agg(replace(mandi_name, 'ZZ Cmp ', ''), ',') into names
    from public.compare_no_recent(17.0, 80.0, 'zz_cmp_crop', 'Red');
  perform pg_temp.check(names = 'S', 'no-recent list: got ' || coalesce(names, 'none'));

  -- 8. reference tables readable, placeholders marked
  select count(*) into n from public.vehicle_types where source like 'placeholder%';
  perform pg_temp.check(n >= 4, 'vehicle types seeded as placeholders');
  select count(*) into n from public.cost_defaults where crop is null and source like 'placeholder%';
  perform pg_temp.check(n = 2, 'one all-crop placeholder row per state');

  -- 9. writes refused for users
  begin
    insert into public.road_distances (origin_cell, mandi_id, distance_km, duration_min)
    values ('1:1', pg_temp.m('M1'), 1, 1);
    perform pg_temp.check(false, 'user could write road_distances');
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.road_distance_calls limit 1;
    perform pg_temp.check(false, 'user could read road_distance_calls');
  exception when insufficient_privilege then null;
  end;

  -- 10. profiles.cost_overrides: default {}, own row writable, must be an object
  update public.profiles set cost_overrides = '{"commission_pct": 1.5}'
   where id = '06000000-0000-4000-8000-000000000006';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 1, 'user can save own cost_overrides');
  begin
    update public.profiles set cost_overrides = '[1]' where id = '06000000-0000-4000-8000-000000000006';
    perform pg_temp.check(false, 'array cost_overrides must be rejected');
  exception when check_violation then null;
  end;
end $$;

-- ------------------------------------------------------------ anon is refused
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
set local role anon;
do $$
begin
  begin
    perform * from public.compare_candidates(17.0, 80.0, 'zz_cmp_crop', 'Red');
    raise exception 'FAIL: anon could call compare_candidates';
  exception when insufficient_privilege then null;
  end;
  begin
    perform * from public.road_distances limit 1;
    raise exception 'FAIL: anon could read road_distances';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
select 'ALL COMPARE TESTS PASSED' as result;
rollback;
