# Olympus 2.1 — record integrity and storage safety

Scope: the parts of HANDOFF.md P0 items 2 (reliability) and 3 (nutrition correctness) that can be built and tested without Apple SDKs. No new features. Still source only: **no native iOS build has been made.**

## What was wrong in 2.0 (each confirmed in source, each now covered by a test)
| Problem | Consequence | Fix |
|---|---|---|
| `Store.init` used `try? Data(contentsOf:)`, so "file missing" and "file unreadable" were the same case. The file is written with `completeFileProtectionUnlessOpen`, which cannot be read while the phone is locked. | A background launch on a locked phone (Watch message, URL) would start empty and the next save would replace the whole history. | `LocalFile.load` distinguishes the two. An unreadable file puts the store in `waitingForUnlock`: changes are refused, nothing is written, and it reloads when the app becomes active. |
| The validator ran only when loading. Several inputs could save values it rejects: set weight and custom load had no upper bound, the Coach profile fields saved every keystroke (typing "7" for height), manual exercises had unbounded loads, a manual day could exceed 50 exercises, recipes could exceed 1,000 ingredient lines. | The next launch declared the entire file unreadable. | One rule set (`BackupValidation.validate`) is checked on load **and** before every write. Inputs are clamped (`Limits`), the profile editor saves only complete valid values, and a change that still fails validation is refused with a message instead of saved. |
| One copy of the data. | A single damaged write lost everything. | Each good launch keeps `local.previous.json`. A damaged main file is copied aside and the previous copy is loaded. Damaged files can be exported or deleted under Coach. |
| A failed save showed an alert and was forgotten. | Changes silently existed only in memory. | `unsaved` state, a notice on Today with a retry button, automatic retry on app activation/backgrounding, one alert rather than one per change. |
| Logged meals were stored as ids and re-resolved from the current plan, catalog and preferences. | Regenerating a plan, changing preferences or renaming a catalog meal changed or removed past totals. | Logging stores a snapshot of the meal (`mealSnapshots`). The day view and totals use the snapshot. 2.0 logs are frozen once on load exactly as 2.0 displayed them (`MealLog.migrate`). |
| Dietary preferences were ignored on any day without a generated plan, and a saved plan kept excluded meals after preferences changed. | A person marked vegan was shown eggs and chicken. | `MealPlanner.planned` filters on every path. A slot with no permitted meal is shown as missing; nothing excluded is substituted. |
| Exclusions matched literal text only. | "dairy" did not exclude milk or yogurt; "gluten" did not exclude bread; "nuts" did not exclude trail mix; "eggs" did not match "egg". | Category words expand to common ingredients, plurals match singulars, plant butters and milks are not treated as dairy. Still a text filter, **not allergy protection**; the on-screen warning stays. |
| Swapping a stand-in meal did nothing. | Dead button. | `MealLog.swap` handles it. |
| Day keys came from a default `DateFormatter`. | Keys changed with the device calendar or numbering system (Buddhist year, Arabic digits), orphaning records. | `DayKey`: always Gregorian, ASCII digits. |
| Exercise history matched by name only. | The same exercise logged as "lbs / hand" and "total lbs" fed each other's progression. | Logs record their load convention; prefill, progression and the plateau check compare one convention only. Logs without a unit (2.0) still count. |
| A workout left open overnight logged the idle hours as training time and was dated on the day it was closed. | Wrong durations and dates. | Sets stamp `lastActivity`; a session untouched for 3 hours closes at its last activity. Duration is capped at 24 hours. |
| No way to delete data (required by HANDOFF "export/restore/delete"). | — | Coach > "Delete all my data", with confirmation; removes records and safety copies. |

## New and changed files
- `Olympus/Integrity.swift` (new): `DayKey`, `MealPlanner.planned`, `MealLog`, `Limits`, `ExerciseHistory`.
- `Olympus/Persistence.swift` (new): `LocalFile`.
- `Olympus/StorageUI.swift` (new): `StorageNotice`, `StoragePanel`, `StoredFitnessProfilePanel`.
- `Olympus/Store.swift`: load/save rewritten around `LocalFile`; no longer imports SwiftUI, so it compiles and is tested on Linux.
- `Tests/IntegrityTests.swift`, `Tests/StoreTests.swift`, `Tests/Shims.swift` (new).
- Small edits in `Models`, `Experience`, `ReleaseLogic`, `Personalization`, `PersonalRecipes`, `OlympusApp`, `Nutrition`, `ReleaseUI`, and the legacy `project.pbxproj` (three files added).
- Saved-file format: three optional fields added (`ExerciseLog.unit`, `ActiveSession.lastActivity`, `AppData.mealSnapshots`). 2.0 files load unchanged; a test decodes a literal 2.0 file.

## Verification
- `./Scripts/test-portable.sh` on Swift 6.2 (Linux x86_64, Ubuntu 24.04 container): **378 assertions pass** — the 192 from 2.0 unchanged, plus 186 new. The new suites drive the real `Store` against a temporary folder: relaunch mid-workout, damaged file, unreadable file, failed write and retry, restore, erase.
- All Apple-target sources pass `swiftc -frontend -parse` (syntax only).

## Not verified
- **Nothing has been compiled against the iOS SDK.** The SwiftUI edits in this release (`StorageUI.swift`, and the edits to `OlympusApp`, `Nutrition`, `ReleaseUI`) are syntax-checked only and must be type-checked in Xcode.
- The legacy `project.pbxproj` was edited by hand; open it in Xcode or regenerate with XcodeGen.
- The locked-phone case is simulated in tests with an unreadable path. Real behaviour of `completeFileProtectionUnlessOpen` under background launch needs a device test. If the Watch must log sets while the phone is locked and Olympus is not running, the protection class needs an owner decision (`completeUntilFirstUserAuthentication` allows it at lower at-rest protection).
- Every change still encodes and writes the whole file on the main thread. Fine for tests; measure with a long history on a device.

## Known gaps left for later
- Exercise identity is still the name within a day. Convention-aware history removes the load-mixing bug, but a full stable-id migration should be done with the compiler available.
- Records keyed by 2.0 on a non-Gregorian device are not re-keyed (2.0 was never built or installed, so none should exist).
- Personal recipes are not checked against dietary preferences when a person assigns their own recipe; `FoodPreferences.conflicts` exists to show a caution.
- HealthKit workout start/end times are separate from the session log and were not changed.
