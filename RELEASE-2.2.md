# Olympus 2.2 — first native build, simulator tests, and the rest of the portable P0 list

2.1 was source only. 2.2 is the first version that has been compiled against the Apple SDKs and run.
It is still **not** a shipping build: nothing here has run on a physical iPhone or Watch.

## What is verified, and where
| Check | Result | Where |
|---|---|---|
| Portable suite | 464 assertions pass (192 from 2.0 + 272) | Swift 6.2 on Linux, and Swift 6.3.3 on the cloud Mac |
| Type-check of iPhone, Watch and Live Activity sources | 0 errors, 0 warnings each | Xcode 26.6, iOS/watchOS 26.5 SDKs, macOS 26.7 (GitHub-hosted `macos-26`) |
| `xcodegen generate` + `xcodebuild build-for-testing` | Succeeds | same |
| Four UI tests in the iPhone 17 simulator (iOS 26.5) | 4 pass, 0 failures | run 46943855156 (commit 5c62377, Apple silicon, 413 s) and run 46948283291 (commit ba5279c with the dark-appearance card fix, Intel, 973 s) |

The UI tests (`UITests/WalkthroughTests.swift`) are acceptance tests, not screenshots only:
1. **First run** — onboarding to a saved program with no payment or upsell text, log a meal, start a workout from Train, complete two sets, save, relaunch: no onboarding again and the saved workout is on Progress.
2. **Dark appearance at an accessibility text size** — all five tabs, for visual review.
3. **Six strength plus six cardio, cardio with lifting** — the saved week must list seven days, six lifting days and six cardio sessions. It does: six combined days and one recovery day.
4. **Changing your mind** — Back returns to step 1, the manual routine builder opens, Close leaves onboarding without a program and Today offers to build one.

Screenshots, accessibility trees and the test log for the latest run are on the `screenshots` branch.

## Fixed since 2.1
**Found by compiling**
- `NavigationLink(_:systemImage:destination:)` does not exist; nine call sites relied on it (`Compat.swift`).

**Found by running in the simulator**
- Train: a day row could only be opened by its chevron, which VoiceOver announced as "Forward". The whole row is now the link.
- Progress showed "Best completed load: 0" for bodyweight exercises. It now charts reps ("Most in one set").
- Each onboarding step opened scrolled to where the previous step was left, hiding its first controls.
- At accessibility text sizes the two-column tiles split values such as "30 / 120 g" across lines; they use one column there.
- In dark appearance cards were black on a black page; they use the grouped secondary background.
- Cardio placement rows: full-width tap target and a selected state for VoiceOver.

**Record integrity**
- Exercise history is keyed by a stable key (`Exercise.uid`, falling back to a normalised name), so renaming an exercise in a manual routine keeps its history and two exercises never share one by accident. 2.1 logs load unchanged.
- A Watch "Confirm set" delivered twice saves one set and answers "saved" both times (`WatchCommand`). A late duplicate cannot overwrite a correction made on the phone, and the phone only answers "saved" when the store holds the set. The Watch no longer claims "No set saved" when it simply got no answer.
- Finishing a workout writes the local record first, then closes the Apple Health session; it used to wait on Health.
- Personal recipes are checked against dietary exclusions: a notice on the recipe, a confirmation before planning or logging it, and a flag on the meal card if preferences change later. Built-in meals are still filtered out, not flagged.
- Extra-food names are trimmed and capped at 200 characters, a day holds at most 200 extra foods and there are at most 500 favourites; the screens say when a food could not be logged.
- Barcode replies are parsed as untrusted data (`FoodLookup.product`): size limit, plain numbers in range only, a missing nutrient is never zero, and a new lookup clears the previous product.
- Recipe amounts: "1 lb 4 oz" and "1 kg 200 g" are added together, punctuation after a unit is not searched for, and a chosen USDA entry that is specifically cooked or raw says which weight to enter.

## Not verified
- **No physical device.** HealthKit with real sensors, the Watch app on a Watch, Live Activities on a lock screen, on-device AI (the simulator run used the deterministic generator), camera and barcode scanning, haptics and audio have not been exercised.
- The Watch and Live Activity targets compile; they have not been launched.
- VoiceOver has not been driven. The tests read the accessibility tree, which found two labelling problems, but that is not a VoiceOver pass.
- HealthKit: a workout resumed after the app was killed starts a new Health session, and a session closed hours later ends in Health at the time it was closed rather than at the last set. Both need a device to fix safely.
- File protection: the owner chose (3 Dec 2026) to allow Watch set logging while the iPhone is locked, so records are now written with `completeUntilFirstUserAuthentication` instead of `completeUnlessOpen`. They stay encrypted until the first unlock after a restart; the "Unlock to load your data" state still covers that window. Behaviour under a real locked-phone background launch still needs a device test.
- `Olympus.xcodeproj` is still the hand-edited legacy project; the cloud build uses the XcodeGen project.
- No signing, StoreKit, TestFlight or App Store work has been done.

## Build notes
- `.github/workflows/ios.yml` runs on both `macos-26` (Apple silicon) and `macos-26-intel` for every push, because GitHub often has no Apple-silicon machine free; either one publishes screenshots.
- Push-triggered runs have arrived up to 20 minutes late. `workflow_dispatch` starts one immediately.
- Debug-only launch arguments used by the tests: `-olympus-reset` (start from an empty store) and `-olympus-dark`.
