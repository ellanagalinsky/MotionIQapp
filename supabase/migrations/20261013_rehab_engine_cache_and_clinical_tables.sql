-- 2026-10-13: make the server-side rehab engine usable from the app, close
-- the AI-cache poisoning hole, and give the app's clinical-rule override
-- table a home.

-- 1. The app may now ask the progression rules about its own injuries.
--    Both functions refuse injuries that belong to someone else
--    (auth.uid() check inside), so this is safe to expose.
grant execute on function public.apply_progression(uuid)    to authenticated;
grant execute on function public.evaluate_progression(uuid) to authenticated;

-- 2. evaluate_progression v2: the workout screen logs sets but doesn't ask
--    about pain the next day or range of motion. The daily check-in does,
--    so its answers now feed the same gates (flare detection, 24 h pain,
--    full-ROM confirmation). Everything else is unchanged from v1.
create or replace function public.evaluate_progression(p_user_injury_id uuid)
returns table(decision text, reason text, rule_id integer, from_phase text, to_phase text, metrics jsonb)
language plpgsql
stable
security definer
set search_path to 'public'
as $function$
declare
  ui public.user_injuries%rowtype;
  r public.progression_rules%rowtype;
  v_days_in_phase numeric;
  v_sessions integer;
  v_flare_count integer;
  v_max_pain_during integer;
  v_max_pain_after integer;
  v_latest_rom boolean;
  v_window_sessions integer;
