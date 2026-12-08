-- Module 7 live mandi status + posts tests. Paste the whole file into the Supabase SQL
-- Editor and Run (after 012_mandi_status.sql). ONE transaction ending in ROLLBACK: test
-- users, mandis, reports, votes, posts, trips and notifications are never saved, and any
-- pg_net push request queued here is dropped by the rollback.
-- Success = last row 'ALL MANDI STATUS TESTS PASSED'.
--
--   reports: 2 km rule (boundary), unverified mandi, bad values / words, 20-min cooldown,
--            10 a day, not signed in
--   privacy: no user_id / GPS / distance / hidden column readable, no direct writes,
--            no identity in any read RPC, Realtime only on mandi_activity
--   votes:   not on own report, 2 km rule, expired report, re-vote replaces
--   status:  recency fade x trust, weighted median, majority crowd / open, 4 h cut-off,
--            hidden excluded, trust clamp 0.3..2.0, 50/50 median, mandi_status_many
--   posts:   length / crop / bad words (en, te, spaced), 3 a day, 3 flags hide,
--            can't flag own, author delete
--   busy:    one 'mandi_busy' per user per mandi per day, to trip owners + accepted
--            requesters travelling today/tomorrow, not to the reporter

begin;

create function pg_temp.u(n int) returns uuid language sql immutable as $$
  select ('7e570000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;
-- A..F = 1..6, V1..V12 = 101..112
insert into auth.users (id, aud, role, email)
select pg_temp.u(n), 'authenticated', 'authenticated', 'mandi-status-test-' || n || '@example.invalid'
  from (select generate_series(1, 6) as n union all select generate_series(101, 112)) s;
insert into public.profiles (id, full_name, village, state, crops, language)
select pg_temp.u(n), 'Status ' || n, 'Pedakakani', 'Andhra Pradesh', '{red_chilli}', 'en'
  from (select generate_series(1, 6) as n union all select generate_series(101, 112)) s;

insert into public.mandis (name, district, state, lat, lng, geocode_status) values
  ('MS Test 1', 'MS Test District', 'Andhra Pradesh', 16.30, 80.44, 'ok'),
  ('MS Test 2', 'MS Test District', 'Andhra Pradesh', 16.40, 80.50, 'manual'),
  ('MS Test 3', 'MS Test District', 'Andhra Pradesh', 16.50, 80.60, 'needs_review'),
  ('MS Test 4', 'MS Test District', 'Andhra Pradesh', 16.60, 80.70, 'ok'),
  ('MS Test 5', 'MS Test District', 'Andhra Pradesh', 16.70, 80.80, 'ok'),
  ('MS Test 6', 'MS Test District', 'Andhra Pradesh', 16.80, 80.90, 'ok'),
  ('MS Test 8', 'MS Test District', 'Andhra Pradesh', 16.90, 81.00, 'ok');

create function pg_temp.m(n int) returns bigint language sql stable as $$
  select id from public.mandis where name = 'MS Test ' || n and district = 'MS Test District'
$$;
create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;
-- p_sql must be refused with 'code: ...'
create function pg_temp.refused(p_sql text, p_code text) returns void language plpgsql as $$
begin
  execute p_sql;
  raise exception 'FAIL: expected % for: %', p_code, p_sql;
exception when raise_exception then
  if sqlerrm like 'FAIL:%' or sqlerrm not like p_code || ':%' then
    raise exception 'FAIL: expected % got "%" for: %', p_code, sqlerrm, p_sql;
  end if;
end $$;
-- p_sql must fail with a permission error
create function pg_temp.denied(p_sql text) returns void language plpgsql as $$
begin
  execute p_sql;
  raise exception 'FAIL: allowed: %', p_sql;
exception when insufficient_privilege then null;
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
grant execute on function pg_temp.u(int), pg_temp.m(int), pg_temp.check(boolean, text),
  pg_temp.refused(text, text), pg_temp.denied(text), pg_temp.as_user(uuid), pg_temp.as_admin()
  to authenticated;

-- ------------------------------------------------------------ submit rules (A)
select pg_temp.as_user(pg_temp.u(1));
do $$
declare res jsonb; m1 bigint := pg_temp.m(1);
begin
  -- 16.33 is ~3.3 km north; 16.319 is ~2.11 km; 16.317 is ~1.89 km
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.33, 80.44, ''low'', true)', m1), 'too_far');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.319, 80.44, ''low'', true)', m1), 'too_far');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.50, 80.60, ''low'', true)', pg_temp.m(3)),
                          'mandi_unverified');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, null, 80.44, ''low'', true)', m1), 'no_location');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''huge'', true)', m1), 'bad_value');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', null)', m1), 'bad_value');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', true, 501)', m1), 'bad_value');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', true, null, 721)', m1), 'bad_value');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', true, null, null, 201)', m1), 'bad_value');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', true, null, null, null, %L)',
                                 m1, repeat('x', 141)), 'bad_value');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', true, null, null, null, %L)',
                                 m1, 'what a shit place'), 'bad_words');
  perform pg_temp.refused('select public.submit_mandi_report(-1, 16.30, 80.44, ''low'', true)', 'not_found');

  res := public.submit_mandi_report(m1, 16.317, 80.44, 'low', true, 5, 30, 4, '  Gate 2 is faster  ');
  perform pg_temp.check((res->>'distance_m')::int between 1800 and 2000, 'report at ~1.89 km accepted: ' || res::text);
  perform pg_temp.check(res ?& array['report_id', 'distance_m'] and (select count(*) from jsonb_object_keys(res)) = 2,
                        'submit returns only report_id + distance');
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.304, 80.44, ''low'', true)', m1), 'too_soon');
end $$;

