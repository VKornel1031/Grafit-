# Grafit 4.0.0 for iOS (Developer version, build 35)

A native SwiftUI port of the Android **Grafit 4.0.0 developer build (versionCode 35, `DEVELOPER_BETA = true`)**.
The screens, navigation, dialogs, wording (Hungarian) and features follow the Android app one to one. The About page shows the
"Developer version" badge exactly like the Android dev build.

## Build (Xcode 15 or newer, macOS)

1. Open `Grafit.xcodeproj`.
2. Select the **Grafit** target → *Signing & Capabilities* → pick your Team. Do the same for **GrafitWidgets**.
   - With a free Apple ID, change the bundle IDs to something unique (e.g. `hu.grafit.<yourname>` and `hu.grafit.<yourname>.widgets`)
     and the App Group in both `.entitlements` files plus `Shared/WidgetShared.swift` (`SharedConfig.appGroup`) to `group.hu.grafit.<yourname>`.
3. Pick an iPhone (iOS 16.0+) or a simulator and press **Run** (scheme *Grafit*).

Command line: `xcodebuild -project Grafit.xcodeproj -scheme Grafit -destination 'generic/platform=iOS Simulator' build`

If the project file ever gets corrupted, regenerate it with `python3 scripts/generate_xcodeproj.py`
(or `xcodegen` using `project.yml`). No third-party packages are used: only Apple frameworks.

## Layout

| Folder | What |
| --- | --- |
| `Grafit/Core` | KRÉTA OAuth/PKCE, API client, cache, AES-GCM encrypted store (Keychain key), models, grade maths, study tools, school extras, notification rules, theme CSS |
| `Grafit/App` | App entry, `AppModel` (= `GrafitViewModel`), background refresh, notifications, Live Activity, calendar export, widget data, GitHub update check |
| `Grafit/UI` | Every screen: welcome, login, home, timetable, grades, absences, detail pages, subject page, simulator, tools (planner, statistics, calendar, accounts, search, preparation, widgets, monthly recap stories, timetable changes, catch-up, workload, excuses, room finder), settings, profile menu, about, licences |
| `GrafitWidgets` | The 4 home-screen widgets and the live lesson Live Activity / Dynamic Island |
| `Shared` | Code shared by the app and the widget extension (App Group snapshot, Live Activity attributes) |

## Android → iOS differences (platform limits, not missing features)

| Android | iOS |
| --- | --- |
| Material You dynamic colour | iOS has no wallpaper palette API: the 7 Grafit seed palettes, custom roles and CSS theming all work |
| 120 Hz / 60 Hz setting | ProMotion is controlled by iOS, the setting is kept for parity |
| In-app APK download + install | iOS cannot sideload: the updater checks GitHub releases and opens the release page |
| Promoted ongoing lesson notification (Android 16) | Live Activity + Dynamic Island countdown, plus time-sensitive start-of-lesson notifications |
| Home-screen widgets with pin button | 4 WidgetKit widgets (Mai órarend, Következő tanóra, Feladatok, Jegyek), added from the widget gallery |
| Google Calendar export | EventKit export into any calendar on the device (iCloud, Google, Exchange…) |
| JobScheduler every 15 min | BGAppRefresh (`hu.grafit.refresh`); iOS decides the exact timing |
| Demo mode (test only on Android) | Visible on the welcome screen only in Debug builds |

Data stays on the device exactly like on Android: session tokens and school data are encrypted with AES-GCM and the key lives in the Keychain.

## Licence

CC BY-NC-SA 4.0, see `LICENSE.txt` and `ATTRIBUTION.md` (adapts Firka by QwIT Development). Made By Kodi ❤️
