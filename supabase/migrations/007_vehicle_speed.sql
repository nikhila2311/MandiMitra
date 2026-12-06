-- MandiMitra Module 4: average loaded speed per vehicle type, for travel times
-- ("about 3 h by tractor"). Road km come from OpenRouteService (car profile);
-- its car duration is too short for a loaded tractor or lorry.
-- Run once in the Supabase SQL Editor (re-runnable). PLACEHOLDER values.

alter table public.vehicle_types
  add column if not exists avg_speed_kmh numeric(5,1) not null default 40;

alter table public.vehicle_types drop constraint if exists vehicle_types_avg_speed_check;
alter table public.vehicle_types add constraint vehicle_types_avg_speed_check
  check (avg_speed_kmh between 5 and 100);

-- placeholder averages (loaded, village roads + highway); only rows still on the
-- column default are changed, so values you set later are kept on a re-run
update public.vehicle_types v
   set avg_speed_kmh = s.kmh
  from (values ('tractor_trolley', 30), ('mini_truck', 45), ('tempo_407', 45), ('lorry_10w', 50)) s(code, kmh)
 where v.code = s.code and v.avg_speed_kmh = 40;

comment on column public.vehicle_types.avg_speed_kmh is
  'Average loaded speed (km/h) for travel-time estimates. placeholder - confirm with field data';

notify pgrst, 'reload schema';