-- not signed in
select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
do $$
begin
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.30, 80.44, ''low'', true)', pg_temp.m(1)),
                          'not_signed_in');
  perform pg_temp.check((select count(*) from public.mandi_status(pg_temp.m(1))) = 0, 'no status without sign-in');
end $$;

-- cooldown over after 20 min; then the daily limit
select pg_temp.as_admin();
do $$
declare r public.mandi_reports;
begin
  select * into r from public.mandi_reports where user_id = pg_temp.u(1);
  perform pg_temp.check(r.note = 'Gate 2 is faster' and r.distance_m between 1800 and 2000
                        and r.reporter_lat = 16.317 and not r.hidden, 'stored: trimmed note, GPS, distance');
  update public.mandi_reports set created_at = now() - interval '21 minutes' where user_id = pg_temp.u(1);
end $$;

select pg_temp.as_user(pg_temp.u(1));
select public.submit_mandi_report(pg_temp.m(1), 16.301, 80.441, 'medium', true, 8, 45, 6, null);

select pg_temp.as_admin();
do $$
declare n int;
begin
  select count(*) into n from public.mandi_reports
   where user_id = pg_temp.u(1) and (created_at at time zone 'Asia/Kolkata')::date = public.ist_today();
  insert into public.mandi_reports (mandi_id, user_id, crowd_level, market_open, reporter_lat, reporter_lng, distance_m)
  select pg_temp.m(2), pg_temp.u(1), 'low', true, 16.40, 80.50, 0 from generate_series(1, 10 - n);
end $$;
select pg_temp.as_user(pg_temp.u(1));
do $$
begin
  perform pg_temp.refused(format('select public.submit_mandi_report(%s, 16.80, 80.90, ''low'', true)', pg_temp.m(6)),
                          'daily_limit');
end $$;
select pg_temp.as_admin();
delete from public.mandi_reports where mandi_id = pg_temp.m(2);

-- ------------------------------------------------------------ privacy (B)
select pg_temp.as_user(pg_temp.u(2));
do $$
declare n int; bad text;
begin
  select count(*) into n from public.mandi_reports where mandi_id = pg_temp.m(1);
  perform pg_temp.check(n = 2, 'B reads the values of 2 reports');
  perform pg_temp.denied('select user_id from public.mandi_reports');
  perform pg_temp.denied('select reporter_lat from public.mandi_reports');
  perform pg_temp.denied('select reporter_lng from public.mandi_reports');
  perform pg_temp.denied('select distance_m from public.mandi_reports');
  perform pg_temp.denied('select hidden from public.mandi_reports');
  perform pg_temp.denied('select * from public.mandi_reports');
  perform pg_temp.denied('select user_id from public.mandi_posts');
  perform pg_temp.denied('select * from public.report_votes');
  perform pg_temp.denied('select * from public.post_flags');
  perform pg_temp.denied(format('insert into public.mandi_reports (mandi_id, user_id, crowd_level, market_open, reporter_lat, reporter_lng, distance_m) values (%s, %L, ''low'', true, 0, 0, 0)',
                                pg_temp.m(1), pg_temp.u(2)));
  perform pg_temp.denied('update public.mandi_reports set unload_wait_min = 0');
  perform pg_temp.denied('delete from public.mandi_reports');
  perform pg_temp.denied(format('insert into public.mandi_posts (mandi_id, user_id, text) values (%s, %L, ''hello there'')',
                                pg_temp.m(1), pg_temp.u(2)));
  perform pg_temp.denied('insert into public.mandi_activity (mandi_id) values (1)');
  perform pg_temp.denied('select private.reporter_trust(array[]::uuid[])');

  -- no read RPC has an identity / location column
  select string_agg(p.proname || '.' || a, ', ') into bad
    from pg_proc p cross join unnest(p.proargnames) a
   where p.pronamespace = 'public'::regnamespace
     and p.proname in ('mandi_status', 'mandi_status_many', 'mandi_reports_recent', 'mandi_posts_recent')
     and a in ('user_id', 'reporter_lat', 'reporter_lng', 'distance_m', 'name', 'full_name', 'phone', 'hidden');
  perform pg_temp.check(bad is null, 'read RPCs expose no identity/GPS: ' || coalesce(bad, ''));
