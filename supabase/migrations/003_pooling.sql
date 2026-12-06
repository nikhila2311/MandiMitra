-- MandiMitra Module 8: truck pooling
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001_init.sql + 002_profiles.sql.
--
-- Rules enforced here (not just in the app):
--   * signed-in users see OPEN trips (+ trips they own or have requested); never phones
--   * only the owner edits/cancels a trip; only the requester edits/cancels a request;
--     only the trip owner accepts/rejects
--   * you cannot request your own trip
--   * accepting beyond vehicle capacity is refused (trigger + CHECK constraint)
--   * phone numbers (trip_contacts) are readable only between the owner and
--     ACCEPTED requesters of the same trip
-- Error messages raised by triggers start with a stable code the app maps to text:
--   own_trip, trip_not_open, over_capacity, not_allowed, trip_closed

create schema if not exists private;   -- helpers here are NOT exposed via the REST API
grant usage on schema private to authenticated;

-- ---------------------------------------------------------------- tables
create table if not exists public.trips (
  id                 bigint generated always as identity primary key,
  owner_id           uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  owner_name         text not null default '',
  crop               text not null
                     check (crop in ('red_chilli','cotton','paddy','groundnut','tomato','onion')),
  quantity_q         numeric(8,2) not null check (quantity_q > 0),
  mandi_id           bigint not null references public.mandis (id),
  travel_date        date not null,
  window_start       time not null,
  window_end         time not null,
  pickup_village     text not null check (length(btrim(pickup_village)) > 0),
  pickup_lat         double precision check (pickup_lat is null or pickup_lat between -90 and 90),
  pickup_lng         double precision check (pickup_lng is null or pickup_lng between -180 and 180),
  vehicle_type       text not null default 'tractor'
                     check (vehicle_type in ('tractor','auto','mini_truck','lorry','other')),
  vehicle_capacity_q numeric(8,2) not null check (vehicle_capacity_q > 0),
  vehicle_cost_rs    integer check (vehicle_cost_rs is null or vehicle_cost_rs >= 0), -- null = not hired yet
  accepted_q         numeric(8,2) not null default 0 check (accepted_q >= 0),        -- maintained by trigger
  status             text not null default 'open'
                     check (status in ('open','full','completed','cancelled')),
  notes              text check (notes is null or length(notes) <= 500),
  created_at         timestamptz not null default now(),
  constraint trips_window_order check (window_end > window_start),
  constraint trips_within_capacity check (quantity_q + accepted_q <= vehicle_capacity_q)
);

create index if not exists trips_open_mandi_date_idx on public.trips (mandi_id, travel_date)
  where status = 'open';
create index if not exists trips_owner_idx on public.trips (owner_id);

create table if not exists public.trip_requests (
  id              bigint generated always as identity primary key,
  trip_id         bigint not null references public.trips (id) on delete cascade,
  requester_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  requester_name  text not null default '',
  quantity_q      numeric(8,2) not null check (quantity_q > 0),
  pickup_village  text not null check (length(btrim(pickup_village)) > 0),
  pickup_lat      double precision check (pickup_lat is null or pickup_lat between -90 and 90),
  pickup_lng      double precision check (pickup_lng is null or pickup_lng between -180 and 180),
  message         text check (message is null or length(message) <= 300),
  status          text not null default 'pending'
                  check (status in ('pending','accepted','rejected','cancelled')),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  unique (trip_id, requester_id)
);

create index if not exists trip_requests_requester_idx on public.trip_requests (requester_id);

-- Phone numbers live apart from trips/requests so they never leak through those tables.
create table if not exists public.trip_contacts (
  trip_id     bigint not null references public.trips (id) on delete cascade,
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  phone       text not null check (phone ~ '^[6-9][0-9]{9}$'),   -- 10-digit Indian mobile
  created_at  timestamptz not null default now(),
  primary key (trip_id, user_id)
);

-- ---------------------------------------------------------------- helpers
-- SECURITY DEFINER so policies can look across tables without RLS recursion.
create or replace function private.trip_owner(p_trip bigint)
returns uuid language sql stable security definer set search_path = '' as $$
  select owner_id from public.trips where id = p_trip
$$;

create or replace function private.is_trip_requester(p_trip bigint, p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.trip_requests
                 where trip_id = p_trip and requester_id = p_user)
$$;

