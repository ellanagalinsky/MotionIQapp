# MotionIQ – what stands between the app and the App Store

Audit date: 2026-10-13. Based on the Xcode project, the Swift code (131 files),
the Supabase project (tables, policies, edge functions) and Apple's current
review guidelines. Items are grouped by what happens if you skip them.

Legend: **[Reject]** App Review or App Store Connect will refuse it ·
**[Broken]** a feature silently does nothing today · **[Users]** will bite at
100+ users · **[Polish]** worth doing, not required.

---

## 1. Must fix before submitting

- [ ] **App icon [Reject]** – the AppIcon set in `Assets.xcassets` is empty.
      Needs one 1024×1024 PNG (no transparency, no rounded corners).
- [ ] **Placeholder Settings rows [Reject]** – Notifications "On", Help &
      Support and Privacy Policy in Profile → Settings do nothing when
      tapped. Apple rejects visible controls that don't work (guideline 2.1).
      Wire each one or remove it. Privacy Policy must open your hosted
      policy; Help & Support can open a mailto: link. (Units is done: it
      flips between pounds and kilograms, remembered on the device, and
      every load on the workout screens converts. Loads stay in pounds in
      the database.)
- [x] **"Video Coming Soon" on 1,152 of 1,153 exercises** – done 2026-11-03.
      Videos are deferred by decision (the AI clips were not accurate; see
      `tools/exercise-videos/` for the pipeline and the filming plan). The
      exercise screen now shows the media block only when the row has an
      approved clip and nothing otherwise, so no placeholder ships. The one
      approved clip (Abdominal Bracing, `REHAB_LUMBAR_SPINE_002`) still plays;
      set its `video_status` away from `approved` to hide it too.
- [x] **Exercise detail reachable from every workout** – fixed 2026-11-06.
      Each exercise card on the workout screen (name, prescription, badge,
      chevron) opens `ExerciseDetailView`, which carries the bookmark, so
      Saved Exercises can fill and the stop-rule notice is seen. Home now
      pushes today's workout by value (`navigationDestination(for:
      Workout.self)`), because value links inside a Bool-presented screen
      never fire; the Exercise destination is declared on each tab root.
      Also: one badge per card (REHAB for therapeutic rows, else the
      movement pattern) and one therapeutic badge on the detail header.
      Verified in the simulator from both the Home and Programs routes.
- [ ] **Privacy policy [Reject]** – none exists. Required as a URL in App Store
      Connect and reachable in-app, because the app collects email, name and
      health data (injuries, pain scores). The policy must say so. (AI is
      switched off for v1, so nothing goes to OpenAI; add that paragraph
      when you turn `AIFeatures.enabled` on.)
- [x] **Health disclaimer** – done 2026-10-15. The injury step ends with a
      "not medical advice, see a clinician for sharp pain, numbness, swelling
      or an unassessed injury" notice; every exercise detail ends with the
      stop rule (pain above 3/10 or worse next morning, pain-free range
      only). Injuries the catalog flags `requires_physician`, or whose
      answers are red flags (numbness/tingling, giving way, severe pain),
      show "See a clinician before training this" on the entry sheet and on
      the summary card (`Injury.needsClinician`).
- [x] **Privacy manifest** – `MotionIQ/PrivacyInfo.xcprivacy` added
      2026-10-15: no tracking; collects name, email, user ID, health
      (injuries, pain, check-ins) and fitness (programs, logged sets), all
      linked to the user, app-functionality only; UserDefaults reason
      `CA92.1`. Verified present in the built bundle.
- [x] **Export compliance** – `ITSAppUsesNonExemptEncryption = NO` is in
      `Info.plist` (2026-10-15).
- [ ] **Devices and orientation** – the target currently claims iPhone, iPad
      and Apple Vision, with landscape enabled. Every claimed device needs
      screenshots and working layouts. Recommendation for v1: iPhone only
      (`TARGETED_DEVICE_FAMILY = 1`), portrait only.
- [ ] **Email delivery [Reject risk + Users]** – Supabase's built-in mailer is
      dev-only (a couple of emails per hour, sender shows as Supabase). App
      Review creating an account could simply never get the confirmation.
      Configure custom SMTP (Resend free tier is enough), reword the templates
      to MotionIQ, and raise the auth email rate limit.
- [x] **Redirect URLs** – `motioniq://auth/callback` and
      `motioniq://auth/reset-password` added under Authentication → URL
      Configuration on 2026-10-15. Confirmation and reset links now open
      the app. (Site URL is still `http://localhost:3000`; set it to your
      website once there is one, it is only the fallback.)