end $$;

select pg_temp.as_admin();
do $$
declare bad text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    select string_agg(tablename, ', ') into bad from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public'
       and tablename in ('mandi_reports', 'report_votes', 'mandi_posts', 'post_flags');
    perform pg_temp.check(bad is null, 'no user-carrying table in Realtime: ' || coalesce(bad, ''));
    perform pg_temp.check(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime'
                                     and schemaname = 'public' and tablename = 'mandi_activity'),
                          'mandi_activity is in Realtime');
  else
    raise notice 'no supabase_realtime publication here: Realtime check skipped';
  end if;
  perform pg_temp.check(exists (select 1 from public.mandi_activity where mandi_id = pg_temp.m(1)),
                        'report bumped mandi_activity');
  -- an old report for the expired-vote check
  insert into public.mandi_reports (mandi_id, user_id, created_at, crowd_level, market_open, reporter_lat, reporter_lng, distance_m)
  values (pg_temp.m(1), pg_temp.u(3), now() - interval '5 hours', 'high', true, 16.30, 80.44, 0);
end $$;
create temp table act0 as select reports_at from public.mandi_activity where mandi_id = pg_temp.m(1);
grant select on act0 to authenticated;

-- ------------------------------------------------------------ votes
select pg_temp.as_user(pg_temp.u(1));
do $$
declare rid bigint := (select id from public.mandi_reports where mandi_id = pg_temp.m(1) and crowd_level = 'medium');
begin
  perform pg_temp.refused(format('select public.vote_mandi_report(%s, true, 16.30, 80.44)', rid), 'own_report');
end $$;

select pg_temp.as_user(pg_temp.u(2));
do $$
declare
  rid bigint := (select id from public.mandi_reports where mandi_id = pg_temp.m(1) and crowd_level = 'medium');
  old_id bigint;
  r record;
  n int;
begin
  perform pg_temp.refused(format('select public.vote_mandi_report(%s, true, 16.33, 80.44)', rid), 'too_far');
  perform pg_temp.refused(format('select public.vote_mandi_report(%s, null, 16.30, 80.44)', rid), 'bad_value');
  perform pg_temp.refused('select public.vote_mandi_report(-1, true, 16.30, 80.44)', 'not_found');
  perform public.vote_mandi_report(rid, true, 16.305, 80.44);
  perform public.vote_mandi_report(rid, false, 16.305, 80.44);   -- changes the vote

  -- the 5 h old report is not listed and can't be voted on
  select id into old_id from public.mandi_reports where mandi_id = pg_temp.m(1) and crowd_level = 'high';
  perform pg_temp.check(old_id is not null, 'B can read the old report row');
  perform pg_temp.refused(format('select public.vote_mandi_report(%s, true, 16.30, 80.44)', old_id), 'report_expired');

  select count(*) into n from public.mandi_reports_recent(pg_temp.m(1));
  perform pg_temp.check(n = 2, 'recent list: 2 reports in the last 4 h');
  select * into r from public.mandi_reports_recent(pg_temp.m(1)) x where x.id = rid;
  perform pg_temp.check(not r.is_mine and r.my_vote = false and r.still_true_votes = 0 and r.not_true_votes = 1,
                        'B''s re-vote replaced the first one');
  perform pg_temp.check((select reports_at from act0) < (select reports_at from public.mandi_activity where mandi_id = pg_temp.m(1)),
                        'vote bumped mandi_activity');
