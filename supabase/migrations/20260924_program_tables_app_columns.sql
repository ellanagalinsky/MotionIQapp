-- Applied to project lesgyzngwjihqtpzlvla on 2026-09-24 via Supabase MCP
-- (two migrations: program_tables_app_payload_columns, program_workouts_policy_by_user_id).
--
-- Aligns user_programs / program_workouts with the columns the iOS app writes
-- (see MotionIQ/Services/SchemaConstants.swift). Both tables were empty.

alter table public.user_programs
  add column if not exists program_id text,
  add column if not exists payload jsonb,
  add column if not exists created_at timestamptz not null default now();
alter table public.user_programs alter column id set default gen_random_uuid();
alter table public.user_programs alter column generated_at set default now();
create unique index if not exists user_programs_program_id_key on public.user_programs (program_id);

alter table public.program_workouts
  add column if not exists workout_id text,
  add column if not exists user_id uuid,
  add column if not exists name text,
  add column if not exists payload jsonb;
alter table public.program_workouts alter column id set default gen_random_uuid();
alter table public.program_workouts alter column program_id drop not null;
create unique index if not exists program_workouts_workout_id_key on public.program_workouts (workout_id);

-- The app writes program_workouts with user_id and a client-generated
-- program_id; the old policy joined on user_programs.id (a server surrogate
-- the app never sends), so no row ever matched. Key on user_id instead.
drop policy if exists own_workouts on public.program_workouts;
create policy own_workouts on public.program_workouts
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
