# Latest release: Olympus 1.7

See [RELEASE-1.7.md](RELEASE-1.7.md) for current features, limitations, build instructions and the 145 portable checks. See [BETA-TEST-PLAN.md](BETA-TEST-PLAN.md) for release gates. The historical sections below describe prior versions.

# OLYMPUS — native iPhone fitness coach

Version 1.5 — an iOS 26+ SwiftUI prototype with a calm Apple-inspired design, system typography, light/dark appearance, five native tabs, local persistence, and a custom icon. No third-party packages, backend, or subscription are needed for the implemented features. Optional AI runs on the Apple Intelligence on-device model where supported.

## Install on your iPhone

1. Extract this archive on a Mac with Xcode 26 or newer and the iOS 26 SDK installed.
2. Open `Olympus.xcodeproj`.
3. Select the Olympus target, then Signing & Capabilities. Select your Apple developer team and change the example bundle identifier to a unique value. Verify the HealthKit capability is enabled and that your provisioning profile supports it.
4. Connect your iPhone (iOS 26 or newer), select it as the run destination, and press Run. Follow Apple's device trust / Developer Mode prompts if needed. Simulator is useful for the UI, but real hardware is necessary for wearable tests. If your signing profile cannot provision HealthKit, use an eligible developer team or remove that capability and disable Health features during a UI-only development build.
5. In Coach, optionally enable HealthKit. Choose which measurements to share. Start a workout in Train; pair compatible AirPods Pro 3 or another supported external HR sensor. Check the time stamp and source shown in the player; readings are never simulated. An Apple Watch's historical measurements may be available in Health if synced. A dedicated Watch app and live mirrored Watch sessions are not included.

## What the project implements

- Today: daily schedule, workout resume, nutrition totals, optional Health metrics, weekly session checkmarks.
- Train: personalized Monday/Thursday gym days, home lower-body days, cardio, abs, mobility and recovery. Beginner mode starts with two sets, with optional full volume. Exercise details include specific technique cues and an external technique-video search link.
- Player: editable loads, reps or seconds, reps-in-reserve, per-set completion, previous workout values, spoken prompts and rest timer, persistent active workout, finish and save. The overload rule increases resistance only when every previously planned set was completed at the upper rep target with uniform load and at least one rep left. Adjust suggested loads to your equipment, ability and pain-free form.
- Fuel: rotating seven-day meal plans, ten editable-by-substitution recipe choices, estimated calories and protein, meal checkmarks, recipe ingredients and steps, grocery portions and persistent grocery checkmarks. User-set calorie/protein dashboard targets are flexible estimates, not automatically recalculated recipe portions. Grocery entries group identical portions rather than converting units.
- Progress: actual session history, per-exercise working-load chart, primary-muscle set totals, cardio minutes.
- Coach: manual recovery check-in and simple rules-based advice, audio setting, beginner volume, adjustable nutrition targets and HealthKit settings.
- HealthKit: opt-in request, recent heart rate and timestamp, resting HR, HRV, VO2 max and overlapping-sleep-interval deduplication; iPhone HKWorkoutSession + HKLiveWorkoutBuilder for supported sensors, workout saving, energy collection. No sensor means no fabricated reading. On-device integration needs testing. The iPhone app does not directly pair to or control an Apple Watch workout.
- App data is locally stored in Application Support/Olympus/local.json; no external transmission. No API key included; the on-device plan builder does not send HealthKit readings or logs to the model.

## Scope and limitations

This is source code, not an IPA, installed app, or App Store release. The Linux environment has Swift but not Xcode, iOS SDK, SwiftUI, or HealthKit, so native compilation and signing, real-device UI inspection and sensor validation are outstanding. No guarantee of a clean iOS build until it is tested. Workout background behavior, audio interruptions, health authorization failures, and device disconnects require real-device QA. The starter includes exercise-specific written guidance and a link to search for videos, not licensed or curated in-app videos. There is no dedicated watchOS app, camera-based form analysis, barcode/photo food logging, cloud AI, conversational AI coaching, pantry-based recipe generation, iCloud synchronization or automated medical recommendations. Meal numbers are approximate, not clinically validated. Cardio duration is manually logged; live heart rate collection is separate from calorie estimates and depends on the paired sensor. Calendar scheduling uses the device's local time.

## Tests run in the supplied environment

