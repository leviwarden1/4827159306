# Olympus 2.3 — simpler screens, a coach that acts, and locked-phone logging

Owner direction for this round: Apple-style UI, extremely easy and simple to use. Still **not** a shipping build:
nothing here has run on a physical iPhone or Watch.

## What is verified, and where
| Check | Result | Where |
|---|---|---|
| Portable suite | 548 assertions pass (192 from 2.0 + 356) | Swift 6.2 on Linux; also run on the cloud Mac before each build |
| Type-check of iPhone, Watch and Live Activity sources | 0 errors, 0 warnings each | Xcode 26.6, iOS/watchOS 26.5 SDKs |
| Six UI tests in the iPhone 17 simulator (iOS 26.5) | 6 pass, 0 failures, 757 s | run 47128751899, commit e2d3007, Apple silicon |
| Eight UI tests, adding the accessibility audit and the inner-screen tour | 8 pass, 0 failures, 1,323 s | run 47135729501, commit e1310af, Apple silicon. Covers exercise swapping, personal bests, sample-plan labels, haptics and the privacy manifest. |
| Nine UI tests: adds routine import and discarding an accidental start; includes the device-code review fixes | 9 pass, 0 failures, 1,512 s | run 47176352129, commit 2fe4c72, Apple silicon. See "Verified last". |
| Release build for devices, unsigned, with 13 package checks | archive succeeded, 13 of 13 | run 47168866303, commit 0b0c690, Apple silicon |

UI tests added this round (`UITests/WalkthroughTests.swift`):
- **Simplicity** (in test 1): on Train, Nutrition and Coach the thing the tab is for must be on screen before any scrolling.
- **Coach menu** (test 5): save a check-in and see it confirmed; reach nutrition targets, Apple Health, export and delete.
- **Coach chat** (test 6): a question is answered with its source; "make today easier" produces a proposal that lists its
  changes, is applied, and is undone; "my knee hurts, make it shorter" is declined with no plan change offered.

## Simpler screens
- **Train** opens on the week, with today marked. Customising, routines, gym equipment, on-demand workouts and sports
  conditioning are one "More" menu underneath, replacing two promotional cards and four scattered links.
- **Coach** is a settings-style menu: Ask, Today, You, Data. Check-in, Apple Health, nutrition targets, training
  preferences, backup and storage each have their own short page. Nothing was removed.
- **Nutrition** shows the day's meals directly after the totals; food logging, the planner, recipes and the grocery list
  are a menu below.
- **Today, Nutrition, Progress** lose their slogans; the large title is the heading. A rest day no longer shows
  "0 min / 0 exercises". Heart-rate and sleep tiles appear only when Apple Health is on.
- **Onboarding**: one step indicator instead of three; the last step has one primary button, "Build my program", which
  uses on-device AI where available and the validated planner otherwise. The preview appears directly under it.
- **Sample plan**: with no program built, Train says "Sample week" and Today's session is marked "Sample".
- Workout: the effort control is labelled; the heart-rate tile appears only with a reading or Apple Health on.
  A day no longer lists "Suggested: 0 bodyweight".
- Shared pieces: `MenuCard` / `MenuRow` (`Olympus/MainTabs.swift`) and `MetricGrid` (one column at accessibility text sizes).

## Coach actions (`Olympus/CoachActions.swift`, `Olympus/CoachChat.swift`)
- `CoachParser` understands everyday wording with no AI: shorter, easier, at home, a rest day, swap an exercise, back to
  my plan, more of a muscle group, and questions for the reviewed research library. Before, only four exact sentences
  worked unless on-device AI was available.
- Safety first, and final: pain, symptoms and medical conditions, aggressive dieting, and under-18s are declined before
  anything else is considered. No wording, and no embedded instruction, turns them into a plan change. On-device AI is
  asked only to classify text the parser did not recognise, and can only select one of the same fixed requests.
- Every change is a `CoachProposal` with plain-language differences ("About 60 min → 30 min", "Leaves out: …",
  "Push-up → Incline push-up"). Nothing is applied until approved.
- An applied change can be undone. Undo restores only the three fields the coach can touch (today's override, the
  program, the preferences) and leaves anything logged since.
- Nothing can be proposed, applied or undone during a workout. A routine the person built is never rebuilt. A swap uses
  only the reviewed catalog and the person's equipment; if nothing fits, nothing is invented.
- Known limit: "more of a muscle" reorders that muscle's exercises earlier in the session; the planner does not add
  sets. The preview says exactly that. Whether a priority should add volume is a training decision for qualified review.

## Other changes
- **Locked-phone logging (owner decision, 3 Dec 2026):** records are written with `completeUntilFirstUserAuthentication`
  instead of `completeUnlessOpen`, so a set confirmed on the Watch can be saved while the iPhone is locked. They stay
  encrypted until the first unlock after a restart; the "Unlock to load your data" state still covers that window.
