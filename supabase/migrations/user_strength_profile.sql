-- user_strength_profile: aggregated weight history per user per exercise
create table if not exists user_strength_profile (
  user_id           uuid references auth.users not null,
  exercise_id       text not null,
  last_weight_kg    double precision,
  estimated_1rm     double precision,
  top_set_reps      int,
  trend             text,              -- 'up' | 'stable' | 'down'
  last_performed_at timestamptz,
  primary key (user_id, exercise_id)
);

alter table user_strength_profile enable row level security;

create policy "users manage own strength profile"
  on user_strength_profile for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
