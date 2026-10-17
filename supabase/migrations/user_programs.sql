-- user_programs: one row per generated program per user
create table if not exists user_programs (
  program_id  text primary key,
  user_id     uuid references auth.users not null,
  payload     jsonb not null,          -- full JSON-encoded Program model
  is_active   boolean default true,
  created_at  timestamptz default now()
);

alter table user_programs enable row level security;

create policy "users manage own programs"
  on user_programs for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create index if not exists user_programs_user_id_idx on user_programs(user_id);