- **Onboarding audit (HANDOFF P0 item 4):** over 30,000 generated plans across every goal, 20–90 minute sessions, 0–6
  lifting and cardio sessions, every cardio placement and equipment from none to everything, plus a third of all possible
  exact-day weeks with no equipment and a 20-minute limit. No requested session is dropped, nothing needs equipment the
  person lacks, recovery is kept or its absence warned about, hard practice on a lifting day is explained, and every
  result can be saved. No defects found; the sweep is a permanent test (`Tests/PlannerTests.swift`).
- **Personal bests** on Progress: the heaviest completed set in 1–5, 6–10, 11–15 and 16+ reps, with the date.
- **Haptics** for a completed set, a logged meal and a saved workout.
- **Privacy:** `Olympus/PrivacyInfo.xcprivacy` (no tracking, no collected data, file-timestamp reason C617.1) and
  `PRIVACY.md`, which lists what is stored, what leaves the phone and when, checked against the source. No legal review.
- Version numbers come from the build settings (the app still reported 1.9); now 2.3 (13).

## Accessibility audit
`test7AccessibilityAudit` runs Apple's `performAccessibilityAudit` (contrast, tap-target size, labels, Dynamic Type,
clipped text, traits) on onboarding, the five tabs in light and dark, the chat, check-in, Apple Health, storage, a day
and the workout. First run: 131 findings. Acted on:
- **Accent colour.** The emerald measured about 3.3:1 as text on white and under white button labels. Light appearance now
  uses a deeper emerald, about 5.5:1; dark appearance keeps the original. (CLAUDE.md allows changing the accent when
  testing shows an accessibility problem.)
- Brighter session note on Today's card; 44 pt tap areas for "Change today's workout" and "Swap meal".
- Decorative progress bars and the session symbol are hidden from VoiceOver; each day in "This week" is one labelled element.

Left alone, with reasons: system secondary text reported as "nearly passed" (the standard semantic colour; it follows
the Increase Contrast setting), system toolbar buttons, and text that was measured while under the translucent tab bar.

## Inner screens
From the screenshot tour (`test8InnerScreens`): meal planner, explore, gym profiles, sports, research and "adjust today"
no longer repeat their title as a second large heading. Meal planner reads preferences → Suggest meals → result, with the
optional estimate collapsed below. A new gym starts with nothing selected and a "Select all" button. Sports can be chosen
from the Sports page, which used to say only "add your sports in the program builder". Profile lists its actions as rows.

## Routine import (`Olympus/RoutineImport.swift`)
Paste a routine as plain text ("Monday / Bench press 3x8 @ 135 lb / Run 20 min") to get a draft week in the routine
editor. Day names or "Day 1…" start a day; sets × reps, rep ranges, "3 sets of 10", loads in lb or kg, timed holds and
cardio minutes are read. Known exercises take their catalog entry; others keep their own name under "Other". Lines that
are not understood are listed, not guessed at. The text is untrusted: size-limited, every number clamped to the editor's
ranges, and nothing is saved until the draft is reviewed and saved in the editor.

## Release packaging (`.github/workflows/archive.yml`, `TESTFLIGHT.md`)
Until now only the Debug build for the simulator had been compiled. The archive check builds the **Release**
configuration for real devices (iPhone, Watch, Live Activity extension), unsigned, and inspects the package.
Run 47168866303, commit 0b0c690, Xcode 26.6, Apple silicon: archive succeeded with 0 errors, and all thirteen
checks passed — Watch app and extension embedded, iPhone and Watch icons compiled in, privacy manifest present,
one version and build number across the three, identifiers consistent, Health/camera/Live Activity
declarations present, export-compliance answer declared, arm64 binary, and the test-only launch arguments
absent from the release binary. Added for packaging: a Watch app icon (it had none), a display name for the
extension, the export-compliance key, and an app identifier that can be replaced from the command line
(`OLYMPUS_BUNDLE_ID`; the checked-in value is a placeholder).

`testflight.yml` signs and uploads to TestFlight. **It has never run**: it needs the owner's Apple Developer
Program membership and five repository secrets. `TESTFLIGHT.md` is the step-by-step guide. An unsigned archive
says nothing about signing, App Store validation or behaviour on a device.

## Review of the code that only runs on a device (3 Dec 2026)
Health recording, the Watch link, the Live Activity and spoken cues cannot be exercised in the simulator, so they
were read line by line by an independent reviewer. **None of the fixes below has run on a device**; they compile
(see "Verified last") and the rules that can be tested without one are in the portable suite.

