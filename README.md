# Overload

A native gamified Apple Watch fitness app (with an iPhone companion) built around **three circular progress rings, independent timed workout windows, progressive overload, and recovery cooldowns** — backed by real Apple Watch biometrics (`HKWorkoutSession` / `HKLiveWorkoutBuilder`) and Apple HealthKit, running 100% on-device.

> Original branding, visuals, and copy only. No third-party trademarks, logos, fonts, or game assets are included.

---

## Run it on your own Apple Watch (free Apple ID)

No paid Apple Developer account is needed to install and test Overload on your own Apple Watch and iPhone.

1. **Install XcodeGen** (requires macOS + Xcode 16.4+ / 26+):
   ```bash
   brew install xcodegen
   ```
2. **Clone and generate the Xcode project:**
   ```bash
   git clone https://github.com/aayanrahman/overload-watch.git
   cd overload-watch
   ./scripts/generate-project.sh
   open Overload.xcodeproj
   ```
3. **Add your personal Apple ID in Xcode:**
   - Open **Xcode → Settings → Accounts**, click **+**, and sign in with your **personal Apple ID**.
   - **Tip:** Use a personal Apple ID rather than a work or company Apple ID so managed organization policies do not block Personal Team signing.
4. **Pick your Personal Team & set a unique Bundle ID prefix:**
   - Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored) and set a unique reverse-DNS prefix so Apple's provisioning servers do not collide with another developer's bundle ID:
     ```
     OVERLOAD_BUNDLE_ID_PREFIX = com.yourname
     OVERLOAD_APP_GROUP_ID = group.$(OVERLOAD_BUNDLE_ID_PREFIX).overload
     ```
     *(You can also change `PRODUCT_BUNDLE_IDENTIFIER` directly in `project.yml`, though `Config/Local.xcconfig` keeps your personal prefix out of git.)* Re-run `./scripts/generate-project.sh` after editing `Config/Local.xcconfig` or `project.yml`.
   - In Xcode, select the **OverloadWatch** and **OverloadCompanion** targets (and **OverloadWatchWidgets**) → **Signing & Capabilities** and choose your **Personal Team** under **Team**.
   - Remove the **App Groups** capability on those targets if Xcode flags it as unsupported for a free Personal Team (Overload automatically falls back to local storage).
5. **Enable Developer Mode on both devices:**
   - On your **iPhone**: **Settings → Privacy & Security → Developer Mode** → toggle on and restart.
   - On your **Apple Watch**: **Settings → Privacy & Security → Developer Mode** → toggle on and restart.
6. **Build & Run on your Watch:**
   - Plug your paired iPhone into your Mac via USB and keep your Apple Watch **unlocked and nearby**.
   - In Xcode's top toolbar, select the **`OverloadWatch`** scheme and choose your **Apple Watch** as the run destination.
   - Press **Run (`Cmd + R`)**. On first launch you may be prompted on iPhone/Watch to trust your Personal Team certificate under **Settings → General → VPN & Device Management**.

### Free Apple ID limits
- **7-day expiry:** Apps signed with a free Personal Team expire after 7 days — simply connect your iPhone and press **Run** in Xcode again to renew (your local data stays intact).
- **3-app cap:** Apple limits free accounts to **3 sideloaded apps** installed per device at a time.
- **No App Groups:** Free Personal Teams do not include the App Groups entitlement, so Watch complications fall back to local storage (`OverloadContainerFactory` and `WidgetSnapshotStore` handle this gracefully without crashing).

---

## Screenshots

Captured from the watchOS 11 and iOS 18 Simulators using deterministic demo scenes (`-overload-demo-scene`), with ring states checked against the design spec.

### Apple Watch (watchOS)

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/watch-home-open.png" width="200" alt="Watch home: Strength workout window open, target band and white tick"/><br/><sub>Home: window open</sub></td>
    <td align="center"><img src="docs/screenshots/watch-in-progress.png" width="200" alt="Watch Strength detail: in progress inside the 33.3% slice"/><br/><sub>Strength: in progress</sub></td>
    <td align="center"><img src="docs/screenshots/watch-completed-rest.png" width="200" alt="Watch Cardio detail: completed white ring with Rest and recover card"/><br/><sub>Cardio: completed, rest</sub></td>
    <td align="center"><img src="docs/screenshots/watch-focus.png" width="200" alt="Watch Focus detail: permanent lavender ring"/><br/><sub>Focus: permanent</sub></td>
  </tr>
