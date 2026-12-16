# Overload

A native gamified Apple Watch fitness app (with an iPhone companion) built around **three circular progress rings, independent timed workout windows, progressive overload, and recovery cooldowns** — backed by real Apple Watch biometrics (`HKWorkoutSession` / `HKLiveWorkoutBuilder`) and Apple HealthKit, running **100% on-device** with no accounts, no servers, and no analytics.

> Original branding, visuals, sounds, and copy only. No third-party trademarks, logos, fonts, or game assets are included.

---

## How It Works

### The Three Stats

| Stat | Accent | Icon | How You Train It | Window & Decay |
| --- | --- | --- | --- | --- |
| **Strength** | `#FBB4D0` Pink | Heart | Start a Strength session on your Watch and pick a **Push / Pull / Legs / Core** split (48h split rotation + per-window exercise variety lockouts). | Independent timed window, ~24h cooldown, missed-window decay |
| **Cardio** | `#85ECDA` Mint | Lightning | **Auto-credited** from Apple Health workouts (running, walking, hiking, cycling, swimming, rowing, HIIT, boxing/kickboxing, elliptical, stairs, and any other Health workout as **Other Workout**, capped at half a window) or live sessions started in Overload. | Independent timed window, ~24h cooldown, missed-window decay |
| **Focus** | `#B799FF` Lavender | Eye | Permanent mindfulness & recovery progress. | **Permanent** — no window, no cooldown, no decay |

### Windows, Rings, Levels & Decay

- **Three 1/3 slices close a ring:** Each open Strength or Cardio window shows a translucent target band covering the next **1/3 (`120°`)** of the ring, ending at a **crisp white radial tick**. Completing a session fills that `1/3` slice; **3 completed sessions close the full `360°` ring**.
- **Lock-in & "Rest and recover":** Crossing the white tick locks in your gains, turns the earned arc **crisp white (`#F2F4F8`)**, and switches the sub-card to **"Session complete. Rest and recover."** for a **~24-hour cooldown** (configurable; logging recovery protein halves remaining cooldown down to a 12h floor). Leaving a session before the white tick warns *"Finish the session to lock in your gains."*
- **Levels:** Every **3 completed windows** (one full 360° ring) advances that stat by **+1 level** (`1/4` → `4/4`, with data-driven support for `5/5` Peak).
- **Closing warning:** When an open window with partial progress nears its end (8 hours before expiry in production), the Watch shows a banner and posts a one-time local notification (*"Window closing soon"*) with the usual wrist haptic. Each window warns once.
- **Expiry reset:** If a window expires before the white tick, its partial progress is cleared and the window counts as missed. The stat's banked progress is not lost, but it accrues missed-window decay that can drop a level (*"You dropped a level."*). Turn on **Rest / Injury Freeze** during travel or recovery to pause expiry and decay.

### How Focus Goes Up

- **Mindful minutes from Apple Health (live):** Mindful sessions logged in Apple's Mindfulness app or other HealthKit apps automatically advance your Focus ring.
- **In-app guided breathing, 1–3 min:** Pick 1, 2, or 3 minutes under Focus on the Watch. A pacer guides 5.5s in and 5.5s out, and the session ends on its own. It saves a Mindful Minute to Apple Health and can earn a stress-drop bonus when your heart rate falls during the session.
- **Daily recovery bonus (once per day):** Overload reads your last 30 days of resting heart rate and HRV (SDNN) from Apple Health and compares them with your 14-day baselines. Resting HR at or below baseline, or HRV above baseline, awards a one-time Focus bonus that day. No Health data means no bonus.

---

## Sounds & Haptics

Every sound is synthesized locally by `scripts/generate-sounds.py` (Python stdlib only, normalized 22.05 kHz mono WAVs, 100% original — zero game audio). Audio uses `.ambient` playback so it respects Watch **Silent Mode** and never ducks your workout music. When a ring close also triggers a level-up, `OverloadCore` staggers `.levelUp` `+0.56s` after `.ringClosed` so chords never overlap into mush. See [`docs/SOUND-DESIGN.md`](docs/SOUND-DESIGN.md) for the full choreography and timing breakdown.

| Event | Sound File | Sound Character | watchOS Haptic |
| --- | --- | --- | --- |
| **Window open** | `overload_window_open.wav` | Crisp glassy two-note rise | `.start` |
| **Progress tick** | `overload_progress_tick.wav` | Feather-light glass tap | `.click` |
| **Window closing soon** | `overload_window_closing.wav` | Subtle descending glass pair | `.directionDown` |
| **White-tick lock-in** | `overload_lock_in.wav` | Crisp double-ting lock | `.success` |
| **Session / cycle complete (`1/3` ring)** | `overload_session_complete.wav` | Rising 3-note glassy ting cadence (`A6 → D7 → F#7`) | `.success` → `+0.14s` `.click` |
| **Full ring close (`3/3` cycles)** | `overload_ring_closed.wav` | Biggest payoff: 4-note rising ting chord (`C7 → E7 → G7 → C8`) + shimmer tail | `.success` → `+0.16s` `.notification` |
| **Level up** | `overload_level_up.wav` | Bright ascending harmonic fanfare (sequenced after ring close) | `.notification` → `+0.18s` `.success` |
| **Level lost / decay** | `overload_level_lost.wav` | Low muted descending tone | `.failure` |
| **Locked / resting tap** | `overload_locked.wav` | Short muted knock | `.retry` |
| **Focus gain** | `overload_focus_gain.wav` | Soft airy crystalline chime | `.directionUp` |

