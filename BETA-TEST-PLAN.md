# Olympus release gates and beta testing

## Blockers before a beta
- Build every configured target with Xcode 26+, resolve compiler/SDK issues, ensure signing and embedded Watch/widget products, run on physical devices. Verify launch on iPhone with and without Apple Intelligence, AirPods, and Watch. Do not ship on syntax checks alone.
- Check local data migrations from 1.0–1.6, backup restore, invalid files, interrupted writes, force-quit/resume, no duplicate sets when a Watch reply arrives twice, and offline workout use.
- Validate permission denial/revocation, no sensor connected, old sensor samples, workout stop/save failure, background and foreground transitions, lock screen and Dynamic Island rest timer. Confirm Watch commands reject stale set IDs and mismatched numbers.
- Test food scan with known UPC/EAN, missing and invalid results, network timeout, permission denial, photo OCR, serving changes and confirmation. Verify no calorie estimate masquerades as a measurement. Check allergy warnings and catalog filters. Review estimates and supplement recommendations with qualified professionals.
- Verify AI requests never apply unapproved changes, reject unsupported intents, respect exclusions, cannot invent citations, and preserve history. Test malicious instructions and unrelated questions. Check adaptive workout time and equipment constraints.

## Usability tasks (measure, do not assume targets are achieved)
| Task | Target |
|---|---|
| New user completes onboarding | under 3 minutes, no moderator help |
| Start scheduled workout | 1 tap from Today |
| Log unchanged set | 1 tap; rest timer starts automatically |
| Change weight and decline increase | discoverable without help |
| Replace busy machine | find compatible option within 3 taps |
| Move gym workout home | review proposal then apply |
| Resume interrupted workout | zero completed sets lost |
| Log recommended meal | 1 tap |
| Scan food and verify portion | no accidental duplicate logging |
| Export and restore | clear confirmation; all expected records retained |

Test with 8–12 varied users as an initial formative study (beginners, experienced lifters, sport athletes, limited-equipment users, and accessibility users); no claim of statistical market leadership. Observe tasks, record task completion, time, errors and subjective ease. Iterate and repeat before broad release.

## Accessibility and visual quality
Use Apple's native controls, minimum comfortable touch targets (44pt), Dynamic Type including accessibility sizes, VoiceOver focus order/labels, Reduce Motion, contrast in light/dark modes, one-handed reach, numeric entry and kg/lb clarity. Check small and large iPhone screens. Avoid showing technical options on Today by default. Measure with Accessibility Inspector and actual users.

## TestFlight
On Mac, use the Apple Developer Program and App Store Connect to create the app record, unique bundle identifier and version/build; archive a signed release, validate and upload. Prepare privacy policy, privacy nutrition labels, HealthKit purpose descriptions, screenshots of actual builds, review notes, and test credentials if needed. Start with internal testers, then external beta review. Collect opt-in feedback and crash reports. Do not claim medical benefits or competitive superiority without evidence. Release only after high-priority regressions are resolved and safety/privacy reviews complete.

### Personal recipes (1.8)
- Import a text PDF, a UTF-8 text file and a recipe photo; verify extraction and user review. Try a scanned PDF and unreadable image. Test cancel and unavailable Apple Intelligence.
- Save recipes with and without nutrition; verify incomplete data never becomes zero or logs accidentally.
- Add a recipe to an unlogged meal slot, log it, and check nutrition totals; reject replacement of logged slots. Edit/delete library recipe and ensure historical snapshot is unchanged. Test plan regeneration with a personal slot, fractional serving logs, grocery batch annotations, export/restore, and offline manual editing.
- Verify imported text is never transmitted by the app and the original image/file is not retained.

## 1.9 recipe nutrition gates
- Confirm USDA search payload, nutrient IDs/units, raw/cooked matching, unavailable nutrients, API key/rate-limit behavior, and correct serving weights with actual records. Review calculations with a registered dietitian. No assumed cup-to-gram conversion.
- Test goal-aware recipe defaults, AI availability, dietary exclusions, unsafe/incorrect cooking instructions, unknown quantities and original recipe preservation. Verify nutrition is cleared after edits and historical food snapshots are unchanged. Validate import and backup migration from 1.8.

## Commerce release gate (new requirement)
Execute all acceptance tests in MONETIZATION.md once StoreKit products and complimentary offers are implemented and configured. No live billing or redemption tests have been run in this baseline.

## Premium-first experience gates
Run the first-run, offline, declined-permission, free starter plan and meal, explicit upgrade/dismissal and complimentary redemption tests in PREMIUM-EXPERIENCE.md. Verify zero unsolicited upsells and no purchase dependency on core tasks. These tests remain outstanding until native commerce is implemented.
