# Olympus — what happens to your data

This describes what the app in this repository actually does, checked against the source. It is the basis
for the App Store privacy answers and a published policy; it is not legal advice and has not had a legal review.

## The short version
- Everything you log stays on your iPhone. There is no account, no server, no analytics and no advertising.
- Nothing is sent anywhere unless you ask for a lookup, and then only the search text is sent.
- You can export everything, restore it, and delete it all, from Coach.

## What is stored, and where
| What | Where | Protection |
|---|---|---|
| Workouts, sets, meals, recipes, plans, preferences, check-ins, optional body details, optional body-weight readings, reminder choices, optional chat history | One file in the app's private storage on this iPhone (`Application Support/Olympus/local.json`), plus one safety copy | Encrypted by iOS until the first unlock after a restart (owner decision, so a set confirmed on the Watch can be saved while the phone is locked) |
| Damaged files that could not be loaded | Same folder, kept so they can be exported or sent for recovery | Same |
| Backups you export | Wherever you choose to save them | Not encrypted by Olympus. They contain everything above. |

Nothing is stored in iCloud by Olympus. If iPhone backup is on, iOS includes the app's storage in your device backup as it does for any app.

## What leaves your iPhone
| When | What is sent | To whom |
|---|---|---|
| You tap "Find ingredient matches" for a recipe | The ingredient search text and, if you entered one, your own USDA API key | USDA FoodData Central (`api.nal.usda.gov`) |
| You look up a barcode | The barcode number | Open Food Facts (`world.openfoodfacts.org`) |
| You search for a food by name | The words you typed | Open Food Facts (`world.openfoodfacts.org`) |
| You photograph a meal | Nothing. The photo is examined on the iPhone and not kept; only a food name you then tap is searched for, as above | — |
| You open a research source | A normal web request, in Safari | The journal or agency site |
| You tap "Technique & video search" | The exercise name, as a search | YouTube, in Safari or the YouTube app |

Your profile, logs and health readings are never included in these requests. Replies from these services are treated
as untrusted: size-limited, range-checked, and never used without your confirmation.

## Apple Health
Off until you turn it on under Coach. With your permission Olympus reads heart rate, active energy, resting heart rate,
HRV, VO₂ max, sleep and step counts to show context, and writes workouts you record. Health readings are shown, not stored in the
Olympus file, except the active-energy total saved with a workout. They are never sent to any service or to a language
model. Readings are context, not medical measurements. You can turn it off in the app or in the Health app at any time.

## Reminders
Off until you turn one on under Coach. A reminder is a notification created on this iPhone by iOS: when your rest
ends, or at the time you choose on days with a session planned. It contains the name of the session or the next
exercise. Nothing is sent to a server, and there are no marketing notifications.

## On-device AI
Where the iPhone supports Apple Intelligence, these use Apple's on-device model: building a program, adjusting today,
suggesting meals, tidying an imported recipe, tailoring a recipe, matching a research question to a reviewed topic, and
classifying chat wording the app did not recognise. The request stays on the device. Apple Health readings are never
given to the model. Things you typed yourself may be: your goals, schedule, equipment, sex and experience if you
entered them, food preferences, and the recipe or question text. Without Apple Intelligence the same features work
using built-in rules.

## Camera and photos
The camera is used only to scan a barcode when you ask. A label or recipe photo you choose is read on the device and is
not uploaded or kept.

## Watch
The Watch shows the current set and sends a "confirm" message to your iPhone. It stores nothing itself.

## Your controls
- Export all data: Coach › Units, backup & restore.
- Restore from a backup: same place. The file is validated before anything is replaced.
- Delete everything: Coach › Storage & privacy › Delete all my data. This removes records and safety copies. Workouts
  already written to Apple Health are managed in the Health app.
- Chat history is off unless you turn on "Remember chat on this iPhone", and can be cleared from the chat menu.

## App Store privacy answers this supports
- Data used to track you: none. Tracking: no.
- Data collected by the developer: none. (Lookups go directly from your iPhone to USDA or Open Food Facts.)
- Privacy manifest (`Olympus/PrivacyInfo.xcprivacy`): no tracking, no collected data, file-timestamp API used to
  list the app's own files (reason C617.1).

## Not yet true, and must be re-checked before release
- No crash reporting or support channel exists. Adding one changes the answers above.
- iCloud sync and purchases do not exist yet. Each will need this document updated.
- A published policy URL and terms are required for the App Store and have not been written.
