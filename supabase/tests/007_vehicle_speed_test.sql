-- Run after 007_vehicle_speed.sql. ONE transaction ending in ROLLBACK.
-- Success = last row says 'ALL VEHICLE SPEED TESTS PASSED'.
begin;

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'FAIL: %', what; end if;
end $$;

do $$
declare n int;
begin
  perform pg_temp.check((select avg_speed_kmh from public.vehicle_types where code = 'tractor_trolley') = 30, 'tractor 30 km/h');
  perform pg_temp.check((select avg_speed_kmh from public.vehicle_types where code = 'mini_truck') = 45, 'mini truck 45 km/h');
  perform pg_temp.check((select avg_speed_kmh from public.vehicle_types where code = 'tempo_407') = 45, '407 tempo 45 km/h');
  perform pg_temp.check((select avg_speed_kmh from public.vehicle_types where code = 'lorry_10w') = 50, 'lorry 50 km/h');
  select count(*) into n from public.vehicle_types where avg_speed_kmh is null;
  perform pg_temp.check(n = 0, 'every vehicle has a speed');
  begin
    update public.vehicle_types set avg_speed_kmh = 0 where code = 'lorry_10w';
    perform pg_temp.check(false, 'speed 0 must be rejected');
  exception when check_violation then null;
  end;
end $$;

-- readable by signed-in users (the app reads it)
set local role authenticated;
do $$
begin
  perform pg_temp.check((select count(*) from public.vehicle_types where avg_speed_kmh > 0) >= 4, 'authenticated can read speeds');
end $$;

reset role;
select 'ALL VEHICLE SPEED TESTS PASSED' as result;
rollback;