```sh
swiftc -frontend -parse Olympus/*.swift
swiftc Olympus/Models.swift Olympus/Plan.swift Olympus/Personalization.swift Olympus/Evidence.swift Tests/main.swift -o /tmp/olympus-tests
/tmp/olympus-tests
plutil -lint -- Olympus.xcodeproj/project.pbxproj Olympus/Info.plist Olympus/Olympus.entitlements
```

Core tests passed. Syntax and property-list validation passed. These checks do not typecheck Apple's SDK APIs or replace UI/device testing.

## First real-device QA checklist

- Open all five tabs in dark and light mode, test Dynamic Type and VoiceOver.
- Start a workout offline, edit sets, complete and uncomplete sets, minimize, relaunch, resume, finish and inspect history.
- Check progress at target and below target, and confirm machine/hand/side units are understood.
- Check a meal, swap it, reopen the app, test date navigation and grocery list totals.
- Enable Health access; test declined permissions, no sensor, AirPods Pro 3, interruption, lock screen and sensor disconnect. Confirm readings are current and completed workouts save without duplication.
- Test audio over music and route changes, rest timer, manual stop, and Health session cleanup.
- Verify individual exercise suitability, food nutrition values, and accessibility before distributing.

## Apple developer references

- https://developer.apple.com/documentation/healthkit/building-a-workout-app-for-iphone-and-ipad
- https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data
- https://developer.apple.com/documentation/healthkit/hkworkoutsession
- https://developer.apple.com/videos/play/wwdc2025/322/

## Version 1.1 — personalized program builder

Open Today, Train or Coach and tap **Build my program**. The four-step wizard supports multiple goals (muscle, strength, endurance, general fitness, core), experience level, session-length estimates, explicit seven-day scheduling (home lift, gym lift, cardio, rest), separate home and gym equipment inventories, and exercise exclusions. Clear the equipment list for bodyweight-only training. Review and apply a full seven-day program; the Today screen, workout player, progress logging and weekly schedule use the saved custom plan. Existing logs are retained; program replacement is disabled while a session is active.

**AI:** Uses `FoundationModels` and the default Apple Intelligence on-device model on iOS 26. On supported, enabled devices, the model selects from pre-filtered exercise alternatives using guided generation; all returned exercise names are checked against the slot's allowed options. The deterministic planner controls schedule, equipment compatibility, volume, weights, and rep targets. Missing or invalid choices fall back to the local catalog. If AI is unavailable or fails, the same wizard works without AI. There is no cloud key, subscription, or HealthKit-data prompt. This is bounded exercise selection, not a free-form coach or arbitrary plan generator. It has not been compiled or run against the Apple SDK here.

**Supplement guide:** Optional, food-first, rule-based education with adult confirmation and a conservative medical/medication/pregnancy/uncertainty gate. Includes creatine monohydrate, protein powder, electrolytes/carbs, beta-alanine, caffeine, micronutrients, and products to avoid. Optional daily logging for creatine and protein. AI cannot invent doses or override the safety gate. References: https://ods.od.nih.gov/factsheets/ExerciseandAthleticPerformance-Consumer/ and https://ods.od.nih.gov/factsheets/ExerciseandAthleticPerformance-HealthProfessional/. Supplement advice is general information, not clinical screening or personalized medical treatment.

**Limits:** Exercise catalog is finite; short sessions and limited equipment can leave coverage gaps. The planner flags several of these and does not assume access to missing equipment. Cardio days are home/outdoor sessions. Session durations are estimates. Nutrition remains the previous local recipe planner with manually adjustable targets, not AI-generated or automatically macro-scaled. Exercise videos, dedicated watch app, barcode/food photo scanning and cloud AI remain outside this release. Existing workout weights are estimates; adjust to ability and actual equipment.

**Validation:** 10 original core checks and 18 new personalization checks passed (gym frequency, exact equipment filtering, bodyweight-only plans, AI-choice validation, exclusions, supplement opt-in and safety gates, serialization and compatibility with prior saved data). Swift syntax and project plist validation passed; no Xcode/iOS compilation or on-device AI/HealthKit testing was possible.

**Additional QA on iPhone:** Test setup with Apple Intelligence enabled, disabled and unavailable; AI errors and missing options; home-only, gym-only and mixed plans; very short sessions and no equipment; apply new plan after finishing a workout; relaunch and verify saved schedule and prior logs; supplement opt-in/out and gate; Dynamic Type and VoiceOver.

Apple Foundation Models: https://developer.apple.com/documentation/FoundationModels/generating-content-and-performing-tasks-with-foundation-models

## Version 1.2 — outcome-first onboarding

