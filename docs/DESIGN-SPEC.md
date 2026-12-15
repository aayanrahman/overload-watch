# Overload Watch — V1 watchOS & iPhone Companion Design Specification

> **Repository:** `aayanrahman/overload-watch`  
> **Target Platforms:** watchOS 11+ (primary wrist experience) & iOS 18+ (companion iPhone app)  
> **Tech Stack:** Native Swift 6, SwiftUI, SwiftData, HealthKit, WorkoutKit (`HKWorkoutSession`), WatchConnectivity, WidgetKit, ActivityKit (Live Activities), UserNotifications  
> **Research Basis:** [`docs/RESEARCH.md`](./RESEARCH.md)

---

## 1. Product Vision & Deliberate IP / Safety Departures

**Overload Watch** brings the addictive, minimalist, dark-OLED **three-ring + workout window + progressive overload** training loop from *Grand Theft Auto VI*'s in-game Fitness app onto the user's real wrist and iPhone — backed by real Apple Watch biometric sensors and Apple HealthKit, completely on-device with zero required servers or accounts.

### Deliberate Departures (IP Cleanliness & Real-World Health)

| Dimension | GTA VI In-Game Fitness App | Overload Watch (V1) | Reason for Departure |
| --- | --- | --- | --- |
| **Brand & Assets** | Named `Fitness` on `iFruit`, Rockstar icons, `Gainz` gyms, Jason & Lucia portraits, Leonida geography | Original brand **Overload** / **Overload Watch**, original vector app icon & glyphs, SF Pro / SF Rounded typography, user's own Memoji/photo avatar | **Zero IP infringement:** no Rockstar/Take-Two trademarks, art, fonts, or character names shipped. |
| **Level 5 ("Max Enhanced")** | Lucia unlocks Strength `5/5` (`Max Enhanced`) during a steroid-offer mission (*Making Gainz*) | **Peak Tier (Level 5/5 — "Peak")** unlocked naturally via sustained Level 4 mastery (e.g., 14 consecutive days at Level 4 + new personal overload benchmark) | **Safety & App Store Review:** never gamify PEDs or illicit substances; reward real natural mastery instead. |
| **Workout Window Clock** | Ticks down every in-game minute (~48 real min = 1 in-game day) | **Real-world human circadian cadence:** 20h default cooldown (min 12h safety floor with sleep + protein), 48h active open window, 4-day decay threshold | Real human physiology needs ~16–24h recovery between sessions, not 48 minutes. |
| **Unhealthy Weight / Starvation Loops** | Explicitly rewards gorging fast food to reach `Overweight` or undereating into `Calorie Deficit` | **Opt-in Body & Fuel Readiness** card showing neutral HealthKit trends (weight/body-fat optional & hideable by default, protein target check-in, sleep quality, active vs. basal energy) | Avoids triggering eating-disorder patterns and satisfies App Store Health & Fitness review norms. |
| **Decay Forgiveness** | Missing windows unconditionally regresses levels | Standard decay with a **Rest / Injury Freeze** toggle (up to 7 days/month or manual sick/travel pause) that preserves earned levels cleanly | Real-life illness, injury, or travel shouldn't punish users or incentivize training injured. |
| **Focus Activities** | Shooting range, headshots/takedowns, fishing, pool, golf, meditation, feeding a snake | Real-world concentration & mindfulness via HealthKit: **Mindful Minutes / Meditation, Yoga, Mobility/Stretching, Skill Sports (Golf, Archery, Bowling, Climbing, Martial Arts, Table Tennis), and optional Focus Timers** | Translates combat/open-world Focus into healthy real-world mental recovery & skill mastery. |
| **Input & Feedback** | PlayStation DualSense L2/R2 adaptive triggers & X/A mashing | Apple Watch live sensors (`HKWorkoutSession` HR, active calories, pace, distance, cadence, wrist motion) + **`WKHapticType`** rhythmic haptics & Digital Crown quick logging | Native wrist ergonomics — minimal tapping during sweaty workouts. |

---

## 2. Core Stat Architecture

Overload Watch faithfully preserves the **three-stat ring architecture** verified in `docs/RESEARCH.md`:

| Stat | Display Name (V1) | Accent Palette (Original) | Icon Glyph (Original Vector / SF-aligned) | Window & Decay? | Max Level |
| --- | --- | --- | --- | --- | --- |
| **Strength** | `Strength` *(card: `Strength Workout`)* | Soft Coral-Rose (`#F7A8C4`) | Solid anatomical/geometric Heart or Kettlebell-Heart hybrid (`heart.fill` / custom vector) | **Yes** (independent) | `4/4` *(natural unlock to `5/5 Peak`)* |
| **Cardio** *(Endurance / Stamina)* | `Cardio` *(card: `Cardio Workout`)* | Electric Seafoam-Mint (`#7AE8D5`) | Crisp angled Lightning Bolt (`bolt.fill` / custom vector) | **Yes** (independent) | `4/4` *(natural unlock to `5/5 Peak`)* |
| **Focus** | `Focus` | Soft Electric Violet (`#B394FA`) | Minimalist stylized Eye / Iris (`eye.fill` / custom vector) | **No** (permanent, never decays) | `4/4` *(natural unlock to `5/5 Peak`)* |

> **Note on "Endurance" naming:** Because *Cardio* governs Stamina/Endurance in *GTA VI* and the user originally thought of Endurance, Cardio's detail screen explicitly displays `"Builds Endurance & Stamina"` as its subtitle and maps all endurance sports (running, cycling, swimming, rowing, kayaking, hiking) directly into the Cardio ring.

---

## 3. Visual Design System, Ring Geometry & Motion

### 3.1 Original Dark-OLED Color Palette
Inspired by the calm dark-charcoal + pastel-neon mood of the in-game phone UI, tuned for **OLED Apple Watch battery efficiency** and WCAG AA readability in bright outdoor sunlight:

