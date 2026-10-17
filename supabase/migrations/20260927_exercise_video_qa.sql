-- Result of the automated form check run by tools/exercise-videos/generate_videos.py
-- on frames sampled from the beginning, middle and end of each generated clip.
alter table public.exercises add column if not exists video_qa jsonb;

comment on column public.exercises.video_qa is
  'Automated form check of the generated clip: {passed, failures[], phases{start,mid,end,always}, checked_at, model}.';