The five-step builder now asks for a single main outcome first: aesthetic physique, maximum muscle growth, strength & power (currently strength-oriented; no specialized power block), hybrid athlete, endurance & conditioning, general health & fitness, or body recomposition. An optional description in the user's own words provides context to the on-device exercise-selection AI; the local engine uses structured goals rather than interpreting free text. Supporting goals are separate; the main goal's required goals remain included. Aesthetics prioritizes balanced upper-body development and direct abs, strength changes compound rep ranges, supporting strength modestly adjusts rows/hinges, and endurance recommends more dedicated aerobic sessions. These are programming priorities, not attractiveness guarantees. Recomposition does not automatically prescribe weight loss.

Choose the number of strength workouts, separate cardio days and gym visits per week. The suggested week keeps gym visits within strength days, prioritizes gym equipment for upper-body sessions and reserves at least one rest day. Exact weekdays can be edited afterward; changing counts regenerates the proposed week. Dedicated cardio days are home/outdoor sessions, not counted as gym visits. Equipment is selected separately for each location. New profiles start with unconfirmed (empty) inventories rather than silently assuming access. A suggested schedule can be reapplied from the selected goal. The app presents onboarding when launched without a custom program and no active session; a user can dismiss and reopen it. Existing plans and logs are preserved; older preferences without a main goal remain decodable and can be updated through the builder.

Validation: 10 original checks, 18 v1.1 checks and 13 new goal/scheduling checks passed (41 total). Swift parsing and project/permission plist validation passed. Native compilation, rendering, VoiceOver, Apple Intelligence and sensor/device testing remain outstanding. Meal planning, supplement guidance and the existing bounded AI exercise selection are retained; nutrition targets are still manually adjustable, not calculated from an individual health assessment. Strength & power is currently strength-oriented, not a validated sports-power program.

## Version 1.3 — flexible scheduling, manual programs and sports

The frequency screen replaces small sliders with large 54-point plus/minus controls. Lifting and cardio are independent (0–6 sessions of each); cardio may occur on lifting days. Choose AI placement, together, separate when possible, or edit exact days. Generated schedules preserve at least one day without planned lifting/cardio; sport practice can occupy that day, which triggers a recovery warning. Cardio on lifting days consumes part of the selected session time. On-device AI selects among validated scheduling options and compatible exercises, not arbitrary workouts; unavailable AI falls back to deterministic rules.

Use **Build or edit my own routine** in Train or **I already have a routine** in onboarding. Start with a blank week, copy the current plan, or edit an AI-generated preview. Each day supports a custom title, location, session duration, cardio minutes, notes, exercise search, custom exercise creation, ordering/deletion, sets, rep or time range, starting load, load increment, measurement units, rest and technique notes. Manual programs use the exact saved set counts even when beginner mode is enabled. Duplicate exercise names in a day are rejected because workout logs use names as keys. Renaming an exercise changes its history key. The editor saves a single active weekly routine, not multiple independently named programs. It does not import external plans automatically, validate arbitrary custom exercise technique, or implement supersets/periodized blocks. Existing workout records are retained.

The optional sports selector includes archery, running, cycling, swimming, basketball, soccer, football, baseball/softball, tennis, volleyball, combat sports, golf, hiking and other. Choose multiple sports, practice weekdays, typical duration and whether practice is demanding; add free-text details. AI receives sport context, the local planner promotes sport-relevant accessories after primary priorities, reduces lifting sets on demanding practice days and prefers placing cardio away from demanding practice. Practice appears on Today and day detail. Sport practice is not automatically logged as a workout or credited as aerobic minutes. Sport conditioning guidance is general, not a specialized speed/agility, competition taper, rehabilitation or skill-training program. Manual plans remain user-controlled; sport selections do not silently change them.

Validation: 71 named core checks across five groups passed, including 14 mixed-cardio checks with exhaustive automatic frequency combinations and 16 manual/sport checks. All Swift files passed syntax parsing. Native SwiftUI type-checking, iOS compilation, accessibility inspection, Apple Intelligence and actual wearable testing still require Xcode and a compatible device. Existing nutrition, supplement, and health integration limitations remain as documented above.

## Version 1.4 — flexible progression, athlete profiles and workout discovery

