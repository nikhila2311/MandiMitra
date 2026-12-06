-- MandiMitra Module 4: net-profit mandi comparison.
-- Run once in the Supabase SQL Editor (re-runnable).
--
-- ALL COST AND VEHICLE VALUES BELOW ARE PLACEHOLDERS (source column says so).
-- Replace them with field data (PLAN.md 3.5) before relying on the numbers;
-- farmers can also override every value in the app ("Edit costs").

-- ------------------------------------------------------------ cost_defaults
-- One row per state for all crops (crop null) + optional crop-specific rows.
create table if not exists public.cost_defaults (
  id              bigint generated always as identity primary key,
  state           text not null check (state in ('Andhra Pradesh', 'Telangana')),
  crop            text references public.crops (canonical_name),
  commission_pct  numeric(5,2)  not null default 0 check (commission_pct between 0 and 20),
  market_fee_pct  numeric(5,2)  not null default 0 check (market_fee_pct between 0 and 20),
  hamali_per_q    numeric(10,2) not null default 0 check (hamali_per_q >= 0),
  weighing_per_q  numeric(10,2) not null default 0 check (weighing_per_q >= 0),
  misc_per_q      numeric(10,2) not null default 0 check (misc_per_q >= 0),
  note            text,
  source          text not null default 'placeholder - confirm with field data',
  updated_at      timestamptz not null default now(),
  unique nulls not distinct (state, crop)
);

insert into public.cost_defaults
  (state, crop, commission_pct, market_fee_pct, hamali_per_q, weighing_per_q, misc_per_q, note, source)
values
  ('Andhra Pradesh', null,         1.00, 1.00, 15, 3, 5, 'all crops',  'placeholder - confirm with field data'),
  ('Telangana',      null,         1.00, 1.00, 15, 3, 5, 'all crops',  'placeholder - confirm with field data'),
  ('Andhra Pradesh', 'red_chilli', 2.00, 1.00, 25, 5, 5, 'bagged dry chilli', 'placeholder - confirm with field data'),
  ('Telangana',      'red_chilli', 2.00, 1.00, 25, 5, 5, 'bagged dry chilli', 'placeholder - confirm with field data'),
  ('Andhra Pradesh', 'cotton',     1.00, 1.00, 20, 3, 5, 'loose / bales', 'placeholder - confirm with field data'),
  ('Telangana',      'cotton',     1.00, 1.00, 20, 3, 5, 'loose / bales', 'placeholder - confirm with field data')
on conflict (state, crop) do nothing;

-- ------------------------------------------------------------ vehicle_types
create table if not exists public.vehicle_types (
  code         text primary key,
  name_en      text not null,
  name_te      text not null,
  capacity_q   numeric(8,2)  not null check (capacity_q > 0),
  rate_per_km  numeric(8,2)  not null check (rate_per_km >= 0),   -- per road km to the mandi (return trip priced in)
  min_charge   numeric(10,2) not null default 0 check (min_charge >= 0),
  sort_order   smallint not null default 0,
  note         text,
  source       text not null default 'placeholder - confirm with field data'
);

insert into public.vehicle_types (code, name_en, name_te, capacity_q, rate_per_km, min_charge, sort_order, note, source) values
  ('tractor_trolley', 'Tractor with trolley',   'ట్రాక్టర్ ట్రాలీ',      40,  35, 1500, 1, 'about 4 t', 'placeholder - confirm with field data'),
  ('mini_truck',      'Mini truck (Tata Ace)',  'మినీ ట్రక్ (టాటా ఏస్)', 15,  25, 1000, 2, 'about 1.5 t', 'placeholder - confirm with field data'),
  ('tempo_407',       '407 tempo',              '407 టెంపో',           25,  32, 1500, 3, 'about 2.5 t', 'placeholder - confirm with field data'),
  ('lorry_10w',       '10-wheel lorry',         '10 చక్రాల లారీ',       160, 60, 5000, 4, 'about 16 t', 'placeholder - confirm with field data')