end $$;

select pg_temp.as_user(pg_temp.u(1));
do $$
begin
  perform pg_temp.check((select bool_and(is_mine) from public.mandi_reports_recent(pg_temp.m(1))), 'A sees both as own');
end $$;

select pg_temp.as_admin();
do $$
declare n int;
begin
  select count(*) into n from public.report_votes v join public.mandi_reports r on r.id = v.report_id
   where r.mandi_id = pg_temp.m(1);
  perform pg_temp.check(n = 1, 'one vote row per voter per report');
end $$;

-- ------------------------------------------------------------ aggregation (mandi 4)
select pg_temp.as_admin();
insert into public.mandi_reports (mandi_id, user_id, created_at, vehicles_waiting, unload_wait_min, crowd_level,
                                  buyers_active, market_open, reporter_lat, reporter_lng, distance_m, hidden) values
  -- C: fresh (recency 1.0)
  (pg_temp.m(4), pg_temp.u(3), now(),                                   10,  60, 'low',       5,  true,  16.6, 80.7, 0, false),
  -- D: 2 h old (recency 0.5)
  (pg_temp.m(4), pg_temp.u(4), now() - interval '2 hours',              40, 180, 'high',      15, false, 16.6, 80.7, 0, false),
  -- E: just past 4 h -> out
  (pg_temp.m(4), pg_temp.u(5), now() - interval '4 hours 1 minute',    200, 600, 'very_high', 50, false, 16.6, 80.7, 0, false),
  -- F: hidden -> out
  (pg_temp.m(4), pg_temp.u(6), now(),                                  300, 700, 'very_high', 60, false, 16.6, 80.7, 0, true),
  -- mandi 5: only a report older than 4 h
  (pg_temp.m(5), pg_temp.u(3), now() - interval '4 hours',              10,  60, 'low',       5,  true,  16.7, 80.8, 0, false),
  -- mandi 8: two equal reports -> the median is the middle of 60 and 180
  (pg_temp.m(8), pg_temp.u(101), now(),                                 10,  60, 'low',       5,  true,  16.9, 81.0, 0, false),
  (pg_temp.m(8), pg_temp.u(102), now(),                                 30, 180, 'high',      9,  true,  16.9, 81.0, 0, false);

do $$
declare s record; w record; n int;
begin
  select count(*) filter (where abs(weight - 1.0) < 1e-6 and unload_wait_min = 60)
       + count(*) filter (where abs(weight - 0.5) < 1e-6 and unload_wait_min = 180),
         count(*)
    into n from private.weighted_reports(array[pg_temp.m(4)]);
  perform pg_temp.check(n = 2, 'weights: fresh 1.0, 2 h old 0.5; old + hidden out');

  select * into s from private.status_for(array[pg_temp.m(4)]);
  perform pg_temp.check(s.status = 'live' and s.report_count = 2 and s.unload_wait_min = 60 and s.vehicles_waiting = 10
                        and s.buyers_active = 5 and s.crowd_level = 'low' and s.market_open and s.newest_age_min = 0
                        and not s.busy, 'status before votes: ' || row_to_json(s));

  -- 3 "not true" votes on C's report: C's trust 1 - 0.6 = 0.4 < D's 0.5 -> D's values win
  insert into public.report_votes (report_id, user_id, still_true)
  select r.id, v.uid, false
    from public.mandi_reports r, unnest(array[pg_temp.u(1), pg_temp.u(2), pg_temp.u(6)]) v(uid)
   where r.mandi_id = pg_temp.m(4) and r.user_id = pg_temp.u(3);
  select trust into w from private.reporter_trust(array[pg_temp.u(3)]);
  perform pg_temp.check(abs(w.trust - 0.4) < 1e-9, 'trust 1.0 - 3 x 0.2 = 0.4, got ' || w.trust);
  select * into s from private.status_for(array[pg_temp.m(4)]);
  perform pg_temp.check(s.unload_wait_min = 180 and s.vehicles_waiting = 40 and s.crowd_level = 'high'
                        and not s.market_open and s.busy, 'status after votes: ' || row_to_json(s));

  -- clamps: a 4th "not true" -> 0.2 -> 0.3; 11 "still true" for D -> 2.1 -> 2.0
  insert into public.report_votes (report_id, user_id, still_true)
  select id, pg_temp.u(5), false from public.mandi_reports where mandi_id = pg_temp.m(4) and user_id = pg_temp.u(3);
  insert into public.report_votes (report_id, user_id, still_true)
  select r.id, pg_temp.u(v), true
    from public.mandi_reports r, generate_series(101, 111) v
   where r.mandi_id = pg_temp.m(4) and r.user_id = pg_temp.u(4);
  select trust into w from private.reporter_trust(array[pg_temp.u(3)]);
  perform pg_temp.check(abs(w.trust - 0.3) < 1e-9, 'trust clamped at 0.3, got ' || w.trust);
  select trust into w from private.reporter_trust(array[pg_temp.u(4)]);
  perform pg_temp.check(abs(w.trust - 2.0) < 1e-9, 'trust clamped at 2.0, got ' || w.trust);
  select trust into w from private.reporter_trust(array[pg_temp.u(112)]);
  perform pg_temp.check(abs(w.trust - 1.0) < 1e-9, 'new reporter starts at 1.0');
  select count(*) into n from private.weighted_reports(array[pg_temp.m(4)])
   where (user_id = pg_temp.u(3) and abs(weight - 0.3) < 1e-6) or (user_id = pg_temp.u(4) and abs(weight - 1.0) < 1e-6);
  perform pg_temp.check(n = 2, 'weight = recency x trust (1 x 0.3, 0.5 x 2.0)');

  -- 50/50 split averages the middle values; exactly 120 counts as busy
  select * into s from private.status_for(array[pg_temp.m(8)]);
  perform pg_temp.check(s.unload_wait_min = 120 and s.vehicles_waiting = 20 and s.busy and s.report_count = 2,
                        '50/50 median: ' || row_to_json(s));