**Profile and goals:** The AI builder and manual setup ask for optional age, height (inches), weight (pounds), sex (male, female, other/not listed or prefer not to say), and lifting experience. The Coach screen allows profile changes. The optional on-device AI receives sex and experience as nonmedical context, plus structured muscle priorities and the user's own goal description. The local planner promotes selected muscle groups within the weekly split while retaining major movements; limited time or equipment may prevent all requested coverage. Sex does not impose stereotypes or determine lifting strength. Height is recorded but is not a validated strength predictor and does not change the trial-load formula. Age, body weight and experience are used only in a conservative heuristic that reduces catalog trial loads; actual working weights must be calibrated with warm-up sets and controlled repetitions. The profile is not a clinical assessment. Relative hypertrophy is broadly similar across sexes in the literature: https://pubmed.ncbi.nlm.nih.gov/40028215/.

**Progression:** Each weighted exercise has a suggested trial load, with an option to enter an initial load before the workout from its exercise detail or during a workout. The recommendation uses the most recent completed session after the first workout. The player offers the suggested increment, half the increment, no increase, a reduction, or a custom load. Use only resistance available on the equipment; half increments may not exist on a machine. Overrides apply to unfinished sets only and are recorded through actual completed sets. Each set remains editable. First-session overrides persist by exercise name; existing logs take precedence. Timed and bodyweight movements do not automatically gain resistance. Manual programs retain user-entered initial loads. No maximum-strength prediction or forced increase.

**Workout discovery:** Train > Explore workouts gives goal-based activity suggestions, muscle-group shortcuts and a full muscle picker, location, duration, and custom activity name. It uses a finite local catalog, equipment and exclusions to recommend full-body or targeted strength sessions. Recommendations are practical selections, not scientifically established best-exercise rankings. Users can log strength, mixed workouts, walking/running/cycling, swimming, rowing, hiking, stairs, elliptical, yoga, Pilates, dance, mobility, intervals, sport practice or a custom activity using Other. Non-strength activities are timed recording options rather than fully coached exercise sequences. On-demand sessions store their own day snapshot and do not replace the weekly program or mark the scheduled workout complete. Cardio minutes are explicitly logged; timed aerobic workouts offer an elapsed-minutes shortcut. The workout session selects the closest HealthKit activity type. Mixed sessions use cross training; sport/custom uses Other. Live active energy is displayed when the connected workout builder supplies it and saved as a nullable sensor estimate in session history, never a guessed number when missing. Calories are not automatically deducted from food targets. Actual sensor availability, authorization, background recording, energy accuracy and workout saving must be tested on Apple hardware.

**Sports:** Running/track includes individual sprint, middle/distance, hurdle, jump, pole vault, throwing, relay and combined event options. Event selections influence accessory priority ordering, AI context and general conditioning guidance; the app respects demanding practice days. This is general supporting strength/conditioning, not a substitute for event-specific technique, speed sessions, mileage programming or competition periodization from a qualified coach. See https://www.nsca.com/education/articles/nsca-coach/a-framework-for-annual-planning-and-programming-for-division-ii-womens-cross-country-and-track-and-field-distance-runners/ and https://trackandfieldnews.com/track-coach/year-round-individualized-resistance-training-for-collegiate-track-field-event-groups/.

**Validation:** 96 named portable checks (71 previous + 25 profile/progression/discovery/track checks) and Swift syntax parsing passed. These do not exercise the SwiftUI, HealthKit or FoundationModels runtimes. No Mac/iOS SDK available here; native compilation, UI accessibility inspection, HealthKit and AirPods/Apple Watch tests remain required. Apple Watch companion, bundled exercise videos, AI-generated meal plans and food scanning remain unimplemented. Local recipe planning and supplement guidance are retained. Manual/editor settings and profile data remain on device; optional Apple Intelligence is on-device. No cloud AI key is included.

## Version 1.5 — Research-backed planning and research coach

- `Evidence.swift` contains 13 curated research notes, reviewed December 1, 2026, with stable PubMed, DOI and official agency links, evidence type, paraphrased findings and limitations. ACSM 2026, resistance training and concurrent training reviews, specific exercise comparisons, sex differences, abdominal training, protein and NIH supplement guidance are included.
- Both AI scheduling and exercise selection receive relevant evidence context; AI output still must match a permitted schedule/slot/exercise. The existing local planner uses conservative evidence-informed programming and now adds adult/youth and cardio context. Exact loads, repetitions, frequency layouts, sport priorities and progression increments remain coaching heuristics, not scientifically validated optimal prescriptions.
- Coach > Research coach provides on-device AI topic routing for reviewed questions, not unrestricted chat. The model returns only a known topic ID. The answer and citation are retrieved from the local library, or the app reports that it cannot answer. Offline browsing is available. This prevents invented citation URLs but cannot guarantee that the model always selects the most relevant topic. It does not search new papers live.
- Generated plan previews and exercise detail pages link to relevant studies. General resistance training evidence is shown for exercises without a direct comparative study; this does not establish the superiority of those exercises. Supplement guidance remains separately screened and linked to NIH.
- The app does not automatically modify plans based on newly published studies. Research updates require a reviewed library update; this prototype has not been independently clinically or professionally reviewed. Youth, clinical, pregnancy, injury and elite sport prescriptions require additional domain review.
- All 105 named portable checks passed (96 previous plus 9 research checks), syntax parsing and configuration validation passed. Native compilation, UI, FoundationModels, HealthKit and wearable verification remain outstanding. AI-generated meal plans, open-ended coaching, embedded videos and dedicated Apple Watch support remain unimplemented.

