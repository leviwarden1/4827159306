# Getting Olympus onto your iPhone (TestFlight)

**Status: prepared, never run.** The upload job (`.github/workflows/testflight.yml`) cannot be tried until the
steps below are done, so expect the first attempt to need a fix or two. What *has* been checked on a cloud Mac
is that the release version of the app builds and packages correctly (`.github/workflows/archive.yml`).

You do not need a Mac. You need a web browser, your iPhone, and about an hour for the first time.

## What it costs
The Apple Developer Program is US $99 per year. Without it Apple does not allow TestFlight, in-app purchases,
or an install that lasts longer than seven days.

## One-time setup

1. **Join the Apple Developer Program.** On your iPhone, install Apple's *Developer* app, sign in with your
   Apple Account and choose *Enroll*. Approval can take from a few minutes to two days.

2. **Choose the app's identifier.** It is a reverse-domain name that is yours alone and never changes, for
   example `com.yourname.olympus`. Letters, numbers, dots and hyphens only. Write it down.

3. **Create the app record.** At appstoreconnect.apple.com choose *Apps*, then *+*, then *New App*.
   Platform: iOS. Name: the name people will see in TestFlight (it must be unused on the App Store, so
   "Olympus" alone may be taken). Bundle ID: register the identifier from step 2 when asked, with the
   HealthKit capability ticked. SKU: anything, for example `olympus1`.

4. **Create an upload key.** In App Store Connect choose *Users and Access*, then *Integrations*, then
   *App Store Connect API*. Create a key with the **Admin** role. Download the `.p8` file (Apple lets you
   download it once). Note the **Key ID** and the **Issuer ID** shown on that page.

5. **Find your Team ID.** At developer.apple.com/account, under *Membership details*. Ten letters and digits.

6. **Give the build job those five values.** In this repository on GitHub: *Settings*, then
   *Secrets and variables*, then *Actions*, then *New repository secret*. Add each of these:

   | Secret name | Value |
   |---|---|
   | `ASC_KEY_ID` | the Key ID from step 4 |
   | `ASC_ISSUER_ID` | the Issuer ID from step 4 |
   | `ASC_PRIVATE_KEY` | the whole text of the `.p8` file, including the BEGIN and END lines |
   | `APPLE_TEAM_ID` | the Team ID from step 5 |
   | `OLYMPUS_BUNDLE_ID` | the identifier from step 2 |

   GitHub encrypts secrets and never shows them again, not even to you. **Do not paste any of them into a
   chat, an issue or a file in the repository.** The repository is public.

## Each time you want a new build on your phone

1. On GitHub: *Actions*, then *TestFlight*, then *Run workflow*.
2. Wait for it to finish (about 30 to 60 minutes), then up to 30 more while Apple processes the build.
3. First time only: in App Store Connect, open the app, choose *TestFlight*, create an *Internal Testing*
   group and add yourself. Install Apple's *TestFlight* app on your iPhone and accept the invitation.
4. Open TestFlight on the iPhone and install or update Olympus. The Watch app installs from the Watch app on
   the iPhone once the iPhone app is installed.

Internal testing (up to 100 people you add to your team) needs no Apple review. Inviting anyone else as an
external tester does, and that requires a privacy-policy web address.

## What the job does
Runs the portable tests, generates the Xcode project, archives the Release build signed for your team with
your identifier, lets Xcode create the certificates and profiles through the upload key, and uploads the
result. The build number is the date and time, so every upload is newer than the last. The key is written to
a temporary file on the build machine and deleted at the end.

## Known unknowns
- Automatic signing through an upload key has not been exercised for this project. If Apple rejects the
  first archive, the log (in the run's *testflight-logs* download) says why.
- App Store validation has not seen this app. The archive check covers what can be checked without an
  account: icons for iPhone and Watch, the privacy manifest, matching version numbers, the Health, camera
  and Live Activity declarations, the export-compliance answer, and that test-only switches are compiled out.
- TestFlight is the first time any of this will run on a real iPhone or Watch. Work through
  `BETA-TEST-PLAN.md` before trusting it with real training records, and export a backup first
  (Coach, then *Units, backup & restore*).