- [ ] **Demo account for review** – reviewers need a confirmed login. Create
      one, note it in App Review Information. Guest mode helps but is not a
      substitute.
- [x] **Signed-in programmes are saved [Broken]** – fixed 2026-11-16. A
      programme was written to the server once, when it was created, so an
      account lost completed workouts, logged loads and deletes on the next
      launch. Every change is now saved to the device and the server, kept
      when there is no signal and sent later. Details in
      `PROGRAM_ALGORITHM_REVIEW.md`, "Phase 5 changes".
- [ ] **Check program saving once with a real account** – tested against
      a stand-in server and the live database rules, but not yet in the
      running app with a sign-in. Sign in, build a program, finish a
      workout with a logged weight, close and reopen: it should all still
      be there. Do this before TestFlight.
- [x] **Injuries can be added and edited after setup [Broken]** – fixed
      2026-11-13. The Body tab and Profile opened a desktop-sized panel
      whose Save and Cancel were off-screen on a phone. Both now use the
      first-run injury sheet, which also asks when the injury started.
- [x] **Five remaining crash sites** – fixed 2026-10-14. Every
      `Dictionary(uniqueKeysWithValues:)` in the program builder, prehab
      selector and AI classifier now tolerates duplicate keys.

## 2. Backend mismatches (resolved 2026-10-14)

- [x] **Functions the app calls are all deployed** – `adaptNextWorkout` and
      `generateStrengthExercises` deployed; `generateWorkout`,
      `generateRehabWorkout` and `analyzeMovement` redeployed. The one that
      never existed (`generateRehabExercises`) was invented-rehab-exercise AI;
      its callers were removed, so rehab and prehab days use catalog rows
      only (they carry the contraindication data the safety filter needs).
- [x] **Tables** – `clinical_contraindications` now exists (empty = the
      app's built-in rules apply; add rows in the dashboard to override).
      Correction to the audit: prehab and rehab rows were already read from
      `exercises` via `is_prehab` / `is_rehab`; only the clinical table was
      missing.
- [x] **One rehab engine** – the app now calls `apply_progression` for each
      active injury after every completed workout and every daily check-in,
      and adopts the phase the server sets. `evaluate_progression` v2 reads
      the check-in (pain today, "full range of motion?") as well as exercise
      logs, so a flare can regress a phase and a confirmed full range can
      unlock the next one. Verified with a rolled-back scenario test:
      advance → hold (no ROM) → advance (ROM confirmed) → regress (flare).
- [x] **Open functions closed** – all five OpenAI functions require a
      signed-in user's token (JWT verification on, plus a user check inside).
      Verified: calls with the public key alone get 401.
- [x] **AI cache** – rebuilt to the shape the app reads (it never matched
      before, so the cache was dead), writes happen only inside
      `analyzeMovement` with the service role, keyed by a hash of the prompt.
- [x] **AI switched off on purpose (2026-10-15)** – `AIFeatures.enabled =
      false` in `Services/AIFeatures.swift` gates every OpenAI call (program
      generation, strength augmenter, contraindication classifier, next-
      workout adaptation), so the app never even attempts the network and
      the on-device generator is the product. When the OpenAI balance is
      funded and has a spend limit, flip the one flag.
- [x] **Stale config** – `testFunction` removed from `supabase/config.toml`;
      `analyzeMovement` marked `verify_jwt = true`.
- [x] **Leaked-password protection** – Supabase's own switch (Sign In /
      Providers → Email → "Prevent use of leaked passwords") is Pro-plan
      only; the save was rejected on 2026-10-17 with "available on Pro
      Plans and up". The app now does the same check itself
      (`Services/PasswordLeakCheck.swift`): before sign-up and password
      reset it queries Have I Been Pwned's range API with the first five
      characters of the password's SHA-1 hash and blocks passwords that
      appear in breaches. If the service is unreachable the password is
      allowed. Flip the Supabase switch too if you ever move to Pro.