## Version 1.6 — frictionless training experience

- Today provides a quick start/resume action, daily nutrition totals, and a one-day workout adjustment sheet. Choose shorter, easier, home or recovery alternatives, preview them, and explicitly approve. Weekly program and history remain intact. The on-device AI routes natural-language requests to these supported actions only; unsupported requests are acknowledged. No general conversational agent or medical triage is implemented.
- Workout player emphasizes the next incomplete set, with large plus/minus controls, prefilled loads and reps, optional effort input, undo, advanced set editing and load overrides. Completed sets and rest deadline are saved locally; resume finds the first unfinished exercise. Swap an unstarted exercise for an equipment-compatible alternative of the same primary muscle. Alternative availability depends on the confirmed inventory. Shortened/easier sessions are excluded from normal progression comparisons. Exact time estimates and swap suitability require user judgment.
- Save and reuse named weekly routine templates, swap recurring weekdays with explicit action, and preserve history. Review sport practice conflicts after swapping. Local JSON data export is available; no restore/import or cloud synchronization yet. Kilogram display applies to quick set controls, with internal load storage in pounds; other views still use original units.
- Nutrition supports editable meal servings, one-tap logging, manual extra food entries, and portion-adjusted calorie/protein totals. The underlying recipe estimates and local meal planner remain; no barcode/photo scanning, verified food database, allergy-aware meal generator or automatic adaptive nutrition targets yet.
- Validation: 121 named portable checks passed (105 previous, 15 experience checks, 1 resume regression). Swift frontend syntax and plist checks passed. Xcode type-check/build, UI/VoiceOver, audio, HealthKit, AirPods, Apple Intelligence and background lifecycle testing remain unverified. No claim of comparative superiority is supported without testing real devices and users. See PRODUCT-QUALITY.md for competitive goals and release gates.

Updated test command (includes Experience.swift):
```sh
swiftc -frontend -parse Olympus/*.swift
swiftc Olympus/Models.swift Olympus/Plan.swift Olympus/Personalization.swift Olympus/Evidence.swift Olympus/Experience.swift Tests/main.swift -o /tmp/olympus-tests
/tmp/olympus-tests
plutil -lint -- Olympus.xcodeproj/project.pbxproj Olympus/Info.plist Olympus/Olympus.entitlements
```

## Version 1.8: Personal Recipes
See [RELEASE-1.8.md](RELEASE-1.8.md) for recipe imports, serving calculations, personal meal-plan slots, local persistence, validation and remaining limitations. Use the updated portable test command there (including PersonalRecipes.swift).

## Version 1.9 — Goal-based recipe nutrition
See [RELEASE-1.9.md](RELEASE-1.9.md) for USDA-backed ingredient calculation, goal-derived AI recipe variations, data handling, setup and testing limitations. The native application still requires Xcode compilation and iPhone testing.

## Version 2.0 — Handoff candidate
Start with [CLAUDE.md](CLAUDE.md), [HANDOFF.md](HANDOFF.md) and [RELEASE-2.0.md](RELEASE-2.0.md). Run `./Scripts/test-portable.sh` for the current regression suite. Previous version sections describe historical states, not the current completion status. Xcode compilation, real-device QA, broader implementation and independent review remain outstanding.

## Monetization addendum
MONETIZATION.md documents the proposed free/Pro business model and Apple-supported friends-and-family complimentary access. It is a new implementation requirement; no payment integration or live products are included in this source.

## Premium-first experience addendum
See [PREMIUM-EXPERIENCE.md](PREMIUM-EXPERIENCE.md) for the latest owner requirement: no paywall during onboarding; free starter workout and meal plan; optional user-initiated upgrade only. This is a specification update, not new tested native code.