end $$;

select pg_temp.as_user(pg_temp.u(2));
do $$
declare s record; n int;
begin
  select * into s from public.mandi_status(pg_temp.m(5));
  perform pg_temp.check(s.status = 'no_recent_reports' and s.report_count = 0 and s.unload_wait_min is null
                        and s.newest_at is null and s.crowd_level is null and not s.busy,
                        '4 h old report only -> no recent reports: ' || row_to_json(s));
  select * into s from public.mandi_status(pg_temp.m(4));
  perform pg_temp.check(s.status = 'live' and s.report_count = 2, 'mandi_status for B');

  select count(*) into n from public.mandi_status_many(array[pg_temp.m(4), pg_temp.m(5), pg_temp.m(8), null, pg_temp.m(4)]);
  perform pg_temp.check(n = 2, 'mandi_status_many: only live mandis, once each');
  select count(*) into n from public.mandi_status_many(array[]::bigint[]);
  perform pg_temp.check(n = 0, 'mandi_status_many: empty list');
end $$;

-- ------------------------------------------------------------ posts (mandi 1)
select pg_temp.as_user(pg_temp.u(1));
do $$
declare p1 bigint; m1 bigint := pg_temp.m(1);
begin
  perform pg_temp.refused(format('select public.create_mandi_post(%s, ''ok  '')', m1), 'bad_value');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, %L)', m1, repeat('a', 501)), 'bad_value');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, ''Good rates today'', ''wheat'')', m1), 'bad_value');
  perform pg_temp.refused('select public.create_mandi_post(-1, ''Good rates today'')', 'not_found');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, ''The weighman is a BASTARD'')', m1), 'bad_words');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, ''f.u.c.k this queue'')', m1), 'bad_words');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, %L)', m1, 'వాడు లంజకొడుకు'), 'bad_words');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, %L)', m1, 'Neeyamma ilanti rate'), 'bad_words');
  -- whole-word English entries don't hit inside other words
  p1 := public.create_mandi_post(m1, '  Scunthorpe traders and Dickens fans came today, shitake mushrooms too  ', 'red_chilli');
  perform pg_temp.check(p1 is not null, 'clean post accepted');
  perform public.create_mandi_post(m1, 'Teja chilli buyers leave by 2 pm');
  perform public.create_mandi_post(m1, 'మధ్యాహ్నం తర్వాత గేట్ 2 ఖాళీ');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, ''Fourth tip today'')', m1), 'post_limit');
  perform pg_temp.refused(format('select public.flag_mandi_post(%s, ''spam'')', p1), 'own_post');
end $$;

