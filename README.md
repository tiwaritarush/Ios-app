# Dayloop

A native iOS todo and streak tracker app built with SwiftUI and SwiftData, designed as a warm paper notebook: paper background with a faint dot grid, ink text, hairline separators instead of cards, serif display type for greetings and plan titles, and one ember accent reserved for the streak, today, selection, and adding. Dark mode is the same notebook at night.

- **Todo** on the left of the floating Liquid Glass pane: add, edit, search, filter with text tabs, prioritise, categorise, set due dates and reminders, and swipe to complete or delete. Rows sit directly on the paper, separated by hairlines, with a thin progress line under the greeting.
- **Tracker** on the right: name the work (for example `DSA`), choose how many days (for example `10`), pick a start date, color, icon, and daily reminder time. Dayloop builds a tree:

```text
DSA
|
|_ Day 1   (checkbox fills when done)
|_ Day 2
|_ Day 3
...
|_ Day 10
```

Each day hangs off the trunk on a curved branch, with a circular checkbox that fills when done, a date label, an ember ring on today, and an optional note. Plans show a thin progress line, percent complete, current streak flame, best streak, and a last-7-days week view. Checking off a milestone streak (3, 7, 14, 21, 30, 50, 100 days) or finishing a plan triggers a confetti celebration that respects Reduce Motion.

## Tech

- SwiftUI, iOS 26 deployment target, real Liquid Glass for the floating Todo/Tracker pane and add buttons (`GlassEffectContainer` and `.glassEffect(...)` in capsule and circle shapes). Content sits on the paper with hairlines and quiet type, so glass stays where Apple intends it: controls and navigation. In the simulator only, an empty store seeds a small demo (a few todos and a DSA tracker on day 5) so screenshots show the real design; it never seeds on a device.
- SwiftData persistence for todos, tracker plans, and tracker days. No backend, no third-party dependencies, no account needed.
- UserNotifications local reminders: a daily streak reminder per tracker at your chosen time, and optional due-time reminders for todos. Permission is requested when you enable a reminder, not on first launch. Reminders are cancelled or rescheduled when you edit, complete, or delete items.
- Serif display type with Dynamic Type text styles, a warm paper and ink palette with muted earthy category and plan colors, short state animations that respect Reduce Motion, haptic sensory feedback, first-class dark mode, accessibility labels, and 44pt touch targets.
- Unit tests for the pure streak engine in `DayloopTests/StreakEngineTests.swift`.
- Bundle ID: `com.tarush.dayloop`, version 1.0, automatic signing, development team intentionally left blank for you to select.

## Get the unsigned IPA from GitHub Actions (no Mac needed)

The workflow at `.github/workflows/ios-build.yml` does three things on a GitHub macOS runner:

1. Generates the 1024x1024 app icon with `scripts/generate_icon.py` (the PNG is generated, not stored in git; run the same script locally before opening the project in Xcode from a fresh clone).
2. Selects the newest Xcode 26+ on the runner.
3. Runs the unit tests on an iPhone simulator, then installs and launches the app in the simulator and captures a smoke-test screenshot.
4. Builds the Release app for real iPhone hardware (`iphoneos`) with code signing disabled, packages `Payload/Dayloop.app` into `Dayloop-unsigned.ipa`, uploads it as a workflow artifact, and on pushes to `main` also publishes the IPA and screenshot as a GitHub Release (`build-<run number>`).

Steps:

1. Create a new **private** GitHub repository, for example `dayloop-ios`. Do not initialise it with a README, so the first push is clean.
2. Push this project:

   ```bash
   cd dayloop-ios
   git init
   git add .
   git commit -m "Dayloop iOS app"
   git branch -M main
   git remote add origin https://github.com/<your-username>/dayloop-ios.git
   git push -u origin main
   ```

3. On GitHub, open the repository, then **Actions**. The `Build Dayloop (unsigned IPA)` workflow runs automatically on push to `main`. You can also run it manually any time with **Run workflow** (`workflow_dispatch`), and it runs on pull requests too.
4. Wait for the green check. If a compile or test error ever appears, it fails here in CI with the exact Xcode log, before you ever touch signing.
5. Open the finished run, scroll to **Artifacts**, and download `Dayloop-unsigned-ipa`. Inside is `Dayloop-unsigned.ipa`, a real Release build for iPhone hardware, just not signed yet.

No secrets are needed for this unsigned build. Never put Apple credentials, certificates, or API keys in the repo or in chat.

## Sign and install it yourself

An unsigned IPA cannot install directly. Sign it with your Apple Developer license using whichever route you prefer:

- **Sideloadly** (Windows or Mac): connect your iPhone, drag in `Dayloop-unsigned.ipa`, sign in with your Apple ID, and start. With a paid developer account the signed app lasts a year; with a free Apple ID it lasts 7 days and is limited to 3 sideloaded apps.
- **AltStore / SideStore**: add the IPA from Files or your computer and let it sign with your Apple ID. Same expiry rules as above.
- **Xcode on a Mac**: open `Dayloop.xcodeproj`, select the Dayloop target, open **Signing & Capabilities**, tick **Automatically manage signing**, and choose your team. Then either run it straight onto your connected iPhone, or use **Product > Archive**, then **Distribute App** to export a signed IPA (Ad Hoc for registered devices, or App Store Connect for TestFlight).
- **TestFlight**: archive in Xcode (or add a signed CI job later), upload to App Store Connect, and install through TestFlight. Best if you want easy updates.