Fixed:
- **Music stayed quiet after the first spoken cue.** The audio session was switched on for each cue and never
  released. It is now released when the last cue ends. Through headphones a cue lowers music and always plays;
  through the phone's own speaker it follows the silent switch, so a silenced phone stays silent.
- **Watch confirmation when the iPhone app is not open.** The Watch link was created by the first window. A set
  confirmed on the Watch can start the iPhone app in the background with no window, where nothing was listening.
  The link (`WearableBridge.shared`) is now connected when the app launches.
- **A second Live Activity after relaunching mid-workout.** The activity from the previous launch is adopted, and
  any extras ended, before anything can request a new one. Updates are applied strictly in order.
- **Health recording could diverge from the saved workout.** Health is stopped only after the session was really
  saved (a refused save used to stop it anyway and a resumed session then made a second Health workout); it ends at
  the time the session really ended, not hours later for one left open; it waits for Health to report the session
  stopped before finishing; and it says "saved" only when Health returned a workout. A recording ended from
  outside the app no longer leaves "Start Health recording" doing nothing.
- **Discarding an accidental start.** A workout with nothing recorded in it offers "Discard workout", which drops
  it and the Health recording with it. One with a completed set or logged cardio can only be saved. (7 assertions,
  one simulator test.)
- **Readings and their age.** Today's heart-rate tile shows when the reading was taken. A reading is cleared when
  Health has none (for example after permission is withdrawn), and answers that arrive after Apple Health is
  turned off in the app are dropped.
- **Rest.** The Watch countdown stops at zero instead of counting up. "Rest complete" is not spoken minutes late
  after the phone was locked. The Watch says whether the iPhone is out of reach or the workout is not open.

Reported and left for a device, because the right fix depends on behaviour that cannot be observed here:
- Recovering a Health recording after the app is killed mid-workout (today a new, shorter recording starts).
- A notification when rest ends while the phone is locked; spoken cues do not play while it is locked.
- Whether `workout-processing` is the right background mode on iPhone; swimming needs a pool or open-water
  setting before Health will record it.

## Measured
- Saving with three years of steady use (780 sessions, 5,460 exercise logs, 1,095 days of logged meals; 3.1 MB file):
  validation 5 ms, encode and write 130 ms per change on Linux x86_64. Foundation's encoder is faster on Apple platforms,
  but every change still writes the whole file on the main thread; measure on a device before deciding whether saving
  needs to move off it.

## Not verified
- **No physical device.** Apple Health with real sensors, the Watch, Live Activities, on-device AI, camera, haptics and
  audio have not been exercised. The locked-phone change in particular needs a real iPhone and Watch.
- VoiceOver has not been driven by a person.
- The privacy manifest has not been through App Store validation.
- `Olympus.xcodeproj` is still the hand-edited legacy project; the cloud build uses the XcodeGen project.

## Deliberately not done
- Cup and spoon to gram conversions: the right source is USDA's own per-food household measures, and the USDA service
  could not be reached from the build environment to confirm how search results report them. Volumes still need a
  confirmed weight.
- Warm-up set prescriptions and added volume for a prioritised muscle: training content that should be reviewed first.
- Moving saves off the main thread: see "Measured".

## Verified last
Run 47176352129, commit 2fe4c72, Apple silicon, Xcode 26.6, iPhone 17 simulator on iOS 26.5:
- Type-check of iPhone, Watch and Live Activity sources: 0 errors, 0 warnings each. 548 portable assertions pass.
- **Nine UI tests, 0 failures, 1,512 s.** This is the build with the device-code review fixes in it.
- Routine import (test 9): the pasted text is read, the draft is saved from the editor, and the routine appears on
  Train.
- Discarding an accidental start (in test 4): an untouched workout offers "Discard workout"; afterwards no workout
  is running and Progress shows no session.
- Accessibility audit: 107 findings, down from 131. No tap-area findings remain. What is left is system secondary
  text ("contrast nearly passed", 53), text measured under the translucent tab bar or on tinted cards ("contrast
  failed", 44) and ten text-size notes on system toolbar buttons and the Today tiles.
- Release build for devices of the same code: archive succeeded, 13 of 13 package checks (run 47171849226,
  commit fb64ab4).

The slower Intel Mac ran the commit before the review fixes (run 47153047085, commit 4c579d7): six of nine tests
passed there, and the first three failed with "timed out while evaluating UI query" and "failed to terminate"
in the first minutes of the run. The same three pass on Apple silicon; the cause on Intel was not established.
That run's audit also reported 128 findings, the extra ones being text-size notes across whole screens of
system-styled text, which the Apple-silicon run does not report.

What this run cannot show: the review fixes change audio, the Watch link, the Live Activity and Health recording,
none of which the simulator exercises. The run shows they compile and that nothing visible regressed.
