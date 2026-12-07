-- Module 6 forecast tests. Paste the whole file into the Supabase SQL Editor and Run
-- (after 009_forecasts.sql). ONE transaction ending in ROLLBACK: nothing is saved.
-- Success = last row says 'ALL FORECAST TESTS PASSED'.
--
--   constraints: horizons 1/3/5/7, low <= mid <= high, tier, unique key, published
--   forecast_for: always 4 horizons; newest metrics decide the tier; unpublished
--     (tier none) hides forecasts; newest made_on wins; stale forecasts hidden
--   access: anon/authenticated read tables but can't write; RPC signed-in only

begin;

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;
grant execute on function pg_temp.check(boolean, text) to anon, authenticated;

create temp table t_ids (k text primary key, v bigint);
grant select on t_ids to anon, authenticated;

insert into public.mandis (name, district, state, geocode_status)
values ('Forecast Test Mandi', 'Guntur', 'Andhra Pradesh', 'pending');
insert into t_ids values ('m', (select id from public.mandis where name = 'Forecast Test Mandi'));

-- metrics: paddy h1 direction; h3 old 'direction' then newer 'none'; h5 range; h7 none.
insert into public.forecast_metrics (crop, horizon_days, n, mae_model, mae_baseline, best_baseline,
  improvement_pct, ci_low, ci_high, folds_won, n_folds, hit_rate, coverage, avg_width_pct, tier,
  trained_at, model_version) values
  ('paddy', 1, 100, 50, 55, 'naive', 9.1, 4, 12, 6, 6, 0.62, 0.84, 5.5, 'direction', now() - interval '7 days', 'v1'),
  ('paddy', 1, 120, 52, 57, 'naive', 8.8, 4, 12, 6, 6, 0.63, 0.85, 5.6, 'direction', now(), 'v2'),
  ('paddy', 3, 100, 60, 66, 'naive', 9.0, 3, 11, 5, 6, 0.60, 0.83, 6.0, 'direction', now() - interval '7 days', 'v1'),
  ('paddy', 3, 100, 66, 66, 'naive', 0.0, -2, 2, 2, 6, 0.50, 0.95, 6.0, 'none', now(), 'v2'),
  ('paddy', 5, 100, 70, 72, 'naive', 2.8, -1, 6, 3, 6, 0.55, 0.80, 7.0, 'range', now(), 'v2'),
  ('paddy', 7, 100, 80, 79, 'naive', -1.0, -4, 2, 2, 6, 0.50, 0.60, 7.5, 'none', now(), 'v2');

-- forecasts for this mandi (variety 'BPT'); made today unless said otherwise.
insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
  last_price, last_price_date, tier, model_version)
select (select v from t_ids where k = 'm'), 'paddy', 'BPT', public.ist_today() - x.age, x.h,
       x.lo, x.mid, x.hi, 2000, public.ist_today() - x.age, x.tier, 'v2'
  from (values (1, 0, 1950, 2010, 2080, 'direction'),
               (1, 2, 1900, 1990, 2050, 'direction'),   -- older: must lose to age 0
               (3, 0, 1900, 2000, 2100, 'direction'),   -- tier now none: hidden
               (5, 5, 1900, 2000, 2100, 'range'),       -- too old (> 3 days): hidden
               (7, 0, 1900, 2000, 2100, 'range'))       -- tier none: hidden
       as x(h, age, lo, mid, hi, tier);

-- ------------------------------------------------------------ constraints
do $$
declare m bigint := (select v from t_ids where k = 'm');
begin
  begin
    insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
      last_price, last_price_date, tier, model_version)
    values (m, 'paddy', 'BPT', public.ist_today(), 2, 1, 2, 3, 2, public.ist_today(), 'range', 'x');
    perform pg_temp.check(false, 'horizon 2 must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
      last_price, last_price_date, tier, model_version)
    values (m, 'paddy', 'X', public.ist_today(), 1, 2100, 2000, 2200, 2000, public.ist_today(), 'range', 'x');
    perform pg_temp.check(false, 'low > mid must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
      last_price, last_price_date, tier, model_version)
    values (m, 'paddy', 'X', public.ist_today(), 1, 1, 2, 3, 2, public.ist_today(), 'none', 'x');
    perform pg_temp.check(false, 'tier none must not be stored as a forecast');
  exception when check_violation then null; end;
  begin
    insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
      last_price, last_price_date, tier, model_version)
    values (m, 'paddy', 'X', public.ist_today(), 1, 1, 2, 3, 2, public.ist_today() + 1, 'range', 'x');
    perform pg_temp.check(false, 'last price after made_on must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
      last_price, last_price_date, tier, model_version)
    values (m, 'paddy', 'BPT', public.ist_today(), 1, 1, 2, 3, 2, public.ist_today(), 'range', 'x');
    perform pg_temp.check(false, 'duplicate (mandi, crop, variety, made_on, h) must be rejected');
  exception when unique_violation then null; end;
  -- upsert on the unique key replaces the row (what predict.py relies on)
  insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
    last_price, last_price_date, tier, model_version)
  values (m, 'paddy', 'BPT', public.ist_today(), 1, 1950, 2010, 2080, 2000, public.ist_today(), 'direction', 'v2')
  on conflict (mandi_id, crop, variety, made_on, horizon_days)
  do update set low = excluded.low, mid = excluded.mid, high = excluded.high;
  perform pg_temp.check((select count(*) from public.forecasts where mandi_id = m and horizon_days = 1
                          and made_on = public.ist_today()) = 1, 'upsert keeps one row');
  perform pg_temp.check((select published from public.forecast_metrics
                          where crop = 'paddy' and horizon_days = 5 and model_version = 'v2'),
                        'range tier is published');
  perform pg_temp.check(not (select published from public.forecast_metrics
                              where crop = 'paddy' and horizon_days = 7),
                        'none tier is not published');
