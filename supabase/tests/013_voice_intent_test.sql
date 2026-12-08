-- Module 10 voice_intent_calls tests. Paste into the Supabase SQL Editor and Run
-- (after 013_voice_intent.sql). ONE transaction ending in ROLLBACK.
-- Success = last row 'ALL VOICE INTENT TESTS PASSED'.
--   - no transcript column exists
--   - app users (authenticated) cannot read or insert
--   - intent / latency checks
--   - cleanup removes only rows older than 30 days

begin;

create function pg_temp.u() returns uuid language sql immutable as $$
  select '7e570000-0000-4000-8000-000000010001'::uuid
$$;
insert into auth.users (id, aud, role, email)
values (pg_temp.u(), 'authenticated', 'authenticated', 'voice-test@example.invalid');

do $$
declare n int; ok boolean;
begin
  -- privacy: only these columns
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'voice_intent_calls'
     and column_name not in ('id','user_id','called_at','intent','latency_ms','status');
  if n <> 0 then raise exception 'unexpected column on voice_intent_calls'; end if;

  -- service role (we are postgres here) can insert
  insert into public.voice_intent_calls (user_id, intent, latency_ms, status)
  values (pg_temp.u(), 'where_to_sell', 900, 'ok'),
         (pg_temp.u(), 'unknown', 10, 'no_key');
  insert into public.voice_intent_calls (user_id, called_at, intent, latency_ms, status)
  values (pg_temp.u(), now() - interval '31 days', 'help', 5, 'ok');

  -- bad intent rejected
  ok := false;
  begin
    insert into public.voice_intent_calls (user_id, intent, latency_ms, status) values (pg_temp.u(), 'sell_now', 1, 'ok');
  exception when check_violation then ok := true;
  end;
  if not ok then raise exception 'bad intent accepted'; end if;

  -- negative latency rejected
  ok := false;
  begin
    insert into public.voice_intent_calls (user_id, intent, latency_ms, status) values (pg_temp.u(), 'help', -1, 'ok');
  exception when check_violation then ok := true;
  end;
  if not ok then raise exception 'negative latency accepted'; end if;
end $$;

-- app users: no access at all
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', pg_temp.u(), 'role', 'authenticated')::text, true);
do $$
declare ok boolean := false;
begin
  begin
    perform 1 from public.voice_intent_calls;
  exception when insufficient_privilege then ok := true;
  end;
  if not ok then raise exception 'authenticated can read voice_intent_calls'; end if;
  ok := false;
  begin
    insert into public.voice_intent_calls (user_id, intent, latency_ms, status) values (pg_temp.u(), 'help', 1, 'ok');
  exception when insufficient_privilege then ok := true;
  end;
  if not ok then raise exception 'authenticated can insert voice_intent_calls'; end if;
  ok := false;
  begin
    perform public.voice_intent_calls_cleanup();
  exception when insufficient_privilege then ok := true;
  end;
  if not ok then raise exception 'authenticated can run cleanup'; end if;
end $$;
reset role;

do $$
declare n int;
begin
  if public.voice_intent_calls_cleanup() <> 1 then raise exception 'cleanup should delete exactly the 31-day-old row'; end if;
  select count(*) into n from public.voice_intent_calls where user_id = pg_temp.u();
  if n <> 2 then raise exception 'expected 2 rows left, got %', n; end if;
end $$;

select 'ALL VOICE INTENT TESTS PASSED' as result;
rollback;