on conflict (code) do nothing;

-- ------------------------------------------------------------ road_distances (cache)
-- origin_cell = floor(lat*100):floor(lng*100), a ~1 km grid cell. Written only
-- by the road-distances Edge Function (service role). Estimates are not cached.
create table if not exists public.road_distances (
  id            bigint generated always as identity primary key,
  origin_cell   text not null,
  mandi_id      bigint not null references public.mandis (id) on delete cascade,
  distance_km   numeric(8,2) not null check (distance_km >= 0),
  duration_min  numeric(8,1) not null check (duration_min >= 0),
  provider      text not null default 'ors' check (provider in ('ors', 'manual')),
  fetched_at    timestamptz not null default now(),
  unique (origin_cell, mandi_id)
);

-- per-user call log for the Edge Function's rate limit (service role only)
create table if not exists public.road_distance_calls (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  called_at  timestamptz not null default now(),
  misses     smallint not null default 0
);
create index if not exists road_distance_calls_user_idx on public.road_distance_calls (user_id, called_at);

create or replace function public.origin_cell(p_lat double precision, p_lng double precision)
returns text
language sql
immutable
set search_path = ''
as $$ select floor(p_lat * 100)::bigint::text || ':' || floor(p_lng * 100)::bigint::text $$;

-- ------------------------------------------------------------ RLS
alter table public.cost_defaults        enable row level security;
alter table public.vehicle_types        enable row level security;
alter table public.road_distances       enable row level security;
alter table public.road_distance_calls  enable row level security;

drop policy if exists "public read cost_defaults" on public.cost_defaults;
create policy "public read cost_defaults" on public.cost_defaults for select to anon, authenticated using (true);
drop policy if exists "public read vehicle_types" on public.vehicle_types;
create policy "public read vehicle_types" on public.vehicle_types for select to anon, authenticated using (true);
drop policy if exists "signed-in read road_distances" on public.road_distances;
create policy "signed-in read road_distances" on public.road_distances for select to authenticated using (true);
-- no insert/update/delete policies: only the service role (Edge Function) writes.
revoke all on public.road_distances from anon;
revoke insert, update, delete, truncate on public.road_distances from authenticated;
revoke all on public.road_distance_calls from anon, authenticated;

-- ------------------------------------------------------------ compare_candidates
-- Mandis to compare for a crop (+ variety; null = any): verified location within
-- p_radius_km, a price in the last 14 days. One price per mandi (newest date, then
-- FAQ grade, then highest modal). Picks the 5 nearest + the 5 highest-priced
-- (deduplicated, at most p_max), sorted by straight-line distance. Includes the
-- cached road distance from this ~1 km origin cell when there is one.
drop function if exists public.compare_candidates(double precision, double precision, text, text, double precision, integer);
create or replace function public.compare_candidates(
  p_lat        double precision,
  p_lng        double precision,
  p_crop       text,
  p_variety    text             default null,
  p_radius_km  double precision default 200,
  p_max        integer          default 10)
returns table (
  mandi_id        bigint,
  mandi_name      text,
  district        text,
  state           text,
  lat             double precision,
  lng             double precision,
  crop            text,
  variety         text,
  grade           text,
  arrival_date    date,
  min_price       numeric,
  max_price       numeric,
  modal_price     numeric,
  days_old        integer,
  straight_km     double precision,
  road_km         double precision,
  road_minutes    double precision,
  pick_reason     text)
