-- 2026-10-09: self-service account deletion (App Store requirement) and the
-- security fixes Supabase's advisor flagged.

-- 1. Views over user data ran with the owner's rights, so anyone holding the
--    app's public key could read every user's injuries through them. Run them
--    as the caller instead, so the row-level security on user_injuries applies.
alter view public.user_exercise_blocks  set (security_invoker = true);
alter view public.user_safe_patterns    set (security_invoker = true);
alter view public.user_red_flags        set (security_invoker = true);
alter view public.v_active_injury_rules set (security_invoker = true);

-- 2. The rehab-progression functions run with elevated rights and were
--    callable by anyone. Only the generateSession edge function uses them,
--    and it calls them with the service role.
revoke execute on function public.apply_progression(uuid)    from public, anon, authenticated;
revoke execute on function public.evaluate_progression(uuid) from public, anon, authenticated;
revoke execute on function public.next_load_envelope(uuid)   from public, anon, authenticated;
grant  execute on function public.apply_progression(uuid)    to service_role;
grant  execute on function public.evaluate_progression(uuid) to service_role;
grant  execute on function public.next_load_envelope(uuid)   to service_role;

-- update_strength_profile only ever runs as a trigger on user_exercise_logs;
-- triggers don't need EXECUTE, so nobody needs to call it directly.
revoke execute on function public.update_strength_profile() from public, anon, authenticated;

-- 3. Delete the calling user's account and everything saved under it.
--    Runs as the owner so it can reach auth.users; it only ever acts on
--    auth.uid(), so a caller cannot delete anyone but themselves.
create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  -- Children first: several of these foreign keys are NO ACTION, so the
  -- order matters. Rows are matched by owner and by what they hang off.
  delete from public.user_exercise_logs
   where user_id = v_uid
      or program_id in (select id from public.user_programs where user_id = v_uid)
      or workout_id in (select id from public.program_workouts where user_id = v_uid);
  delete from public.plan_snapshots
   where user_id = v_uid
      or program_id in (select id from public.user_programs where user_id = v_uid);
  delete from public.progression_events
   where user_id = v_uid
      or user_injury_id in (select id from public.user_injuries where user_id = v_uid);
  delete from public.program_workouts
   where user_id = v_uid
      or program_id in (select id from public.user_programs where user_id = v_uid);
  delete from public.user_checkins         where user_id = v_uid;
  delete from public.user_strength_profile where user_id = v_uid;
  delete from public.user_injuries         where user_id = v_uid;
  delete from public.user_programs         where user_id = v_uid;

  -- Sessions, identities and tokens cascade from here.
  delete from auth.users where id = v_uid;
end;
$$;

revoke execute on function public.delete_own_account() from public, anon;
grant  execute on function public.delete_own_account() to authenticated;
