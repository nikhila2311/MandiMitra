-- MandiMitra Module 3: price explorer queries.
-- Run once in the Supabase SQL Editor (re-runnable). Read-only over prices/mandis;
-- adds profiles.crop_varieties (RLS on profiles unchanged).
--
-- "Today" is the India date (Asia/Kolkata), not the server's UTC date.
-- A mandi's distance is computed only when its location is verified
-- (geocode_status ok/manual). Unverified (needs_review/pending) or missing
-- coordinates -> distance null, listed after the located mandis.

-- ------------------------------------------------------------ helpers
create or replace function public.ist_today()
returns date
language sql
stable
set search_path = ''
as $$ select (now() at time zone 'Asia/Kolkata')::date $$;

-- Great-circle distance in km (haversine, earth radius 6371 km). Null if any input is null.
create or replace function public.haversine_km(lat1 double precision, lng1 double precision,
                                               lat2 double precision, lng2 double precision)
returns double precision
language sql
immutable
parallel safe
set search_path = ''
as $$
  select 2 * 6371 * asin(least(1, sqrt(
           power(sin(radians(lat2 - lat1) / 2), 2)
         + cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2))))
$$;

-- ------------------------------------------------------------ indexes
-- latest_prices scans the last 14 days across all crops (mandi detail, home card).
-- Per-crop scans use prices_crop_date_idx; price_history uses the unique key
-- (mandi_id, crop_id, variety, grade, arrival_date).
create index if not exists prices_date_idx on public.prices (arrival_date);

-- ------------------------------------------------------------ latest_prices
-- For each (mandi, crop, variety, grade): the most recent row from the last 14 days
-- (arrival_date >= India today - 14, so days_old is 0..14).
create or replace view public.latest_prices
with (security_invoker = true)
as
select distinct on (p.mandi_id, p.crop_id, p.variety, p.grade)
       p.mandi_id,
       m.name                               as mandi_name,
       m.district,
       m.state,
       m.lat,
       m.lng,
       m.geocode_status,
       (m.geocode_status in ('ok', 'manual') and m.lat is not null and m.lng is not null)
                                            as location_verified,
       p.crop_id,
       c.canonical_name                     as crop,
       p.variety,
       p.grade,
       p.arrival_date,
       p.min_price,
       p.max_price,
       p.modal_price,
       (public.ist_today() - p.arrival_date) as days_old
  from public.prices p
  join public.mandis m on m.id = p.mandi_id
  join public.crops  c on c.id = p.crop_id
 where p.arrival_date >= public.ist_today() - 14
 order by p.mandi_id, p.crop_id, p.variety, p.grade, p.arrival_date desc;

-- ------------------------------------------------------------ nearby_latest_prices
-- Latest prices for one crop (and optionally one variety) near a point.
-- Located mandis within p_radius_km sorted by distance, then mandis whose location
-- is not verified (distance null). p_limit counts MANDIS (all varieties/grades of an
-- included mandi are returned), so "All varieties" grouping never cuts a mandi in half.
-- Null p_lat/p_lng -> no radius filter, distance null for all.
drop function if exists public.nearby_latest_prices(double precision, double precision, text, text, double precision, integer);
create or replace function public.nearby_latest_prices(
  p_lat        double precision,
  p_lng        double precision,
  p_crop       text,
  p_variety    text             default null,
  p_radius_km  double precision default 150,
  p_limit      integer          default 50)
returns table (
  mandi_id          bigint,
  mandi_name        text,
  district          text,
  state             text,
  lat               double precision,
  lng               double precision,
  geocode_status    text,
  location_verified boolean,
  crop              text,
  variety           text,
  grade             text,
  arrival_date      date,
  min_price         numeric,
  max_price         numeric,
  modal_price       numeric,
  days_old          integer,
  distance_km       double precision)
language sql
stable
security invoker
set search_path = ''
as $$
  with lp as (
    select l.*,
           case when l.location_verified
                then public.haversine_km(p_lat, p_lng, l.lat, l.lng) end as dist
      from public.latest_prices l
     where l.crop_id = (select id from public.crops where canonical_name = p_crop)
       and (p_variety is null or l.variety = p_variety)
  ), kept as (
    select lp.*,
           dense_rank() over (order by lp.dist asc nulls last, lp.mandi_id) as mandi_rank
      from lp
     where lp.dist is null or lp.dist <= p_radius_km
  )
  select k.mandi_id, k.mandi_name, k.district, k.state, k.lat, k.lng, k.geocode_status,
         k.location_verified, k.crop, k.variety, k.grade, k.arrival_date, k.min_price,
         k.max_price, k.modal_price, k.days_old, round(k.dist::numeric, 1)::double precision
    from kept k
   where k.mandi_rank <= greatest(coalesce(p_limit, 50), 1)
   order by k.dist asc nulls last, k.mandi_id, k.modal_price desc, k.variety, k.grade