Notes for signing:

- The bundle ID is `com.tarush.dayloop`, and the home-screen widget extension is `com.tarush.dayloop.widget`. If your signing tool or team needs different ones, change them in each target's **Signing & Capabilities** tab, or in `PRODUCT_BUNDLE_IDENTIFIER` in the project settings. Keep the widget ID prefixed by the app ID.
- **Widget + App Group:** the streak widget shares data with the app through the App Group `group.com.tarush.dayloop`, declared in both targets' entitlements. Your developer team provisioning must include that App Group for both the app and the widget, or the widget will show its empty state. In Xcode automatic signing this is handled when you select your team on **both** targets. With Sideloadly or AltStore/SideStore, enable app groups / keep the original entitlements when signing; if your tool strips entitlements or cannot register the App Group, the app still works and only the widget data sharing is affected.
- For Ad Hoc distribution, your iPhone UDID must be registered in the Apple Developer portal under **Devices**. Sideloadly, AltStore, and Xcode automatic signing handle registration for development installs.
- Your iPhone needs iOS 26 or later, because Dayloop uses Liquid Glass APIs.

## Home-screen widget

Long-press the home screen, tap **+**, and add **Dayloop Streak**:

- **Small:** a crafted 3D flame, your streak as "X Days", and the reverse year countdown underneath (365 on 1 January, 364 the next day, down to 1 on 31 December; 366 in a leap year).
- **Medium:** the same streak block on the left, today's tracker items on the right. If no tracker is due today it shows today's todos instead, and if both are empty it prompts you to add something to get started.
- **Large:** streak header plus a longer today list.
- Lock-screen circular and rectangular accessories show the flame and streak too.

The app writes a small snapshot (streak, today's tracker items, today's todos) to the shared App Group whenever data changes, and the widget timeline rolls over at midnight so the countdown drops by one each day on its own. Tapping the widget opens Dayloop on the Tracker tab.

## Build locally on a Mac (optional)

1. Install Xcode 26 or later and open `Dayloop.xcodeproj`.
2. Select the **Dayloop** scheme and an iPhone simulator, then press Run.
3. Run tests with **Product > Test** (`Cmd+U`). The `DayloopTests` target covers streak logic: streak ending today, yesterday grace, broken streaks, duplicates, best streak, percent, and milestones.
4. To install on your iPhone, connect it, select it as the destination, choose your team under **Signing & Capabilities**, and press Run.

## Optional: signed CI builds later

This project intentionally ships an unsigned IPA from CI and leaves signing to you. If you later want GitHub Actions to produce a signed IPA, the usual route is a manual `workflow_dispatch` job on a macOS runner that archives with automatic signing and an App Store Connect API key, passing `-allowProvisioningUpdates`, `-authenticationKeyPath`, `-authenticationKeyID`, and `-authenticationKeyIssuerID` to `xcodebuild`, with the team ID, issuer ID, key ID, and private key stored only as GitHub Actions secrets, plus an `ExportOptions.plist` (`release-testing` in current Xcode, called `ad-hoc` in older versions). That job is not included, so there are no Apple secrets to manage for the default flow.

## Alternative: xtool on Linux

`xtool` is an open-source tool that can build and sign iOS apps from Linux in some setups, using your Apple ID for development signing. It is a fun option if you want to avoid GitHub Actions, but it is less predictable than the macOS runner for a SwiftUI iOS 26 project with SwiftData and Liquid Glass, so the workflow above is the recommended path.

## Project structure

```text
Dayloop.xcodeproj/          Xcode project and shared Dayloop scheme
Dayloop/
  App/DayloopApp.swift      App entry point and SwiftData container
  Models/Models.swift       TodoItem, TrackerPlan, TrackerDay, categories, colors
  Services/
    StreakEngine.swift      Pure, unit-tested streak logic
    NotificationManager.swift  Local reminder scheduling
  Components/Components.swift  Paper theme, dot-grid background, progress
                               line, fill checkbox, streak flame, week dots,
                               empty states, confetti
  Views/
    RootView.swift          Liquid Glass Todo/Tracker pane
    TodoListView.swift      Todo list, text-tab filters, search, header
    TodoEditorView.swift    Add/edit todo
    TrackerListView.swift   Streak header and plan rows
    TrackerEditorView.swift Create/edit tracker (work, days, color, icon, reminder)
    TrackerDetailView.swift Streak tree, day notes, celebration
  Assets.xcassets/          App icon (1024x1024) and accent color
DayloopTests/
  StreakEngineTests.swift   Streak engine unit tests
.github/workflows/
  ios-build.yml             Simulator tests + unsigned IPA artifact
```

## Privacy

Everything stays on device. Dayloop has no backend, no analytics, no tracking, and no third-party SDKs. Notifications are local only.
