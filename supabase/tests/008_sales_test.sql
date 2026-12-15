-- Module 5 sales ledger tests. Paste the whole file into the Supabase SQL Editor and Run
-- (after 008_sales.sql). ONE transaction ending in ROLLBACK: the two test users and
-- their sales are never saved. Success = last row says 'ALL SALES TESTS PASSED'.
--
--   owner CRUD works (incl. client-supplied uuid upsert, last-write-wins)
--   another user sees / edits / deletes nothing, and can't insert as the owner
--   payment rules: amount_paid range, pending / partial / paid, offer stays unpaid

begin;

insert into auth.users (id, aud, role, email) values
  ('5a000000-0000-4000-8000-00000000005a', 'authenticated', 'authenticated', 'sales-test-a@example.invalid'),
  ('5b000000-0000-4000-8000-00000000005b', 'authenticated', 'authenticated', 'sales-test-b@example.invalid');
insert into public.profiles (id, full_name, state, crops) values
  ('5a000000-0000-4000-8000-00000000005a', 'Sales Test A', 'Andhra Pradesh', '{red_chilli}'),
  ('5b000000-0000-4000-8000-00000000005b', 'Sales Test B', 'Andhra Pradesh', '{red_chilli}');

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;
create function pg_temp.as_user(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.as_admin() returns void language plpgsql as $$
begin
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', '', true);
end $$;
grant execute on function pg_temp.check(boolean, text) to authenticated;
grant execute on function pg_temp.as_user(uuid) to authenticated;
grant execute on function pg_temp.as_admin() to authenticated;

-- ------------------------------------------------------------ A: create / read / update
select pg_temp.as_user('5a000000-0000-4000-8000-00000000005a');
do $$
declare n int; r public.sales;
begin
  -- client-supplied uuid (offline create), user_id from auth.uid() default
  insert into public.sales (id, crop, variety, quantity_q, offer_price, trader_name, reference_modal, reference_date)
  values ('5a5a0000-0000-4000-8000-000000000001', 'red_chilli', 'Red', 30, 26500, 'Trader X', 27200, current_date);
  -- the same row synced again (upsert) must not duplicate
  insert into public.sales (id, crop, variety, quantity_q, offer_price, trader_name)
  values ('5a5a0000-0000-4000-8000-000000000001', 'red_chilli', 'Red', 30, 26500, 'Trader X')
  on conflict (id) do update set offer_price = excluded.offer_price;
  select count(*) into n from public.sales;
  perform pg_temp.check(n = 1, 'owner sees exactly 1 row after re-sync');

  -- record the sale: 30 q x 26,500 = 7,95,000 - 3,000 deductions = 7,92,000
  update public.sales
     set stage = 'sold', final_price = 26500,
         deductions = '[{"label":"commission","amount":2000},{"label":"hamali","amount":1000}]',
         net_received = 792000, due_date = current_date + 7
   where id = '5a5a0000-0000-4000-8000-000000000001';
  -- part payment
  update public.sales set payment_status = 'partial', amount_paid = 500000
   where id = '5a5a0000-0000-4000-8000-000000000001';
  -- paid
  update public.sales set payment_status = 'paid', amount_paid = 792000
   where id = '5a5a0000-0000-4000-8000-000000000001';
  select * into r from public.sales where id = '5a5a0000-0000-4000-8000-000000000001';
  perform pg_temp.check(r.payment_status = 'paid' and r.amount_paid = 792000, 'owner marks paid');
  perform pg_temp.check(r.user_id = '5a000000-0000-4000-8000-00000000005a', 'user_id = owner');

  -- last-write-wins: an older offline edit is ignored, a newer one applies
  update public.sales set notes = 'old edit', updated_at = r.updated_at - interval '1 hour'
   where id = r.id;
  perform pg_temp.check((select notes from public.sales where id = r.id) is null, 'older edit ignored');
  update public.sales set notes = 'new edit', updated_at = r.updated_at + interval '1 second'
   where id = r.id;
  perform pg_temp.check((select notes from public.sales where id = r.id) = 'new edit', 'newer edit applied');
  -- phone clock in the future is clamped to now()
  update public.sales set updated_at = now() + interval '2 days' where id = r.id;
  perform pg_temp.check((select updated_at from public.sales where id = r.id) <= now(), 'future updated_at clamped');

  -- a second sale A will delete
  insert into public.sales (id, crop, quantity_q) values ('5a5a0000-0000-4000-8000-000000000002', 'cotton', 10);
end $$;

-- ------------------------------------------------------------ payment rules (as A)
do $$
begin
  begin
    insert into public.sales (crop, quantity_q) values ('red_chilli', 0);
    perform pg_temp.check(false, 'quantity 0 must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, stage, net_received, amount_paid, payment_status)
    values ('red_chilli', 5, 'sold', 1000, 1500, 'partial');
    perform pg_temp.check(false, 'amount_paid > net_received must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, stage, net_received, amount_paid, payment_status)
    values ('red_chilli', 5, 'sold', 1000, -1, 'pending');
    perform pg_temp.check(false, 'negative amount_paid must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, stage, net_received, amount_paid, payment_status)
    values ('red_chilli', 5, 'sold', 1000, 0, 'partial');
    perform pg_temp.check(false, 'partial with 0 paid must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, stage, net_received, amount_paid, payment_status)
    values ('red_chilli', 5, 'sold', 1000, 1000, 'partial');
    perform pg_temp.check(false, 'partial with full amount must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, stage, net_received, amount_paid, payment_status)
    values ('red_chilli', 5, 'sold', 1000, 900, 'paid');
    perform pg_temp.check(false, 'paid with less than net must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, stage, net_received, amount_paid, payment_status)
    values ('red_chilli', 5, 'sold', 1000, 400, 'pending');
    perform pg_temp.check(false, 'pending with money paid must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, payment_status, amount_paid)
    values ('red_chilli', 5, 'paid', 0);
    perform pg_temp.check(false, 'paid without net_received must be rejected');
  exception when check_violation then null; end;
  begin
    insert into public.sales (crop, quantity_q, deductions) values ('red_chilli', 5, '{"a":1}');
    perform pg_temp.check(false, 'deductions must be a list');
  exception when check_violation then null; end;
end $$;

-- ------------------------------------------------------------ B: sees and changes nothing
select pg_temp.as_user('5b000000-0000-4000-8000-00000000005b');
do $$
declare n int;
begin
  select count(*) into n from public.sales;
  perform pg_temp.check(n = 0, 'other user sees 0 rows');
  select count(*) into n from public.sales where trader_name is not null;
  perform pg_temp.check(n = 0, 'other user sees no trader names');

  update public.sales set notes = 'hacked' where id = '5a5a0000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 0, 'other user updates 0 rows');

  delete from public.sales where id = '5a5a0000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 0, 'other user deletes 0 rows');

  begin
    insert into public.sales (user_id, crop, quantity_q)
    values ('5a000000-0000-4000-8000-00000000005a', 'red_chilli', 5);
    perform pg_temp.check(false, 'insert as another user must be refused');
  exception when insufficient_privilege then null; end;

  -- upsert onto A's uuid must not take it over
  begin
    insert into public.sales (id, crop, quantity_q)
    values ('5a5a0000-0000-4000-8000-000000000001', 'red_chilli', 1)
    on conflict (id) do update set notes = 'hijack';
    perform pg_temp.check(false, 'upsert onto another user''s row must be refused');
  exception when insufficient_privilege then null; end;

  -- B's own row works
  insert into public.sales (crop, quantity_q) values ('onion', 12);
  select count(*) into n from public.sales;
  perform pg_temp.check(n = 1, 'B sees only own row');
end $$;

-- ------------------------------------------------------------ anon sees nothing
select pg_temp.as_admin();
set local role anon;
do $$
begin
  begin
    perform 1 from public.sales;
    perform pg_temp.check(false, 'anon must not read sales');
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- ------------------------------------------------------------ A: delete; data untouched by B
select pg_temp.as_user('5a000000-0000-4000-8000-00000000005a');
do $$
declare n int;
begin
  perform pg_temp.check((select notes from public.sales where id = '5a5a0000-0000-4000-8000-000000000001') = 'new edit',
                        'B''s attempts changed nothing');
  delete from public.sales where id = '5a5a0000-0000-4000-8000-000000000002';
  get diagnostics n = row_count;
  perform pg_temp.check(n = 1, 'owner deletes own row');
  select count(*) into n from public.sales;
  perform pg_temp.check(n = 1, 'owner sees own remaining row only');
end $$;

select pg_temp.as_admin();
select 'ALL SALES TESTS PASSED' as result;
rollback;
