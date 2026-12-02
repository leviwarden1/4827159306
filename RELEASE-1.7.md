# Olympus 1.7 — Expanded beta source

This release builds on 1.6. It is **source code, not a signed or device-tested iPhone app**. The supplied `Olympus.xcodeproj` is the iPhone-only project. `project.yml` is a separate, untested XcodeGen specification for generating an iPhone + Watch + widget project. The Apple SDK, Xcode and devices are not available in the Linux test environment.

## Implemented in source
- Coach chat routes supported multi-turn requests to validated research answers, short/home/easy/recovery workout proposals or muscle-priority changes. Changes require explicit approval. No general-purpose unrestricted AI, cloud model, live literature search, medical advice or invented citations. Chat context is in-memory only.
- AI meal selection from a 20-recipe catalog, with offline selection, vegan/vegetarian and ingredient text filters, approximate flexible energy/protein estimates, per-day and seven-day generation, and preservation of days with logged meals. Ingredient filtering is not an allergy safety system. Recipe nutrition is approximate, not laboratory verified. No automatic weight-loss prescriptions or dynamic energy expenditure estimation.
- Barcode camera / manual barcode input, explicit Open Food Facts lookup, nutrition-label photo OCR via Vision, review before logging, editable serving grams and saved food portions. Photo OCR reads text, not automatic meal or portion identification. External API, camera and photo access need testing. Open Food Facts data is user-contributed; package labels take precedence. Review production API terms/attribution and configure a contact-bearing User-Agent before shipping.
- Named gym equipment inventories. Changing inventory requires reviewing/rebuilding the current routine; the app does not silently rewrite it.
- Manual backup export/import with structural validation and confirmation. iCloud Drive can be selected in the Files export picker for manual backup; automatic cloud synchronization/merge is not implemented.
- Event-specific supplemental conditioning from existing equipment-compatible exercise catalog. Not specialized technical drills, periodization or competition coaching.
- Five types of original start/finish movement schematics (lateral raise, curl, calf raise, squat and pulldown). No professional review, no embedded filmed/video library. Existing exercise instructions and external video search remain.
- Watch companion source: display upcoming set and prefilled weight/reps, confirm via WatchConnectivity with session/set/value validation, and show rest time. Effort unknown on wrist, so reserve is conservatively set to zero to prevent automatic load increases. Watch does not itself record HealthKit heart rate. Existing phone HealthKit integration remains, sensor availability must be tested.
- Live Activity source: set completion, next exercise, countdown and deep-link back into phone workout. No lock-screen set-editing or direct completion buttons yet. Requires embedded widget target; available on compatible iPhones when enabled.
- Existing routines, progressive overload, research, sports, nutrition logging, health code and five-tab structure retained. Optional fields support older saved JSON.

## Verification performed here
- 145 portable Swift logic checks passed (121 from 1.6 plus 24 new). The original test groups include exhaustive scheduling combinations within a check. This is not native UI, HealthKit or Apple framework test coverage.
- Swift syntax parsing for iOS, Watch and widget sources; plist/project syntax; ZIP integrity. No Apple SDK type checking, code signing, native build or simulator execution.

## Mac setup
1. Install Xcode 26+, select a personal development team, and change bundle IDs to unique identifiers. Use iOS 26+.
2. For the phone-only build, open `Olympus.xcodeproj`, add HealthKit capability if signing requires it, choose a physical iPhone and Run. Check the generated signing entitlements and privacy permission strings.
3. For Watch + widget, make a working copy of this directory. Install XcodeGen (for example via Homebrew), run `xcodegen generate --spec project.yml`, and inspect the generated targets and embedded products in Xcode. **This spec has not been generated or built here.** The iPhone bundle ID, Watch companion bundle ID, and widget extension prefix must agree. Configure all targets' teams, signing and deployment. Verify the Watch target is embedded in the phone app and Live widget extension is embedded and enabled. Fix any SDK/build issues on the Mac before attempting install.
4. Test on a physical iPhone and paired Apple Watch; enable Developer Mode as needed. Apple Intelligence requires a compatible device and enabled model; the offline planner works without it. Device availability and OS configuration affect HealthKit, AirPods, WatchConnectivity and Live Activities.
5. Before public release, verify all permissions, accessibility, nutrition sources/labels, data migration, data loss/restore, privacy disclosures, production app identifiers, and code-signing settings. See `BETA-TEST-PLAN.md`.

## Repeat portable checks
```sh
swiftc Olympus/Models.swift Olympus/Plan.swift Olympus/Personalization.swift Olympus/Evidence.swift Olympus/Experience.swift Olympus/ReleaseLogic.swift Tests/main.swift -o /tmp/olympus-tests
/tmp/olympus-tests
swiftc -frontend -parse Olympus/*.swift
swiftc -frontend -parse CompanionWatch/*.swift
swiftc -frontend -parse LiveWorkout/*.swift
```

## Still needed for commercial quality
Full native build and device verification; independently reviewed exercise videos and sport programs; broader exercise/recipe and nutritional database; real adaptive nutrition (professional review and safe energy estimation); camera food recognition if validated; more coach actions and long-term conversation storage; Watch-native workout recording and live sensor behavior; lock-screen interactive actions; robust cloud sync/conflict resolution and account deletion/privacy policy if accounts are added; verified accessibility and real-user beta results. No claim of market superiority or App Store approval has been established.
