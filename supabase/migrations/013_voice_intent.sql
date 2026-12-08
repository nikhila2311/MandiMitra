-- MandiMitra Module 10: voice assistant call log (rate limit only).
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001.
--
-- voice_intent_calls: one row per voice-intent call. Holds ONLY the user, time,
-- detected intent, latency and status: never the transcript, audio or location.
-- Written and read by the Edge Function (service role); app users can't touch it.
-- Rows older than 30 days are deleted by the cleanup function below.

create table if not exists public.voice_intent_calls (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users(id) on delete cascade,
  called_at   timestamptz not null default now(),
  intent      text not null check (intent in ('where_to_sell','price_at_mandi','check_offer',
                'sell_or_wait','my_dues','open_screen','help','unknown')),
  latency_ms  int not null check (latency_ms >= 0),
  status      text not null check (length(status) <= 40)
);

create index if not exists voice_intent_calls_user_time on public.voice_intent_calls (user_id, called_at desc);

alter table public.voice_intent_calls enable row level security;
-- no policies: only the service role (Edge Function) reads/writes
revoke all on public.voice_intent_calls from anon, authenticated;

create or replace function public.voice_intent_calls_cleanup() returns int
language sql security definer set search_path = public as $$
  with d as (delete from public.voice_intent_calls where called_at < now() - interval '30 days' returning 1)
  select count(*)::int from d
$$;
revoke all on function public.voice_intent_calls_cleanup() from public, anon, authenticated;