begin
  select * into ui from public.user_injuries where id = p_user_injury_id;
  if not found then
    raise exception 'user_injury % not found', p_user_injury_id;
  end if;
  if auth.uid() is not null and auth.uid() <> ui.user_id then
    raise exception 'not authorised';
  end if;

  r := public.resolve_rule(ui.catalog_id, ui.rehab_phase, ui.severity);
  if r.rule_id is null then
    raise exception 'no progression rule for phase=% severity=%', ui.rehab_phase, ui.severity;
  end if;

  v_days_in_phase := extract(epoch from (now() - ui.phase_entered_at)) / 86400.0;

  -- sessions in this phase = distinct calendar days with exercise logs
  -- (logs tagged to this injury, or untagged logs by the same user)
  with phase_logs as (
    select *
    from public.user_exercise_logs l
    where l.user_id = ui.user_id
      and l.logged_at >= ui.phase_entered_at
      and (l.user_injury_id = ui.id or l.user_injury_id is null)
  ),
  sessions as (
    select (logged_at at time zone 'UTC')::date as d,
           max(pain_during)     as pd,
           max(pain_after_24h)  as pa,
           bool_and(rom_full)   as rom
    from phase_logs
    group by 1
  ),
  recent as (
    -- the last N sessions the rule says must be clean
    select * from sessions order by d desc limit r.min_sessions_to_advance
  ),
  -- daily check-in answers for this injury: pain today, full range of motion
  checkins as (
    select (c.checked_at at time zone 'UTC')::date as d,
           c.checked_at,
           nullif(u ->> 'pain', '')::int as pain,
           case u ->> 'romFull' when 'true' then true when 'false' then false else null end as rom
    from public.user_checkins c
    cross join lateral jsonb_array_elements(coalesce(c.injury_updates, '[]'::jsonb)) u
    where c.user_id = ui.user_id
      and c.checked_at >= ui.phase_entered_at
      and lower(u ->> 'injuryId') = lower(ui.id::text)
  )
  select
    (select count(*) from sessions),
    (select count(*) from phase_logs
      where logged_at >= now() - interval '7 days'
        and (pain_during >= r.flare_pain_threshold or pain_after_24h >= r.flare_pain_threshold))
    + (select count(*) from checkins
        where checked_at >= now() - interval '7 days'
          and pain >= r.flare_pain_threshold),
    (select coalesce(max(pd), 0) from recent),
    greatest(
      (select coalesce(max(pa), 0) from recent),
      (select coalesce(max(pain), 0) from checkins
        where d >= coalesce((select min(d) from recent), (now() - interval '7 days')::date))
    ),
    (select x.rom from (
        select rom, d from sessions where rom is not null
        union all
        select rom, d from checkins where rom is not null
      ) x
      order by x.d desc
      limit 1),
    (select count(*) from recent)
  into v_sessions, v_flare_count, v_max_pain_during, v_max_pain_after, v_latest_rom, v_window_sessions;

  rule_id    := r.rule_id;
  from_phase := ui.rehab_phase;
  metrics    := jsonb_build_object(
    'days_in_phase',          round(v_days_in_phase, 1),
    'sessions_in_phase',      v_sessions,
    'flare_events_7d',        v_flare_count,
    'max_pain_during_recent', v_max_pain_during,
    'max_pain_after_recent',  v_max_pain_after,
    'latest_rom_full',        v_latest_rom,
    'rule_version',           r.rule_version);

  -- 1. Flare -> regress (or hold with physician flag if already acute)
  if v_flare_count > 0 then
    if ui.rehab_phase = 'acute' then
      decision := 'hold';
      to_phase := ui.rehab_phase;
      reason   := format('Flare (pain >= %s/10) while already in acute phase: hold, reduce load %s%%, consider physician review.',
                         r.flare_pain_threshold, r.regress_load_pct);
    else
      decision := 'regress';
      to_phase := public.prev_phase(ui.rehab_phase);
      reason   := format('Flare (pain >= %s/10) in last 7 days: regress to %s and reduce load %s%%.',
                         r.flare_pain_threshold, to_phase, r.regress_load_pct);
    end if;
    return next;
    return;
  end if;

  -- 2. Gates for advancing
  if v_days_in_phase < r.min_days_in_phase then
    decision := 'hold';
    to_phase := ui.rehab_phase;
    reason   := format('Tissue-timeline floor: %s of %s days in phase.', round(v_days_in_phase), r.min_days_in_phase);
    return next;
    return;
  end if;
  if v_sessions < r.min_sessions_to_advance then
    decision := 'hold';
    to_phase := ui.rehab_phase;
    reason   := format('%s of %s sessions completed in phase.', v_sessions, r.min_sessions_to_advance);
    return next;
    return;
  end if;
  if v_max_pain_during > r.max_pain_during then
    decision := 'hold';
    to_phase := ui.rehab_phase;
    reason   := format('Pain during exercise reached %s/10 in recent sessions (limit %s).', v_max_pain_during, r.max_pain_during);
    return next;
    return;
  end if;
  if v_max_pain_after > r.max_pain_after_24h then
    decision := 'hold';
    to_phase := ui.rehab_phase;
    reason   := format('24h post-exercise pain reached %s/10 (limit %s): tissue not tolerating current dose.', v_max_pain_after, r.max_pain_after_24h);
    return next;
    return;
  end if;
  if r.require_full_rom and coalesce(v_latest_rom, false) = false then
    decision := 'hold';
    to_phase := ui.rehab_phase;
    reason   := 'Full range of motion not yet confirmed; required before leaving this phase.';
    return next;
    return;
  end if;

  -- 3. All gates passed
  if ui.rehab_phase = 'return_to_sport' then
    decision := 'resolve';
    to_phase := null;
    reason   := 'All return-to-sport criteria met; injury can be marked resolved (confirm strength symmetry).';
  else
    decision := 'advance';
    to_phase := public.next_phase(ui.rehab_phase);
    reason   := format('%s clean sessions over %s days, pain within limits: advance to %s.', v_sessions, round(v_days_in_phase), to_phase);
  end if;
  return next;
end
$function$;

-- 3. AI contraindication cache. The old table's columns never matched what
--    the app reads (prompt_hash / response), so it was empty and unused.
--    Rebuilt to the app's shape; only the analyzeMovement edge function
--    (service role) writes it, signed-in users can only read.
drop table if exists public.ai_contraindication_cache;
create table public.ai_contraindication_cache (
  id          uuid primary key default gen_random_uuid(),
  prompt_hash text not null unique,
  response    jsonb not null,
  model       text,
  tokens_used integer,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz
);
alter table public.ai_contraindication_cache enable row level security;
create policy "signed-in read" on public.ai_contraindication_cache
  for select to authenticated using (true);

-- 4. Clinical contraindication overrides: body region -> muscle group the
--    generator must not load. The app has read this table since the
--    beginning (falling back to its built-in rules when the fetch failed);
--    it just never existed. Empty rows = built-in rules apply.
create table if not exists public.clinical_contraindications (
  id                     bigint generated by default as identity primary key,
  body_region            text not null,
  contraindicated_muscle text not null,
  reason                 text,
  created_at             timestamptz not null default now(),
  unique (body_region, contraindicated_muscle)
);
alter table public.clinical_contraindications enable row level security;
create policy "public read" on public.clinical_contraindications
  for select using (true);
