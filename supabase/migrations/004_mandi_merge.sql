-- MandiMitra Module 1 fix: one mandi per market across the 2016/2022 district splits.
-- Agmarknet history rows use old districts (e.g. Kesamudram | Warangal), current rows
-- the new ones (Kesamudram | Mahabubabad), which created two mandis for one market.
-- Run once in the Supabase SQL Editor (re-runnable). The merge itself is done by
-- data_pipeline/src/merge_mandis.py, which calls merge_mandis() once = one transaction.

-- Source spellings (name, district, state) that point at an existing mandi.
create table if not exists public.mandi_aliases (
  id          bigint generated always as identity primary key,
  name        text not null,
  district    text not null,
  state       text not null,
  mandi_id    bigint not null references public.mandis (id) on delete cascade,
  reason      text,
  created_at  timestamptz not null default now(),
  unique (name, district, state)
);

alter table public.mandi_aliases enable row level security;
drop policy if exists "public read mandi_aliases" on public.mandi_aliases;
create policy "public read mandi_aliases" on public.mandi_aliases
  for select to anon, authenticated using (true);

-- plan: [{"from_id": 12, "to_id": 34, "reason": "district split: Warangal -> Mahabubabad"}, ...]
-- For each pair: prices move to to_id (a row whose key already exists on to_id is
-- dropped - to_id wins), trips move, the from-spelling becomes an alias of to_id,
-- to_id inherits from's coordinates if it has none, from is deleted.
-- Any error aborts the whole call (single transaction).
create or replace function public.merge_mandis(plan jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p        jsonb;
  old_id   bigint;
  new_id   bigint;
  o        public.mandis;
  moved    integer;
  dropped  integer;
  n        integer := 0;
  t_moved  integer := 0;
  t_drop   integer := 0;
begin
  for p in select * from jsonb_array_elements(plan) loop
    old_id := (p ->> 'from_id')::bigint;
    new_id := (p ->> 'to_id')::bigint;
    if old_id is null or new_id is null or old_id = new_id then
      raise exception 'bad pair %', p;
    end if;
    select * into o from public.mandis where id = old_id for update;
    if not found then raise exception 'mandi % not found', old_id; end if;
    perform 1 from public.mandis where id = new_id for update;
    if not found then raise exception 'mandi % not found', new_id; end if;

    delete from public.prices po
     using public.prices pn
     where po.mandi_id = old_id and pn.mandi_id = new_id
       and pn.crop_id = po.crop_id and pn.variety = po.variety
       and pn.grade = po.grade and pn.arrival_date = po.arrival_date;
    get diagnostics dropped = row_count;

    update public.prices set mandi_id = new_id where mandi_id = old_id;
    get diagnostics moved = row_count;

    update public.trips set mandi_id = new_id where mandi_id = old_id;
    update public.mandi_aliases set mandi_id = new_id where mandi_id = old_id;
    insert into public.mandi_aliases (name, district, state, mandi_id, reason)
    values (o.name, o.district, o.state, new_id, p ->> 'reason')
    on conflict (name, district, state)
      do update set mandi_id = excluded.mandi_id, reason = excluded.reason;

    update public.mandis t
       set lat = o.lat, lng = o.lng, geocode_status = o.geocode_status
     where t.id = new_id and t.lat is null and o.lat is not null;

    delete from public.mandis where id = old_id;
    n := n + 1;
    t_moved := t_moved + moved;
    t_drop := t_drop + dropped;
  end loop;
  return jsonb_build_object('merged', n, 'prices_moved', t_moved,
                            'prices_dropped_duplicate', t_drop);
end;
$$;

revoke all on function public.merge_mandis(jsonb) from public, anon, authenticated;
grant execute on function public.merge_mandis(jsonb) to service_role;