</table>

### iPhone Companion

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/companion-dashboard-open-rest.png" width="240" alt="Companion dashboard: Strength window open, Cardio resting"/><br/><sub>Dashboard: window open and resting</sub></td>
    <td align="center"><img src="docs/screenshots/companion-in-progress.png" width="240" alt="Companion dashboard: Strength in progress, Cardio closing soon"/><br/><sub>Dashboard: in progress and closing soon</sub></td>
    <td align="center"><img src="docs/screenshots/companion-history.png" width="240" alt="Companion history: stat progression, window log, and sessions"/><br/><sub>History: progression and logs</sub></td>
  </tr>
</table>

---

## Feature Overview

### Three Core Stats & 360° Rings
| Stat | Accent | Icon | Role | Window & Decay |
| --- | --- | --- | --- | --- |
| **Strength** (`Strength Workout`) | `#FBB4D0` Pink | Heart | Live Watch `HKWorkoutSession` lifting with Push / Pull / Legs / Core split rotation (48h rest) & variety padlocks | Independent window, cooldown & decay |
| **Cardio** (`Cardio Workout`) | `#85ECDA` Mint | Lightning | Auto-detected Apple Health workouts (run, walk, cycle, swim, row, HIIT, boxing/kickboxing, elliptical, stairs) scaled by duration, active energy & HR Zone 2+ | Independent window, cooldown & decay |
| **Focus** (`Focus`) | `#B799FF` Lavender | Eye | Permanent meditation, yoga, and skill XP (mindful minutes count toward Focus). No window, no decay. |

---

## Apple Health Data & Privacy

**100% on-device privacy:** Overload has no backend servers, no accounts, no analytics, and no network telemetry. All HealthKit reads, 14-day baselines, workout scoring, and SwiftData persistence stay exclusively on your Apple Watch and paired iPhone.

### What Apple Health Data Is Used per Stat

| Stat | HealthKit Data Read | HealthKit Data Written | How It Scores |
| --- | --- | --- | --- |
| **Strength** | Workouts (`traditionalStrengthTraining`, `functionalStrengthTraining`, `coreTraining`), Heart Rate, Active Energy | Strength workouts (`HKWorkoutSession` + `HKLiveWorkoutBuilder`) with `overload_muscle_split` metadata (`push`, `pull`, `legs`, `core`) | Rotates Push / Pull / Legs / Core while avoiding splits trained in the last 48h. Logging ~3 distinct exercises (with per-window variety lockout) fills the 33.3% slice past the white tick. |
| **Cardio** | Workouts (`running`, `walking`, `hiking`, `cycling`, `swimming`, `rowing`, `paddleSports`, `highIntensityIntervalTraining`, `boxing`, `kickboxing`, `elliptical`, `stairClimbing`, `stairs`, `stepTraining`), Heart Rate samples, Active Energy, Distance | Live Cardio workouts started inside Overload | Observed via `HKObserverQuery` + `HKAnchoredObjectQuery` (with background delivery where allowed) and deduplicated by HealthKit `UUID`. Scales by duration, active calories, and time in **HR Zone 2+** (60%+ max HR). Boxing/kickboxing caps at 50% of a Cardio window. |
| **Focus** | Mindful Minutes (`mindfulSession`) | Mindful Sessions when completing Meditation on Watch | Permanent XP with no window or decay. Recovery readouts and guided breathing ship in a follow-up increment. |

---

## Filming demo mode

A hidden on-device mode for recording promo footage on a real Apple Watch. It is off by default, watch-only, and never persists.

**Turn it on**
1. On the Watch home screen, press and hold the **Overload** title for 2 seconds.
2. Turn on **Demo mode**. The home screen looks exactly like normal use, so it is safe to film.
3. Tap **Play Scene**. The panel closes and a roughly 70-second sequence runs: a Strength window opens (sound and haptic), three sets fill the ring to the white tick and lock it in, the third lock levels Strength up, Cardio locks in across two segments, and a Focus meditation gain lands.

