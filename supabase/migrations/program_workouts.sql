-- program_workouts: individual workout rows denormalized from user_programs
-- allows fast queries for "what's today's workout" without decoding the full
-- program payload
create table if not exists program_workouts (
  workout_id    text primary key,
  program_id    text not null,
  user_id       uuid references auth.users not null,
  week_number   int not null,
  day_number    int not null,
  name          text not null,
  payload       jsonb not null,          -- full JSON-encoded Workout model
  is_completed  boolean default false,
  completed_at  timestamptz
);

alter table program_workouts enable row level security;

create policy "users manage own workouts"
  on program_workouts for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create index if not exists program_workouts_user_id_idx on program_workouts(user_id);
create index if not exists program_workouts_program_id_idx on program_workouts(program_id);
