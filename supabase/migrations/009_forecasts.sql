-- MandiMitra Module 6: sell-now-or-wait price forecasts.
-- Run once in the Supabase SQL Editor (re-runnable).
--
-- forecasts        : one row per (mandi, crop, variety, made_on, horizon), written daily
--                    by data_pipeline/ml/predict.py (service role) - only for crop x
--                    horizon combinations that passed the backtest gate (tier
--                    'direction' or 'range').
-- forecast_metrics : backtest results per crop x horizon per model version, written
--                    weekly by data_pipeline/ml/train.py.
-- Tiers: 'direction' -> range + sell/wait verdict; 'range' -> likely range only, no
--        verdict; 'none' -> app shows "No reliable forecast".
-- Public read; writes only via the service role (bypasses RLS; no write policies).

create table if not exists public.forecasts (
  id               bigint generated always as identity primary key,
  mandi_id         bigint   not null references public.mandis(id) on delete cascade,
  crop             text     not null references public.crops(canonical_name),
  variety          text     not null,
  made_on          date     not null,
  horizon_days     smallint not null check (horizon_days in (1, 3, 5, 7)),
  low              numeric(10,2) not null check (low > 0),
  mid              numeric(10,2) not null,
  high             numeric(10,2) not null,
  last_price       numeric(10,2) not null check (last_price > 0),
  last_price_date  date     not null check (last_price_date <= made_on),
  tier             text     not null check (tier in ('direction', 'range')),
  model_version    text     not null,
  created_at       timestamptz not null default now(),
  check (low <= mid and mid <= high),
  unique (mandi_id, crop, variety, made_on, horizon_days)
);
create index if not exists forecasts_lookup_idx
  on public.forecasts (mandi_id, crop, variety, horizon_days, made_on desc);
create index if not exists forecasts_made_on_idx on public.forecasts (made_on);

create table if not exists public.forecast_metrics (
  id               bigint generated always as identity primary key,
  crop             text     not null references public.crops(canonical_name),
  horizon_days     smallint not null check (horizon_days in (1, 3, 5, 7)),
  n                integer  not null check (n >= 0),
  mae_model        numeric(10,2) not null,
  mae_baseline     numeric(10,2) not null,
  best_baseline    text     not null check (best_baseline in ('naive', 'snaive', 'ma7')),
  improvement_pct  numeric(6,2) not null,
  ci_low           numeric(6,2),
  ci_high          numeric(6,2),
  folds_won        smallint,
  n_folds          smallint,
  hit_rate         numeric(5,4) check (hit_rate between 0 and 1),
  coverage         numeric(5,4) not null check (coverage between 0 and 1),
  avg_width_pct    numeric(6,2) not null,
  tier             text     not null check (tier in ('direction', 'range', 'none')),
  published        boolean  generated always as (tier <> 'none') stored,
  trained_at       timestamptz not null default now(),
  model_version    text     not null,
  unique (crop, horizon_days, model_version)
);
create index if not exists forecast_metrics_latest_idx
  on public.forecast_metrics (crop, horizon_days, trained_at desc);

alter table public.forecasts        enable row level security;
alter table public.forecast_metrics enable row level security;

drop policy if exists "public read forecasts" on public.forecasts;
create policy "public read forecasts" on public.forecasts
  for select to anon, authenticated using (true);
drop policy if exists "public read forecast_metrics" on public.forecast_metrics;
create policy "public read forecast_metrics" on public.forecast_metrics
  for select to anon, authenticated using (true);

revoke insert, update, delete, truncate on public.forecasts        from anon, authenticated;
revoke insert, update, delete, truncate on public.forecast_metrics from anon, authenticated;
grant select on public.forecasts, public.forecast_metrics to anon, authenticated;
grant all on public.forecasts, public.forecast_metrics to service_role;

-- ------------------------------------------------------------ forecast_for
-- Always 4 rows (horizons 1, 3, 5, 7) with the crop's latest metrics for that horizon
-- (null if never trained). Forecast columns are filled only when the latest metrics
-- for that crop x horizon are published (tier <> 'none') AND a forecast for this
-- mandi/crop/variety was made in the last p_max_age_days days (newest made_on wins).
-- A crop x horizon that loses its tier at a retrain stops showing old forecasts at once.
drop function if exists public.forecast_for(bigint, text, text, integer);
create or replace function public.forecast_for(
  p_mandi_id      bigint,
  p_crop          text,
  p_variety       text,
  p_max_age_days  integer default 3)
returns table (
  horizon_days     smallint,
  made_on          date,
  low              numeric,
  mid              numeric,
  high             numeric,
  last_price       numeric,
  last_price_date  date,
  tier             text,
  model_version    text,
  n                integer,
  mae_model        numeric,
  mae_baseline     numeric,
  improvement_pct  numeric,
  hit_rate         numeric,
  coverage         numeric,
  avg_width_pct    numeric,
  metrics_tier     text,
  trained_at       timestamptz)
language sql
stable
security invoker
set search_path = ''
as $$
  with h(horizon_days) as (values (1::smallint), (3::smallint), (5::smallint), (7::smallint)),
  m as (
    select distinct on (fm.horizon_days) fm.*
      from public.forecast_metrics fm
     where fm.crop = p_crop
     order by fm.horizon_days, fm.trained_at desc, fm.id desc
  ),
  f as (
    select distinct on (fc.horizon_days) fc.*
      from public.forecasts fc
     where fc.mandi_id = p_mandi_id
       and fc.crop = p_crop
       and fc.variety = p_variety
       and fc.made_on >= public.ist_today() - greatest(coalesce(p_max_age_days, 3), 0)
     order by fc.horizon_days, fc.made_on desc
  )
  select h.horizon_days,
         f.made_on, f.low, f.mid, f.high, f.last_price, f.last_price_date,
         case when f.id is not null then m.tier end,
         f.model_version,
         m.n, m.mae_model, m.mae_baseline, m.improvement_pct, m.hit_rate, m.coverage,
         m.avg_width_pct, coalesce(m.tier, 'none'), m.trained_at
    from h
    left join m on m.horizon_days = h.horizon_days
    left join f on f.horizon_days = h.horizon_days and m.published
   order by h.horizon_days
$$;

-- The tables are public-read; the RPC is for the signed-in app (like 005/006).
revoke all on function public.forecast_for(bigint, text, text, integer) from public, anon;
grant execute on function public.forecast_for(bigint, text, text, integer)
  to authenticated, service_role;
