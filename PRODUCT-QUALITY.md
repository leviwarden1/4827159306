# Olympus — competitive product and release standards

Benchmark reviewed December 1, 2026. These are vendor-described features, not independent performance comparisons. Olympus is an uncompiled native source prototype; the following goals are not claims of current superiority.

| Benchmark | What to learn | Olympus release objective |
|---|---|---|
| Hevy | Fast workout logging, Apple Watch, Live Activities | One-tap set completion, easy corrections, reliable resume, watch/lock-screen controls |
| Fitbod | Equipment-aware and adaptive programming | Stable, explainable programs, exercise preferences, multiple equipment inventories, sport-aware changes |
| RP Hypertrophy | Feedback-based progression | Optional effort and recovery feedback, user-approved adjustments, sensible deloads |
| MacroFactor Nutrition and Workouts | Adaptive targets and lifting progression | Connect actual training, nutrition and recovery without counting sensor calories as precise food allowances |

Sources: https://apps.apple.com/us/app/hevy-workout-tracker-gym-log/id1458862350 ; https://help.fitbod.me/hc/en-us/sections/360001078993-Understanding-Fitbod-How-It-Works ; https://rpstrength.com/pages/hypertrophy-app ; https://macrofactor.com/workouts/ ; https://macrofactor.com/macrofactor/

## Product rules
- One obvious next action; advanced features disclosed only when requested. No ads in the workout player. Use native iOS controls, scalable typography and accessibility labels. Prefer 44pt minimum targets and larger primary workout buttons.
- Keep routine history intact, never silently increase load, never silently overwrite a program. Preview coach changes, require approval and provide undo where possible.
- Research citations come from a reviewed catalog. Distinguish guidelines, trials and coaching heuristics. Individual ability and comfort take precedence over theoretical optimization.
- Offline core workflows; local storage by default; explicit permission for sensors and future cloud features. Do not fabricate readings or use wearable energy as an exact nutrition prescription.

## Proposed measurable beta release gates (not yet measured)
1. With at least 15 representative users, 90% can generate a plan and start their first workout without assistance. Median onboarding below three minutes. Include beginner, advanced, home-only, hybrid and sport users.
2. Completing an unchanged set takes one tap. Changing load and reps has clear large controls. No data loss across force-quit/resume in scripted tests. Verify rest timer after background/lock-screen transitions.
3. Generated plans satisfy verified equipment, training-day and exclusion constraints across automated cases; report uncovered muscle groups or incompatible schedule rather than improvising. Test progress with incomplete sets, swapped equipment and changed loads.
4. Verify native build and signed installation, VoiceOver, Dynamic Type, dark/light appearance, HealthKit denial, AirPods and watch connection/disconnection, no duplicated workouts, and sensor freshness. Test actual device battery and performance.
5. Before wider release: reviewed exercise videos, nutrition ingredient database and allergen handling, complete backup/restore, dedicated watch app and lock-screen controls, more flexible coach actions, privacy/data deletion, independent fitness professional review and TestFlight feedback.

Do not label Olympus the best fitness app until comparative usability, reliability and outcome evidence support that claim.

## Premium-first commerce quality
See PREMIUM-EXPERIENCE.md. First value precedes any upgrade; initial onboarding and first workout/meal flows have zero unsolicited paywalls. Free and Pro must share the same polished visual and interaction quality. No ads at launch. Include these requirements in usability tests.