end $$;

-- ------------------------------------------------------------ forecast_for (signed in)
set local role authenticated;
do $$
declare m bigint := (select v from t_ids where k = 'm'); r record; cnt int;
begin
  select count(*) into cnt from public.forecast_for(m, 'paddy', 'BPT');
  perform pg_temp.check(cnt = 4, 'always 4 horizons');

  select * into r from public.forecast_for(m, 'paddy', 'BPT') where horizon_days = 1;
  perform pg_temp.check(r.mid = 2010 and r.low = 1950 and r.high = 2080, 'h1: newest made_on wins');
  perform pg_temp.check(r.tier = 'direction' and r.metrics_tier = 'direction', 'h1 direction');
  perform pg_temp.check(r.model_version = 'v2' and r.n = 120, 'h1 uses newest metrics');
  perform pg_temp.check(r.last_price = 2000 and r.made_on = public.ist_today(), 'h1 last price');

  select * into r from public.forecast_for(m, 'paddy', 'BPT') where horizon_days = 3;
  perform pg_temp.check(r.mid is null and r.tier is null, 'h3: newest metrics none -> no forecast');
  perform pg_temp.check(r.metrics_tier = 'none' and r.mae_model = 66, 'h3 metrics still returned');

  select * into r from public.forecast_for(m, 'paddy', 'BPT') where horizon_days = 5;
  perform pg_temp.check(r.mid is null and r.metrics_tier = 'range', 'h5: 5-day-old forecast hidden');
  select * into r from public.forecast_for(m, 'paddy', 'BPT', 7) where horizon_days = 5;
  perform pg_temp.check(r.mid = 2000 and r.tier = 'range', 'h5 visible with max age 7');

  select * into r from public.forecast_for(m, 'paddy', 'BPT') where horizon_days = 7;
  perform pg_temp.check(r.mid is null and r.metrics_tier = 'none', 'h7 unpublished');

  select count(*) into cnt from public.forecast_for(m, 'paddy', 'Other') where mid is not null;
  perform pg_temp.check(cnt = 0, 'other variety: no forecasts');
  select count(*) into cnt from public.forecast_for(m, 'tomato', 'BPT')
   where metrics_tier = 'none' and n is null;
  perform pg_temp.check(cnt = 4, 'crop never trained: 4 rows, tier none');

  -- read ok, writes refused
  perform pg_temp.check((select count(*) from public.forecasts where mandi_id = m) = 5, 'authenticated reads forecasts');
  begin
    insert into public.forecast_metrics (crop, horizon_days, n, mae_model, mae_baseline, best_baseline,
      improvement_pct, coverage, avg_width_pct, tier, model_version)
    values ('paddy', 1, 1, 1, 1, 'naive', 0, 0.8, 1, 'direction', 'hack');
    perform pg_temp.check(false, 'authenticated must not insert metrics');
  exception when insufficient_privilege then null; end;
  begin
    update public.forecasts set mid = 9999 where mandi_id = m;
    perform pg_temp.check(false, 'authenticated must not update forecasts');
  exception when insufficient_privilege then null; end;
  begin
    delete from public.forecasts where mandi_id = m;
    perform pg_temp.check(false, 'authenticated must not delete forecasts');
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- ------------------------------------------------------------ anon
set local role anon;
do $$
declare m bigint := (select v from t_ids where k = 'm');
begin
  perform pg_temp.check((select count(*) from public.forecast_metrics where crop = 'paddy') = 6, 'anon reads metrics');
  perform pg_temp.check((select count(*) from public.forecasts where mandi_id = m) = 5, 'anon reads forecasts');
  begin
    insert into public.forecasts (mandi_id, crop, variety, made_on, horizon_days, low, mid, high,
      last_price, last_price_date, tier, model_version)
    values (m, 'paddy', 'Y', public.ist_today(), 1, 1, 2, 3, 2, public.ist_today(), 'range', 'x');
    perform pg_temp.check(false, 'anon must not insert forecasts');
  exception when insufficient_privilege then null; end;
  begin
    perform * from public.forecast_for(m, 'paddy', 'BPT');
    perform pg_temp.check(false, 'anon must not call forecast_for');
  exception when insufficient_privilege then null; end;
end $$;
reset role;

select 'ALL FORECAST TESTS PASSED' as result;
rollback;