-- owner, or a requester whose request is ACCEPTED
create or replace function private.is_confirmed_member(p_trip bigint, p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select p_user is not null and (
    exists (select 1 from public.trips where id = p_trip and owner_id = p_user)
    or exists (select 1 from public.trip_requests
               where trip_id = p_trip and requester_id = p_user and status = 'accepted'))
$$;

revoke all on function private.trip_owner(bigint) from public, anon;
revoke all on function private.is_trip_requester(bigint, uuid) from public, anon;
revoke all on function private.is_confirmed_member(bigint, uuid) from public, anon;
grant execute on function private.trip_owner(bigint) to authenticated;
grant execute on function private.is_trip_requester(bigint, uuid) to authenticated;
grant execute on function private.is_confirmed_member(bigint, uuid) to authenticated;

-- ---------------------------------------------------------------- trip triggers
create or replace function private.trips_before_write()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  internal boolean := pg_trigger_depth() > 1;   -- called from another trigger
begin
  if tg_op = 'INSERT' then
    new.accepted_q := 0;
    new.status := 'open';
    new.created_at := now();
    select coalesce(nullif(btrim(p.full_name), ''), '') into new.owner_name
      from public.profiles p where p.id = new.owner_id;
    new.owner_name := coalesce(new.owner_name, '');
  else
    new.id := old.id;
    new.owner_id := old.owner_id;
    new.owner_name := old.owner_name;
    new.created_at := old.created_at;
    if not internal then
      new.accepted_q := old.accepted_q;          -- only the request trigger changes it
      if old.status in ('cancelled', 'completed') then
        raise exception 'trip_closed: this trip is % and cannot be changed', old.status
          using errcode = 'P0001';
      end if;
    end if;
  end if;
  if new.quantity_q + new.accepted_q > new.vehicle_capacity_q then
    raise exception 'over_capacity: capacity %q is less than %q already booked',
      new.vehicle_capacity_q, new.quantity_q + new.accepted_q using errcode = 'P0001';
  end if;
  -- open/full is derived from remaining space; owner may only cancel/complete
  if new.status in ('open', 'full') then
    new.status := case when new.quantity_q + new.accepted_q >= new.vehicle_capacity_q
                       then 'full' else 'open' end;
  end if;
  return new;
end;
$$;

drop trigger if exists trips_before_write on public.trips;
create trigger trips_before_write before insert or update on public.trips
  for each row execute function private.trips_before_write();

-- cancelling a trip rejects its pending requests
create or replace function private.trips_after_cancel()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.trip_requests set status = 'rejected'
   where trip_id = new.id and status = 'pending';
  return null;
end;
$$;

drop trigger if exists trips_after_cancel on public.trips;
create trigger trips_after_cancel after update of status on public.trips
  for each row when (old.status <> 'cancelled' and new.status = 'cancelled')
  execute function private.trips_after_cancel();

-- ---------------------------------------------------------------- request triggers
create or replace function private.trip_requests_before_write()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
  uid uuid := auth.uid();
  internal boolean := pg_trigger_depth() > 1;
  remaining numeric;
begin
  select * into t from public.trips where id = new.trip_id for update;  -- serialise capacity checks
  if not found then
    raise exception 'trip_not_open: trip % not found', new.trip_id using errcode = 'P0001';
  end if;
  remaining := t.vehicle_capacity_q - t.quantity_q - t.accepted_q;

  if tg_op = 'INSERT' then
    if new.requester_id = t.owner_id then
      raise exception 'own_trip: you cannot request your own trip' using errcode = 'P0001';
    end if;
    if t.status <> 'open' then
      raise exception 'trip_not_open: trip is %', t.status using errcode = 'P0001';
    end if;
    if new.quantity_q > remaining then
      raise exception 'over_capacity: only %q space left', remaining using errcode = 'P0001';
    end if;
    new.status := 'pending';
    new.created_at := now();
    new.updated_at := now();
    select coalesce(btrim(p.full_name), '') into new.requester_name
      from public.profiles p where p.id = new.requester_id;
    new.requester_name := coalesce(new.requester_name, '');
    return new;
  end if;

  -- UPDATE
  if new.trip_id <> old.trip_id or new.requester_id <> old.requester_id then
    raise exception 'not_allowed: trip/requester cannot change' using errcode = 'P0001';
  end if;
  new.requester_name := old.requester_name;
  new.created_at := old.created_at;
  new.updated_at := now();

  if not internal and uid is not null then       -- uid null = SQL editor / service role
    if uid = old.requester_id then
      if new.status is distinct from old.status and not (
           (old.status in ('pending', 'accepted') and new.status = 'cancelled')
        or (old.status = 'cancelled' and new.status = 'pending')) then
        raise exception 'not_allowed: requester can only cancel or re-send' using errcode = 'P0001';
      end if;
      if old.status = 'accepted'
         and row(new.quantity_q, new.pickup_village, new.pickup_lat, new.pickup_lng, new.message)
             is distinct from
             row(old.quantity_q, old.pickup_village, old.pickup_lat, old.pickup_lng, old.message) then
        raise exception 'not_allowed: an accepted request can only be cancelled' using errcode = 'P0001';
      end if;
      if old.status = 'cancelled' and new.status = 'pending' then
        if t.status <> 'open' then
          raise exception 'trip_not_open: trip is %', t.status using errcode = 'P0001';
        end if;
        if new.quantity_q > remaining then
          raise exception 'over_capacity: only %q space left', remaining using errcode = 'P0001';
        end if;
      end if;
    elsif uid = t.owner_id then
      if row(new.quantity_q, new.pickup_village, new.pickup_lat, new.pickup_lng, new.message)
         is distinct from
         row(old.quantity_q, old.pickup_village, old.pickup_lat, old.pickup_lng, old.message) then
        raise exception 'not_allowed: owner can only accept or reject' using errcode = 'P0001';
      end if;
      if new.status is distinct from old.status
         and not (old.status = 'pending' and new.status in ('accepted', 'rejected')) then
        raise exception 'not_allowed: owner can only accept or reject a pending request'
          using errcode = 'P0001';
      end if;
    else
      raise exception 'not_allowed: not your trip or request' using errcode = 'P0001';
    end if;
  end if;

  -- capacity: applies to everyone, including the SQL editor
  if new.status = 'accepted' and old.status <> 'accepted' then
    if t.status not in ('open', 'full') then
      raise exception 'trip_not_open: trip is %', t.status using errcode = 'P0001';
    end if;
    if new.quantity_q > remaining then
      raise exception 'over_capacity: only %q space left, request is %q', remaining, new.quantity_q
        using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trip_requests_before_write on public.trip_requests;
create trigger trip_requests_before_write before insert or update on public.trip_requests
  for each row execute function private.trip_requests_before_write();

-- keep trips.accepted_q (and so open/full) in sync with accepted requests
create or replace function private.trip_requests_sync_trip()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  tid bigint := coalesce(new.trip_id, old.trip_id);
  total numeric;
begin
  select coalesce(sum(quantity_q), 0) into total
    from public.trip_requests where trip_id = tid and status = 'accepted';
  update public.trips set accepted_q = total
   where id = tid and accepted_q is distinct from total;
  return null;
end;
$$;

drop trigger if exists trip_requests_sync_trip on public.trip_requests;
create trigger trip_requests_sync_trip after insert or update or delete on public.trip_requests
  for each row execute function private.trip_requests_sync_trip();

revoke all on function private.trips_before_write() from public, anon, authenticated;
revoke all on function private.trips_after_cancel() from public, anon, authenticated;
revoke all on function private.trip_requests_before_write() from public, anon, authenticated;
revoke all on function private.trip_requests_sync_trip() from public, anon, authenticated;

-- ---------------------------------------------------------------- RLS
alter table public.trips         enable row level security;
alter table public.trip_requests enable row level security;
alter table public.trip_contacts enable row level security;

-- trips
drop policy if exists "trips select" on public.trips;
create policy "trips select" on public.trips for select to authenticated
  using (status = 'open'
         or owner_id = (select auth.uid())
         or private.is_trip_requester(id, (select auth.uid())));

drop policy if exists "trips insert own" on public.trips;
create policy "trips insert own" on public.trips for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists "trips update own" on public.trips;
create policy "trips update own" on public.trips for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
-- no delete policy: cancel instead

-- trip_requests
drop policy if exists "requests select" on public.trip_requests;
create policy "requests select" on public.trip_requests for select to authenticated
  using (requester_id = (select auth.uid())
         or private.trip_owner(trip_id) = (select auth.uid())
         or (status = 'accepted' and private.is_confirmed_member(trip_id, (select auth.uid()))));

drop policy if exists "requests insert own" on public.trip_requests;
create policy "requests insert own" on public.trip_requests for insert to authenticated
  with check (requester_id = (select auth.uid())
              and private.trip_owner(trip_id) is distinct from (select auth.uid()));

drop policy if exists "requests update requester or owner" on public.trip_requests;
create policy "requests update requester or owner" on public.trip_requests for update to authenticated
  using (requester_id = (select auth.uid()) or private.trip_owner(trip_id) = (select auth.uid()))
  with check (requester_id = (select auth.uid()) or private.trip_owner(trip_id) = (select auth.uid()));
-- no delete policy: cancel instead

-- trip_contacts: own row always; others' only when BOTH are confirmed members of the trip
drop policy if exists "contacts select" on public.trip_contacts;
create policy "contacts select" on public.trip_contacts for select to authenticated
  using (user_id = (select auth.uid())
         or (private.is_confirmed_member(trip_id, (select auth.uid()))
             and private.is_confirmed_member(trip_id, user_id)));

drop policy if exists "contacts insert own" on public.trip_contacts;
create policy "contacts insert own" on public.trip_contacts for insert to authenticated
  with check (user_id = (select auth.uid())
              and (private.trip_owner(trip_id) = (select auth.uid())
                   or private.is_trip_requester(trip_id, (select auth.uid()))));

drop policy if exists "contacts update own" on public.trip_contacts;
create policy "contacts update own" on public.trip_contacts for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "contacts delete own" on public.trip_contacts;
create policy "contacts delete own" on public.trip_contacts for delete to authenticated
  using (user_id = (select auth.uid()));

-- anon gets nothing
revoke all on public.trips, public.trip_requests, public.trip_contacts from anon;

-- ---------------------------------------------------------------- realtime
do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'trips') then
    alter publication supabase_realtime add table public.trips;
  end if;
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'trip_requests') then
    alter publication supabase_realtime add table public.trip_requests;
  end if;
end $$;