**Retakes:** tap **Play Scene** again. Each play starts from a fresh sandbox, so every take has the same timing. To restart without playing, press and hold the title and tap **Reset Demo**.

**What it guarantees**
- Demo progress lives in an in-memory store. Your real stats, the SwiftData store, the iPhone Companion (WatchConnectivity), widgets, and Apple Health are not written.
- Lift and Train start instantly in demo mode and do not open a HealthKit workout session. Sync Now is hidden.
- Turning Demo mode off discards the sandbox. Demo mode is not remembered across launches.
- Demo windows last 75 seconds with 10-second cooldowns (production: 48 hours and 24 hours). The timeline is `FilmingDemoScript` in OverloadCore, and `FilmingDemoScriptTests` runs it through the real engine.

---

## How to Test on a Real Apple Watch

Use this checklist after sideloading `OverloadWatch` (and optionally `OverloadCompanion`) onto your Watch and iPhone:

- [ ] **1. Grant Apple Health permissions on the Watch:** Launch Overload on your Apple Watch (no iPhone needed). On the **Connect Apple Health** onboarding screen, tap **Allow Apple Health** and enable the requested categories (Workouts, Heart Rate, Active Energy, Distance, Mindful Minutes). Confirm the **Last synced** timestamp updates.
- [ ] **2. Log a Push Strength session:** Tap the **Strength** card. Confirm today's suggested split (select **Push** if not already suggested) and tap **Start Push Session**. While live HR and calories stream, swipe right to the **Push Sets** page and log sets across 3 distinct Push exercises (e.g. Bench Press, Shoulder Press, Dips) — verify each exercise locks after use and the ring crosses the white tick. Swipe left to **End & Lock In**, confirm the Strength ring turns crisp white (*"Session complete. Rest and recover."*), and verify the workout appears in Apple Health Fitness. Re-opening Strength should avoid suggesting Push for the next 48 hours.
- [ ] **3. Record a short run in Apple's Workout app and watch Cardio credit it:** Open Apple's built-in **Workout** app on your Watch and record a short Outdoor/Indoor Run (even 3–5 minutes with HR in Zone 2+). End the run, return to **Overload**, and watch the **Cardio** ring auto-credit it (or tap **Sync Now** to trigger an immediate anchored sync). Tap **Sync Now** a second time to verify HealthKit `UUID` deduplication does not double-credit the run.

### Circle-Filling, Workout Window & Cooldown Loop
- **33.3% (120°) Slice per Window:** Each open Strength or Cardio window renders a dark `#222428` ring track, your earned arc in the stat color, a translucent (~35%) target band covering the next `33.3%` slice of the level, and a **crisp white radial tick mark (`#FFFFFF`)** at the end of that slice. Three completed windows advance a stat by a full level (`Level 1/4` → `4/4`, with data-driven support for `5/5` Peak).
- **Cross the White Tick to Lock In:** Leaving a session early warns *"Finish the session to lock in your gains."* Crossing the white tick banks the slice, plays watchOS haptics, turns the entire earned arc **crisp white (`#F2F4F8`)**, and switches the sub-card to the neutral gray *"Session complete. Rest and recover."* state (clock icon, no numeric timer) for a configurable cooldown (~24h default).
- **Draining Window Bar & Warnings:** Active windows display a tinted `Workout window` sub-card with an hourglass and a draining capsule bar. Windows nearing expiry switch to *"Window closing soon..."* (`< 8h` default).
- **Missed-Window Decay & Level Drops:** Letting an active window expire clears unbanked session progress, breaks your window streak, and applies decay that can drop a stat level (*"You dropped a level."*). An optional **Rest / Injury Freeze** pauses expiry and decay during travel or recovery.
- **Movement Variety & Activity Caps:**
  - **Strength Equipment Variety Lockout:** Logging a set on an exercise (Bench Press, Squat, Deadlift, Pull-Ups, Kettlebell Swings, etc.) padlocks that station for the rest of the Strength window so ~3 distinct movements fill the ring.
  - **Heavy Bag / Boxing Cap:** Heavy bag sessions cap halfway (`50%`) through a Cardio window, prompting you to mix in another cardio mode to close the ring.
