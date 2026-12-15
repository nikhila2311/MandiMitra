-- 011 chart-series tests. Paste into the Supabase SQL Editor and Run (after 011).
-- One transaction ending in ROLLBACK; uses its own crop and mandi.
-- Success = last row 'ALL CHART SERIES TESTS PASSED'.
--
-- Rule (same as the forecast): per day, the FAQ grade if reported, else the
-- median modal of the grades; min/max from the rows used; grade = the grade
-- used (null when it is a median of several).

begin;

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;

insert into public.crops (canonical_name, agmarknet_names) values ('zz_chart_crop', '{}');
insert into public.mandis (name, district, state, lat, lng, geocode_status)
values ('ZZ Chart Mandi', 'ZZ Dist', 'Andhra Pradesh', 18.5, 84.1, 'manual');

-- (variety, grade, days ago, min, max, modal)
insert into public.prices (mandi_id, crop_id, variety, grade, arrival_date, min_price, max_price, modal_price, source)
select (select id from public.mandis where name = 'ZZ Chart Mandi'),
       (select id from public.crops where canonical_name = 'zz_chart_crop'),
       v.variety, v.grade, public.ist_today() - v.ago, v.mn, v.mx, v.modal, 'test'
  from (values
    ('Paddy', 'FAQ',    1, 2300, 2500, 2400),   -- FAQ wins over the other grade that day
    ('Paddy', 'Fine',   1, 3200, 3500, 3400),
    ('Paddy', 'Local',  2, 2000, 2200, 2100),   -- no FAQ: median of three = 3000
    ('Paddy', 'Fine',   2, 2900, 3100, 3000),
    ('Paddy', 'Bold',   2, 3500, 3700, 3600),
    ('Paddy', 'Local',  3, 3300, 3400, 3350),   -- a single non-FAQ grade
    ('Other', 'FAQ',    3, 9000, 9900, 9500),   -- other variety: not in the Paddy chart
    ('Paddy', 'Local', 40, 1000, 1000, 1000)    -- outside 30 days
  ) v(variety, grade, ago, mn, mx, modal);

do $$
declare r record; n int;
  mid bigint := (select id from public.mandis where name = 'ZZ Chart Mandi');
begin
  select count(*) into n from public.price_history(mid, 'zz_chart_crop', 'Paddy');
  perform pg_temp.check(n = 3, '3 days in 30 for Paddy, got ' || n);

  select * into r from public.price_history(mid, 'zz_chart_crop', 'Paddy') where arrival_date = public.ist_today() - 1;
  perform pg_temp.check(r.modal_price = 2400 and r.min_price = 2300 and r.max_price = 2500 and r.grade = 'FAQ'
                        and r.grades = 1, 'FAQ day: FAQ row only (not the Fine row)');

  select * into r from public.price_history(mid, 'zz_chart_crop', 'Paddy') where arrival_date = public.ist_today() - 2;
  perform pg_temp.check(r.modal_price = 3000 and r.min_price = 2000 and r.max_price = 3700 and r.grade is null
                        and r.grades = 3, 'no FAQ: median 3000 of three grades, grade null');

  select * into r from public.price_history(mid, 'zz_chart_crop', 'Paddy') where arrival_date = public.ist_today() - 3;
  perform pg_temp.check(r.modal_price = 3350 and r.grade = 'Local', 'single non-FAQ grade is named');

  select * into r from public.price_history(mid, 'zz_chart_crop', null) where arrival_date = public.ist_today() - 3;
  perform pg_temp.check(r.modal_price = 9500 and r.grade = 'FAQ', 'all varieties: FAQ rule still applies');
end $$;

-- signed-in users only
set local role anon;
do $$
begin
  perform * from public.price_history(1, 'paddy');
  raise exception 'FAIL: anon could call price_history';
exception when insufficient_privilege then null;
end $$;
reset role;

select 'ALL CHART SERIES TESTS PASSED' as result;
rollback;
