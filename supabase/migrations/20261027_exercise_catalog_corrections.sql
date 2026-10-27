-- Catalog corrections found while wiring the program algorithm to the data
-- (2026-10-27). Two kinds of error, both of which the generator now acts on:
--
-- 1. Equipment. Nine rows say "bodyweight" (or nothing) for an exercise that
--    needs a band, a cable stack, a foam roller or a pull-up bar. With
--    equipment gating on, a person who owns none of those was still given them.
--
-- 2. Movement pattern. Twenty-three upper-body rehab and prehab rows carry a
--    lower-body pattern (hinge, gait_locomotion): biceps curls, wrist eccentrics,
--    rotator-cuff rotations, prone Y raises and battle ropes. The generator
--    routes by pattern, so they landed on leg days and were ranked as
--    hip-dominant compounds. Two of them were also tagged split_focus = lower.
--
-- Only unstaged (live) rows are touched, matched by exact name.

-- 1. Equipment -------------------------------------------------------------
update exercises set equipment = 'resistance_band'
 where stage is null and (equipment is null or lower(equipment) like '%bodyweight%')
   and name in ('Band Pull-Apart', 'Banded Clamshell', 'Clamshell with Band',
                'External Rotation (ER) Band', 'Lateral Band Walk', 'Peroneal Strengthening (Band)');

update exercises set equipment = 'cable_machine'
 where stage is null and (equipment is null or lower(equipment) like '%bodyweight%')
   and name = 'Face Pull (Cable)';

update exercises set equipment = 'foam_roller'
 where stage is null and (equipment is null or lower(equipment) like '%bodyweight%')
   and name = 'Thoracic Extension on Foam Roller';

update exercises set equipment = 'pull_up_bar'
 where stage is null and (equipment is null or lower(equipment) like '%bodyweight%')
   and name = 'Chin Up Eccentric Lowering';

-- 2. Movement pattern --------------------------------------------------------
-- Pulling-family upper-body work (elbow flexion, scapular retraction,
-- external rotation, wrist and forearm eccentrics)
update exercises set movement_pattern = 'pull'
 where stage is null and movement_pattern = 'hinge'
   and name in ('Band External Rotation', 'Sidelying External Rotation',
                'Chin Up Eccentric Lowering', 'Eccentric Dumbbell Curl', 'Hammer Curl',
                'Incline Dumbbell Curl', 'Supinated Band Curl', 'Prone Y Raise',
                'Eccentric Wrist Extension Lowering', 'Eccentric Wrist Flexion Lowering',
                'Forearm Pronation Strengthening', 'Forearm Pronation Supination Control',
                'Radial Deviation Strengthening', 'Resisted Forearm Pronation',
                'Tyler Twist FlexBar Eccentric');

-- Pressing-family
update exercises set movement_pattern = 'push'
 where stage is null and name = 'Triceps Extension Control' and movement_pattern = 'hinge';

update exercises set movement_pattern = 'push'
 where stage is null and name in ('Battle Rope Slam', 'Battle Rope Wave') and movement_pattern = 'gait_locomotion';

-- Foot intrinsic work is not a hip hinge
update exercises set movement_pattern = 'isometric_stability'
 where stage is null and name = 'Towel Scrunches' and movement_pattern = 'hinge';

-- Split focus for the two rows that were filed under lower body
update exercises set split_focus = 'pull'
 where stage is null and split_focus = 'lower'
   and name in ('Chin Up Eccentric Lowering', 'Tyler Twist FlexBar Eccentric');