| Token | Hex | Usage |
| --- | --- | --- |
| `bg.oled` | `#000000` | watchOS primary background (true black OLED bezel blend) |
| `bg.canvas` | `#121417` | iOS companion scrollable canvas background |
| `surface.card` | `#0A0B0E` (iOS) / `#14161A` (watchOS) | Primary stat & readiness card fill |
| `surface.cardBorder` | `#23262D` (idle) / `#E6E9EF` (focused/selected) | Subtle 1 px structural outline; crisp white on focus/active |
| `surface.cooldown` | `#25282E` | Neutral dark slate nested banner during `Rest and recover.` |
| `accent.strength` | `#F7A8C4` | Strength ring fill, title, window bar fill, glyph |
| `accent.strengthTint` | `#351E28` | Strength nested `Workout window` banner fill |
| `accent.cardio` | `#7AE8D5` | Cardio ring fill, title, window bar fill, glyph |
| `accent.cardioTint` | `#132E2B` | Cardio nested `Workout window` banner fill |
| `accent.focus` | `#B394FA` | Focus ring fill, title, glyph |
| `accent.focusTint` | `#221B3D` | Focus accent wash / detail header |
| `ring.track` | `#23262C` | Unfilled 360° circular ring track |
| `ring.completeWhite` | `#F4F6FA` | Solid crisp white ring fill while in cooldown + white radial daily tick mark |
| `status.healthy` | `#62C37E` | `Healthy` / `Ready` header status |
| `status.caution` | `#EAB949` | `Low Sleep` / `Under-Fueled` / `Window Closing` amber status |
| `status.decay` | `#F06A78` | Window expired / level drop alert |
| `status.peak` | `#F4C95D` | Peak buff / Level 5 gold shimmer |

### 3.2 Typography
- **Primary UI Font:** Native Apple **SF Pro** (`SF Pro Text` / `SF Pro Display`) in clean **Title Case / Sentence Case** — crisp, legible at wrist glances, zero licensed third-party font risk.
- **Numeric Readouts & Timers:** `SF Pro Rounded` / monospaced digits (`font(.system(..., design: .rounded)).monospacedDigit()`) for `Level 3/4`, rep counts, HR BPM, and countdown bars.
- **Typography Scale:**
  - watchOS Card Title: `15 pt Semibold` · Subtitle (`Level 2/4`): `12 pt Regular` · Banner text: `12 pt Medium`
  - iOS Header Name: `22 pt Bold` · Status: `14 pt Medium` · Section Label: `13 pt Regular (#8E95A0)` · Card Title: `17 pt Semibold` · Card Subtitle: `14 pt Regular`

### 3.3 The Overload Ring Component (`OverloadRingView`)
A custom SwiftUI `Canvas` / `Shape` component shared across watchOS, iOS, and WidgetKit:

- **Geometry:** Full 360° circle starting at **12 o'clock (`-90°`)**, filling **clockwise**. Stroke thickness = `12%` of outer diameter (e.g., `6.5 pt` on a `54 pt` watch ring; `8 pt` on a `66 pt` iOS card ring), flat or subtle `1 pt` rounded butt caps so segment seams stay razor sharp.
- **Four Visual States:**
  1. **`OPEN_UNSTARTED`:**
     - `[0 .. lockedPct]`: Solid accent color (`#F7A8C4` or `#7AE8D5`).
     - `[lockedPct .. min(1.0, lockedPct + 0.3334)]`: Translucent target band (`accent.opacity(0.30)`).
     - At `targetEndAngle = min(1.0, lockedPct + 0.3334) * 360°`: Crisp **`2.5 pt` wide pure white radial tick mark (`#FFFFFF`)** spanning `strokeWidth + 2 pt` across the ring!
  2. **`OPEN_IN_PROGRESS`:**
     - `[0 .. lockedPct]`: Solid accent color.
     - `[lockedPct .. lockedPct + sessionPct]`: Bright solid accent color (with subtle outer glow `shadow(color: accent.opacity(0.45), radius: 4)` while an active workout is running) advancing clockwise *into* the translucent target band toward the white tick!
     - `[lockedPct + sessionPct .. targetEnd]`: Remaining translucent target band + white tick mark.
  3. **`COMPLETED_COOLDOWN`:**
     - Translucent band & white tick disappear immediately upon lock-in.
     - `[0 .. newLockedPct]`: Entire earned arc transitions smoothly (`0.45s easeInOut`) to **solid crisp white (`#F4F6FA`)**, visually signaling *"Done for this window — rest and recover."*
  4. **`FOCUS_PERMANENT`:**
     - Single solid lavender-violet arc `[0 .. pct]` from 12 o'clock, no target band, no white tick, no white cooldown transition.

### 3.4 Original App Icon Concept
A clean, original dark-indigo squircle (`#0B0D26` → `#1B1454`) containing **three concentric broken arc segments** (or three staggered diagonal/horizontal kinetic speed bars) in Overload's pastel coral-rose, seafoam-mint, and electric violet — visually signaling the three-pillar system while clearly distinct from Rockstar's circular icon.

### 3.5 Motion & watchOS Haptic Choreography
- **Ring Progress Tick:** Smooth spring interpolation (`spring(response: 0.4, dampingFraction: 0.82)`) as live HealthKit calories/minutes/sets push the arc toward the white tick.
- **White-Tick Crossing Celebration (Key Dopamine Moment):**
  - Visual: White tick flashes (`scale 1.0 → 1.35 → 0`), ring pulses once in full accent color, then morphs to crisp resting white; card sub-banner cross-fades to `Workout complete. Rest and recover.`
  - Haptic (watchOS): `WKInterfaceDevice.current().play(.success)` followed after `0.18s` by `.directionUp` on a Level-Up!
- **Cardio Target-Zone Tempo Haptic (Optional Toggle):** Subtle `.click` haptic when entering the target HR zone, gentle `.retry` double-tap if drifting below zone for >20s.
- **Window Open Notification:** Local notification chime + `.notification` haptic: `"Strength Workout — Workout window open."`

---

## 4. Screen-by-Screen Specification (V1)

