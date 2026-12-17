# Contributing to Dialed

The bundle ID is still `com.mosattler.Daymark`, from the app's first name. Changing it would make a new app on the App Store, and data on installed copies wouldn't carry over.

## Run it

Open `Dialed.xcodeproj` in Xcode and run the `Dialed` scheme, or from the command line:

```bash
xcodebuild -project Dialed.xcodeproj -scheme Dialed -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build build
```

To see every colour and streak state without weeks of answers, launch with the `-sampleData` argument. It loads five example habits into a store that is not saved to disk:

```bash
xcrun simctl launch booted com.mosattler.Daymark -sampleData
```

## Test the scoring rules

```bash
swift test --package-path DialedCore
```

## Layout

| Path | What it holds |
|---|---|
| `DialedCore/` | The scoring rules as a Swift package with no UI: ratio, tiers, streak, overall score, trend. Unit-tested. |
| `Dialed/` | The SwiftUI app. Data is stored with SwiftData. |
| `DialedWidget/` | The Home Screen widget: the score gauge, as on Today. |
| `Shared/` | Code in both the app and the widget: the colours, day numbers, the gauge, and the App Group where the app leaves the habits' answers for the widget. |
| `Config/` | The version release-please sets, and how a release is signed for App Store Connect. |
| `scripts/` | `make-icon.swift`, which draws the app icon. |
| `design/` | The design canvas source and the rules the design assumes. |
| `docs/` | The README's icon and screenshots. |
| `fastlane/metadata/` | The App Store text, URLs and App Review notes, as App Store Connect shows them. The notes answer App Review's six questions up front, which held Cabs' first version until they were answered. |

## README screenshots

The screens in `docs/screenshots` are taken on an iPhone 18 Pro simulator in light mode and US English, with the status bar at 09:41:

```bash
xcrun simctl status_bar booted override --time 09:41 --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
```

`welcome` is a fresh install launched without `-sampleData`. The others are launched with it: `today` as it opens, `checkin` after tapping Running, `habit` after tapping Running's percentage, `score` after tapping the score card, and `new-habit` after tapping + and typing Meditate. Save each screen (`xcrun simctl io booted screenshot screen.png`) as WebP at half size, 603×1311 (`sips -Z 1311 screen.png && cwebp -q 80 screen.png -o screen.webp`).

## Rules decided while building

These were open in the design and are now fixed in `DialedCore`:

- **A habit counts from its first answer and is judged like any other from then on.** Before the first answer it shows "New". After it, the 4-week percentage counts the whole 4 weeks, with days before the first answer as not done, so a new habit starts low and climbs. Its colour, words and place in the overall score all follow that percentage, as for any habit. There is no separate start period.
- **Unanswered past days count as not done.** They stay grey in the week strip so they are easy to spot and fill in.
- **The week strip is the last seven days**, today on the right, not Monday to Sunday.
- **A streak starts the day a habit is done and lasts while the habit is at its success percentage or more, measured from the streak's first day, over the last 4 weeks at most.** The success percentage is set per habit in the habit form, from 50% to 100% in steps of 5, and starts at 90%. It decides the streak only: the colours and the words Locked in, Dialed in and Building up use the same 90% for every habit. A young streak is judged only by what happened since it started, so a habit at 35% can have one. An old streak follows the same 4 weeks as the percentage. When it ends, the next time done starts a new one. Today, the habit screen and the Score tab show its length, and a dot marks each of its days in the week strip and the 4-week grid. On Today the length sits in a pill whose colour is the share of the target done in the 7 days ending today; an open today counts as not done. While today is open, a grey dot in its box says a rest day would keep the streak.
- **Today's score shows how it changed in a week.** Above the verdict word, an arrow and a number give the change in points from the score at the end of the day 7 days ago: green and up, or red and down. Nothing shows when it is unchanged or there was no score then.
- **Monthly targets** are converted with an average month of 30.44 days.
- **The widget scores the answers itself.** The app saves every habit's answers to an App Group whenever one changes, and the widget works out the score from them, for today and each of the next 7 midnights. So it moves on with the day while the app is closed. Answers synced from another device reach it the next time the app opens.
- **The reminder is one daily notification** at 21:00 for all habits, not one per habit.
- **Habits and answers can sync through iCloud**, in the user's private CloudKit database. Sync is off until turned on in Settings, per device. Switching opens the same store with or without CloudKit, so nothing on the phone is lost, and turning it off leaves the copy in iCloud. CloudKit can't keep one answer per habit and day unique, so if two devices answer the same day before syncing, the answer given last counts, and the next answer for that day removes the other. The reminder and the welcome screen stay per device.

## Release

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org). `feat:` and `fix:` commits make a release and go into its changelog, so write their subjects for the people who use Dialed. `docs:`, `test:`, `refactor:`, `chore:` and `ci:` don't make a release.