- [x] **Flare-ups from the workout screen (2026-10-14)** – finishing a
      workout now asks "Did anything flare up?"; the chosen exercises get a
      pain score and an injury. The flare is remembered with the exercise's
      primary and secondary muscles. For 14 days the programme keeps out that
      exercise, *strength* work sharing its primary muscles, and anything
      contraindicated for the injury; rehab and prehab exercises keep going,
      so a rehab day is never emptied. Scheduled workouts in the current and
      next week are rewritten (a safe stand-in from the modification rules,
      or the exercise is dropped), and new programmes skip them too. Home
      shows a banner with "End early".
- [x] **Exercise logs now reach the server** – the app was writing columns
      that don't exist, so no session ever landed in `user_exercise_logs`
      and the rehab rules had nothing to count. Logs are written per
      exercise with the catalog's text id, pain during and the injury; the
      database trigger maintains `user_strength_profile` from them, so the
      app's duplicate profile write was removed and its read mapped to the
      real columns.

## 3. Before 100+ real users

- [ ] **Supabase plan** – free projects pause after a week without traffic
      and have no backups. Pro ($25/month) before real health data lives there.
- [x] **Exercise catalog download** – done 2026-10-15. The fetch now names
      the 28 columns the app decodes (no more `pose_spec`, `video_prompt`,
      `video_qa`), and `ExerciseCache` keeps the last good catalog in
      Application Support (~340 KB). On launch the cached catalog shows at
      once, the network refreshes it in the background, and if Supabase is
      unreachable the cache stays instead of the offline-seed error.
- [ ] **Remaining old-style screens** – Home, Programs, Workout, Body tab and
      the program-builder chrome still use the previous layout; only the
      first-run flow, check-in and profile pieces are in the new design.
- [ ] **Accessibility** – 2 accessibility labels in the whole app; icon-only
      buttons (back chevrons, tab bar) are unlabeled for VoiceOver, and fixed
      font sizes ignore Dynamic Type. Not a rejection reason, but cheap to fix.
- [ ] **Crash and error reporting** – none. At 100 users you won't hear
      about crashes otherwise (Firebase Crashlytics or Sentry, free tiers).
- [x] **Tests** – done 2026-11-09. `MotionIQTests/ProgramPlannerTests.swift`
      builds every goal × day count × experience × injury scenario from a
      fixture catalog and checks session sizes, lengths, repeats and that
      nothing the safety engine blocks reaches an injured person, plus unit
      tests for load progression, muscle mapping and protocol doses. 41
      tests as of 2026-12-10, all passing, now also covering program
      saving, injury onset, mobility days and the paid version (7 in
      `ProTests.swift`); the command is in `PROGRAM_ALGORITHM_REVIEW.md`.
      Run them on an iOS 27 simulator: the two tests that buy through
      Apple's test store are skipped on an older one (see section 6).
- [ ] **Logging** – 71 `print` calls including a connectivity probe on every
      launch; fine for now, move to `Logger` before you rely on logs.

## 4. App Store Connect setup (no code)

- [ ] Apple Developer Program membership active (team `9P72GV67GH` is in
      the project, so this is likely done).
- [ ] App record: bundle id `com.MotionIQ.MotionIQ`, check the name
      "MotionIQ" is available and not trademarked by another fitness app.
- [ ] Category Health & Fitness; age-rating questionnaire (expect 12+
      because of "medical/treatment information").
- [ ] Screenshots: 6.9-inch iPhone set required (plus 13-inch iPad if you
      keep iPad support). Description, keywords, subtitle, support URL,
      marketing URL (optional), privacy policy URL.
- [ ] App Privacy ("nutrition label"): Contact info (name, email), Health &
      Fitness (injuries, pain, workouts), Identifiers (user id), all linked to
      the user, used for app functionality.
- [ ] App Review Information: demo account, and a note explaining that
      programs adapt around user-entered injuries and that the app is not a
      medical device.
- [ ] TestFlight with a few real phones before public release.

## 5. Repo hygiene

- [x] Committed 2026-10-17 as `fb85767` (358 files): the redesign, auth,
      deletion, rehab engine, flare-ups, migrations and publish prep.
- [x] `UserInterfaceState.xcuserstate` and `.DS_Store` untracked;
      `tools/exercise-videos/work/` (275 MB of generated media),
      `__pycache__/`, `*.pyc` and `.claude/settings.local.json` added to
      `.gitignore`.
