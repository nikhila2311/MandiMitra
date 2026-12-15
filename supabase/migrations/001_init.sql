-- MandiMitra Module 1: data foundation
create table if not exists public.mandis (
  id              bigint generated always as identity primary key,
  name            text not null,
  district        text not null,
  state           text not null,
  lat             double precision,
  lng             double precision,
  geocode_status  text not null default 'pending'
                  check (geocode_status in ('pending','ok','needs_review','manual')),
  created_at      timestamptz not null default now(),
  unique (name, district, state)
);

create table if not exists public.crops (
  id               smallint generated always as identity primary key,
  canonical_name   text not null unique,
  agmarknet_names  text[] not null default '{}'
);

create table if not exists public.prices (
  id            bigint generated always as identity primary key,
  mandi_id      bigint not null references public.mandis(id) on delete cascade,
  crop_id       smallint not null references public.crops(id),
  variety       text not null default 'Other',
  grade         text not null default 'FAQ',
  arrival_date  date not null,
  min_price     numeric(10,2),
  max_price     numeric(10,2),
  modal_price   numeric(10,2) not null check (modal_price > 0),
  source        text not null default 'datagov_current',
  fetched_at    timestamptz not null default now(),
  unique (mandi_id, crop_id, variety, grade, arrival_date)
);

create index if not exists prices_crop_date_idx  on public.prices (crop_id, arrival_date);
create index if not exists prices_mandi_date_idx on public.prices (mandi_id, arrival_date);

create table if not exists public.fetch_runs (
  id             bigint generated always as identity primary key,
  job            text not null default 'fetch_prices',
  started_at     timestamptz not null default now(),
  finished_at    timestamptz,
  status         text not null default 'running'
                 check (status in ('running','success','failed')),
  rows_fetched   integer,
  rows_upserted  integer,
  error          text
);

-- Row Level Security: public read on reference/price data; writes only via
-- service role (which bypasses RLS). No insert/update/delete policies exist.
alter table public.mandis     enable row level security;
alter table public.crops      enable row level security;
alter table public.prices     enable row level security;
alter table public.fetch_runs enable row level security;

drop policy if exists "public read mandis" on public.mandis;
create policy "public read mandis" on public.mandis for select to anon, authenticated using (true);
drop policy if exists "public read crops" on public.crops;
create policy "public read crops"  on public.crops  for select to anon, authenticated using (true);
drop policy if exists "public read prices" on public.prices;
create policy "public read prices" on public.prices for select to anon, authenticated using (true);

-- Seed crops (Agmarknet names confirmed from live data 2026-12-06; fetch_prices.py
-- also syncs this table from data_pipeline/src/crops.py on every run)
insert into public.crops (canonical_name, agmarknet_names) values
  ('red_chilli', array['Dry Chillies','Chili Red']),
  ('cotton', array['Cotton']),
  ('paddy', array['Paddy(Common)','Paddy(Dhan)(Common)']),
  ('groundnut', array['Groundnut']),
  ('tomato', array['Tomato']),
  ('onion', array['Onion'])
on conflict (canonical_name) do update set agmarknet_names = excluded.agmarknet_names;