- **Progressive Overload & Diminishing Returns:** Each stat and strength exercise maintains a rolling performance baseline. Beating your baseline awards an overload multiplier (up to `1.25x`) to close rings faster, while repeating light under-loaded effort yields diminishing returns (`0.35x`–`0.99x`).
- **Optional Recovery Shortcut:** Logging post-workout recovery protein cuts remaining cooldown by 50% down to a healthy 12-hour floor (once per cooldown).
- **HealthKit Backfill:** Imports past Apple Health workouts and Mindful Sessions chronologically (deduplicated by `UUID`) to backfill levels, XP, and achievements.
- **Original Sound Effects & watchOS Haptics:** Eight tiny synthesized WAV cues (`Apps/Shared/Resources/Sounds/`, ~188 KB total, generated via `python3 scripts/generate-sounds.py` with no third-party samples) cover window open, closing warning, progress tick, white-tick lock-in, level up, level lost/decay, locked/resting rejection, and Focus gain — paired with `WKHapticType` choreography, toggleable via **Sound Effects** (on by default), and configured with `.ambient` audio so Silent Mode and workout music are always respected.

---

## Architecture

```
overload-watch/
├── Packages/
│   └── OverloadCore/                 # Pure-Swift 6 domain package (Foundation only; Linux & macOS)
│       ├── Sources/OverloadCore/
│       │   ├── Models/               # Stat, ActivityType, StrengthExercise, MuscleSplit, RecoveryMetrics, WorkoutRecord, WorkoutWindow, PlayerState
│       │   ├── Config/               # OverloadConfig (Codable JSON-tunable curves, windows, overload, decay, recovery, achievements)
│       │   └── Engine/               # OverloadEngine, WindowScheduler, ProgressiveOverloadEngine, RecoveryEngine, SplitRotationEngine, HeartRateZoneScorer, FeedbackMapper, LevelCurve, AchievementEngine
│       └── Tests/OverloadCoreTests/  # Swift Testing unit suite (43 tests across 7 suites)
├── Apps/
│   ├── Shared/
│   │   ├── CoreUI/                   # OverloadTheme, OverloadRingView, WorkoutWindowSubCardView, HealthOnboardingView, WidgetSnapshot, formatters
│   │   └── Services/                 # SwiftData models, OverloadStore, HealthSyncService, SoundEngine, WatchConnectivityBridge, DemoScene
│   ├── OverloadWatch/                # Primary watchOS 11+ standalone SwiftUI app + HKWorkoutSession live HUD + split set logger + haptics
│   ├── OverloadWatchWidgets/         # WidgetKit watchOS complications (Circular, Rectangular, Corner, Inline)
│   └── OverloadCompanion/            # iOS 18+ companion app (Dashboard, Set Logger, Swift Charts History, Achievements)
├── Config/
│   ├── Base.xcconfig                 # Shared bundle prefix, App Group ID, Swift 6 strict concurrency
│   └── Local.xcconfig.example        # Gitignored template for personal Team ID & bundle prefix
├── scripts/
│   ├── generate-icon.py              # Programmatically renders docs/icon.png and watchOS/iOS AppIcon assets
│   └── generate-project.sh           # Generates Overload.xcodeproj via XcodeGen
├── project.yml                       # Reproducible XcodeGen project specification
└── .github/workflows/ci.yml          # SHA-pinned GitHub Actions CI (Linux core tests + macOS Xcode builds)
```

All game balance parameters (window durations, cooldown length, protein shortcut reduction, 33.3% slice cap, progressive overload scaling, decay thresholds, activity mappings, ranks, and achievements) live in `OverloadConfig` (`Codable`, JSON round-trip tested), making future retuning a pure config edit.

---

## Getting Started

### Prerequisites
- **macOS** with **Xcode 26+** (tested against watchOS 11+ / iOS 18+ SDKs and Swift 6)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** (`brew install xcodegen`)

### 1. Run Pure-Swift Core Tests (macOS or Linux)
```bash
swift test --package-path Packages/OverloadCore
```

### 2. Generate & Open the Xcode Project
```bash
brew install xcodegen
./scripts/generate-project.sh
open Overload.xcodeproj
```

