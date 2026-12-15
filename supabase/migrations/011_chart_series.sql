-- 011: price chart uses one consistent series per day, the same rule as the
-- forecast (data_pipeline/ml/dataset.py daily_observations):
--   the FAQ grade when it was reported that day, else the median of the grades.
-- Before, the chart averaged the modal price of all grades of the day, so a day
-- with an extra grade could jump. Also returns which grade the day used
-- (null = median of several non-FAQ grades) so the app can say it.
-- Run in the Supabase SQL Editor after 010.

drop function if exists public.price_history(bigint, text, text, integer);
create or replace function public.price_history(
  p_mandi_id  bigint,
  p_crop      text,
  p_variety   text    default null,
  p_days      integer default 30)
returns table (arrival_date date, min_price numeric, max_price numeric,
               modal_price numeric, grades integer, grade text)
language sql
stable
security invoker
set search_path = ''
as $$
  with d as (
    select p.arrival_date, p.grade, p.min_price, p.max_price, p.modal_price,
           bool_or(p.grade = 'FAQ') over (partition by p.arrival_date) as has_faq
      from public.prices p
     where p.mandi_id = p_mandi_id
       and p.crop_id = (select id from public.crops where canonical_name = p_crop)
       and (p_variety is null or p.variety = p_variety)
       and p.arrival_date >= public.ist_today() - (greatest(coalesce(p_days, 30), 1) - 1)
  )
  select d.arrival_date,
         min(coalesce(d.min_price, d.modal_price)),
         max(coalesce(d.max_price, d.modal_price)),
         round(percentile_cont(0.5) within group (order by d.modal_price)::numeric, 0),
         count(*)::integer,
         case when count(distinct d.grade) = 1 then min(d.grade) end
    from d
   where d.grade = 'FAQ' or not d.has_faq
   group by d.arrival_date
   order by d.arrival_date
$$;

revoke all on function public.price_history(bigint, text, text, integer) from public, anon;
grant execute on function public.price_history(bigint, text, text, integer) to authenticated, service_role;
