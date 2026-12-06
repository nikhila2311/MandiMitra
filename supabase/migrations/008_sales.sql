-- MandiMitra Module 5: My Sales ledger (offers + sales, payment tracking)
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001..003.
--
-- Privacy: a farmer's sales (incl. trader names) are readable/writable ONLY by
-- that farmer (RLS owner-only on every operation). No views/RPCs expose them.
--
-- Offline sync: the app creates the uuid itself and upserts on id.
-- updated_at is the edit time on the phone; the trigger keeps last-write-wins:
--   * an update carrying an OLDER updated_at than the stored row is ignored
--   * an update that doesn't touch updated_at gets now()
--   * a future updated_at (phone clock ahead) is clamped to now()

create schema if not exists private;
grant usage on schema private to authenticated;

create table if not exists public.sales (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  sale_date        date not null default public.ist_today(),
  crop             text not null
                   check (crop in ('red_chilli','cotton','paddy','groundnut','tomato','onion')),
  variety          text check (variety is null or length(variety) <= 80),
  grade            text check (grade is null or length(grade) <= 40),
  mandi_id         bigint references public.mandis (id) on delete set null,
  mandi_name_text  text check (mandi_name_text is null or length(mandi_name_text) <= 120),
  trader_name      text check (trader_name is null or length(trader_name) <= 100),
  quantity_q       numeric(10,2) not null check (quantity_q > 0),
  offer_price      numeric(10,2) check (offer_price is null or offer_price > 0),
  final_price      numeric(10,2) check (final_price is null or final_price > 0),
  reference_modal  numeric(10,2) check (reference_modal is null or reference_modal > 0),
  reference_date   date,
  deductions       jsonb not null default '[]'::jsonb
                   check (jsonb_typeof(deductions) = 'array' and jsonb_array_length(deductions) <= 20),
  net_received     numeric(12,2) check (net_received is null or net_received >= 0),
  stage            text not null default 'offer' check (stage in ('offer','sold')),
  payment_status   text not null default 'pending' check (payment_status in ('pending','partial','paid')),
  amount_paid      numeric(12,2) not null default 0,
  due_date         date,
  notes            text check (notes is null or length(notes) <= 500),
  constraint sales_amount_paid_range
    check (amount_paid >= 0 and (amount_paid = 0 or (net_received is not null and amount_paid <= net_received))),
  constraint sales_pending_rule
    check (payment_status <> 'pending' or amount_paid = 0),
  constraint sales_partial_rule
    check (payment_status <> 'partial' or (net_received is not null and amount_paid > 0 and amount_paid < net_received)),
  constraint sales_paid_rule
    check (payment_status <> 'paid' or (net_received is not null and amount_paid = net_received)),
  constraint sales_offer_unpaid
    check (stage = 'sold' or payment_status = 'pending')
);

create index if not exists sales_user_date_idx on public.sales (user_id, sale_date desc);

-- ------------------------------------------------------------ trigger
create or replace function private.sales_before_write()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.created_at := least(coalesce(new.created_at, now()), now());
    new.updated_at := least(coalesce(new.updated_at, now()), now());
    return new;
  end if;
  -- UPDATE: owner and creation time never change
  new.user_id := old.user_id;
  new.created_at := old.created_at;
  if new.updated_at is null or new.updated_at = old.updated_at then
    new.updated_at := now();
  else
    new.updated_at := least(new.updated_at, now());
  end if;
  if new.updated_at < old.updated_at then
    return null;   -- older offline edit: keep the newer stored row (last write wins)
  end if;
  return new;
end;
$$;

drop trigger if exists sales_before_write on public.sales;
create trigger sales_before_write
  before insert or update on public.sales
  for each row execute function private.sales_before_write();

-- ------------------------------------------------------------ RLS: owner only
alter table public.sales enable row level security;

drop policy if exists "sales select own" on public.sales;
create policy "sales select own" on public.sales
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "sales insert own" on public.sales;
create policy "sales insert own" on public.sales
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "sales update own" on public.sales;
create policy "sales update own" on public.sales
  for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

drop policy if exists "sales delete own" on public.sales;
create policy "sales delete own" on public.sales
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.sales from public, anon;
grant select, insert, update, delete on public.sales to authenticated;
grant all on public.sales to service_role;