---

## Screenshots

Captured from watchOS 11 and iOS 18 Simulators using deterministic demo scenes (`-overload-demo-scene`).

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

## Run It on Your Own Apple Watch (Free Apple ID)

No paid Apple Developer account is needed to install and test Overload on your own Apple Watch and iPhone.

1. **Install XcodeGen** (requires macOS + Xcode 16.4+ / 26+):
   ```bash
   brew install xcodegen
   ```
2. **Clone (or pull) and generate the Xcode project:**
   ```bash
   git clone https://github.com/aayanrahman/overload-watch.git
   cd overload-watch
   ./scripts/generate-project.sh
   open Overload.xcodeproj
   ```
3. **Add your personal Apple ID in Xcode:**
   - Open **Xcode → Settings → Accounts**, click **+**, and sign in with a **personal Apple ID** (avoid managed work/company Apple IDs).
4. **Pick your Personal Team & unique Bundle ID prefix:**
   - Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored) and set a unique reverse-DNS prefix:
     ```
     OVERLOAD_BUNDLE_ID_PREFIX = com.yourname
     OVERLOAD_APP_GROUP_ID = group.$(OVERLOAD_BUNDLE_ID_PREFIX).overload
     ```
     Re-run `./scripts/generate-project.sh` after editing `Config/Local.xcconfig`.
   - In Xcode, select **OverloadWatch**, **OverloadCompanion**, and **OverloadWatchWidgets** → **Signing & Capabilities** → choose your **Personal Team**.
   - Remove **App Groups** if Xcode flags it as unsupported for a free Personal Team (Overload automatically falls back to local storage).
5. **Enable Developer Mode on both devices (required):**
   - **iPhone:** **Settings → Privacy & Security → Developer Mode** → on & restart.
   - **Apple Watch:** **Settings → Privacy & Security → Developer Mode** → on & restart.
6. **Build & Run:**
   - Connect your paired iPhone to your Mac via USB with your Watch unlocked nearby.
   - Build **`OverloadCompanion`** to your iPhone first, then switch to **`OverloadWatch`** and run on your Apple Watch (`Cmd + R`).
   - On first launch, trust your Personal Team certificate under **Settings → General → VPN & Device Management**.

### Free Apple ID Limits
- **7-day expiry:** Apps signed with a free Personal Team expire after **7 days** — reconnect your iPhone and press **Run** in Xcode to renew (your local data stays intact).
- **3-app cap:** Apple limits free accounts to **3 sideloaded apps** per device at once.
- **No App Groups:** On a free Personal Team, the 3-ring Smart Stack widget and complications detect that the App Group container is unavailable and fall back cleanly to placeholder preview data (no crashes, no CFPrefs warnings). Once a paid Apple Developer Team enables the **App Groups** capability on **OverloadWatch** and **OverloadWatchWidgets**, live ring progress and window timers appear automatically.

---

## End-to-End Test Checklist (Real Devices)

Run this checklist after pulling `main`:

- [ ] **1. Pull & build:** Run `git pull`, then `./scripts/generate-project.sh`, open `Overload.xcodeproj`, and build **`OverloadCompanion`** to your iPhone followed by **`OverloadWatch`** to your Apple Watch with your free Personal Team.
- [ ] **2. Allow Apple Health access:** Launch Overload on your Watch and grant the requested Health permissions (Workouts, Heart Rate, Active Energy, Distance, Mindful Minutes).
- [ ] **3. Unmute Watch audio:** Turn **Silent Mode OFF** on your Apple Watch (Control Center → bell icon) and turn **volume up**. Overload uses `.ambient` audio, so Silent Mode mutes sounds and plays haptics only.
- [ ] **4. Demo Mode (~70s):** On the Watch home screen, **press and hold the Overload title for 2 seconds** → turn **Demo mode** ON → tap **Play Scene**. Verify you hear each glassy ting cue in order (window open → progress ticks → lock-in / session complete → full ring close + sequenced level-up → Cardio → Focus). Turn Demo mode **OFF**, relaunch the app, and confirm your **real stats are completely unchanged**.
- [ ] **5. Strength:** Start a Strength session, pick a split (Push / Pull / Legs / Core), log sets across 3 exercises, and end it. Confirm the ring fills **1/3** with the **session-complete** ting cadence and enters *"Rest and recover"*. On the **3rd completed cycle**, confirm the full `360°` ring closes with the **big ring-closed chord** (followed cleanly by level-up).
- [ ] **6. Cardio:** Record a **10-minute walk or run** in Apple's built-in **Workout** app, then open Overload and confirm Cardio **auto-credits** it (without double-counting if you tap Sync Now again).
- [ ] **7. Focus:** Log a mindful session in Apple's Mindfulness app, or run a 1-minute guided breathing session on the Watch, and confirm Focus increases with its chime.
- [ ] **8. iPhone Companion & Icons:** Open `OverloadCompanion` on your iPhone — confirm it shows the same stats as your Watch and that both iPhone and Watch display the concentric neon rings app icon.