select pg_temp.as_admin();
do $$
declare p public.mandi_posts;
begin
  select * into p from public.mandi_posts where user_id = pg_temp.u(1) and crop = 'red_chilli';
  perform pg_temp.check(p.text like 'Scunthorpe%too' and not p.hidden, 'post stored trimmed');
end $$;

select pg_temp.as_user(pg_temp.u(2));
do $$
declare p1 bigint; p2 bigint; hid boolean; n int; r record;
begin
  select id into p1 from public.mandi_posts where crop = 'red_chilli' and mandi_id = pg_temp.m(1);
  select id into p2 from public.mandi_posts where text like 'Teja%' and mandi_id = pg_temp.m(1);
  perform pg_temp.refused(format('select public.flag_mandi_post(%s, ''rude'')', p1), 'bad_value');
  hid := public.flag_mandi_post(p1, 'spam');
  perform pg_temp.check(not hid, '1 flag: still shown');
  hid := public.flag_mandi_post(p1, 'abusive');       -- B again: replaces, still 1 flag
  perform pg_temp.check(not hid, 'B flags twice: still 1 flag');
  perform public.flag_mandi_post(p2, 'wrong_info');
  select * into r from public.mandi_posts_recent(pg_temp.m(1)) x where x.id = p2;
  perform pg_temp.check(r.flagged_by_me and not r.is_mine, 'flagged_by_me for B');
  perform pg_temp.refused(format('select public.delete_mandi_post(%s)', p2), 'not_found');   -- not B's post
end $$;

select pg_temp.as_user(pg_temp.u(3));
select public.flag_mandi_post((select id from public.mandi_posts where crop = 'red_chilli' and mandi_id = pg_temp.m(1)), 'other');
select pg_temp.as_user(pg_temp.u(4));
do $$
declare p1 bigint := (select id from public.mandi_posts where crop = 'red_chilli' and mandi_id = pg_temp.m(1));
begin
  perform pg_temp.check(public.flag_mandi_post(p1, 'spam'), '3rd flag hides the post');
  perform pg_temp.check(not exists (select 1 from public.mandi_posts where id = p1), 'hidden post not readable');
  perform pg_temp.check(not exists (select 1 from public.mandi_posts_recent(pg_temp.m(1)) x where x.id = p1),
                        'hidden post not listed');
  perform pg_temp.refused(format('select public.flag_mandi_post(%s, ''spam'')', p1), 'not_found');
  perform pg_temp.check((select count(*) from public.mandi_posts_recent(pg_temp.m(1))) = 2, '2 tips left');
end $$;

select pg_temp.as_user(pg_temp.u(1));
do $$
declare p2 bigint := (select id from public.mandi_posts where text like 'Teja%' and mandi_id = pg_temp.m(1));
begin
  perform public.delete_mandi_post(p2);
  perform pg_temp.check((select count(*) from public.mandi_posts_recent(pg_temp.m(1))) = 1, 'own tip deleted');
  perform pg_temp.refused(format('select public.create_mandi_post(%s, ''Another tip today'')', pg_temp.m(1)), 'post_limit');
end $$;

select pg_temp.as_admin();
do $$
declare n int;
begin
  select count(*) into n from public.mandi_posts where mandi_id = pg_temp.m(1) and hidden_reason = 'flags';
  perform pg_temp.check(n = 1, 'hidden by flags');
  select count(*) into n from public.mandi_posts where mandi_id = pg_temp.m(1) and hidden_reason = 'author';
  perform pg_temp.check(n = 1, 'hidden by author');
end $$;

