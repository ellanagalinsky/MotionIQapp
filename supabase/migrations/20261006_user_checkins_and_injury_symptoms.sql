-- Daily check-ins: how the person feels and how each injury is doing.
create table if not exists public.user_checkins (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid references auth.users not null,
  checked_at     timestamptz not null default now(),
  feeling        int not null check (feeling between 1 and 5),
  injury_updates jsonb not null default '[]'::jsonb,   -- [{injuryId, trend, pain}]
  note           text,
  created_at     timestamptz not null default now()
);
alter table public.user_checkins enable row level security;
drop policy if exists "own check-ins" on public.user_checkins;
create policy "own check-ins" on public.user_checkins
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create index if not exists user_checkins_user_date_idx on public.user_checkins(user_id, checked_at desc);

-- What the person said the injury feels like, as InjurySymptom raw values.
alter table public.user_injuries add column if not exists symptoms text[] not null default '{}';