- [ ] Database changes are saved as SQL under `supabase/migrations/`; keep
      doing that for every dashboard change.

## 6. MotionIQ Pro (the paid version)

Decided 2026-12-10: two versions, Free and Pro. Pro is to include 10
video form checks a month, 30 seconds each, reviewed by the owner.

What is free and what is Pro today (the whole definition is
`MotionIQ/Models/ProFeature.swift`; change it there):

| | Free | Pro |
|---|---|---|
| Programs | Strength, Return to Working Out | All 6 |
| Length | 4 or 8 weeks | Also 12 and 16 |
| Running at once | 1 | Up to 4 |
| Loads | Shown when the load should hold or drop | Every recommendation, including increases |
| Injury safety, flare-ups, re-planning, logging, saving | Yes | Yes |

- [x] **Purchase code and screen** – built 2026-12-10. `Services/ProStore.swift`
      (StoreKit 2: plans, purchase, restore, renewals and refunds),
      `Views/Pro/PaywallView.swift` (name, length and price of the
      subscription, Restore Purchases, Terms of Use, Privacy Policy),
      a "Your plan" card on Profile. A program someone already has keeps
      running and keeps being re-planned if their Pro ends. Tested
      2026-12-10 against Apple's test store: the plans and prices load, a
      purchase switches Pro on and survives a relaunch, Restore Purchases
      brings it back on a reinstall, and Pro goes when the subscription
      runs out or is refunded. A purchase is only reported when the person
      really ends up with Pro.
- [ ] **Video form checks** – not built. The purchase screen does not
      mention them, and must not until they exist (Apple rejects a purchase
      screen that sells something the app does not have). Needs a private
      storage bucket, tables, a review screen for the owner's account, and
      the server checking the subscription and the monthly count. Pro
      should not go on sale at its full price before this is in.
- [ ] **Create the subscription in App Store Connect** – sign the Paid
      Apps agreement and fill in bank and tax details first. Then one
      subscription group, "MotionIQ Pro", with one auto-renewable
      subscription whose product id is exactly `motioniq.pro.monthly`.
      A yearly plan can be added later as `motioniq.pro.yearly` in the same
      group; the app shows it as soon as it exists, with no update.
- [ ] **Enrol in the App Store Small Business Program** – Apple then keeps
      15% of each payment, not 30%.
- [ ] **Privacy policy link [Reject]** – set `AppLinks.privacyPolicy` in
      `Utilities/AppLinks.swift`. A screen that sells a subscription must
      link the policy; until it is set the link is left out.
- [ ] **Terms of use** – the purchase screen links Apple's standard
      licence agreement. Put the same link in the App Store description,
      or upload your own agreement in App Store Connect and change
      `AppLinks.termsOfUse` to it.
- [ ] **Review material** – each subscription needs a screenshot of the
      purchase screen and a note for App Review.
- [ ] **Try a real test purchase** – in Xcode: Product → Scheme → Edit
      Scheme → Run → Options → StoreKit Configuration →
      `MotionIQPro.storekit`, then run and buy; nothing is charged. Or use
      a sandbox tester on a phone once the product exists. Debug builds
      also have a Free / Pro switch on the Profile tab (under "Your plan")
      to look at both versions without buying; it is not in TestFlight or
      App Store builds.
- [ ] **Decide the price** – `MotionIQPro.storekit` and the debug sample
      plan say $39.99 a month as a stand-in. The real price is whatever is
      set on the subscription in App Store Connect; the app shows that.
- Note for running the tests: Apple's test store only accepts the app on
  a simulator as new as Xcode itself. With Xcode 27 that means an iOS 27
  simulator (for example iPhone 18 Pro). On the iOS 26 simulators the two
  purchase tests are skipped. Add `-collect-test-diagnostics never` to the
  `xcodebuild test` command, or a failing run sits for about ten minutes
  collecting diagnostics.

---

### Suggested order

1. Icon, the three placeholder rows, "Coming Soon", privacy policy page,
   iPhone-only portrait – half a day.
2. SMTP, demo account, leaked-password toggle – an hour in the Supabase
   dashboard.
3. App Store Connect metadata and TestFlight.
