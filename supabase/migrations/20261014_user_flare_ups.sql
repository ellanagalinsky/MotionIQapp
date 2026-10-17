-- 2026-10-14: flare-ups reported at the end of a workout. For two weeks the
-- app keeps the exercise, anything working the same primary muscles, and
-- anything contraindicated for the injury out of the programme.

create table if not exists public.user_flare_ups (
  id                uuid primary key,
  user_id           uuid not null references auth.users(id) on delete cascade,
  user_injury_id    uuid references public.user_injuries(id) on delete set null,
  injury_name       text,
  exercise_id       text,                      -- catalog id when known
  exercise_uuid     uuid not null,             -- the app's stable id
  exercise_name     text not null,
  primary_muscles   text[] not null default '{}',
  secondary_muscles text[] not null default '{}',
  pain_level        smallint not null check (pain_level between 0 and 10),
  workout_id        uuid,
  reported_at       timestamptz not null default now(),
  rest_until        timestamptz not null,
  note              text,
  cleared_at        timestamptz,
  created_at        timestamptz not null default now()
);

alter table public.user_flare_ups enable row level security;

create policy "own flare-ups" on public.user_flare_ups
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create index if not exists user_flare_ups_user_rest_idx
  on public.user_flare_ups (user_id, rest_until);
