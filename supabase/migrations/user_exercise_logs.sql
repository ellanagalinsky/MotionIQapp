-- user_exercise_logs: every individual set the user has ever performed
create table if not exists user_exercise_logs (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid references auth.users not null,
  workout_id      uuid not null,
  exercise_id     text not null,
  set_number      int not null,
  reps            int,
  weight_kg       double precision,
  rpe             int,
  pain_level      int,
  notes           text,
  performed_at    timestamptz not null default now()
);

alter table user_exercise_logs enable row level security;

create policy "users manage own logs"
  on user_exercise_logs for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create index if not exists user_exercise_logs_user_id_idx on user_exercise_logs(user_id);
create index if not exists user_exercise_logs_exercise_id_idx on user_exercise_logs(exercise_id);