**If something fails, please report:**
- iPhone & Apple Watch model + iOS / watchOS version
- Which checklist step failed and what you saw/heard instead
- Whether Watch Silent Mode was OFF and volume was up
- Any error line from the Xcode console (if attached)

---

## Filming Demo Mode

A hidden on-device mode for recording promo footage on a real Apple Watch. It is off by default, watch-only, and never persists.

**Turn it on**
1. On the Watch home screen, press and hold the **Overload** title for 2 seconds.
2. Turn on **Demo mode**. The home screen looks identical to normal use, so it is safe to film.
3. Tap **Play Scene**. The panel closes and runs a ~70-second choreography: Strength window open → sets filling the ring to the white tick → lock-in / session complete → 3rd cycle closing the full ring + sequenced level-up → Cardio lock-in → Focus gain.
4. Tap **Play Missed Window** for a ~90-second scene: one partial Strength set, the closing-soon warning, then the window expires and its partial progress resets.

**Retakes:** Tap **Play Scene** again for a fresh sandbox with identical timing, or hold the title and tap **Reset Demo**.

**Guarantees**
- Runs in an isolated in-memory store — real stats, SwiftData, WatchConnectivity, widgets, and Apple Health are never written.
- Demo windows last 75 seconds with 10-second cooldowns (production: 48h and 24h). Turning Demo mode off or relaunching discards the sandbox.

---

## Apple Health Data & Privacy

**100% on-device privacy:** No backend servers, no accounts, no analytics, and no network telemetry. All HealthKit reads, baselines, workout scoring, and SwiftData storage stay exclusively on your Apple Watch and paired iPhone.

---

## Architecture & Commands

```bash
swift test --package-path Packages/OverloadCore   # Pure-Swift 6 core tests (Linux & macOS)
python3 scripts/generate-sounds.py                # Regenerate all 10 normalized WAVs (stdlib only)
python3 scripts/generate-icon.py                  # Regenerate docs/icon.png and the watchOS/iOS AppIcon assets
./scripts/generate-project.sh                     # Regenerate Overload.xcodeproj via XcodeGen
```

- `Packages/OverloadCore/` — Pure-Swift 6 domain engine (models, `OverloadConfig`, window scheduler, progressive overload, split rotation, HR zone scorer, `FeedbackMapper` & sequencing, `FilmingDemoScript`, `GuidedBreathingPacer`, 70 unit tests).
- `Apps/Shared/` — Shared SwiftUI ring/card UI, SwiftData store, `HealthSyncService`, `SoundEngine`, `WatchConnectivityBridge`, and synthesized WAVs (`Apps/Shared/Resources/Sounds/`).
- `Apps/OverloadWatch/` — Standalone watchOS 11+ app, live `HKWorkoutSession` HUD, split set logger, and `WatchHaptics`.
- `Apps/OverloadWatchWidgets/` — WidgetKit watchOS complications.
- `Apps/OverloadCompanion/` — iOS 18+ companion dashboard, set logger, and Swift Charts history.

---

## Status & Roadmap

### Done (on `main` once current stack merges)
- Standalone watchOS 11+ app & iOS 18+ companion with concentric rings app icons
- Pure-Swift 6 `OverloadCore` engine (70 unit tests across 12 suites, Linux & macOS CI)
- Every `HKWorkoutActivityType` maps to Strength, Cardio, or Focus. Unlisted types become capped **Other Workout** (Cardio) instead of being dropped; sessions under 5 minutes of that type are skipped. Deduped by HealthKit UUID.
- Watch local notifications when a rested window reopens (scheduled at cooldown end, backgrounded or not) and a closing-soon warning, each with a wrist haptic
- Denied-access banner on Watch when Apple Health write access for workouts or mindful minutes is off
- Health onboarding copy covers exactly what Overload reads and writes, with the on-device privacy promise
- Strength (Push/Pull/Legs/Core splits, 48h rotation, variety lockout), Cardio (HealthKit auto-credit + `UUID` deduplication + HR Zone 2+ scaling), and Focus (permanent Mindful Minutes progress, in-app guided breathing, capped once-per-day permanent recovery bonus from resting HR, HRV, sleep stages, respiratory rate, and sleeping wrist temperature)
- 10 original glassy ting WAV cues + `WKHapticType` choreography, including `sessionComplete`, `ringClosed`, and non-overlapping `ringClosed → levelUp` sequencing
- Hidden Watch Filming Demo Mode (`Play Scene` and `Play Missed Window`, isolated in-memory sandbox)
- Window-closing warning (once per window, banner + local notification) and partial-progress reset on expiry
- 3-ring Smart Stack widget & watchOS complications (circular, rectangular, corner, inline) with clean placeholder fallback on free Personal Teams and automatic live data when App Groups are enabled

### Next
