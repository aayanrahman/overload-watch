# Overload Sound & Haptic Design — GTA VI Fitness Audio Research & Scaffolding

> **Project:** `aayanrahman/overload-watch`  
> **Date:** December 16, 2026  
> **IP & Audio Policy:** Zero Rockstar Games audio files, samples, or recordings are downloaded, embedded, or copied anywhere in this repository. All 10 WAV assets in `Apps/Shared/Resources/Sounds/` are synthesized from scratch with Python's standard library (`scripts/generate-sounds.py`).

### Evidence Legend
- **`[Confirmed]`** — Directly verified in retail PS5/Xbox Series X|S captures, official Sony/Rockstar PlayStation Blog posts, or public text/metadata catalogs of retail builds (`six.mics.dev/sounds`, `ragetools/vi-data`, `docs/RESEARCH.md`).
- **`[Reported]`** — Consistently described by hands-on press guides or community previews, without an official Rockstar technical spec.
- **`[Inferred]`** — Design inference drawn from Rockstar's HUD/phone audio conventions across *GTA V*, *Red Dead Redemption 2*, and *GTA VI* captures, adapted for Apple Watch speakers and `WKHapticType`.

---

## 1. How *GTA VI*'s Fitness App Uses Sound & Haptics

### 1.1 Confirmed System & Hardware Architecture
- **Soundset organization (`[Confirmed]`):** Retail build metadata (`audio.rpf` cataloged at [GTA VI Explorer](https://six.mics.dev/sounds) and [ragetools/vi-data](https://github.com/ragetools/vi-data)) confirms *GTA VI* organizes interface audio into named soundsets (such as `PHONE_APP_SOUNDSET` and HUD/menu banks) containing 266+ short interface cues (longest ≤ 10 s), mixing recorded cues with live-synthesized phone tones. Some UI cues layer multiple recordings or pick from a small variation pool.
- **DualSense Adaptive Triggers during workouts (`[Confirmed]`):** Sony & Rockstar's PlayStation Blog and hands-on press ([Atlas of Vice](https://atlasofvice.com/news/gta-6-dualsense-triggers-haptics-ps5), [GameStar](https://www.gamestar.de/artikel/gta-6-ps5-oder-xbox-adaptive-trigger,3463311.html), [VGC](https://www.videogameschronicle.com/news/new-gta-6-trailer-showcases-ps5-exclusive-dualsense-features/)) confirm that `L2`/`R2` triggers push back with progressive weight-scaled tension during gym sets; finding and holding the tension point is tactilely signaled in the player's fingers, while dropping the bar too fast increases stamina drain on the next rep.
- **DualSense Haptics & Controller Speaker (`[Reported]`):** Hands-on PS5 coverage ([Free Roam FYI](https://freeroam.fyi/guides/gta-vi-dualsense-guide-haptic-feedback-adaptive-triggers-ps5), [Atlas of Vice](https://atlasofvice.com/news/gta-6-dualsense-triggers-haptics-ps5)) reports that phone notifications buzz through the DualSense haptic motors so players feel them as or just before the card appears, and phone rings plus key interaction cues route through the controller speaker rather than competing with the TV mix.
- **3-Cycle Ring Structure & HUD Toast Triggers (`[Confirmed]`):** Verified across retail captures ([Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [GTA6Activities](https://www.gta6activities.com/stats), [GitM](https://gitm.gg/guides/gta-6-workout/)):
  - Each Strength and Cardio level is a **360° circular ring split into three 120° (33.3%) workout cycles**.
  - Inside a single cycle, each completed exercise adds **~11%** (3 distinct exercises fill the 33.3% slice and cross the **crisp white radial tick**).
  - Crossing the white tick pops the bottom-right `Workout Complete` toast, turns the earned arc **solid crisp white**, and switches the app sub-card to `Workout complete. Rest and recover.` Press guides ([GTA6 Daily](https://www.gta6daily.net/news/gta-6-how-to-increase-strength-cardio-focus-fast)) specifically note listening for the *"Workout Complete chime"* when clearing the white line (`[Reported]`).
  - Completing the **third cycle (100% / 360°)** closes the full ring and replaces the rest line with `Workout Complete` + `Reached level X/4!` (`[Confirmed]`).
  - Focus has no workout window or decay; permanent gains accumulate smoothly toward 100% (`[Confirmed]`).

### 1.2 What Remains Unconfirmed in Public Sources
- Neither Rockstar nor public press teardowns have published isolated waveform measurements, exact musical pitches, millisecond animation offsets, or the exact internal soundset entry names for Fitness ring-fill vs. ring-close vs. level-up cues (`[Confirmed]` gap, also noted in `docs/RESEARCH.md` §11.7). Everything below regarding tonal character, harmonic escalation, and millisecond choreography is explicitly **`[Inferred]`** for Overload's original watchOS implementation.

---

## 2. Audio Scaffolding: How the Ring Loop Escalates (`[Inferred]` → Overload Spec)

A three-cycle ring needs **four distinct rungs of positive feedback** so the user can tell *by ear and wrist alone* — without staring at the watch face — whether they just logged one set, finished today's 1/3 cycle, closed the entire 360° ring, or leveled up.

1. **Rung 1 — Micro Progress (`progressTick`):** A single tiny, high glass tap (`~170 ms`, `2349 Hz`). Confirms a set or cardio increment registered without pulling attention away from training.
2. **Rung 2 — Mid-Session White-Tick Lock-In (`windowLockedIn`):** When a live set crosses the white radial tick mid-session, a bright simultaneous glassy strike (`C7 + E7 + G7`, `~440 ms`) confirms today's 33.3% slice is safely banked.
3. **Rung 3 — Session / Cycle Complete (`sessionComplete`):** When a workout session ends (tapping End on a Strength session, or Apple Health auto-crediting a Cardio run) and completes one third (120°) of the ring, a crisp **rising 3-note glassy ting cadence** (`A6 → D7 → F#7`, `~400 ms`) with a clean `.success` + soft `.click` haptic resolves the cycle ("1/3 banked — rest and recover").
4. **Rung 4 — Full Ring Close (`ringClosed` — Biggest Payoff):** When the **third workout cycle completes the full 360° ring (100%)**, Overload plays its richest, most rewarding cue: a **layered 4-note rising glassy ting chord** (`C7 → E7 → G7 → C8`, `~580 ms`) with an airy harmonic shimmer tail and a strong two-beat haptic (`.success` → `+160 ms` `.notification`). It is unmistakably larger and brighter than `windowLockedIn` or `sessionComplete`.
5. **Rung 5 — Sequenced Level Up (`levelUp`):** Closing the full ring also advances the stat level (`Level 1/4 → Level 2/4`). **Never play `ringClosed` and `levelUp` at `t = 0` together** — stacking two bright high-register glass chords simultaneously smears their inharmonic partials into harsh metallic mush on a small Apple Watch speaker. Instead, Overload **sequences them**: `ringClosed` blooms at `t = 0.00 s`, its shimmer tail settles, and `levelUp` (`A6 → C#7 → E7` rising arpeggio + `.success` → `.directionUp` haptic) lands at **`t = +0.56 s`**.

---

## 3. Timing & Order Against Visual Animation (`[Inferred]` → Overload Choreography)

| Moment | Haptic Timing | Audio Timing | Visual Animation | Why This Order |
| --- | --- | --- | --- | --- |
| **Window opens** | `t = 0.00 s` (`.notification`) | `t = 0.00 s` (`overload_window_open.wav`) | Card/sub-card expands with hourglass & target band | Mirrors DualSense buzz-with-toast; alerts the wrist before the eye looks down. |
| **Set / Cardio progress** | `t = 0.00 s` (`.click`) | `t = 0.00 s` (`overload_progress_tick.wav`) | Spring arc (`0.40 s`) advances clockwise into target band | Instant tactile confirmation at the start of the fill motion. |
| **White-tick lock-in (mid-session)** | `t = 0.00 s` (`.success`) | `t = 0.00 s` (`overload_window_lock_in.wav`) | Arc crosses white tick; stroke transitions to crisp white | Strike lands on threshold crossing; shimmer carries across the color-to-white transition. |
| **Session / Cycle complete (1/3 ring)** | `t = 0.00 s` (`.success`) → `+0.14 s` (`.click`) | `t = 0.00 s` (`overload_session_complete.wav`, `0.40 s`) | Summary settles; ring displays locked 1/3 or 2/3 white arc | Cadence resolves cleanly as the session ends and recovery state begins. |
| **Full ring close (3/3 cycles → 360°)** | `t = 0.00 s` (`.success`) → `+0.16 s` (`.notification`) | `t = 0.00 s` (`overload_ring_closed.wav`, `0.58 s`) | Ring completes 360° closure | Full 4-note chord + shimmer tail owns the first half-second cleanly. |
| **Level up after ring close** | `t = +0.56 s` (`.success`) → `+0.74 s` (`.directionUp`) | `t = +0.56 s` (`overload_level_up.wav`, `0.44 s`) | Level badge increments (`Level 1/4 → 2/4`) | Sequenced after `ringClosed` decays so the chord and arpeggio stay crystal-clear on the Watch speaker. |
| **Player level up after 1/3 session** | `t = +0.44 s` (`.success`) → `+0.62 s` (`.directionUp`) | `t = +0.44 s` (`overload_level_up.wav`) | Overall rank/level updates | Same anti-overlap rule when overall XP crosses a threshold on cycle 1 or 2. |

---

## 4. Event-to-Sound Mapping Table (*GTA VI* vs. Overload)

All Overload WAVs are `22,050 Hz` 16-bit mono PCM, pure-sine modal glass synthesis (`1.0–3.2 kHz` fundamentals, slightly inharmonic overtones, zero square/saw waves, soft-clipped and peak-normalized for Apple Watch speakers).

| Fitness Loop Moment | *GTA VI* Trigger & Evidence | *GTA VI* Haptic / Audio Notes | Overload `FeedbackEvent` | Overload WAV (`Apps/Shared/Resources/Sounds/`) | Duration & Character | Overload watchOS Haptic |
| --- | --- | --- | --- | --- | --- | --- |
| **Workout window opens** | Bottom-right toast `Workout window open!` (`[Confirmed]`) | Phone-style notification buzz + UI chime (`[Reported]`) | `.windowOpened` | `overload_window_open.wav` | `0.36 s` — Two-note rising `A6 → D7` ting-ting | `.notification` |
| **Window closing warning** | Bottom-right toast `Workout window closing...` (`[Confirmed]`) | Subtle alert tone (`[Inferred]`) | `.windowClosingWarning` | `overload_window_closing.wav` | `0.36 s` — Soft lower double ping `G6 → F6` | `.retry` |
| **Progress tick (set / cardio increment)** | `+1 rep`, `Strength Workout +11%`, `Cardio Workout +5%/+11%` (`[Confirmed]`) | Adaptive trigger tension per rep (`[Confirmed]`); subtle tick (`[Inferred]`) | `.progressTick` | `overload_progress_tick.wav` | `0.17 s` — Tiniest soft single `2349 Hz` glass tap | `.click` |
| **White-tick lock-in (mid-session)** | Ring arc crosses white radial tick (`[Confirmed]`) | `"Workout Complete"` chime (`[Reported]`) | `.windowLockedIn` | `overload_window_lock_in.wav` | `0.44 s` — Bright layered `C7 + E7 + G7` glass strike | `.success` |
| **Session / Cycle complete (1/3 ring)** | Workout ends; 1/3 cycle banked; ring turns white (`Workout complete. Rest and recover.`) (`[Confirmed]`) | Clean completion chime (`[Reported]` / `[Inferred]`) | `.sessionComplete` | `overload_session_complete.wav` | `0.40 s` — Satisfying rising 3-note cadence `A6 → D7 → F#7` | `.success` → `+0.14 s` `.click` |
| **Full ring close (3/3 cycles → 360°)** | 3rd workout cycle hits 100% / closes full ring (`[Confirmed]`) | Elevated completion payoff (`[Inferred]`) | `.ringClosed` | `overload_ring_closed.wav` | `0.58 s` — **Biggest payoff:** 4-note rising glass chord `C7 → E7 → G7 → C8` + airy shimmer tail | `.success` → `+0.16 s` `.notification` |
| **Level up** | `Reached level X/4!` replaces rest copy (`[Confirmed]`) | Distinct positive tier-up sting (`[Inferred]`) | `.levelUp` | `overload_level_up.wav` | `0.44 s` — Quick rising 3-note ting arpeggio `A6 → C#7 → E7` (sequenced `+0.56 s` after `.ringClosed`) | `.success` → `+0.18 s` `.directionUp` |
| **Level lost / decay** | `Workout Incomplete – Gains lost`, `You lost a level` (`[Confirmed]`) | Muted negative tone (`[Inferred]`) | `.levelLost` | `overload_level_lost.wav` | `0.35 s` — Falling muted ping `F#6 → D6` | `.failure` → `+0.16 s` `.directionDown` |
| **Equipment locked / resting** | Padlock prompt, `You need time to recover`, heavy-bag cap (`[Confirmed]`) | Short muted rejection tap (`[Inferred]`) | `.equipmentLockedOrResting` | `overload_locked_or_resting.wav` | `0.16 s` — Dull damped double-tap `C6 → A5` | `.retry` |
| **Focus gain** | Permanent Focus activity (meditation, fishing, range, good deeds) (`[Confirmed]`) | Calm non-urgent chime (`[Inferred]`) | `.focusGain` | `overload_focus_gain.wav` | `0.42 s` — Soft airy bell `G6 + D7` shimmer | `.success` |

---

## 5. Sources

1. `docs/RESEARCH.md` — Project's primary *GTA VI* Fitness app teardown (pixel-sampled colors, ring geometry, verbatim UI strings, DualSense notes).
2. GTA VI Explorer — [UI Sounds Catalog (metadata/names only)](https://six.mics.dev/sounds) and [Gyms and Fitness Game Text](https://six.mics.dev/extras/fitness) (Xbox Series build `1.0.2.1`).
3. ragetools/vi-data — [GTA VI Audio Banks & Metadata Inventory](https://github.com/ragetools/vi-data).
4. Atlas of Vice — [GTA 6 DualSense features: triggers, haptics, speaker](https://atlasofvice.com/news/gta-6-dualsense-triggers-haptics-ps5) (Nov 21, 2026).
5. Free Roam FYI — [GTA VI DualSense Guide: Every Haptic, Trigger and Speaker Feature on PS5](https://freeroam.fyi/guides/gta-vi-dualsense-guide-haptic-feedback-adaptive-triggers-ps5) (Nov 20, 2026).
6. GameStar — [GTA 6 PS5 Adaptive Trigger Hands-On](https://www.gamestar.de/artikel/gta-6-ps5-oder-xbox-adaptive-trigger,3463311.html) (Nov 19, 2026).
7. Polygon — [How to increase your health with the fitness app in GTA 6](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/) (Nov 19, 2026).
8. How To Video Game — [GTA 6: How the Workout Window Works](https://howtovideogame.com/gta-6-workout-window/) & [How to Increase Stats](https://howtovideogame.com/gta-6-increase-stats/) (Nov 2026).
9. Leonida Notebook — [GTA 6 workout window: Fitness app states and cooldown](https://leonidanotebook.com/guides/gta-6-workout-window/) (Nov 21, 2026).
10. GTA 6 Activities — [GTA 6 Stats: Strength, Cardio, Focus and How to Raise Them](https://www.gta6activities.com/stats) (Dec 10, 2026).
11. GTA6 Daily — [GTA 6 How to Increase Strength, Cardio & Focus Fast](https://www.gta6daily.net/news/gta-6-how-to-increase-strength-cardio-focus-fast) (Nov 20, 2026; flagged as `[Reported]`).