### 3. Run on Apple Watch & iPhone Simulators
1. In Xcode, select the **`OverloadWatch`** scheme (primary target) and pick any watchOS 11+ Simulator (e.g., *Apple Watch Series 10 (46mm)*).
2. Press **Cmd + R** to launch the Watch app.
3. Because the Simulator does not stream live biometric heart-rate sensors, each stat detail screen includes **Simulate Session** and **Skip Cooldown (Sim)** buttons, and **LiveWorkoutManager** gracefully falls back to a local timer if `HKWorkoutSession` is unavailable in Simulator.
4. To test the iPhone companion alongside the Watch app, switch to the **`OverloadCompanion`** scheme and run on an iOS 18+ Simulator (paired with a Watch Simulator for WatchConnectivity sync).

---

## Running on a Real Apple Watch (Signing Notes)

### Configure Local Signing
1. Copy the gitignored signing template:
   ```bash
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```
2. Edit `Config/Local.xcconfig` with a unique reverse-DNS prefix and your Apple Team ID:
   ```
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   OVERLOAD_BUNDLE_ID_PREFIX = com.yourname
   OVERLOAD_APP_GROUP_ID = group.$(OVERLOAD_BUNDLE_ID_PREFIX).overload
   ```
3. Regenerate the project (`./scripts/generate-project.sh`) and open `Overload.xcodeproj`.
4. On your iPhone and Apple Watch, enable **Settings → Privacy & Security → Developer Mode**.

### Free Apple ID (Personal Team) vs. Paid Apple Developer Program
- **Paid Apple Developer Account ($99/yr):** Supports all configured capabilities out of the box — **HealthKit**, **App Groups** (shared SwiftData + Watch complication snapshots), and year-long provisioning.
- **Free Apple ID (Personal Team):**
  - Free Personal Teams **do not support App Groups (`com.apple.security.application-groups`)** and have limited HealthKit device provisioning depending on Xcode/iOS version.
  - To run on your own device with a free Apple ID:
    1. In Xcode, select each target (`OverloadWatch`, `OverloadWatchWidgets`, `OverloadCompanion`) → **Signing & Capabilities**.
    2. Choose your **Personal Team** and remove the **App Groups** capability (and **HealthKit** capability if Xcode flags it as unsupported for your Personal Team).
    3. **Built-in graceful fallback:** `OverloadContainerFactory` and `WidgetSnapshotStore` detect at runtime when the App Group container is unavailable and automatically fall back to the local sandbox (`ModelConfiguration` + `UserDefaults.standard`), so the Watch app runs without crashing (complications simply display placeholder data when App Groups are disabled).
  - Provisioning profiles signed with a free Apple ID expire after **7 days** and must be re-run from Xcode to renew.

---

## Roadmap

### V1 (Scaffolded in this repo)
- Pure-Swift `OverloadCore` package with 30 unit tests (Linux & macOS CI)
- Strength, Cardio & Focus 360° rings with translucent 33.3% target band, crisp white tick, and locked resting white state
- Independent Strength & Cardio windows, draining capsule countdown bar, closing-soon warnings, early-exit lock-in prompt, missed-window decay with level drops, and Rest / Injury Freeze
- Strength set logger with per-window equipment variety lockout & Heavy Bag per-window cap
- watchOS standalone app (`HKWorkoutSession` / `HKLiveWorkoutBuilder`), haptics, WidgetKit complications, SwiftData persistence, HealthKit backfill, and iOS companion app

### V2 (Next Iterations)
- **Custom App Icon Artwork:** Original dark-indigo squircle with Overload's three concentric neon arcs (`1024×1024` watchOS & iOS icons)
- **Background HealthKit Auto-Import:** `HKObserverQuery` + `enableBackgroundDelivery` so workouts tracked in Apple's native Workout app or Strava/Hevy automatically fill rings in the background
- **Heart Rate Zone Tempo Arc:** Karvonen Zone 2–4 target-zone dial around the live Watch cardio ring with optional zone haptics
- **Sleep-Based Morning Unlock:** HealthKit `sleepAnalysis` integration to detect well-rested morning wake unlocks (`>= 7h` sleep and `>= 12h` elapsed)
- **iOS Home/Lock Widgets & Live Activities (`ActivityKit`):** Dynamic Island live ring progress during workouts and closing-soon pills
- **Duo / Training Partner Mode:** Optional CloudKit shared accountability windows and streaks
