# Olympus 2.4 — a simpler first ten minutes

Owner direction: make the app easier to understand, and add the features a new person would miss. Every change
came from reading the 2.3 simulator screenshots as a first-time user. Still **not** a shipping build: nothing here
has run on a physical iPhone or Watch.

## What is verified, and where
| Check | Result | Where |
|---|---|---|
| Portable suite | 604 assertions pass (192 from 2.0 + 412) | Swift 6.2 on Linux, and on the cloud Mac before each build |
| Nine UI tests in the iPhone 17 simulator (iOS 26.5) | 9 pass, 0 failures | run 47846138237, commit 2fe4449, Apple silicon |
| Release build for devices, unsigned, 13 package checks | archive succeeded, 13 of 13 | run 47856521217, commit f06d1d9 |

Details and limits are under "Verified" at the end of this file.

## Easier to understand
- **Welcome.** A first launch opens on one screen that says what Olympus is, with one "Get started" button. No
  price, sign-in or permission request (PREMIUM-EXPERIENCE.md, first-run journey step 1). It used to open on
  "Step 1 of 5".
- **Effort in plain words.** Each set showed a 0–5 "Reps left in reserve" selector. It is now an optional,
  collapsed "How hard was that?" with Easy / About right / Hard. The stored value and the progression rule are
  unchanged (Hard keeps the weight the same next time); the exact number is still editable under "All sets & edits".
- **Sets are labelled** "Set 1", "Set 2" instead of unlabelled circles.
- **Setup wording.** Goal descriptions no longer use "progressive resistance training", "not yet specialized" or
  "cardiovascular". "Gym visits · of your strength workouts" is "Gym workouts · how many of the strength workouts
  are at a gym". "Let AI decide" reads "Let Olympus decide". Two redundant tiles were removed from the schedule step.
- **Equipment.** Three quick answers (No equipment / Dumbbells / Full gym) replace a wall of fifteen switches; the
  full list is under "Choose exactly". A gym is never assumed to be empty or fully equipped: with nothing chosen the
  screen says gym days would be bodyweight only.
- **Program label.** "Evidence-informed equipment-aware planner" reads "Built for your goal and equipment",
  including on programs saved by earlier versions.
- **Today's card** shows one short line (the muscles trained, then any cardio) instead of a four-line paragraph. The
  full note is still on the day's page and in the workout.
- **Meals.** Each planned meal is a name, a "Log" button and a "…" menu holding portions and "Swap for another
  meal". The card is about half its former height, and the bare circle is gone.
- **Groceries add up.** "1 cup Greek yogurt ×7 — multiply quantities by count" is now "7 cups Greek yogurt". Different
  amounts of the same food become one line; different units are never added together; a line with no readable amount
  is kept as written.
- **Fewer overlapping rows.** Coach's Ask section is "Ask Olympus" and "Research library" (the separate "research
  coach" page did what the chat already does and was removed). Train's four plan-editing rows are one "Change my
  plan" page whose rows each say what they are for.

## New
- **Workout summary** after "Finish & save": time, sets, cardio, the sensor's energy estimate when there is one, and
  any personal best beaten in that session. A first attempt at an exercise is not called a record.
- **Optional body weight** on Progress: add a reading, see the latest and a chart, delete any reading. Olympus never
  asks for one, sets no target from one and makes no comment on one. One reading per day; stored in pounds, shown
  in the chosen unit; included in export, restore and delete.
- **Reminders** (Coach → Reminders), both off until turned on: a notification when rest ends, and one on each day
  with a session planned, at a chosen time. Local notifications only; permission is asked when a switch is turned
  on, never at launch. The sample week sends none.

## Fixed
- **Building a program could get stuck.** With on-device AI available, "Build my program" showed "Building…" and
  disabled Close, Back and "Build without AI" until the model answered. In the simulator the first build of a fresh
  install did not answer, leaving no way out. Now Close and Back always work, the secondary button becomes "Stop
  waiting and build without AI", and after 25 seconds the checked planner builds the program by itself and says so.
- Session notes say "Stop each set with 2–3 good reps left" instead of "reps in reserve" (newly built programs).
- Meal cards stack their name and Log button at the largest text sizes.

## Tests
- Portable suite: 604 assertions (192 from 2.0 + 412). New sections: grocery totals 13, effort in plain words 4,
  plain wording 9, workout summary 8, optional body weight 13, reminders 9. Every built-in ingredient line is
  checked to have an amount that can be added up.
- Simulator tests updated for the welcome, the summary, the Log button, the quick equipment answers and the new
  menu rows; new checks for reminders being two plain switches and for adding a body-weight reading.

## Not verified
- **No physical device.** Notifications in particular: scheduling compiles and its rules are tested, but delivery
  on a locked iPhone, and the permission prompt, have not been seen.
- Everything listed as unverified in RELEASE-2.3.md still stands.

## Deliberately not done
- **Built-in exercise demonstrations.** "Technique & video search" still opens a YouTube search. Real
  demonstrations need licensed or professionally reviewed content.
- Workout reminders use one time for every training day. Per-day times can follow if wanted.

## Verified
Xcode 26.6, iPhone 17 simulator on iOS 26.5, Apple silicon unless stated.
- **Run 47846138237, commit 2fe4449: nine UI tests, 0 failures, 1,807 s.** Type-check of iPhone, Watch and Live
  Activity sources: 0 errors, 0 warnings each. 604 portable assertions pass on the cloud Mac as well.
- What the tests saw: the welcome with one "Get started" button; a saved program; a meal logged with "Log" and
  shown as logged with its options menu; a workout saved, its summary shown and closed with "Done"; six strength
  plus six cardio sessions kept using the quick equipment answers; reminders as two switches; a body-weight reading
  added and displayed; every row of "Change my plan" reachable.
- Accessibility audit: 121 findings, none about tap-target size. It now also covers the welcome and reminders
  screens, which is why the count is above 2.3's 107; the findings are the same three kinds as before.
- Release build for devices: archive succeeded, 13 of 13 package checks, version 2.4 (14) (run 47856521217,
  commit f06d1d9, Intel Mac).
- Earlier runs of this version: 47829610643 (commit cc4cd10) passed 9 of 9; 47838195332 (commit 162186b) passed
  8 of 9, the failure being the stuck build described under "Fixed".

Not shown by these runs: in run 47846138237 the build did not hang, so "Stop waiting and build without AI" and
the 25-second fallback were not exercised. They compile; their behaviour with a slow model is unconfirmed.