-- ------------------------------------------------------------ busy notification (mandi 6)
-- A: open trip today (owner)       -> told
-- B: accepted on A's trip          -> told
-- C: pending on A's trip           -> not told
-- D: trip in 2 days                -> not told
-- E: cancelled trip tomorrow       -> not told
-- F: trip to another mandi today   -> not told
-- V1: trip tomorrow, reported    -> not told (reported there, also by a later report)
-- V3: trip tomorrow                -> told
select pg_temp.as_user(pg_temp.u(1));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end, pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(6), public.ist_today(), '06:00', '09:00', 'Busy A', 'lorry', 100);
select pg_temp.as_user(pg_temp.u(4));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end, pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(6), public.ist_today() + 2, '06:00', '09:00', 'Busy D', 'lorry', 100);
select pg_temp.as_user(pg_temp.u(5));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end, pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(6), public.ist_today() + 1, '06:00', '09:00', 'Busy E', 'lorry', 100);
update public.trips set status = 'cancelled' where pickup_village = 'Busy E';
select pg_temp.as_user(pg_temp.u(6));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end, pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(1), public.ist_today(), '06:00', '09:00', 'Busy F', 'lorry', 100);
select pg_temp.as_user(pg_temp.u(101));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end, pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(6), public.ist_today() + 1, '06:00', '09:00', 'Busy V1', 'lorry', 100);
select pg_temp.as_user(pg_temp.u(103));
insert into public.trips (crop, quantity_q, mandi_id, travel_date, window_start, window_end, pickup_village, vehicle_type, vehicle_capacity_q)
values ('red_chilli', 20, pg_temp.m(6), public.ist_today() + 1, '06:00', '09:00', 'Busy V3', 'lorry', 100);
select pg_temp.as_user(pg_temp.u(2));
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
select id, 10, 'Tenali' from public.trips where pickup_village = 'Busy A';
select pg_temp.as_user(pg_temp.u(3));
insert into public.trip_requests (trip_id, quantity_q, pickup_village)
select id, 10, 'Ponnur' from public.trips where pickup_village = 'Busy A';
select pg_temp.as_user(pg_temp.u(1));
update public.trip_requests set status = 'accepted'
 where requester_id = pg_temp.u(2) and trip_id = (select id from public.trips where pickup_village = 'Busy A');

-- not busy yet (90 min) -> nothing
select pg_temp.as_user(pg_temp.u(102));
select public.submit_mandi_report(pg_temp.m(6), 16.80, 80.90, 'medium', true, 20, 90, 5, null);
select pg_temp.as_admin();
do $$
begin
  perform pg_temp.check(not exists (select 1 from public.notifications where type = 'mandi_busy'), 'no busy note at 90 min');
end $$;

-- V1 reports 180 -> median 135 >= 120 -> busy
select pg_temp.as_user(pg_temp.u(101));
select public.submit_mandi_report(pg_temp.m(6), 16.801, 80.90, 'very_high', true, 60, 180, 5, null);
-- another report the same day -> no second message
select pg_temp.as_user(pg_temp.u(104));
select public.submit_mandi_report(pg_temp.m(6), 16.80, 80.901, 'high', true, 50, 150, 5, null);

select pg_temp.as_admin();
do $$
declare n int; d jsonb; who uuid[];
begin
  select array_agg(user_id order by user_id) into who from public.notifications where type = 'mandi_busy';
  perform pg_temp.check(who = array[pg_temp.u(1), pg_temp.u(2), pg_temp.u(103)],
                        'busy told A (owner), B (accepted), V3 (tomorrow) only, once each: ' || coalesce(who::text, 'none'));
  select data into d from public.notifications where type = 'mandi_busy' and user_id = pg_temp.u(1);
  perform pg_temp.check(d->>'route' = '/mandis/mandi/' || pg_temp.m(6) and (d->>'mandi_id')::bigint = pg_temp.m(6)
                        and d->>'mandi_name' = 'MS Test 6' and (d->>'unload_wait_min')::int >= 120
                        and not d ? 'user_id',
                        'busy data: route, mandi, wait, no reporter: ' || d::text);
  select count(*) into n from public.notifications
   where type = 'mandi_busy' and push_status = 'pending' and title = ''
     and dedupe_key = 'mandi_busy:' || pg_temp.m(6) || ':' || public.ist_today();
  perform pg_temp.check(n = 3, 'busy rows wait for send-push, deduped per mandi per day');
  perform pg_temp.check((select column_default from information_schema.columns
                              where table_schema = 'public' and table_name = 'notification_prefs'
                                and column_name = 'mandi_busy') = 'true',
                        'mandi_busy pref exists, default on');

  -- a report never fails because of notifications
  create or replace function private.add_notification(p_user uuid, p_type text, p_data jsonb, p_dedupe text)
  returns bigint language plpgsql security definer set search_path = '' as $f$
  begin raise exception 'simulated notifier failure'; end $f$;
end $$;
select pg_temp.as_user(pg_temp.u(105));
select public.submit_mandi_report(pg_temp.m(6), 16.80, 80.90, 'high', true, 50, 200, 5, null);
select pg_temp.as_admin();
do $$
begin
  perform pg_temp.check(exists (select 1 from public.mandi_reports where user_id = pg_temp.u(105)),
                        'report saved although the notifier failed');
end $$;

select 'ALL MANDI STATUS TESTS PASSED' as result;

rollback;