language sql
stable
security invoker
set search_path = ''
as $$
  with one as (
    select distinct on (l.mandi_id) l.*,
           public.haversine_km(p_lat, p_lng, l.lat, l.lng) as km
      from public.latest_prices l
     where l.crop_id = (select id from public.crops where canonical_name = p_crop)
       and (p_variety is null or l.variety = p_variety)
       and l.location_verified
     order by l.mandi_id, l.arrival_date desc, (l.grade = 'FAQ') desc, l.modal_price desc
  ), inside as (
    select * from one where km <= p_radius_km
  ), nearest as (
    select mandi_id from inside order by km, mandi_id limit 5
  ), best as (
    select mandi_id from inside order by modal_price desc, km, mandi_id limit 5
  ), picked as (
    select i.*,
           case when i.mandi_id in (select mandi_id from nearest) and i.mandi_id in (select mandi_id from best)
                  then 'nearest+price'
                when i.mandi_id in (select mandi_id from nearest) then 'nearest'
                else 'price' end as why
      from inside i
     where i.mandi_id in (select mandi_id from nearest union select mandi_id from best)
     order by i.km, i.mandi_id
     limit greatest(coalesce(p_max, 10), 1)
  )
  select p.mandi_id, p.mandi_name, p.district, p.state, p.lat, p.lng, p.crop, p.variety, p.grade,
         p.arrival_date, p.min_price, p.max_price, p.modal_price, p.days_old,
         round(p.km::numeric, 1)::double precision,
         rd.distance_km::double precision, rd.duration_min::double precision, p.why
    from picked p
    left join public.road_distances rd
      on rd.mandi_id = p.mandi_id and rd.origin_cell = public.origin_cell(p_lat, p_lng)
   order by p.km, p.mandi_id
$$;

-- Nearby verified mandis that traded this crop (+variety) in the last 90 days but
-- have no price in the last 14 -> listed as "no recent price" (never as Rs 0).
drop function if exists public.compare_no_recent(double precision, double precision, text, text, double precision, integer);
create or replace function public.compare_no_recent(
  p_lat        double precision,
  p_lng        double precision,
  p_crop       text,
  p_variety    text             default null,
  p_radius_km  double precision default 200,
  p_max        integer          default 5)
returns table (mandi_id bigint, mandi_name text, district text, last_date date, straight_km double precision)
language sql
stable
security invoker
set search_path = ''
as $$
  select m.id, m.name, m.district, max(p.arrival_date),
         round(public.haversine_km(p_lat, p_lng, m.lat, m.lng)::numeric, 1)::double precision as km
    from public.prices p
    join public.mandis m on m.id = p.mandi_id
   where p.crop_id = (select id from public.crops where canonical_name = p_crop)
     and (p_variety is null or p.variety = p_variety)
     and p.arrival_date >= public.ist_today() - 90
     and m.geocode_status in ('ok', 'manual') and m.lat is not null and m.lng is not null
     and public.haversine_km(p_lat, p_lng, m.lat, m.lng) <= p_radius_km
   group by m.id, m.name, m.district, m.lat, m.lng
  having max(p.arrival_date) < public.ist_today() - 14
   order by km, m.id
   limit greatest(coalesce(p_max, 5), 1)
$$;

-- ------------------------------------------------------------ access
revoke all on function public.compare_candidates(double precision, double precision, text, text, double precision, integer) from public, anon;
revoke all on function public.compare_no_recent(double precision, double precision, text, text, double precision, integer) from public, anon;
grant execute on function public.compare_candidates(double precision, double precision, text, text, double precision, integer) to authenticated, service_role;
grant execute on function public.compare_no_recent(double precision, double precision, text, text, double precision, integer) to authenticated, service_role;
grant execute on function public.origin_cell(double precision, double precision) to authenticated, service_role;

-- ------------------------------------------------------------ per-user cost overrides
-- The farmer's own values from "Edit costs" (JSON: commission_pct, market_fee_pct,
-- hamali_per_q, weighing_per_q, misc_per_q, rate_per_km, vehicle). RLS unchanged.
alter table public.profiles
  add column if not exists cost_overrides jsonb not null default '{}'::jsonb;
alter table public.profiles drop constraint if exists profiles_cost_overrides_object;
alter table public.profiles add constraint profiles_cost_overrides_object
  check (jsonb_typeof(cost_overrides) = 'object');

notify pgrst, 'reload schema';