### A. watchOS App (Primary Experience — 41mm–49mm Ultra)

#### `W1`: Watch Home Dashboard (Vertical Crown-Snap Card Stack)
- **Layout:** Vertical `ScrollView` with subtle paging/snap on Digital Crown (`scrollTargetBehavior(.viewAligned)`):
  - **Compact Header Strip:** User's Readiness pill (`Healthy` green dot / `Low Sleep` amber dot) + tiny current streak/Freeze indicator.
  - **Card 1 — Strength Workout:** Left: `Strength` + `Level X/4`; Right: `52 pt` `OverloadRingView` (Heart). Directly underneath inside the card:
    - If Open: Tinted dark-rose sub-bar (`Workout window` + hourglass + draining capsule progress bar).
    - If Resting: Neutral slate sub-bar (`Rest & recover` + clock icon; subtle relative hint on tap, e.g., *"Opens ~6:00 AM"*).
    - If Level 1 & 0%: Collapsed compact card (`Ready to train`).
  - **Card 2 — Cardio Workout:** Identical geometry in Seafoam-Mint (Lightning).
  - **Card 3 — Focus:** Compact card in Electric Violet (`Focus` + `Level X/4` + Eye ring).
  - **Card 4 — Readiness & Fuel (Scroll-bottom):** Compact two-line summary: Sleep (`7h 40m · Well Rested`) + Post-Workout Protein quick button (`+ Protein Boost` when a window is in cooldown!).
- **Interaction:** Tap any stat card → `W2 Stat Detail`. Long-press or tap quick-action pill → start workout directly (`W3`).

#### `W2`: Watch Stat Detail & Quick Start
- Large centered `84 pt` `OverloadRingView` showing exact percentage toward next level (e.g., `66% → Level 4/4`) and today's target remaining (e.g., `+18% needed to lock in`).
- Window status card: exact remaining time if Open (e.g., `Window closes in 31h 12m`), or estimated unlock time if Resting (e.g., `Recovery active · Log protein or sleep to unlock sooner`).
- Primary CTA button (tinted to stat color):
  - Strength: `Start Strength Session` (or `Log Quick Sets`)
  - Cardio: `Start Cardio` (picks from Running, Cycling, Treadmill, Swimming, Rowing, Boxing, Kayaking)
  - Focus: `Start Mindful / Focus` (5 / 10 / 15 min guided breath/focus timer or Yoga/Mobility)
- Secondary info row: Current **Progressive Overload Target** for this level (e.g., *"Level 3 Target: 35 min moderate-hard or 14,000 lb volume / Beat last session"*).

#### `W3`: Watch Live Active Workout HUD (`HKWorkoutSession`)
A 3-page horizontal `TabView` matching native watchOS workout ergonomics:
- **Page 1 (Center — Primary Live Ring HUD):**
  - Hero `OverloadRingView` filling **live** in real time as you move/log sets, with the **white target tick** prominently glowing ahead so you see *exactly* how close you are to locking in today's window!
  - Below ring: Elapsed Time (`24:18`), Live Heart Rate (`148 BPM` + Zone badge `Z3`), Active Calories (`242 kcal`).
  - **Cardio Tempo Zone Arc (for Treadmill / Cycle / Run):** Optional sleek outer pink/mint target-zone band around the dial (directly honoring the GTA VI treadmill/bike pink-zone pacing gauge — mapped to real-world **Target Heart Rate Zone 2–4** instead of button mashing!).
  - **Strength Quick-Set Counter:** `+ Set` pill button + Digital Crown weight/rep adjuster (`185 lb × 8`) so lifters can log sets effortlessly without pulling out their phone, immediately jumping the Strength ring forward with a `.click` haptic!
- **Page 2 (Left — Controls):** `Pause / Resume`, `End & Lock In`, `Water Lock` (auto-enabled for Swimming/Kayaking), `Segment / Lap`.
- **Page 3 (Right — Now Playing):** Native `NowPlayingView()` for workout music/podcasts.