$$;

-- ------------------------------------------------------------ crop_varieties
-- Varieties of a crop seen in the last 30 days at the same mandis
-- nearby_latest_prices would show (located within radius, or location not verified),
-- most common first.
drop function if exists public.crop_varieties(text, double precision, double precision, double precision);
create or replace function public.crop_varieties(
  p_crop       text,
  p_lat        double precision default null,
  p_lng        double precision default null,
  p_radius_km  double precision default 150)
returns table (variety text, row_count bigint, mandi_count bigint, last_date date)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.variety, count(*), count(distinct p.mandi_id), max(p.arrival_date)
    from public.prices p
    join public.mandis m on m.id = p.mandi_id
   where p.crop_id = (select id from public.crops where canonical_name = p_crop)
     and p.arrival_date >= public.ist_today() - 29
     and (   not (m.geocode_status in ('ok', 'manual') and m.lat is not null and m.lng is not null)
          or public.haversine_km(p_lat, p_lng, m.lat, m.lng) is null
          or public.haversine_km(p_lat, p_lng, m.lat, m.lng) <= p_radius_km)
   group by p.variety
   order by count(*) desc, count(distinct p.mandi_id) desc, p.variety
$$;

-- ------------------------------------------------------------ price_history
-- One row per day with data in the last p_days days (today included):
-- min of min, max of max, average modal across grades of that variety.
-- p_variety null -> all varieties together (not recommended for charts).
drop function if exists public.price_history(bigint, text, text, integer);
create or replace function public.price_history(
  p_mandi_id  bigint,
  p_crop      text,
  p_variety   text    default null,
  p_days      integer default 30)
returns table (arrival_date date, min_price numeric, max_price numeric,
               modal_price numeric, grades integer)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.arrival_date,
         min(coalesce(p.min_price, p.modal_price)),
         max(coalesce(p.max_price, p.modal_price)),
         round(avg(p.modal_price), 0),
         count(*)::integer
    from public.prices p
   where p.mandi_id = p_mandi_id
     and p.crop_id = (select id from public.crops where canonical_name = p_crop)
     and (p_variety is null or p.variety = p_variety)
     and p.arrival_date >= public.ist_today() - (greatest(coalesce(p_days, 30), 1) - 1)
   group by p.arrival_date
   order by p.arrival_date
$$;

-- ------------------------------------------------------------ access
-- Signed-in users only. prices/mandis/crops RLS already allow public read.
revoke all on public.latest_prices from public, anon;
grant select on public.latest_prices to authenticated, service_role;

revoke all on function public.nearby_latest_prices(double precision, double precision, text, text, double precision, integer) from public, anon;
revoke all on function public.crop_varieties(text, double precision, double precision, double precision) from public, anon;
revoke all on function public.price_history(bigint, text, text, integer) from public, anon;
grant execute on function public.nearby_latest_prices(double precision, double precision, text, text, double precision, integer) to authenticated, service_role;
grant execute on function public.crop_varieties(text, double precision, double precision, double precision) to authenticated, service_role;
grant execute on function public.price_history(bigint, text, text, integer) to authenticated, service_role;
grant execute on function public.ist_today() to authenticated, service_role;
grant execute on function public.haversine_km(double precision, double precision, double precision, double precision) to authenticated, service_role;

-- ------------------------------------------------------------ profiles.crop_varieties
-- Farmer's chosen variety per crop, e.g. {"red_chilli": "Red", "cotton": null}.
-- null / missing key = "All varieties". RLS policies on profiles are unchanged.
alter table public.profiles
  add column if not exists crop_varieties jsonb not null default '{}'::jsonb;
alter table public.profiles drop constraint if exists profiles_crop_varieties_object;
alter table public.profiles add constraint profiles_crop_varieties_object
  check (jsonb_typeof(crop_varieties) = 'object');

notify pgrst, 'reload schema';