[release-please](https://github.com/googleapis/release-please) keeps a release PR open with the next version and its changelog: a `feat:` raises the minor version, a `fix:` the patch. Merging it sets `Config/Version.xcconfig`, updates `CHANGELOG.md`, tags the version and publishes a GitHub release. It works the same way as in Cabs. For release-please to open its PR, the repository's Settings › Actions › General allow GitHub Actions to create and approve pull requests.

### TestFlight

Once switched on, [`release.yml`](.github/workflows/release.yml) also builds each released version, signs it and uploads it to App Store Connect, and TestFlight gives it to the Me group. [`scripts/submit-for-review.swift`](scripts/submit-for-review.swift) then fills in the build's What to Test with that version's Features and Bug Fixes from `CHANGELOG.md`, as Cabs does; `swift scripts/submit-for-review.swift --what-to-test 1.4.2` prints them. If a step fails, fix the cause and re-run the failed job. It stays off until the repository variable `TESTFLIGHT` is `true`.

Everything the workflow signs and uploads with lives in the `app-store` environment's secrets, which only that job can read, and only on `main`. There is no approval step, so merging a release PR uploads it. A distribution certificate can't be limited to one app, but the profile next to it covers only Dialed, and an App Store build can't be installed until it's uploaded. The key has the Developer role, which can upload builds but can't submit them for App Review.

To switch it on, once. The distribution certificate and the App Store Connect key from Cabs can be reused. The certificate and profiles expire after a year, so each year redo steps 2 and 3 and their four secrets.

1. In App Store Connect › Apps, add an iOS app named `Dialed: Lasting Change` with the bundle ID `com.mosattler.Daymark`. Plain Dialed is taken on the App Store; the home screen still shows Dialed.
2. Use the Apple Distribution certificate from Cabs, or in Xcode › Settings › Accounts › Manage Certificates add one, then Control-click it and export it as `Distribution.p12` with a password.
3. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), add the App Group `group.com.mosattler.Daymark`. Turn on iCloud (with CloudKit, and the container `iCloud.com.mosattler.Daymark`), Push Notifications and App Groups (with that group) for the identifier `com.mosattler.Daymark`. Add the identifier `com.mosattler.Daymark.Widget` for the widget, with App Groups and the same group. Then add an App Store Connect profile for each with that certificate, name them `Daymark App Store` and `Daymark Widget App Store`, and download them. The Release configuration signs with these profiles while archiving, so the app keeps its iCloud entitlements and both keep the App Group. A profile made before a capability was turned on has to be made again.
4. Use the App Store Connect API key from Cabs, or in App Store Connect › Users and Access › Integrations › App Store Connect API generate a team key with the Developer role and download it. It doesn't expire.
5. In TestFlight, make Me an internal group with automatic distribution on.
6. In the repository's Settings › Environments, create an environment named `app-store`, and limit its deployment branches to `main`. Then add its secrets from the folder with the downloaded files:

   ```bash
   base64 -i Distribution.p12 | gh secret set DIST_CERT_P12 --env app-store --repo MoSattler/dialed
   ```

   ```bash
   gh secret set DIST_CERT_PASSWORD --env app-store --repo MoSattler/dialed
   ```

   ```bash
   base64 -i Daymark_App_Store.mobileprovision | gh secret set APP_STORE_PROFILE --env app-store --repo MoSattler/dialed
   ```

   ```bash
   base64 -i Daymark_Widget_App_Store.mobileprovision | gh secret set WIDGET_APP_STORE_PROFILE --env app-store --repo MoSattler/dialed
   ```

   ```bash
   gh secret set ASC_KEY --env app-store --repo MoSattler/dialed < AuthKey_KEYID.p8
   ```

   ```bash
   gh secret set ASC_KEY_ID --env app-store --repo MoSattler/dialed
   ```

   ```bash
   gh secret set ASC_ISSUER_ID --env app-store --repo MoSattler/dialed
   ```

   The key ID is in the key's file name, and the issuer ID is above the list of keys. Then delete the downloaded files.

7. Switch the upload on. From the next release, each one goes to TestFlight.

   ```bash
   gh variable set TESTFLIGHT --body true --repo MoSattler/dialed
   ```

### App Store

Releases go to TestFlight on their own, but not to the App Store: each one would wait days in App Review, and a version a day is noise for people who use Dialed. When a TestFlight build should go out, start Actions › [Submit to App Store](.github/workflows/submit.yml) › Run workflow on `main`. Leave the version empty to send the newest one on TestFlight, or give one like `1.2.0`. What's New is optional: leave it empty for the release notes below, or type your own, with `\n` for a new line, since the field has one line.

[`scripts/submit-for-review.swift`](scripts/submit-for-review.swift) then makes that version the App Store version with its newest processed build, sets What's New to the text typed in, or else to the Features and Bug Fixes lines of every release since the version on the App Store, and submits it, to be released as soon as Apple approves it. It refuses a version that isn't newer than the one on the App Store. To see the What's New it would write, run `swift scripts/submit-for-review.swift --whats-new 1.0.0 1.2.0`. The store text and screenshots stay as they are; change them in App Store Connect, and keep `fastlane/metadata` in step.

Submitting takes a key with the App Manager role, more than the release key's Developer role. It can also change the listing and prices, so it only lives in the `app-store` environment, which only `main` can use. Setup, once:

1. In App Store Connect › Users and Access › Integrations › App Store Connect API, generate a team key named `Dialed submit` with the App Manager role and download it.
2. Add it to the environment, then delete the downloaded file:

   ```bash
   gh secret set ASC_SUBMIT_KEY --env app-store --repo MoSattler/dialed < AuthKey_KEYID.p8
   ```

   ```bash
   gh secret set ASC_SUBMIT_KEY_ID --env app-store --repo MoSattler/dialed
   ```

   The issuer ID is the same as the release key's, already in `ASC_ISSUER_ID`.

### iCloud schema

Builds run from Xcode sync with CloudKit's development environment, and TestFlight and App Store builds with production. Production only gets the record types a development build created, after they are deployed. Otherwise sync quietly does nothing in TestFlight. So after any change to `Habit` or `Entry`, and once before the first release with sync:

1. Run a Debug build on an iPhone signed in to iCloud, turn on iCloud sync in Settings and answer a habit, so the development schema has every field.
2. In the [CloudKit Console](https://icloud.developer.apple.com), open `iCloud.com.mosattler.Daymark` › Schema and choose Deploy Schema Changes to production.

Production only accepts additions, so never rename or remove a stored property of `Habit` or `Entry`. Add a new one instead.