#### `W4`: Post-Workout Summary & Lock-In Sheet
- Shown automatically when ending a workout (or when a workout synced from Apple's native Workout app completes in the background!):
  - **Case A — Crossed White Tick (`>= 100%` of daily cap):**
    - Animated ring lock-in → turns crisp white; headline `Workout Complete` (+ `Reached Level X/4!` celebration banner if leveled up).
    - Shows Overload evaluation badge (e.g., `Progressive Overload +15% PR Bonus!` or `Light Load — 65% Credit`).
    - One-tap CTA: **`Log Protein (+25% Faster Recovery)`** (writes optional `dietaryProtein` or logs quick check-in, immediately firing `"Recovery time reduced"` toast).
  - **Case B — Stopped Early (`< 100%` of daily cap):**
    - Amber warning ring still in accent color; headline: `Workout Incomplete` · subtitle: `Finish +12% more before window closes to lock in your gains.`

---

### B. iPhone Companion App (iOS 18+ SwiftUI)

#### `P1`: Main Dashboard (Tab 1 — `Overview`)
Faithfully echoes the exact vertical rhythm, calm dark cards, and scannable hierarchy of the *GTA VI* phone app, modernized for native iOS:
- **Top Profile Header:** Bold user display name (left), colored Readiness status (`Healthy`, `Well Rested`, `Low Sleep`, `Needs Fuel`, or `Freeze Active`) underneath, circular user avatar on the right (tappable for Profile/Freeze settings).
- **Section `Fitness`:**
  - `Strength Workout` card (`Level X/4`, 360° ring + Heart, nested `Workout window` countdown bar or `Workout complete. Rest and recover.` banner).
  - `Cardio Workout` card (`Level X/4`, 360° ring + Lightning, nested `Workout window` or `Rest and recover.` banner).
  - `Focus` card (`Level X/4`, 360° ring + Eye).
- **Section `Body & Readiness`** *(opt-in configurable in Settings)*:
  - **Readiness & Sleep Card:** Last night's HealthKit sleep duration & quality (`Well Rested · 7h 45m`), Resting HR / HRV trend pill, and Protein Recovery status (`Protein logged — cooldown reduced`).
  - **Physique & Energy Card (Opt-in):** Clean non-judgmental HealthKit summary — Lean/Active trend (`Weight`, `Body Fat %` only if user enables Apple Health body metrics) + `Energy Balance` (`Maintenance` / `Active Surplus` / `Active Deficit` from HealthKit Active+Basal Energy vs. Dietary Energy if tracked).

#### `P2`: Stat Detail & Rulebook Sheet (Tap any Card on `P1`)
- Hero animated `OverloadRingView` (`120 pt`) + Level progress bar (`Level 2/4 · 66% → Level 3`).
- **Window Timeline Card:** Exact open/close timestamps, active countdown bar, cooldown reduction log (`-5h from post-workout protein`, `Unlocked on morning wake`), and `"How it works"` concise rulebook copy modeled on the in-game detail cards.
- **Progressive Overload Meter:** Visual comparison of your **Current Level Benchmark** vs. your **Last 3 Sessions** (e.g., *"Strength Lv 3 Benchmark: 12,500 lb session tonnage or 40 min weighted training. Lifting above benchmark earns full 33% in fewer sets."*).
- **Recent Sessions List:** Every HealthKit-imported or Watch-logged workout contributing to this stat, with XP awarded and overload multiplier.

#### `P3`: Activities & Logbook (Tab 2 — `Log`)
- **Auto-Sync Feed:** Automatically ingests workouts recorded in Apple's built-in Watch Workout app, Strava, Hevy, Strong, Peloton, etc. via `HKObserverQuery` — users don't *have* to abandon their favorite logger to play Overload Watch!
- **Manual Quick-Log / Exercise Picker:** Fast strength set logger (16 classic movements: Bench Press, Deadlift, Squat, Leg Press, Leg Extension, Hip Thrust, Chest Fly, Cable Crossover, Lat Pulldown, Shoulder Press, Dumbbell Curl, EZ Bar Curl, Kettlebell Swing, Dip, Pull-Up, Sled/Tire Flip) with auto-suggested progressive overload target weights based on previous session!
- **Quick Recovery Actions:** 1-tap `Log Post-Workout Protein (25g+)` and `Log Hydration / Meal`.

#### `P4`: Challenges & Milestones (Tab 3 — `Challenges`)
10 original **Overload Challenges** honoring *GTA VI*'s 10 Fitness Challenges, translated cleanly for real-world HealthKit tracking:

| # | Challenge Name | Real-World Condition | Reward (Original App Cosmetics) |
| --- | --- | --- | --- |
| 1 | **First Membership** | Complete your first Strength or Cardio workout window | Unlocks `Midnight Charcoal` Watch face accent |
| 2 | **5-Mile Stride** | Cover 5 miles on foot (run/walk/hike) in a single day | Badge + `+10%` Focus XP bonus |
| 3 | **Metric Cyclist** | Cycle 15 miles (24 km) in a single day | Badge |
| 4 | **Open Water** | Swim 1,500 m (or 1 mile) in a single day *(scaled safely from GTA's 3-mile arcade swim)* | Badge |
| 5 | **Full Circuit** | Log 5 distinct movement patterns (Push, Pull, Legs, Core/Carry, Cardio) in one week | Badge |
| 6 | **Iron Regime** | Hold Strength at Level 4 for 14 consecutive real-world days | Unlocks **Peak Tier (Level 5)** eligibility for Strength |
| 7 | **Engine Regime** | Hold Cardio at Level 4 for 14 consecutive real-world days | Unlocks **Peak Tier (Level 5)** eligibility for Cardio |
| 8 | **Sub-60 10K / Speed Trial** | Complete a 5K under personal target pace (auto-calibrated to user's baseline) | Badge |
| 9 | **Zen Consistency** | Complete 10 Mindful / Focus sessions across 10 different days | Unlocks `Ultraviolet` theme accent |
| 10 | **Centurion** | Complete 100 total locked-in workout windows | Unlocks `Gold Peak` ring highlight skin |

#### `P5`: Settings & Permissions (Tab 4 — `Settings`)
- HealthKit permission checklist (Workouts, Heart Rate, Active Energy, Sleep, Mindful Minutes, Optional Body Mass / Dietary Protein).
- **Rest / Injury Freeze Toggle** (pauses open window decay without losing levels).
- **Workout Window Calibration** (Standard `48h open / 20h cooldown`, Relaxed `72h open / 20h cooldown`, or Hardcore `36h open / 16h cooldown`).
- **Notifications Preferences** (Window Open, Window Closing Soon [8h left], Workout Complete, Recovery Boosted).
- **V2 Hook — Training Partner Mode:** Placeholder/opt-in CloudKit share invite to pair with one real-world workout buddy (mirrors Jason & Lucia's shared gym accountability!).

---

## 5. Data Model (SwiftData + App Group + WatchConnectivity)

All state is stored locally in an App Group **SwiftData** container (`group.com.overloadwatch.shared`) so the iOS app, watchOS app, WidgetKit extensions, and Live Activities share a single source of truth, synced between iPhone and Watch via `WCSession` (`updateApplicationContext` + `transferUserInfo`).

```swift
import Foundation
import SwiftData

enum FitnessStatKind: String, Codable, CaseIterable {
    case strength   // Pink / Heart -> Max Health fantasy -> Strength & Tonnage
    case cardio     // Mint / Bolt  -> Max Stamina fantasy -> Endurance & HR Zones
    case focus      // Violet / Eye -> Combat Focus fantasy -> Mindfulness & Skill
}

enum WindowPhase: String, Codable {
    case unstartedBase      // Level 1, 0% XP — no countdown bar yet
    case open               // Window active, 0% session XP logged
    case inProgress         // Window active, 0% < sessionXP < 33.34%
    case completedCooldown  // Session locked in; ring turns crisp white; resting
}

enum WindowCadencePreset: String, Codable {
    case standard   // 48h open window, 20h cooldown (12h floor)
    case relaxed    // 72h open window, 20h cooldown (12h floor)
    case hardcore   // 36h open window, 16h cooldown (12h floor)
}

@Model
final class UserProfile {
    @Attribute(.unique) var id: UUID
    var displayName: String
    var cadencePreset: WindowCadencePreset
    var showBodyMetricsCard: Bool          // Opt-in, default false
    var freezeActiveUntil: Date?           // Rest/Injury Freeze pause
    var totalCompletedWindows: Int         // Tracks Centurion (100) challenge
    var createdAt: Date
}

@Model
final class StatState {
    @Attribute(.unique) var kindRaw: String // FitnessStatKind.rawValue
    var level: Int                          // 1...4 (or 5 when Peak unlocked)
    var maxLevelUnlocked: Int               // 4 default, 5 after Regime challenge
    var lockedLevelProgress: Double         // 0.0..<1.0 (persisted banked progress in current level)
    var currentSessionProgress: Double      // 0.0...0.3334 (unbanked progress inside active window)
    var phase: WindowPhase
    var windowOpenedAt: Date?
    var windowExpiresAt: Date?
    var cooldownStartedAt: Date?
    var cooldownEndsAt: Date?
    var proteinBoostAppliedThisCooldown: Bool
    var consecutiveMissedWindows: Int       // 0, 1 (warning), 2 (decay step)
    var consecutiveDaysAtMaxLevel: Int      // Tracks 14-day Regime challenges
    var lastUpdatedAt: Date
}

@Model
final class WorkoutSessionRecord {
    @Attribute(.unique) var id: UUID
    var healthKitWorkoutUUID: UUID?         // Deduplication key for HKWorkout imports
    var statKind: FitnessStatKind
    var activityTypeRaw: UInt               // HKWorkoutActivityType.rawValue
    var startedAt: Date
    var endedAt: Date
    var durationSeconds: TimeInterval
    var activeEnergyKcal: Double
    var averageHeartRateBPM: Double?
    var distanceMeters: Double?
    var totalVolumeKg: Double?              // Optional strength tonnage (sets × reps × load)
    var rawSessionXP: Double                // Before cap
    var appliedProgressDelta: Double        // Actual delta added to ring (0.0...0.3334)
    var overloadMultiplier: Double          // 0.35...1.25
    var readinessMultiplier: Double         // 0.85...1.10
    var lockedInWindow: Bool                // True if this session crossed the white tick
}

@Model
final class OverloadBenchmark {
    @Attribute(.unique) var id: UUID
    var statKind: FitnessStatKind
    var exerciseKey: String?                // e.g. "bench_press" or nil for aggregate stat
    var rollingBaselineScore: Double        // Exponential moving average of last 5 sessions
    var personalBestScore: Double
    var lastEvaluatedAt: Date
}

@Model
final class RecoveryEvent {
    @Attribute(.unique) var id: UUID
    var kind: String                        // "protein_intake" | "sleep_completed" | "hydration"
    var timestamp: Date
    var proteinGrams: Double?
    var sleepDurationSeconds: TimeInterval?
    var cooldownReductionSeconds: TimeInterval
}

@Model
final class ChallengeState {
    @Attribute(.unique) var challengeID: String
    var title: String
    var progress: Double                    // 0.0...1.0
    var isCompleted: Bool
    var completedAt: Date?
}
```

---

## 6. XP, Leveling, Progressive Overload & Decay Formulas

### 6.1 Core Progression Constants
- **Level Cap:** `1 → 4` standard (`5` Peak unlocked via 14-day Regime challenge).
- **Daily Window Cap (`DAILY_CAP`):** `1 / 3 = 0.3334` (33.34% of a level per window).
- **Windows per Level:** **3 completed workout windows** = `100%` → `+1 Level` (mirrors *GTA VI*'s 3 × 33% = 1 level rule!).
- **Single Exercise / Activity Contribution:** Roughly `11.1%` per solid strength movement or ~10–15 min target-zone cardio block so **3 exercises / ~30–40 min of focused training** closes the daily ring cleanly.

### 6.2 Session Ring Credit Formula (Strength & Cardio)

For any session `S` inside an active `OPEN` or `IN_PROGRESS` window:

\[
\text{EffortScore}(S) = \begin{cases}
\text{StrengthEffort}(S) & \text{if Strength} \\
\text{CardioEffort}(S) & \text{if Cardio}
\end{cases}
\]

#### Strength Effort Score (supports BOTH HealthKit-only Watch workouts AND set-logged sessions)
- **If sets/reps/weights are logged:**
  - Compute normalized volume load: `V = Σ (sets × reps × weightKg)` (bodyweight exercises use `0.65 × userBodyMassKg`).
  - Also credit movement variety: each distinct exercise (up to 3) adds `+0.111` base credit scaled by `OverloadMultiplier` — mirroring *GTA VI*'s "3 distinct exercises = full ring" rule!
- **If imported automatically from Apple Health (no manual sets logged):**
  - `BaseCredit = clamp(durationMin / TargetMinutes(level), 0.0, 1.0) × 0.3334`, weighted by average HR elevation above resting HR (`HRIntensityFactor ∈ [0.75, 1.15]`).
  - `TargetMinutes(level)`: Level 1 = `20 min`, Level 2 = `25 min`, Level 3 = `30 min`, Level 4 = `35 min`, Level 5 = `40 min`.

#### Cardio Effort Score (Zone-Weighted Endurance)
- Uses **Heart Rate Reserve (Karvonen) Zones** (Zones 1–5) from HealthKit HR samples when available, falling back to active calories / duration:
  \[
  \text{ZoneMinutes}(S) = 0.4 \cdot m_{Z1} + 1.0 \cdot m_{Z2} + 1.4 \cdot m_{Z3} + 1.8 \cdot m_{Z4} + 2.0 \cdot m_{Z5}
  \]
- `TargetZoneMinutes(level)`: Level 1 = `20`, Level 2 = `28`, Level 3 = `36`, Level 4 = `45`, Level 5 = `55`.
- `BaseCredit = clamp(ZoneMinutes(S) / TargetZoneMinutes(level), 0.0, 1.0) × 0.3334`.

#### Progressive Overload & Diminishing Returns Multiplier (`M_overload`)
Directly mirrors *GTA VI*'s diminishing returns on low-tier weights and faster completion on heavier tiers:
- Let `B` = user's rolling 5-session baseline score (`OverloadBenchmark.rollingBaselineScore`) for that stat (or per-exercise Epley 1RM `weight × (1 + reps/30)` for logged lifts).
- Let `R = SessionScore / max(B, LevelFloor(level))`:
  - **Progressive Overload / PR (`R >= 1.05`):** `M_overload = clamp(1.0 + (R - 1.0) × 0.5, 1.05, 1.25)` — closes the ring up to **25% faster** (fewer sets/minutes needed, rewarding real strength/fitness growth!).
  - **Maintenance Band (`0.85 <= R < 1.05`):** `M_overload = 1.00` — full standard credit.
  - **Under-Load / Diminishing Returns (`R < 0.85`):** `M_overload = clamp(0.35 + (R / 0.85) × 0.65, 0.35, 0.99)` — repeating beginner-tier effort at Level 3–4 gives only ~35–75% credit, nudging gradual progression without ever giving zero credit!

#### Readiness Modifier (`M_readiness`)
Mirrors *GTA VI*'s sleep & nutrition feedback while staying supportive:
- **Sleep (HealthKit `sleepAnalysis`, last 24h):**
  - `>= 7.0h`: `1.05` (`Well Rested`)
  - `5.5h – 6.9h`: `1.00` (`Normal`)
  - `< 5.5h`: `0.90` (`Tired` — gentle reminder, never harsh)
- **Fuel / Nutrition (optional HealthKit `dietaryProtein` or pre-workout check-in):**
  - Logged meal/fuel within 4h or no deficit flag: `1.00` (if `>= 7h` sleep AND fueled: capped at `1.10` total).
- **Final Applied Delta:**
  \[
  \Delta = \min\big(\text{DAILY\_CAP} - \text{currentSessionProgress},\; \text{BaseCredit} \times M_{\text{overload}} \times M_{\text{readiness}}\big)
  \]

#### Worked Example
> Maya is **Strength Level 2/4** with `lockedLevelProgress = 0.3334` (1 of 3 windows done; ring filled 12→4 o'clock, translucent band 4→8 o'clock, white tick at 8 o'clock).  
> Her Strength window is `OPEN`. She got `7.5h` sleep (`M_readiness = 1.05`) and hits a 3-exercise lifting session on her Apple Watch (Squats, Bench, Rows) beating her rolling volume baseline by `+10%` (`R = 1.10 → M_overload = 1.05`).  
> - Exercise 1 (Squats): `+11.1% × 1.05 × 1.05 = +12.2%` → ring advances to `45.5%`  
> - Exercise 2 (Bench): `+12.2%` → ring advances to `57.7%`  
> - Exercise 3 (Rows): `+12.2%` → hits `66.68%` cap (`currentSessionProgress == 0.3334`), **crossing the white tick at 8 o'clock!**  
> - Watch plays `.success` haptic, ring locks in (`lockedLevelProgress = 0.6668`, `currentSessionProgress = 0`), arc turns **crisp white**, sub-card switches to `Workout complete. Rest and recover.`, and 20h cooldown starts. She taps `Log Protein` (28g shake), cutting 5h off cooldown → next window opens in 15h (tomorrow morning upon waking)!

### 6.3 Focus XP Formula (No Window, Permanent, No Decay)
- Focus requires **100 Focus XP per Level** (`Level 1 → 2 → 3 → 4 → 5`).
- No daily lock-in requirement, no countdown window, and **0% decay**:
  - Mindful Minutes / Meditation (`HKCategoryTypeIdentifier.mindfulSession`): **`+1.2 XP / min`** (a 10-min meditation = **`+12%`**, exact match to GTA VI's 12% meditation gain!).
  - Yoga / Mind & Body / Cooldown / Tai Chi (`HKWorkoutActivityType`): **`+0.4 XP / min`** (capped at `+15 XP / session`).
  - Concentration / Skill Sports (Golf, Archery, Bowling, Climbing, Fencing, Table Tennis, Martial Arts, Fishing): **`+0.35 XP / min`** (e.g., 30 min = `+10.5%`, matching GTA VI's mini-golf/pool/fishing yields!).
  - Optional Focus Block Timer (in-app Pomodoro / deep focus): **`+4 XP`** per completed 25-min block (max 3/day to prevent gaming).

### 6.4 Decay Rules
- Only applies to **Strength** and **Cardio** when `freezeActiveUntil == nil` (or expired) AND `level > 1 || lockedLevelProgress > 0`.
- **Unfinished Session on Window Expiry:** Any unbanked `currentSessionProgress < 0.3334` is cleared (`Workout Incomplete — Gains lost`).
- **Missed Window #1 (`consecutiveMissedWindows == 1`):** No level drop yet! Fires gentle warning notification (`"Missed Strength window — hit the next one to keep your level"`), immediately opens a fresh 48h window.
- **Missed Window #2 (`consecutiveMissedWindows >= 2`, i.e., ~4 days inactive — matching GTA VI's ~4-day threshold!):**
  - Deducts `0.3334` (one window step) from `lockedLevelProgress`.
  - If `lockedLevelProgress < 0`: drops `level -= 1` (minimum `Level 1`) and sets `lockedLevelProgress = 0.6666`, firing `"Strength Workout — You lost a level"`.

---

## 7. Workout Window State Machine & Timing Rules

```
                   (First workout or window scheduled)
  [UNSTARTED_BASE] ───────────────────────────────────────► [OPEN]
   (Lv 1, 0% XP;                                             │  ▲
    no countdown bar)                                        │  │
                                            Session logged   │  │ Cooldown ends
                                            (0 < Δ < 33.3%)  │  │ (20h default;
                                                             ▼  │  15h w/ protein;
                                                       [IN_PROGRESS]  min 12h + sleep)
                                                        │        │
                                      Crosses white tick│        │ Window timer hits 0
                                      (Δ == 33.34%)     │        │ without finishing
                                                        ▼        ▼
                                            [COMPLETED_COOLDOWN] [EXPIRED_DECAY]
                                             (Ring turns white;   (Clear unbanked XP;
                                              "Rest & recover")    missedWindows += 1;
                                                                   if >=2 -> -33.34%;
                                                                   re-open fresh window)
```

### Concrete Real-World Timing Parameters (Standard Preset)

| Parameter | Standard Default | Relaxed Preset | Hardcore Preset | Notes |
| --- | --- | --- | --- | --- |
| **Open Window Duration** | **48 hours** | 72 hours | 36 hours | Draining capsule progress bar maps `remaining / total` from `1.0 → 0.0` |
| **Closing Warning Threshold** | **8 hours left** | 12 hours left | 6 hours left | Triggers local notification: `"[Stat] Workout — Workout window closing..."` |
| **Base Recovery Cooldown** | **20 hours** | 20 hours | 16 hours | Allows comfortable daily training at roughly the same time next day |
| **Post-Workout Protein Boost** | **-25% (-5h → 15h)** | -25% (-5h) | -25% (-4h) | Triggered by `>= 20g` HealthKit `dietaryProtein` within 3h post-workout OR 1-tap `Log Protein` button (max 1× per cooldown) |
| **Sleep Wake Unlock** | **Unlocks on wake if `>= 7h` sleep AND `>= 12h` elapsed** | Same | Unlocks at `>= 6.5h` & `>= 10h` | Mirrors GTA VI's "sleep until morning opens window", while the **12h floor** prevents unhealthy overtraining |
| **Grace Period Before Decay** | **1 missed window (48h)** | 1 missed window (72h) | 0 missed windows | Level step drops on 2nd consecutive missed window (~96h / 4 days on Standard) |

---

## 8. HealthKit Mappings per Activity

Overload Watch requests read-only access to HealthKit data (plus write access for workouts started natively in Overload Watch).

### 8.1 Workout Activity Mappings (`HKWorkoutActivityType`)

| HealthKit Activity Type | Primary Stat | Secondary Credit | Overload Metric | GTA VI Equivalent |
| --- | --- | --- | --- | --- |
| `.traditionalStrengthTraining` | **Strength** (100%) | — | Tonnage (if logged) or Duration × HR | Bench, Squats, Deadlifts, Machines |
| `.functionalStrengthTraining` | **Strength** (100%) | Cardio (15% bonus if Avg HR ≥ Z3) | Tonnage / Duration × HR | Kettlebell Swings, Tire Flips, Pull-Ups, Dips |
| `.coreTraining` | **Strength** (100%) | — | Duration × HR | Bodyweight / Core |
| `.running` (outdoor & treadmill) | **Cardio** (100%) | — | HR Zone-Minutes & Pace | Running / Treadmill |
| `.cycling` (outdoor & indoor) | **Cardio** (100%) | — | HR Zone-Minutes & Speed/Power | Cycling / Stationary Cycle |
| `.swimming` (pool & open water) | **Cardio** (100%) | — | HR Zone-Minutes & Distance/SWOLF | Swimming |
| `.paddleSports` | **Cardio** (100%) | Strength (20% bonus) | HR Zone-Minutes & Distance | Kayaking |
| `.rowing` | **Cardio** (80%) | Strength (20%) | HR Zone-Minutes & Distance/Watts | Cardio + Back Strength |
| `.boxing` / `.kickboxing` | **Cardio** (85%) | Strength (15%) | HR Zone-Minutes & Active Kcal | Punching Bag (Heavy Bag) |
| `.highIntensityIntervalTraining` | **Cardio** (70%) | Strength (30%) | HR Zone-Minutes & Active Kcal | Circuit Training |
| `.stairClimbing` / `.elliptical` / `.jumpRope` | **Cardio** (100%) | — | HR Zone-Minutes | Gym Cardio |
| `.walking` / `.hiking` | **Cardio** (100% — slower rate: 0.6× zone weight, rewards sustained brisk pace/elevation) | — | Zone-Minutes & Distance | `Foot Travel` / Outdoor Walking |
| `.yoga` / `.mindAndBody` / `.pilates` / `.flexibility` / `.taiChi` | **Focus** (100%) | — | Duration (min) | Meditation / Mobility |
| `.golf` / `.archery` / `.bowling` / `.climbing` / `.martialArts` / `.fishing` / `.tableTennis` | **Focus** (80%) | Cardio (20% if active) | Duration (min) | Golf, Shooting Range, Fishing, Pool |
| `.basketball` / `.tennis` / `.soccer` / `.pickleball` | **Cardio** (70%) | **Focus** (30%) | HR Zone-Minutes + Duration | Basketball & Court Sports |

### 8.2 Biometric & Wellbeing HealthKit Types

| HealthKit Identifier | Access | Purpose in Overload Watch |
| --- | --- | --- |
| `HKObjectType.workoutType()` | Read + Write | Auto-import third-party/Apple Workouts; save Overload Watch sessions |
| `HKQuantityType(.heartRate)` | Read | Live HR & Zone 1–5 calculation during Cardio & Strength sessions |
| `HKQuantityType(.restingHeartRate)` | Read | Karvonen Heart Rate Reserve calculation & Recovery Readiness |
| `HKQuantityType(.activeEnergyBurned)` | Read + Write | Fallback effort metric & Energy Balance card |
| `HKQuantityType(.basalEnergyBurned)` | Read | Maintenance baseline for opt-in Energy Balance |
| `HKQuantityType(.distanceWalkingRunning)` / `.distanceCycling` / `.distanceSwimming` | Read | Challenge tracking (`5-Mile Stride`, `Metric Cyclist`, `Open Water`) |
| `HKQuantityType(.vo2Max)` | Read | Long-term Cardio benchmark calibration (optional display on Cardio detail) |
| `HKCategoryType(.sleepAnalysis)` | Read | `Well Rested` vs `Low Sleep` header status, Readiness modifier, morning wake window unlock |
| `HKCategoryType(.mindfulSession)` | Read + Write | Primary Focus XP source (`+1.2 XP/min`) |
| `HKQuantityType(.dietaryProtein)` | Read + Write | Auto-detects `>= 20g` post-workout protein to trigger `-25%` cooldown reduction! |
| `HKQuantityType(.bodyMass)` & `.bodyFatPercentage` | Read *(Opt-in only)* | Powers opt-in `Body & Readiness` section on iPhone |

---

## 9. watchOS Complications, Smart Stack & iOS Widgets / Live Activities

Built with **WidgetKit** + **ActivityKit**, refreshed immediately via `WidgetCenter.shared.reloadAllTimelines()` on workout lock-in, window open, and protein boost.

### 9.1 watchOS Complications (`WidgetFamily`)
1. **`accessoryCircular` (Signature Complication — Configurable: Strength, Cardio, or Focus):**
   - Renders the exact **`OverloadRingView`** (360° ring + translucent target band + **white radial tick** + center Heart/Lightning/Eye glyph, turning crisp white during cooldown!).
   - Gives instant wrist-glance feedback of whether today's ring is open or closed.
2. **`accessoryCorner`:**
   - Curved corner gauge showing the active **Workout Window countdown bar** (draining right-to-left) with stat icon & level badge (`L3`).
3. **`accessoryRectangular` (Hero Multi-Stat Complication):**
   - Top row: All **three mini Overload rings** side-by-side (Strength `L3`, Cardio `L2`, Focus `L3`).
   - Bottom row: The **most urgent open Workout Window bar** (hourglass + capsule countdown bar, e.g., `Strength · 11h left`), or `All windows complete · Rest`.
4. **`accessoryInline`:**
   - Single glanceable text line: `♥ L3 Window 18h · ⚡ L2 Done` (or `♥ L3 Window Closing!`).
5. **watchOS Smart Stack Widget:**
   - Matches `accessoryRectangular` with richer dark-tinted sub-card styling and Smart Stack `RelevanceConfiguration` boost whenever a workout window has `< 8 hours` remaining or just opened!

### 9.2 iOS Home Screen, Lock Screen & Live Activities
- **iOS Home Screen Small (`systemSmall`):** Compact 3-ring overview + header Readiness status (`Healthy`).
- **iOS Home Screen Medium (`systemMedium`):** Mirrors the top two cards of the in-game phone UI (`Strength Workout` + `Cardio Workout` with live rings and nested `Workout window` / `Rest and recover.` bars!).
- **iOS Lock Screen (`accessoryCircular` & `accessoryRectangular`):** Reuses the watchOS ring & window countdown views natively.
- **Dynamic Island & Lock Screen Live Activity (`ActivityKit`):**
  - **Active Workout Mode:** Compact leading = live stat ring filling toward white tick; compact trailing = live HR BPM or `% to lock-in`; expanded view = full ring + elapsed timer + overload progress bar.
  - **Window Closing Soon Mode (opt-in):** Subtle countdown pill in the final 4 hours before a workout window expires so users never accidentally lose a streak.

---

## 10. V1 Technical Architecture & Implementation Scope

### 10.1 Target Structure (Xcode Project)
- `OverloadApp` — iOS 18+ SwiftUI companion app
- `OverloadWatch Watch App` — watchOS 11+ standalone SwiftUI app (`WKRunsIndependentlyOfCompanionApp = true`)
- `OverloadCore` (local Swift Package) — Shared `SwiftData` models, deterministic `ProgressionEngine` (XP, Overload, Window State Machine, Decay), `HealthKitMapper`, and `OverloadRingView` SwiftUI component (100% unit-testable!)
- `OverloadWidgetsExtension` — Shared WidgetKit complications, Smart Stack widgets, iOS Home/Lock widgets, and `ActivityKit` Live Activities

### 10.2 Privacy & Offline-First Guarantee
- **100% On-Device Processing:** Zero backend servers, zero third-party analytics SDKs, zero mandatory accounts.
- **Background Sync Reliability:** Uses `HKObserverQuery` + `enableBackgroundDelivery(for:frequency:.immediate)` on iOS and watchOS so workouts recorded in Apple's native Workout app automatically fill Overload rings and fire completion notifications within minutes.
- **Deterministic Engine:** All window transitions, XP math, and decay checks run through a pure `ProgressionEngine.evaluate(at: Date, ...)` function taking an injectable clock — making time-travel unit tests across 48h windows, 20h cooldowns, sleep unlocks, and 4-day decay trivial and rock-solid.

### 10.3 V1 Scope vs. V2 Backlog
- **In Scope for V1:**
  - Full 3-ring system (`Strength`, `Cardio`, `Focus`) with all 4 visual states & crisp white target tick
  - Independent Strength & Cardio Workout Windows (open countdown, lock-in rule, cooldown, protein boost, sleep wake unlock, decay + Rest/Injury Freeze)
  - Standalone watchOS app (`W1`–`W4`) with `HKWorkoutSession` live ring HUD, HR zone tempo arc, quick set logger, and haptics
  - iPhone companion app (`P1`–`P5`) with HealthKit auto-import, progressive overload benchmarks, opt-in Body & Readiness cards, and 10 Overload Challenges
  - watchOS Complications (`Circular`, `Corner`, `Rectangular`, `Inline`, Smart Stack) + iOS Widgets + Live Activities
- **Deferred to V2:**
  - **Partner / Duo Mode** (CloudKit/SharePlay 2-for-1 shared gym sessions & accountability streaks inspired by Jason & Lucia)
  - Custom gym equipment routines & plate calculator
  - Apple Watch Ultra Action Button shortcut ("Start Open Window Workout")
  - Optional Siri / App Intents (`"Hey Siri, how long is my Strength window?"` / `"Log post-workout protein"`)
