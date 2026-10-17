-- Per-exercise demonstration spec used by tools/exercise-videos/generate_videos.py.
-- Shape: { camera, equipment, start_pose, end_pose, motion, avoid }
-- NULL = the script falls back to pattern-level cues.
alter table public.exercises add column if not exists pose_spec jsonb;

comment on column public.exercises.pose_spec is
  'Per-exercise demonstration spec for video generation: {camera, equipment, start_pose, end_pose, motion, avoid}. NULL = fall back to pattern-level cues.';
