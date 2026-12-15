-- MandiMitra Module 11: "Delete my account" (Settings).
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001-014.
--
-- public.delete_my_account(), called by the signed-in user only:
--   1. cancels the user's open / full trips -> every pending and accepted member
--      gets a 'trip_cancelled' notification + push (010's trips_after_cancel)
--   2. withdraws the user's pending / accepted requests on other farmers' trips
--      (their booked space is freed by 003's request trigger)
--   3. deletes the auth user. Everything else goes with it through ON DELETE CASCADE
--      (auth.users -> profiles -> ...): profile, sales, trips, trip requests,
--      trip contacts (phone numbers), alert rules, notifications, notification
--      prefs, device tokens, mandi reports, votes, posts, flags, road-distance
--      and voice-assistant call logs.
-- Nothing is kept: reports and posts are deleted (the live status recomputes).
-- Notifications already sent to OTHER farmers about this user's trips stay with
-- them (they hold only the trip's mandi/date, not the deleted user's phone).

create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_signed_in: sign in first' using errcode = 'P0001';
  end if;

  update public.trips set status = 'cancelled'
   where owner_id = uid and status in ('open', 'full');

  update public.trip_requests set status = 'cancelled'
   where requester_id = uid and status in ('pending', 'accepted');

  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
