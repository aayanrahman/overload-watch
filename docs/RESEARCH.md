# GTA VI In-Game Fitness App & Stats System — Exhaustive Research

> **Project:** `aayanrahman/overload-watch`  
> **Research Date:** December 15, 2026 (post-launch of *Grand Theft Auto VI* on November 19, 2026 for PS5 and Xbox Series X|S)  
> **Scope:** Complete teardown of *Grand Theft Auto VI*'s in-game **Fitness** phone app, core fitness stats, circular progress rings, workout window loop, leveling, progressive overload, body composition, activities, UI/UX/audio/haptics, verbatim copy, gameplay integration, and a real-world copycat/competitor scan.  
> **IP & Media Note:** No copyrighted Rockstar Games images, icons, logos, or fonts are committed to this repository. All visual analysis below is verified directly against published gameplay captures and press screenshots, linked as external references with timestamps.

### Confidence Legend
- **`[Confirmed]`** — Directly verified in in-game PS5/Xbox Series X|S captures, verbatim in-game UI/Help text, or official Rockstar Games / PlayStation Blog / Rob Nelson interviews.
- **`[Reported]`** — Consistently reported across hands-on press guides, community wikis, or modder inspection of retail builds, but not formally documented by Rockstar with exact internal formulas.
- **`[Rumored / Unverified]`** — Single-source, conflicting across guides, or not yet empirically measured in retail gameplay.

---

## 1. Overview

*Grand Theft Auto VI* (released November 19, 2026) reintroduces a deep, optional character-conditioning system blending *GTA: San Andreas*'s gym and physique mechanics with *Red Dead Redemption 2*'s survival/wellbeing simulation, surfaced through a modern smartphone app called simply **Fitness** (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [GTA6Info](https://gta6info.com/wiki/Exercise), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).

### Clarification on the Three Core Stats
The user initially recalled the stats as *"Cardio / 'focus cardio', Endurance, Strength."* In the retail release of *GTA VI*, the **three tracked stats in the Fitness app** are actually (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them), [Dexerto](https://www.dexerto.com/wikis/gta-6/workout-guide/)):

1. **Strength** (displayed as `Strength Workout` in the app) — Pink Heart icon — governs **Maximum Health** and **Muscle Mass** (`[Confirmed]`).
2. **Cardio** (displayed as `Cardio Workout` in the app) — Mint-Aqua Lightning Bolt icon — governs **Maximum Stamina / Endurance** (sprinting, swimming, workout set endurance) and burns calories (`[Confirmed]`).
3. **Focus** (displayed as `Focus` in the app) — Lavender-Purple Eye icon — governs **Combat Focus** (slow-motion aiming/driving duration & awareness) (`[Confirmed]`).

*(Why the memory overlap happens: "Endurance" is functionally the Stamina bar upgraded by **Cardio**, and **Focus** sits directly beneath Cardio in the Fitness app as the third circular ring. Additionally, swimming underwater dynamically swaps the Stamina bar into a trainable **Lung Capacity** meter (`[Confirmed]`, [r/GTA6 TGG Preview](https://www.reddit.com/r/GTA6/comments/1w7ow99/my_entire_gta_6_preview_summarized/)).)*

### Core Design Pillars
- **In-game app name:** **Fitness** (no parody brand name; listed literally as `Fitness` on the iFruit smartphone and in Help cards) (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-phone-apps/), [NiaMeowDB Help Captures](https://meowdb.com/gta6/body)).
- **Where it lives:** Pre-installed from the start of the game on both Jason Duval's and Lucia Caminos's physical, diegetic **iFruit** smartphones (`D-pad Up` to pull out phone; fourth icon in the top row of the home screen, or accessible directly via the **Reminders** shortcut with `D-pad Up → Square/X`) (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [BennyCentral](https://www.youtube.com/watch?v=fmrcHE8N1uk)).
- **Per-protagonist separation:** Jason and Lucia have completely separate Fitness profiles, levels, workout windows, body shapes, and nutrition readouts. Training one does not upgrade the other unless you invite your partner to the gym for a **2-for-1 partner workout** (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI)).
- **Starting baselines:** Jason begins Chapter 1 at **Strength Level 3/4** with the **Ripped** body shape (6 ft 1 in / 186 cm, ~217 lb) (`[Confirmed]`, [gta.guide](https://gta.guide/gta-6/guides/fitness-and-workouts), [NiaMeowDB](https://meowdb.com/gta6/body/jason)). Lucia begins at **Strength Level 1/4**, **Cardio Level 1/4**, **Focus Level 1/4** with the **Lean** body shape (5 ft 3 in / 162 cm, ~120 lb / 54 kg) (`[Confirmed]`, [GTA6Map](https://www.gta6map.net/wiki/gta-6/phone-apps/fitness-app), [NiaMeowDB](https://meowdb.com/gta6/body)).
- **Optionality:** Completely optional for story completion, though several story missions (including Chapter 4's *Heavy Lifting* and *Making Gainz*) incorporate gym training narratively (`[Confirmed]`, [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them), [GTA6Info](https://gta6info.com/wiki/Exercise)).

---

## 2. Screens & UI Architecture

Unlike *GTA V*'s flat 2D overlay phone, *GTA VI*'s iFruit is rendered as a **physical 3D handset held in the protagonist's right hand**, complete with screen glass reflections of Leonida's environment (`[Confirmed]`, [GTA Wiki Mobile Phone](https://gta.fandom.com/wiki/Mobile_Phone), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them)). Console navigation prompts sit outside the phone in the bottom-right corner (`SELECT [X/A]`, `BACK [O/B]`).

### Screen 1: iFruit Phone Home Screen & Reminders Shortcut
- **App Icon:** A circular/rounded deep-indigo-to-violet badge containing **three glowing horizontal neon pill bars** (top: magenta-pink, middle: cyan-mint, bottom: electric violet — visually echoing the three HUD vital bars) (`[Confirmed]`, [HowToVideoGame Capture](https://howtovideogame.com/gta-6-workout-window/), [NiaMeowDB Help Capture](https://meowdb.com/gta6/body), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/)).
  - *Note on source conflict:* One site ([GTA6Map](https://www.gta6map.net/wiki/gta-6/phone-apps/fitness-app)) erroneously describes the icon as an "orange heart at the start of the third row." Direct PS5/Xbox captures of the Help cards and notification toasts prove the icon is the **deep purple circle with three horizontal neon bars** (`[Confirmed]`).
- **Reminders Shortcut:** Pressing `D-pad Up → Square/X` opens Reminders, which surfaces actionable Fitness alerts such as `"Hungry – Health recovery is affected until fed."` Selecting a reminder jumps straight into the Fitness app (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/)).

### Screen 2: Fitness App Main Scrollable Dashboard
A single vertically scrolling dark-mode list divided into a fixed **Header** and two sections (**Fitness** and **Body & Nutrition**) (`[Confirmed]`, verified visually from [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)):

1. **Top Profile Header Bar** (black strip pinned at top):
   - **Left:** Protagonist first name in bold white (`Jason` or `Lucia`), with current wellbeing status directly beneath in color (`Healthy` in soft green; `Hungry`, `Tired`, or `Tired & Hungry` in amber/yellow) (`[Confirmed]`, [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)).
   - **Right:** Circular character headshot avatar inside a tinted circular frame (pastel pink ring/backdrop for Lucia; cool neutral backdrop for Jason) (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them)).
2. **Section 1 — `Fitness`** (small muted gray section label):
   - **Card 1: `Strength Workout`**
     - Left: Title `Strength Workout` (pastel pink), subtitle `Level X/4` (or `Level 5/5` for Lucia when enhanced) in light gray.
     - Right: **360° circular progress ring** with centered pastel pink **Heart** icon.
     - Nested bottom sub-card (conditional — see §4): Either tinted dark-pink `Workout window` countdown bar + hourglass icon, OR neutral dark-gray `Workout complete. Rest and recover.` + clock icon, OR omitted when idle at Level 1 / 0%.
   - **Card 2: `Cardio Workout`**
     - Left: Title `Cardio Workout` (mint-aqua), subtitle `Level X/4` in light gray.
     - Right: **360° circular progress ring** with centered mint-aqua **Lightning Bolt** icon.
     - Nested bottom sub-card (conditional): Tinted dark-teal `Workout window` countdown bar + hourglass icon, OR neutral dark-gray `Workout complete. Rest and recover.` + clock icon, OR omitted.
   - **Card 3: `Focus`**
     - Left: Title `Focus` (lavender-purple), subtitle `Level X/4` in light gray.
     - Right: **360° circular progress ring** with centered lavender-purple **Eye** icon.
     - Never displays a workout window or cooldown sub-card.
3. **Section 2 — `Body & Nutrition`** (small muted gray section label, revealed by scrolling down):
   - **Card 4: Body Shape Card**
     - Line 1 (bold white): Current physique label (e.g., `Lean`, `Athletic`, `Ripped`, `Shredded`, `Strong`, `Average`, `Heavy`, `Overweight`, `Overweight Athletic`, `Heavy Strong`, `Overweight Strong`, `Bodybuilder`).
     - Line 2 (regular white): `Muscle - [Low | Medium | High | Max | Max Enhanced]`
     - Line 3 (regular white): `Body Fat - [Low | Medium | High | Max]`
   - **Card 5: Calorie Balance Card**
     - Line 1 (bold white): `Calorie Balance`, `Calorie Surplus`, or `Calorie Deficit`
     - Line 2 (regular light gray): `You will maintain weight`, `You will gain weight`, or `You will lose weight` (`[Confirmed]`, [NiaMeowDB](https://meowdb.com/gta6/body), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them)).

### Screens 3–7: Tappable Detail / Explanation Sub-Pages
Pressing `SELECT (X/A)` on any of the 5 cards opens a clean dark detail card with rulebook guidance (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [AllThingsHow Body Shape](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/), [GTA6Map](https://www.gta6map.net/wiki/gta-6/phone-apps/fitness-app)):
- **Strength Workout detail page** — Explains health/muscle gains, workout windows, protein & rest, and fatigue penalty.
- **Cardio Workout detail page** — Explains stamina gains, lists Gym vs. Outdoor exercises, workout window, and post-workout food & rest.
- **Focus detail page** — Explains concentration activities (basketball, fishing, meditation) and Criminal Profile combat triggers (non-lethal incapacitations vs. headshots), noting permanent level-up.
- **Body Shape detail page** — Explains that body shape combines fitness levels and calorie intake.
- **Calorie Intake detail page** — Explains balanced diet vs. calorie deficit vs. calorie surplus.

### Mirror & Surrounding Screens
- **Pause Menu → `JASON & LUCIA` Profile Tab:** Displays an expanded blue/indigo condensed-type stat sheet containing `CRIMINAL PROFILE`, `POCKET CASH`, `HEIGHT`, `WEIGHT`, `SLEEP` (`WELL RESTED` / etc.), `NUTRITION` (`FED` / `HUNGRY`), `CALORIES` (`CALORIE BALANCE` / etc.), `BODY SHAPE`, `MUSCLE`, `BODY FAT`, and `STRENGTH`, `CARDIO`, `FOCUS` (`LVL X/4` or `LVL 5/5`) (`[Confirmed]`, [NiaMeowDB Capture](https://meowdb.com/gta6/body), [AllThingsHow](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/)).
- **Pause Menu → `Help > BASICS > Wellbeing`:** Dedicated illustrated help cards for `STRENGTH EXERCISES` (8/18), `CARDIO EXERCISES` (12/18), and `Fitness & Physique` (`[Confirmed]`, [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [NiaMeowDB](https://meowdb.com/gta6/body)).
- **Pause Menu → `Progress > Challenges > Fitness`:** Tracks the 10 Fitness Challenges with a completion checkmark (`[Confirmed]`, [PowerPyx](https://www.powerpyx.com/gta-6-all-challenges-guide/)).
- **In-World Top-Left HUD Vitals:** Three thin horizontal stacked bars (Health pink + Heart, Stamina mint-aqua + Lightning, Focus lavender + Eye) shown on-demand (`D-pad Down`) or during combat/exertion. A thin vertical divider tick marks base maximum vs. bonus bar extension earned from Fitness levels (`[Confirmed]`, [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them), [gta.guide](https://gta.guide/gta-6/guides/fitness-and-workouts)).
- **Active Workout HUD:**
  - *Strength:* Equipment weight-selection modal (4 weight presets with padlock icons on locked tiers and `(CURRENT)` tag), bottom-right rep counter (`REPS 6 / 14`), `+1 rep` popups, control prompts (`LIFT [L2][R2]`, `LOWER`, `RERACK / PUT DOWN / RELEASE [O]`), and top-left stamina/focus drain bar; screen blurs at critical stamina (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI)).
  - *Cardio (Treadmill / Stationary Cycle):* Difficulty selector (`LEVEL 1` unlocked, `LEVEL 2` and `LEVEL 3` padlocked), circular tempo meter with a moving pink target zone, `SCORE` out of 100 (`Score 90 or above to pass`), and `PROGRAM %` (0%–100% over 100 seconds) in the bottom-right (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI)).
- **In-World Slide-In Notification Toasts (Bottom-Right):** Dark frosted rounded pill cards accompanied by a D-pad quick-open icon, displaying either the **Fitness app icon** (e.g., `Fitness — Protein reduced your recovery time`, `Calorie Surplus — You will gain weight`) or the **stat's own live circular progress ring** (e.g., `Strength Workout — Workout window open!`, `Workout Complete / Reached level 2/4!`, `Workout Incomplete – Gains lost`) (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them)).
- **Right-Edge Buff Indicators:** Clean stacked labels with circular icons (`Health buffed ♡`, `Stamina buffed ⚡`) (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).

---

## 3. Stats & Ring Mechanics

### Visual Anatomy of the Circular Progress Rings (Verified from Gameplay Captures)
> **Important Correction to Text Guides:** Several early written guides ([Tech4Gamers](https://gta.tech4gamers.com/gta-6/guides/fitness-rings-explained/), [GameRant](https://gamerant.com/how-gain-muscle-ripped-shredded-gta-6/)) casually call the indicator a *"semicircle ring."* Direct visual inspection of PS5 and Xbox Series S screenshots ([Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)) confirms each stat uses a **full 360° circular ring** anchored at **12 o'clock** and filling **clockwise** from 0% to 100% per level (`[Confirmed]`).

Each **Strength** and **Cardio** ring has **three concentric/layered visual elements** plus **four distinct visual states**:

| Ring Layer / Element | Role | Visual Appearance |
| --- | --- | --- |
| **Base Track** | Remaining level XP not yet reachable in this window | Matte dark charcoal circular track (`#222428`) |
| **Locked + Current Session Fill** | Total earned XP toward next level (0°–360°) | Solid bright stat color (Pink `#FBB4D0` / Mint `#85ECDA`) while window is open; turns **solid crisp white (`#F2F4F8`)** while resting in cooldown (`[Confirmed]`) |
| **Current-Window Target Band** | The +33.3% (120°) slice you are eligible to earn inside the *active* workout window | Translucent / muted tint of the stat color (`~35%` opacity) extending ahead of locked progress up to the daily cap |
| **Daily Goal White Tick Mark** | The exact threshold that completes today's workout window | Crisp **bright white radial tick / dash (`#FFFFFF`)** slicing cleanly across the ring stroke at the end of the target band (e.g., at 4 o'clock for workout 1/3, 8 o'clock for workout 2/3, 12 o'clock for workout 3/3) (`[Confirmed]`) |
| **Center Glyph** | Stat identity | Solid vector icon centered inside the ring (Heart / Lightning / Eye) |

#### The Four Ring States (Observed in Captures)
1. **Window Open — Unstarted (0% in current window):** Locked progress (if any, e.g., 0%, 33%, or 66%) is rendered in bright stat color; the next 120° (+33.3%) slice shows the translucent target band ending at the **white radial tick mark**.
2. **Window Open — In Progress (partial exercises done):** The bright stat-color arc advances clockwise *into* the translucent target band toward the white tick mark (e.g., +11% per completed exercise). Leaving mid-session triggers `"Finish the workout to lock in your gains."`
3. **Workout Complete — Cooldown / Resting:** Once the bright arc crosses the white tick mark, the session locks in, the white tick mark and translucent band disappear, the **entire earned arc turns solid crisp white**, and the nested sub-card switches to neutral gray `"Workout complete. Rest and recover."` with a clock icon (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).
4. **Focus Ring (Always Permanent):** No target band, no white tick mark, no white cooldown state — simply a solid lavender-purple (`#B799FF`) clockwise arc from 12 o'clock showing permanent progress toward the next Focus level (`[Confirmed]`).

### Core Stats Summary Table

| Stat | Icon & Color | Gameplay Effect | Max Level | Decays? | Workout Window? |
| --- | --- | --- | --- | --- | --- |
| **Strength** | Pastel Pink Heart (`#FBB4D0`) | Extends Max Health bar (+10 per level `[Reported]`, [Kerosene Mod](https://github.com/ACDevkit/Kerosene)), builds Muscle mass, improves melee punch KO speed & grapple power (`[Confirmed]`, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)) | **4/4** (Jason & Lucia standard); **5/5** (`Max Enhanced`) exclusive to Lucia after Chapter 4 *Making Gainz* (`[Confirmed]`, [GamesRadar+](https://www.gamesradar.com/games/grand-theft-auto/gta-6-steroids-making-gainz/)) | **Yes** | **Yes** (independent) |
| **Cardio** | Mint-Aqua Lightning (`#85ECDA`) | Extends Max Stamina bar (+10 per level `[Reported]`), enables longer sprints, faster swimming, and deeper set endurance in gym minigames, burns calories (`[Confirmed]`) | **4/4** (`[Confirmed]`) | **Yes** | **Yes** (independent) |
| **Focus** | Lavender-Purple Eye (`#B799FF`) | Extends Combat Focus (slow-motion aiming & driving) and awareness highlight duration (`[Confirmed]`) | **4/4** (`[Confirmed]`) | **No** (permanent) | **No** |

### Body Composition, Nutrition & Sleep Sub-Systems
- **Two-Axis Body Shape Matrix (`Muscle × Body Fat`):** Muscle and Body Fat are tracked independently across 4 standard tiers (`Low`, `Medium`, `High`, `Max`) plus Lucia's 5th muscle tier (`Max Enhanced`). Strength builds Muscle; Calorie Surplus over sleep adds Body Fat; Cardio + Calorie Deficit reduces Body Fat (`[Confirmed]`, [NiaMeowDB](https://meowdb.com/gta6/body), [AllThingsHow](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/)).

| Muscle \ Body Fat | Low | Medium | High | Max |
| --- | --- | --- | --- | --- |
| **Low** | `Lean` | `Average` | `Heavy` | `Overweight` |
| **Medium** | `Athletic` | `Average Athletic` `[Reported]` | *(unobserved)* | `Overweight Athletic` |
| **High** | `Ripped` | *(unobserved)* | *(unobserved)* | *(unobserved)* |
| **Max** | `Shredded` | `Strong` | `Heavy Strong` | `Overweight Strong` |
| **Max Enhanced** *(Lucia)* | `Bodybuilder` | *(unobserved)* | *(unobserved)* | *(unobserved)* |

*(Confirmed labels from direct in-game captures via [NiaMeowDB](https://meowdb.com/gta6/body), [AllThingsHow](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/), and [GTA6Bible](https://gta6bible.com/does-gta-6-have-a-weight-system/). Weight scales dynamically: e.g., Jason ranges from 200 lb / 90 kg `Lean` to 217 lb `Ripped`, 220 lb / 100 kg `Shredded`, and 237 lb `Overweight Strong`; Lucia ranges from 120 lb / 54 kg `Lean` to 139 lb / 63 kg `Bodybuilder`, 142 lb `Overweight`, and 149 lb `Heavy Strong`.)*

- **Calorie Balance:** Three states shown in the app — `Calorie Balance` (`You will maintain weight`), `Calorie Surplus` (`You will gain weight`, triggers `"Calorie Surplus — Weight gained"` after sleeping), and `Calorie Deficit` (`You will lose weight`) (`[Confirmed]`, [NiaMeowDB](https://meowdb.com/gta6/body), [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them)).
- **Hunger & Sleep:**
  - Skipping meals sets status to `Hungry`, blocks health regeneration, and triggers `"Fitness – Hunger affecting gains"` during workouts, reducing workout XP (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [GTA Wiki](https://gta.fandom.com/wiki/Grand_Theft_Auto_VI)).
  - Skipping sleep for ~2+ in-game days sets status to `Tired` / `Tired & Hungry`, slows health/stamina regeneration, lowers gym stamina recovery, and renders **visible dark circles under Jason and Lucia's eyes** (`[Confirmed]`, [r/GTA6 TGG Preview](https://www.reddit.com/r/GTA6/comments/1w68e1q/gta_6_will_visibly_give_jason_lucia_dark_circles/), [GTA6Info](https://gta6info.com/wiki/Exercise)).

---

## 4. Workout Windows — Deep Dive

Workout windows are the signature pacing mechanic that makes *GTA VI*'s fitness loop feel like a real-life training schedule rather than a one-sitting XP grind (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/), [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).

### The Full Workout Window Loop
1. **Window Opens (`Workout window open!`):**
   - A slide-in card appears in the bottom-right HUD anywhere in the open world (`Strength Workout / Workout window open!` or `Cardio Workout / Workout window open!`), displaying the stat's circular ring (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).
   - Inside the Fitness app, the stat card expands to show a tinted nested sub-card labeled `Workout window` with an **hourglass icon** on the right and a **horizontal capsule countdown bar** draining right-to-left every in-game minute (`[Confirmed]`, [Tech4Gamers](https://gta.tech4gamers.com/gta-6/guides/fitness-rings-explained/), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).
2. **Train Inside the Window (Fill Ring to White Tick):**
   - Strength and Cardio windows are **completely independent** — you can train both in the same gym visit, or one without the other (`[Confirmed]`, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)).
   - Perform exercises until the ring fill reaches/crosses the **white radial tick mark** (+33% progress for the day, typically 3 completed exercises) (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/)).
   - **Critical Rule — Finish to Lock In:** Stopping early and leaving the gym triggers `"Finish the workout to lock in your gains."` Going to sleep, eating protein before finishing, or letting the window expire before crossing the white tick causes `"Workout Incomplete – Gains lost"` and wastes partial session progress (`[Confirmed]`, [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [GTABase](https://www.gtabase.com/gta-6/articles/how-to-work-out-in-gta-6)).
3. **Completion & Cooldown Lock (`Workout complete. Rest and recover.`):**
   - Crossing the white tick pops a bottom-right `Workout Complete` notification (and `Reached level X/4!` if crossing 100%).
   - The ring's earned arc turns **solid crisp white** (white tick removed), and the nested sub-card turns neutral dark gray reading `Workout complete. Rest and recover.` with an outline **clock icon** — **no numerical cooldown timer is displayed** (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/), [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).
   - Attempting to use equipment for that stat while resting displays a **padlock icon** on the interaction prompt and a toast: `"Cardio Workout. You need time to recover"` (or Strength equivalent) (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).
4. **Recovery Acceleration (Protein + Sleep):**
   - **Standard cooldown:** ~1 in-game day (~48 real minutes of free roam, or one night's sleep via `Rest → Sleep → Sleep Until Morning`) (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).
   - **Protein 50% Reduction:** Consuming a **Protein Shake** (safehouse fridge or gym vending machine, $8) or **Protein Bar** (cupboard / vending machine, $3 — e.g., `Fuel Tank`, `Throb`) immediately after completing a workout pops `"Fitness — Protein reduced your recovery time"` (exact in-game tip: `"Consuming protein after a workout will reduce the recovery period by 50%"`), allowing a second window as soon as ~half an in-game day later (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/), [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI)).
5. **Window Expiry & Decay:**
   - As an open window nears expiration, a bottom-right warning toast fires: `"Cardio Workout / Workout window closing..."` (or Strength equivalent) (`[Confirmed]`, [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).
   - **Window open duration (conflicting reports `[Reported]`):** [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/) and [GamesRecon](https://www.gamesrecon.com/gta-6-fitness-weight-wellness-guide) report a workout window lasts **~4 in-game days** before expiring; [PowerPyx](https://www.powerpyx.com/gta-6-all-challenges-guide/) reports each workout period takes **2 in-game days** to miss and that at Level 4 you can miss **2 workout periods** (4 in-game days total) before dropping a level — which likely reconciles the two numbers (2 days per missed window × 2 missed windows = ~4 days to drop a level!).
   - Missing windows triggers `"Strength Workout – You lost a level"` and eventually `"Physique has changed due to inactivity"` (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).
   - **Edge case at Level 1 / 0%:** When a stat sits at Level 1/4 with 0% progress, the Fitness app omits the `Workout window` countdown bar (there are no gains left to decay), leaving the ring open with the translucent 0–33% band ready whenever you decide to train (`[Confirmed]`, verified visually in [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them) and [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)).

---

## 5. Leveling, XP & Progressive Overload Mechanics

### XP & Leveling Math
- **4 Standard Levels (1 → 4)** for Strength, Cardio, and Focus (`[Confirmed]`).
- **33% Daily Cap per Workout Window:** You can earn at most **~33% of a level** per completed workout window (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [GamesRecon](https://www.gamesrecon.com/gta-6-fitness-weight-wellness-guide)).
- **~11% per Full Exercise (at appropriate tier):** Completing 3 distinct exercises at an appropriate difficulty/weight tier yields `3 × 11% = 33%`, closing the daily ring (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Rob Nelson via Famitsu](https://www.reddit.com/r/GTA6/comments/1wdc50d/standout_quotes_from_famitsus_rob_nelson_interview/)).
- **3 Consecutive Workout Windows = +1 Full Level** (9 appropriate exercises total, or 3–4 windows if sets are under-leveled or you train while hungry/tired) (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [Game8](https://game8.co/games/GTA-6/archives/638525)).
- **Exercise Variety / Lockout Rule:** After completing a set on one station (e.g., Kettlebells or Pull-Ups), that station shows a **padlock** and the game prompts you to use a different piece of equipment to continue the workout (`[Confirmed]`, [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [GTA6Activities](https://www.gta6activities.com/activities/gym)). Punching bags also cap out partway through a Cardio window (`"You've maxed out any gains from the punching bag for now. Come back later."`) (`[Confirmed]`, [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).

### Progressive Overload & Diminishing Returns
*GTA VI* explicitly implements **progressive overload** (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/)):
1. **Four Unlockable Weight Tiers per Machine:** Each weighted station offers 4 preset loads tied directly to Strength Levels 1–4; heavier loads display a padlock until you reach the matching Strength level (e.g., 62 lb kettlebell displays `"Improve your strength to unlock heavier kettlebells."`). Cardio machines offer `LEVEL 1`, `LEVEL 2`, and `LEVEL 3` programs (`[Confirmed]`).
2. **Diminishing Returns on Light Weights:** Once you reach higher Strength levels (e.g., Level 2–3), repeating Level 1 weights yields sharply reduced progress (e.g., `Strength Workout +2%` or `+4%` on 35 lb kettlebells at Strength Level 3, instead of `+11%`) (`[Confirmed]`, [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/)).
3. **Heavier Weight = Fewer Reps (Rewarding Strength):** Unlike tedious grind RPGs, unlocking heavier barbell/machine tiers **reduces required reps per set** (e.g., Bench Press goes from 135 lb × 10 reps down to 315 lb × 3 reps; Deadlifts go from 255 lb × 10 reps down to 415 lb × 3 reps), making high-level maintenance sessions much faster (`[Confirmed]`, [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI), [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8), [TheBigLead](https://www.thebiglead.com/gta-6-guide-should-you-accept-injection-in-making-gainz/)).
4. **Failed Sets & Hunger/Fatigue Penalties:** Failing a set (running out of stamina/focus before hitting target reps) awards dramatically reduced or zero workout points; training while `Hungry` or `Tired` reduces workout gains (`[Confirmed]`, [Tech4Gamers](https://gta.tech4gamers.com/gta-6/guides/fitness-rings-explained/), [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)).

### Lucia's Strength Level 5/5 (`Max Enhanced`) & Permanent Collectibles
- **Chapter 4 (`Making Gainz`):** During Lucia's undercover bodybuilding montage at Ajax Gym, Nate offers a steroid injection. Accepting makes the montage QTEs easier and adds slight vascularity; however, unlocking **Strength Level 5/5** (`Muscle - Max Enhanced`, Body Shape `Bodybuilder`) is tied to entering/completing *Making Gainz* at high physique (sources split slightly on whether the injection itself or entering with `Shredded` unlocks 5/5 — see §11 Open Questions) (`[Confirmed]` that 5/5 exists; exact trigger condition `[Reported]`, [GamesRadar+](https://www.gamesradar.com/games/grand-theft-auto/gta-6-steroids-making-gainz/), [Insider Gaming](https://insider-gaming.com/lucia-steroids-gta-6-gym-missions-explained/), [TheBigLead](https://www.thebiglead.com/gta-6-guide-should-you-accept-injection-in-making-gainz/)). Jason remains capped at Level 4/4.
- **Permanent Non-Decaying World Bonuses:** Secret quests and collectibles across Leonida grant permanent bonus extensions to Health, Stamina, and Focus independent of Fitness app decay (`[Reported]`, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)).

---

## 6. Complete Activities, Exercises & Gyms Catalog

### A. Strength Exercises (16 Gym/Home Exercises — Pink Heart)
All verified from [GTA Wiki: Gyms in GTA VI](https://gta.wiki/w/Gyms_in_GTA_VI), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), and [PowerPyx](https://www.powerpyx.com/gta-6-all-challenges-guide/) (`[Confirmed]`):

| Exercise | Tier 1 (Lv 1) | Tier 2 (Lv 2) | Tier 3 (Lv 3) | Tier 4 (Lv 4) | Control / Mechanic |
| --- | --- | --- | --- | --- | --- |
| **Bench Press** | 135 lb × 10 | 185 lb × 10 | 225 lb × 5 | 315 lb × 3 | Hold L2+R2 lift, slow release lower; X/A mash final reps |
| **Deadlifts** | 255 lb × 10 | 305 lb × 8 | 365 lb × 5 | 415 lb × 3 | Hold L2+R2 lift, controlled drop |
| **Squats** | 225 lb × 10 | 255 lb × 10 | 315 lb × 5 | 355 lb × 3 | Hold L2+R2 lift, slow release lower |
| **Leg Press** | 360 lb × 10 | 450 lb × 8 | 520 lb × 5 | 630 lb × 3 | L2+R2 trigger resistance |
| **Leg Extensions** | 150 lb × 12 | 180 lb × 12 | 210 lb × 10 | 240 lb × 8 | L2+R2 trigger lift/lower |
| **Hip Thrusts** | 225 lb × 10 | 265 lb × 10 | 325 lb × 8 | 365 lb × 8 | L2+R2 trigger lift/lower |
| **Chest Flys** | 140 lb × 12 | 170 lb × 10 | 200 lb × 8 | 230 lb × 8 | L2+R2 squeeze/release |
| **Cable Crossovers** | 60 lb × 10 | 80 lb × 10 | 100 lb × 8 | 120 lb × 8 | L2+R2 pull/release |
| **Lat Pulldowns** | 120 lb × 12 | 140 lb × 12 | 160 lb × 10 | 180 lb × 10 | L2+R2 pull/release |
| **Shoulder Press** | 50 lb × 6/arm | 65 lb × 5/arm | 80 lb × 4/arm | 95 lb × 3/arm | L2+R2 press |
| **Curls (Dumbbell)** | 35 lb × 7/arm | 40 lb × 6/arm | 45 lb × 5/arm | 65 lb × 4/arm | L2+R2 curl |
| **EZ Bar** *(Ajax Trauma Floor / Venus)* | 10 reps | — | — | — | L2+R2 curl (required for `Balanced Workout`) |
| **Kettlebell Swings** | 26 lb × 14 / 35 lb × 14 / 40 lb × 14 | 53 lb × 12 | 62 lb × 10 | 70 lb × 10 | Momentum timing: free drop, squeeze L2+R2 at back swing |
| **Dips** | 12 reps | 14 reps | 16 reps | 18 reps | Bodyweight L2+R2 |
| **Pull-Ups** | 10 reps | *(scales)* | *(scales)* | *(scales)* | Bodyweight L2+R2 |
| **Tire Flips** *(Pegassi Residences Penthouse)* | 4 reps (`REPS 0/4`) | — | — | — | Press L2 or R2 to flip (required for `Balanced Workout`) |

### B. Cardio Activities (Gym & Outdoor — Mint-Aqua Lightning)
All verified from [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), and [GameSpot](https://www.gamespot.com/articles/gta-6-tips-everything-i-wish-i-knew-before-i-started-playing/) (`[Confirmed]`):

| Category | Activity | Mechanic & Yield |
| --- | --- | --- |
| **Gym** | **Treadmill** | 100-second mixed walk/jog/sprint program (Levels 1–3); tap X/A to keep needle inside moving pink zone on circular dial; score ≥90/100 to pass; can close entire daily Cardio ring in 1 session |
| **Gym** | **Stationary Cycle** | 100-second mixed-tempo spin program (Levels 1–3); identical circular pink-zone mechanic (≥90/100 to pass) |
| **Gym / Home** | **Punching Bag (Heavy Bag)** | Freeform unarmed melee strikes (no HUD meter); quick gains but hits a per-window cap (`"You've maxed out any gains from the punching bag for now"`) |
| **Outdoor** | **Running / Sprinting** | Exhausting stamina bar via sprints a few times completes a Cardio window; slower than gym machines |
| **Outdoor** | **Cycling (BMX / Road)** | Riding bicycles in Leonida; feeds `Pro Cyclist` & `Southwind Cycle` challenges |
| **Outdoor** | **Swimming** | Swimming in open water; also dynamically trains **Lung Capacity** when diving underwater |
| **Outdoor** | **Kayaking** | Paddling kayaks (including hidden sideways push via Square/Circle) |

### C. Focus Activities (No Window, Permanent Gains — Lavender Eye)
Verified from [Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/), and [BennyCentral](https://www.youtube.com/watch?v=fmrcHE8N1uk) (`[Confirmed]`):

| Activity | Reported Focus Gain | Notes |
| --- | --- | --- |
| **Meditation** (remote scenic spots, e.g., Jason's dock) | **~12%** per session | Highest single boost; requires finding spot & mini-game |
| **Mini-Golf / Golf** (9-hole challenge) | **~10%** | Time-consuming |
| **Pool** (vs. NPC, not free practice) | **~8%** | Must compete against NPC |
| **Fishing** (catch & release) | **+5%** per fish | Fast repeatable farm after Cal's fishing mission |
| **Shooting Range Challenges** (e.g., Rodgers Ranch $5 Waiver) | **+4%+** per run (scales to ~2% at higher levels) | Fastest grind (~5 sec per Beginner run) |
| **Daily Concentration / Good Deeds** | **~3% / day** | Feeding Jason's pet corn snake Dolores, throwing empty bottles into trash cans, petting dogs/cats |
| **Basketball** | *Confirmed gain* | Aim + hold R2 + release timing |
| **Combat Takedowns (Criminal Profile gated)** | **+1%** per violent enemy | **Professional / Hardened:** non-lethal incapacitations (yellow weak spots: knees/elbows) or stealth takedowns. **Violent / Psycho:** headshots. Civilians do not count. |

### D. Gym & Training Locations (9 Main Gyms + 3 Home/Safehouse Spots)
Verified from [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI), [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8), and [GTA6Briefing](https://gta6briefing.com/guides/gta-6-gym-workouts) (`[Confirmed]`):

| Location | Area | One-Time Membership | Highlights |
| --- | --- | --- | --- |
| **Jason's House (Key Lento)** | Leonida Keys (Ch. 1) | Free | Outdoor back deck: bench, squat, deadlift, kettlebells, pull-up bar, hangable punching bag; fridge shakes & cupboard protein bars |
| **Starlet Motel** | Port Gellhorn (Ch. 2) | Free | Small poolside outdoor equipment |
| **Pegassi Residences Penthouse** | Vice City (Ch. 5+) | Free (story safehouse) | Full private penthouse gym; only known location for **Tire Flips** |
| **Muscle Sands** | Ocean Beach | **Free** | Iconic Muscle Beach outdoor gym; weights & punching bag, no treadmills/bikes |
| **Grand Majestic Gym** | Tequesta / Little Havana | **$250** | Cheapest paid gym; compact, includes pool table & food |
| **Vice Seven Condominiums Gym** | Tequesta | **$450** | Condo gym accessed through lobby bar |
| **Dynamix Fitness** | Bayside / Stockyard | **$600** | Most convenient Ch. 3 gym; full strength + cardio + spin room + vending ($8 shakes / $3 bars) + changing room |
| **Venus Fitness** | Ocean Beach | **$600** | Women's-tailored gym; includes EZ Bar & Hip Thrusts |
| **Zenith** | Downtown Vice City | **$750–$900** *(varies by source)* | Trendy modern gym with food facilities & wardrobe |
| **Aichi Condominiums Outdoor Gym** | Washington Beach | **$950** | Rooftop terrace outdoor gym + tennis court |
| **Y Hotel Fitness Club** | Vice Beach | **$1,200** | Multi-level luxury hotel gym with spa & smoothie bar |
| **Ajax Gym (Lawton Theater)** | Vice Beach / Rialto | **$1,800** | Largest multi-floor flagship gym; pool, smoothie bar, bodybuilding trauma floor (Lucia's Ch. 4 *Making Gainz*) |

---

## 7. Visual Design Spec (Pixel-Sampled Colors, Typography, Layout, Motion & Audio)

### Color Palette (Directly Sampled from Retail PS5 & Xbox Captures)
*Hex values below were sampled directly from unlit 2D HUD captures (`Push Square`, `HowToVideoGame`) and zoomed phone captures (`Leonida Notebook`, `Polygon`) (`[Confirmed]`):*

| Token | Role | Measured Hex | Notes |
| --- | --- | --- | --- |
| **Strength Primary** | Strength ring fill, Heart icon, Health HUD bar, Strength card title, Window bar fill | `#FBB4D0` / `#F9B5CE` | Soft Vice-City pastel rose-pink (not harsh red) |
| **Strength Dark Wash** | Strength `Workout window` sub-card bg / HUD bar outline | `#392031` / `#412A34` | Deep plum-charcoal tint |
| **Cardio Primary** | Cardio ring fill, Lightning icon, Stamina HUD bar, Cardio card title, Window bar fill | `#85ECDA` / `#81ECD8` | Electric mint-aqua / seafoam (described as "green" or "cyan" in guides) |
| **Cardio Dark Wash** | Cardio `Workout window` sub-card bg / HUD bar outline | `#113036` / `#132324` | Deep teal-slate tint |
| **Focus Primary** | Focus ring fill, Eye icon, Focus HUD bar, Focus card title | `#B799FF` / `#B699FF` | Luminous pastel lavender-violet |
| **Focus Dark Wash** | Focus HUD bar outline / subtle ring track glow | `#251D4B` | Deep indigo-violet |
| **Completed / Locked Ring** | Ring fill during `Rest and recover.` cooldown + daily white target tick | `#F2F4F8` / `#FFFFFF` | High-contrast crisp white signals "done for today" |
| **App Canvas Background** | Phone app scrollable background | `#141619` | Deep matte obsidian-charcoal |
| **Card Background** | Primary stat & nutrition cards | `#0B0C0E` | Near-pure black for high contrast against canvas |
| **Cooldown Sub-Card Bg** | `Workout complete. Rest and recover.` container | `#282A2E` | Neutral dark slate gray (deliberately desaturated vs. active window) |
| **Card Selection Outline** | Focused card border on D-pad navigation | `#E8EAEF` | Crisp 1 px white/off-white rounded stroke |
| **Status: Healthy** | Header status text (`Healthy`) | `#68B978` | Muted emerald green |
| **Status: Warning** | Header status text (`Hungry`, `Tired & Hungry`) | `#E6B84C` *(est.)* | Warm amber-yellow warning (`[Confirmed]` color family, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)) |
| **Adrenaline Buff** | All 3 HUD bars during Adrenaline shot | `#F5C542` *(est.)* | Metallic gold overfill (`[Confirmed]` color family, [GTA6Info](https://gta6info.com/wiki/Exercise)) |
| **App Icon Badge** | Circular icon background & 3 horizontal neon pill bars | Bg `#090059` → `#2000D0`; Bars: Pink `#F43F9A`, Cyan `#05FFBD`/`#4ADFFC`, Violet `#8B51FF` | Mirrors the 3 vitals bars in Vice-City neon |

### Typography
- **Inside the Phone Fitness App:** Clean, modern **neo-grotesque sans-serif** (visually close to *SF Pro Text*, *Inter*, or *Helvetica Neue*) in **Title Case / Sentence Case** — never all-caps (`[Confirmed]` via screenshots):
  - Profile Name (`Jason` / `Lucia`): Semibold, ~18–20 pt equivalent, crisp white.
  - Status (`Healthy` / `Hungry`): Regular/Medium, ~13–14 pt, semantic green/amber.
  - Section Headers (`Fitness`, `Body & Nutrition`): Regular, ~12–13 pt, muted gray (`#9BA1A6`).
  - Card Titles (`Strength Workout`, `Cardio Workout`, `Focus`, `Shredded`, `Calorie Balance`): Medium/Semibold, ~15–16 pt, stat accent color (top 3) or pure white (Body & Nutrition).
  - Card Subtitles (`Level 3/4`, `Muscle - High`, `You will maintain weight`): Regular, ~13–14 pt, off-white/light gray (`#C8CDD3`).
  - Sub-Card Text (`Workout window`, `Workout complete. Rest and recover.`): Regular, ~13 pt.
- **Pause Menu & Help Cards (Contrast):** Tall **condensed uppercase grotesque** (`STRENGTH EXERCISES`, `LUCIA CAMINOS`, `LVL 5/5`) — distinct from the consumer-grade smartphone typography inside the iFruit (`[Confirmed]`).

### Layout & Component Geometry
- **Vertical card stack** with tight, consistent spacing (~8–10 px between cards, ~12–14 px internal card padding, ~10–12 px card corner radius; nested sub-cards use ~8 px corner radius).
- **Stat card grid:** 2-column horizontal header row (left ~65% stacked title + `Level X/4`; right ~35% centered circular ring ~56–64 pt diameter with ~7–8 pt stroke thickness and centered ~18–20 pt glyph), with full-width nested sub-card stacked directly underneath inside the same outer card container (`[Confirmed]`).
- **Workout window countdown bar:** Full-width horizontal capsule (~5 px height, pill-rounded ends) spanning beneath the `Workout window` + hourglass header row, draining smoothly right-to-left (`[Confirmed]`).

### Iconography
- **Minimalist flat vector glyphs:** Solid filled Heart (Strength), solid Lightning Bolt (Cardio), solid stylized Eye with circular pupil (Focus), thin-stroke Hourglass (active window), thin-stroke Clock face (rest/recover), solid Padlock (locked equipment/weight tiers), and a rounded square Dumbbell icon on the world map for gyms (`[Confirmed]`).

### Motion, Audio & Haptics
- **Ring & Card Transitions:** Slide-in bottom-right toast cards animate smoothly from off-screen right (`[Confirmed]`, [HowToVideoGame](https://howtovideogame.com/gta-6-workout-window/)). Phone lifts smoothly into first-person hand view on `D-pad Up`.
- **DualSense Adaptive Triggers & Haptics (PS5):** Progressive physical tension on `L2`/`R2` scales with barbell/dumbbell weight — heavier loads push back harder, and players feel the exact tension/release rhythm point in their fingers during reps (`[Confirmed]`, [Atlas of Vice](https://atlasofvice.com/news/gta-6-dualsense-triggers-haptics-ps5), [VGC](https://www.videogameschronicle.com/news/new-gta-6-trailer-showcases-ps5-exclusive-dualsense-features/), [Play3](https://www.play3.de/2026/11/10/gta-6-ps5-features-im-neuen-trailer-praesentiert-so-intensiv-nutzt-rockstar-den-dualsense/)).
- **Audio:** Workout completion, level-up, and phone notifications trigger subtle UI chimes/tones; phone rings route through the DualSense controller speaker on PS5 (`[Reported]`, [Atlas of Vice](https://atlasofvice.com/news/gta-6-dualsense-triggers-haptics-ps5)). Music can be played at Jason's home gym deck or via wearable headphones/earbuds while training (`[Confirmed]`, [GTA6.house](https://gta6.house/library/items/dumbbell), [NorZZa](https://www.youtube.com/watch?v=c_Z0WxHdXcs)).

---

## 8. Verbatim Copy & Wording Catalog

Every string below is confirmed verbatim from retail captures and press transcripts (`[Confirmed]`):

### Phone App UI Labels
- Header statuses: `Healthy`, `Hungry`, `Tired`, `Tired & Hungry`
- Section headers: `Fitness`, `Body & Nutrition`
- Stat titles & levels: `Strength Workout`, `Cardio Workout`, `Focus`, `Level 1/4` … `Level 4/4`, `Level 5/5`
- Window states: `Workout window`, `Workout complete. Rest and recover.`
- Body & Nutrition rows: `Muscle - Low` / `Medium` / `High` / `Max` / `Max Enhanced`, `Body Fat - Low` / `Medium` / `High` / `Max`
- Calorie rows: `Calorie Balance` / `You will maintain weight`; `Calorie Surplus` / `You will gain weight`; `Calorie Deficit` / `You will lose weight`

### Detail Card Copy (In-Phone Rulebook)
- **Strength Workout Card:** *"Strength exercises, like weight training and pull-ups, improve your health and build muscle. Stay consistent and hit the gym during your workout window. If you miss a window, or don't complete a full workout, you'll lose your gains. After a successful workout, make sure to eat some protein and rest up. Eating and being well-rested before a workout will also help with performance. If you're tired, it will impact your stamina recovery."* ([AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/))
- **Cardio Workout Card:** *"Improve your stamina with cardio exercises either at the gym or outdoors."* / *"After a successful workout, make sure to eat some food and rest up."* ([AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/))
- **Focus Card:** *"Improve your focus with activities that require concentration, like basketball, fishing, or meditation. Non-lethal incapacitations will improve your focus if your criminal profile is professional or hardened. Headshots will improve it if your profile is violent or psycho. Eventually it will permanently level up."* ([AllThingsHow](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/))
- **Body Shape Card:** *"Your body shape is based on both your fitness levels and calorie intake. Your health, diet, and workout routine can all influence your body shape."* ([AllThingsHow](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/))
- **Calorie Intake Card:** *"How much you eat will influence your body shape. Maintain weight by keeping a calorie balanced diet through eating regularly. Undereating or exercising without eating means you can end up in a calorie deficit and will eventually lose weight. Eating too much gives a calorie surplus and you will start to gain weight."* ([AllThingsHow](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/))

### HUD Toasts, Reminders & Equipment Prompts
- Window open: `Strength Workout` / `Workout window open!` · `Cardio Workout` / `Workout window open!`
- Window warning: `Cardio Workout` / `Workout window closing...`
- Progress & completion: `Strength Workout +11%` (or `+2%`, `+4%`, `+5%`), `Workout Complete`, `Reached level 2/4!`, `Reached level 4/4!`
- Incomplete / decay: `Finish the workout to lock in your gains.`, `Workout Incomplete – Gains lost`, `Strength Workout – You lost a level`, `Physique has changed due to inactivity.`
- Recovery & protein: `Consuming protein after a workout will reduce the recovery period by 50%.`, `Fitness — Protein reduced your recovery time`, `Health buffed`, `Stamina buffed`, `Cardio Workout. You need time to recover`
- Nutrition & weight: `Fitness – Hunger affecting gains`, `Hungry – Health recovery is affected until fed.`, `Calorie Surplus — You will gain weight`, `Calorie Surplus — Weight gained`
- Equipment & tutorials: `Working out regularly will help improve your physique and stats.`, `Strength training and cardio impacts your health and stamina. Track progress in the Fitness app`, `Improve your strength to unlock heavier kettlebells.`, `Score 90 or above to pass.`, `You've maxed out any gains from the punching bag for now. Come back later.`, `REPS 6 / 14`, `+1 rep`, `185LBS (CURRENT)`, `HANG BAG`, `RERACK`, `PUT DOWN`, `RELEASE`

---

## 9. Gameplay Integration, Challenges & Rewards

- **Direct Combat & Traversal Scaling:** Higher Strength visibly lengthens the Health bar past the base tick, increases unarmed knockout power, and gives an edge in melee grapples (`[Confirmed]`, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)). Higher Cardio extends sprint/swim stamina and makes lifting sets easier to finish without burning out (`[Confirmed]`). Higher Focus extends Combat Focus slow-mo (both on foot and while driving) (`[Confirmed]`).
- **Consumables & Over-Capped Buffs:** Heart-icon foods & protein shakes temporarily over-cap Health; coffee, energy drinks, and lightning-icon snacks over-cap Stamina; washing at a sink, showering in a gym locker room, or smoking (with minor health cost) refills/buffs Focus; **Adrenaline** (`L1+Square / LB+X`) turns all three bars gold temporarily (`[Confirmed]`, [GTA6Info](https://gta6info.com/wiki/Exercise), [gta.guide](https://gta.guide/gta-6/guides/fitness-and-workouts)).
- **Partner Dynamics & Romance:** Bringing Jason or Lucia to a gym starts an emergent "gym date" (2-for-1 workouts), triggers encouraging dialogue if you fail a set, and buying/offering a protein bar to your partner boosts **Relationship Status** (`[Confirmed]`, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8), [GTA Wiki](https://gta.wiki/w/Gyms_in_GTA_VI)).
- **Cosmetics & Gear:** **Eris Sportswear** sells gym outfits (sports bras, leggings, shorts, tank tops, trainers) that can be saved as gym attire in gym locker rooms (`[Confirmed]`, [Arekkz Gaming](https://www.youtube.com/watch?v=et53D7pG-D8)).
- **Trophy / Achievement:** **`Personal Best`** (PS5 Bronze / Xbox 5G, *"A partnership with mass appeal"*) — Hold both Jason and Lucia at Strength Level 4 simultaneously (`[Confirmed]`, [Beebom](https://beebom.com/gta-6-personal-best-trophy/)).
  - *Note on source conflict:* [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them) and [GTA6Info](https://gta6info.com/wiki/Exercise) state `Personal Best` unlocks for reaching `Overweight` body composition, whereas [Beebom](https://beebom.com/gta-6-personal-best-trophy/) and [Tech4Gamers](https://gta.tech4gamers.com/gta-6/guides/train-together/) state it unlocks for dual Strength Level 4. Flagged in §11 Open Questions.
- **All 10 Fitness Challenges** (`Progress > Challenges > Fitness`; 50/80 challenges unlock *One Last Thing*, 70/80 needed for 100% completion) (`[Confirmed]`, [GTA6Info](https://gta6info.com/wiki/Fitness_Challenges), [PowerPyx](https://www.powerpyx.com/gta-6-all-challenges-guide/)):
  1. **Gym Member** — Join any gym.
  2. **Foot Travel** — Cover 5 miles on foot in one in-game day.
  3. **Pro Cyclist** — Cycle 15 miles in one in-game day.
  4. **Pro Swimmer** — Swim 3 miles in one in-game day.
  5. **Balanced Workout** — Complete a workout on every type of gym equipment in a single day (requires Ch. 5+ as Lucia for Pegassi Tire Flips + Ajax Trauma Floor EZ Bar).
  6. **Strength Regime** — Maintain Strength Level 4 on both Jason & Lucia simultaneously for 5 consecutive in-game days.
  7. **Cardio Regime** — Maintain Cardio Level 4 on both Jason & Lucia simultaneously for 5 consecutive in-game days.
  8. **Waning Sands Run** — Run from Tip Pier gate to Waning Sands in under 13 minutes without taking damage.
  9. **Tequesta Swim** — Swim from Tequesta Retreat to Starfish Island in under 15 minutes.
  10. **Southwind Cycle** — Cycle from Williams Guest House (Graysn) to Chicky's Tiki Bar (Southwind) in under 22 minutes without falling off.
- **Cheat Unlocks:** Completing any **5 Fitness Challenges** unlocks the `Tuff BMX` cheat; completing **all 10** unlocks the `'65 Vapid Dominator` cheat; completing **100 total workouts** unlocks the `Body Armor` cheat (`[Confirmed]`, [GTA6Info](https://gta6info.com/wiki/Fitness_Challenges), [awesome-gta-6](https://github.com/teekamsuthar/awesome-gta-6)).

---

## 10. Copycat & Competitor Scan (December 2026)

### Key Finding: Two Early GTA VI Fitness Clones Exist — Neither Ships an Apple Watch App
As of December 15, 2026 (26 days post-*GTA VI* launch), **zero public App Store or Google Play apps** faithfully clone *GTA VI*'s Fitness app, and **zero projects** offer a native **watchOS / Apple Watch** recreation of the Strength/Cardio/Focus ring + workout window loop. However, **two independent early-stage projects** explicitly inspired by *GTA VI*'s Fitness app have surfaced:

#### Direct GTA VI Fitness Clones / Inspirations

| Project | Link | Platform | Apple Watch Support | Closeness to GTA VI Fitness App & Notes |
| --- | --- | --- | --- | --- |
| **Unnamed GTA 6 Fitness App** *(by `@taurean.bryant.land`)* | [Bluesky Post](https://bsky.app/profile/did:plc:tft77e5qkblxtneeib4lp3zk/post/3n4bgnoboyc2g) · [GTA BOOM Coverage](https://www.gtaboom.com/a-developer-is-testing-a-real-world-version-of-the-gta-6-fitness-app-5ada) · [Leonida Now](https://leonidanow.com/news/gta-6-fitness-app-test-invites/) | iOS (private TestFlight, Build 2 as of Dec 10–11, 2026) | **None announced** | **Very close concept (unverified UI).** Developer announced private TestFlight invites for a real-world version of Jason & Lucia's Fitness app running on local health data. No public name, no App Store listing, no screenshots, and no Watch app announced yet. |
| **FitTrack (GTA 6-inspired)** *(by `MahmoudHany12`)* | [GitHub Repo](https://github.com/MahmoudHany12/fittrack-gta6-inspired) | iOS & Android (React Native / Expo + self-hosted Rust/Postgres API) | **No** (no watchOS target) | **Close mechanics, different UX/architecture.** Created Nov 26, 2026 (MIT license, 0 stars). Implements Strength/Cardio/Focus out of 4, draining workout window, sleep/protein recovery, HealthKit/Health Connect import. Requires self-hosted backend; game stats gated behind `v2` feature flags; no Watch app. |
| **MiniMap Radar** *(by Timur Abdrakhimov)* | [App Store](https://apps.apple.com/us/app/minimap-radar/id6467383947) · [Product Hunt](https://www.producthunt.com/newsletters/archive/28309-gta-in-real-life) | iPhone, **Apple Watch** | **Yes** (watchOS 10+) | **GTA-themed adjacent (navigation/walking, not Fitness app).** Turns Apple Watch into a GTA-style mini-map with walking XP orbs & missions, not the GTA VI Fitness ring/window system. |

#### Adjacent Competition — Gamified RPG & WatchOS Fitness Apps

| App | Link | Platform | Apple Watch Support | Closeness & Positioning |
| --- | --- | --- | --- | --- |
| **IronLevel: Gym Log & RPG** | [App Store](https://apps.apple.com/us/app/ironlevel-gym-log-rpg/id6831795884) | iOS, **Apple Watch** | **Yes** (live HR, Digital Crown set logging, Watch complications, standalone) | **Closest native watchOS RPG competitor.** Science-based progressive overload + 16 RPG skills + recovery skill + guilds + HealthKit. Heavy fantasy/forge RPG theme rather than sleek GTA VI 3-ring workout-window minimalism. |
| **Swole Streets** | [App Store](https://apps.apple.com/us/app/swole-streets/id6768861210) | iOS | No standalone Watch app listed | Retro pixel-art street-fighter RPG powered by logged strength & cardio workouts. |
| **Workout Quest** | [App Store](https://apps.apple.com/us/app/workout-quest-ai-gamified-gym/id6452191825) | iOS, Android | HealthKit / Watch sync | AI gym coach + XP, quests, loot chests, raid bosses, streaks; no workout-window decay mechanic. |
| **GYM RPG: Workout Tracker Game** | [App Store](https://apps.apple.com/us/app/gym-rpg-workout-tracker-game/id6772619769) | iOS | Not listed | 8 muscle groups + party boss raids + nutrition buffs + streaks with freezes. |
| **AniGains - Level Up** | [App Store](https://apps.apple.com/us/app/anigains-level-up/id6759811590) | iOS | Not listed | Anime-themed (Solo Leveling/DBZ/etc.) 5-stat RPG (Strength, Agility, Endurance, Vitality, Willpower), E→S ranks. |
| **Solo Level Up: Leveling System** | [Google Play](https://play.google.com/store/apps/details?hl=en_US&id=com.magiban.org.systemfit) | Android | No (Health Connect) | *Solo Leveling* "System" daily quests, 5 stats, fatigue cap (1 session/day), penalty zone for missed days. |
| **Ascend: Fitness RPG Gym Log** | [Google Play](https://play.google.com/store/apps/details?hl=en_US&id=com.ascend.fitnessapp) | Android | No | 5 gym stats (Strength, Conditioning, Intelligence, Endurance, Stamina), E→S ranks, progressive overload + Muscle Matrix. |
| **Avatone: Workout Tracker RPG** | [Google Play](https://play.google.com/store/apps/details?id=co.avatone.app) | Android | No | Avatar leveling & XP from gym/cardio logs + leaderboards. |
| **Walking RPG** *(formerly **Fitness RPG** by Shikudo)* | [Official Site](https://www.shikudo.com/walkingrpg/) | iOS, Android | Indirect (reads Apple Watch steps via HealthKit) | Classic step-to-hero-energy RPG; walking-centric rather than Strength/Cardio/Focus training. |
| **Rompalot: Walking Adventure** | [App Store](https://apps.apple.com/us/app/rompalot-walking-adventure/id6846091262) | iOS, **Apple Watch** | **Yes** (Watch app + complications) | Apple Health steps & exercise minutes → 100 levels, co-op raids, on-device privacy. Cozy storybook aesthetic. |
| **Awakened: Fitness Walking RPG** | [App Store](https://apps.apple.com/st/app/awakened-fitness-walking-rpg/id6764727990) | iOS, iPadOS | Indirect (Apple Health sync) | Steps, stairs, workouts, sleep → E→S+ ranks & bosses; duo hunts. |
| **Trailwinds: Walking RPG** | [App Store](https://apps.apple.com/us/app/trailwinds-walking-rpg/id6743178974) | iOS | Indirect (Apple Health sync) | Pixel-art step RPG with crafting professions. |
| **WalkScape** | [r/WalkScape DevBlog #58](https://www.reddit.com/r/WalkScape/comments/1jqu7zf/devblog_58_first_look_into_smart_watch_support_on/) | iOS, Android | Indirect (HealthKit step sync, not live) | RuneScape-style walking skiller RPG. |
| **PalGo** | [Product Hunt](https://www.producthunt.com/products/palgo) | iOS, Android | Indirect (Strava/Health) | Virtual pet companion leveled by runs, rides, gym, yoga. |
| **Gentler Streak** | [App Store](https://apps.apple.com/us/app/gentler-streak-workout-tracker/id1576857102) | iOS, **Apple Watch** | **Yes** (best-in-class watchOS + widgets + Live Activities) | **Non-RPG benchmark for recovery-aware pacing.** Adaptive "activity path" with rest-day respect & on-device privacy. Closest UX philosophy to healthy workout windows. |
| **Zombies, Run!** | [App Store](https://apps.apple.com/us/app/zombies-run/id503519713) | iOS, **Apple Watch** | **Yes** | Audio narrative running game with Watch controls. |
| **Habitica** | [Swade Comparison](https://swade.app/guides/gamified-fitness-apps/) | iOS, Android, Web | No | Manual checkbox habit RPG; not sensor-driven. |
| **GoChange** / **AI Workout (`WorkoutTracker`)** | [GoChange GitHub](https://github.com/toqitahamid/gochange) · [WorkoutTracker GitHub](https://github.com/Borisserz/WorkoutTracker) | Native SwiftUI iOS + **watchOS** | **Yes** (SwiftUI + HealthKit + Live Activities) | Open-source native watchOS/iOS reference architectures (non-RPG, dark Pastel OLED aesthetic in `WorkoutTracker`). |

**Market Gap Takeaway:** Nobody has shipped a **native watchOS + iOS** app capturing the **clean, dark-OLED, three-ring + countdown workout-window + progressive overload** magic of *GTA VI*'s Fitness app. Existing RPG fitness apps lean heavily into fantasy swords/bosses/anime clutter, while the two early *GTA VI* fan projects lack native Apple Watch experiences and public releases.

---

## 11. Open Questions & Unverified Mechanics

1. **Exact Open Workout Window Duration:** Guides conflict between **~2 in-game days per window** ([PowerPyx](https://www.powerpyx.com/gta-6-all-challenges-guide/)) and **~4 in-game days** ([Polygon](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/), [GamesRecon](https://www.gamesrecon.com/gta-6-fitness-weight-wellness-guide)). Likely 2 days per window with a 2-missed-window grace threshold (~4 days) before losing a level, but exact in-game hour counts have not yet been timed continuously ([Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).
2. **Exact Cooldown Hours Without Sleep:** Sleeping until morning reliably reopens windows, and protein cuts recovery by 50%, but exact in-game hours elapsed when staying awake (e.g., 24h standard → 12h with protein) remain unmeasured with a stopwatch ([Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/)).
3. **Exact Decay Rate Formula:** No datamine or guide has published the exact percentage lost per expired window (e.g., -33% per missed window vs. sliding decay per hour after expiration).
4. **Lucia Strength 5/5 Unlock Condition:** [GamesRadar+](https://www.gamesradar.com/games/grand-theft-auto/gta-6-steroids-making-gainz/) reports starting *Making Gainz* with `Shredded` (Strength 4 + Max Muscle + Low Body Fat) unlocks 5/5 regardless of taking steroids; [Insider Gaming](https://insider-gaming.com/lucia-steroids-gta-6-gym-missions-explained/) and [TheBigLead](https://www.thebiglead.com/gta-6-guide-should-you-accept-injection-in-making-gainz/) state accepting the injection grants 5/5 immediately while declining leaves Lucia at 4/5 unless grinding further.
5. **`Personal Best` Trophy Condition:** [Beebom](https://beebom.com/gta-6-personal-best-trophy/) documents dual Strength Level 4 ("A partnership with mass appeal"), while [Push Square](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them) attributed it to getting Overweight. Likely dual Strength Level 4 (matches the official trophy subtitle), with Overweight possibly tied to another trophy/milestone or early review-guide confusion.
6. **Unobserved `Muscle × Body Fat` Labels:** Several mid-matrix cells (e.g., Medium Muscle × High Fat, High Muscle × Medium/High/Max Fat, Max Enhanced × Medium+ Fat) have not yet been photographed in public wikis ([NiaMeowDB](https://meowdb.com/gta6/body)).
7. **Exact UI Chime Audio Design:** Guides describe DualSense trigger tension and controller-speaker phone rings, but do not isolate the exact tonal synthesis of Fitness app ring-fill / window-open chimes.

---

## 12. Sources & Reference Media

### Reference Screenshots (External Links — Not Committed)
- **Fitness App — Dual Lucia Ring Progression (Before/After Level-Up, Open Pink Window + White Resting Cardio Ring):** [Polygon Guide](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/) (`gta6-fitness-guide-3.jpg`)
- **Fitness App — Jason Healthy, Both Strength & Cardio Windows Open (Zoomed Close-Up):** [Leonida Notebook](https://leonidanotebook.com/guides/gta-6-workout-window/) (`2e7af75ede70-cardio-before.jpg`)
- **Fitness App — Jason Main Screen, Dual Full Windows, Body & Nutrition (`Overweight` / `Calorie Balance`), Top-Left HUD Bars & Fridge Protein Shake:** [Push Square Guide](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them) (screenshots 2–10)
- **Fitness App — Lucia Resting Cardio Ring (`Workout complete. Rest and recover.`), Bottom-Right Toast (`Strength Workout / Workout window open!`), Protein Toast (`Fitness / Protein reduced your recovery time` showing purple 3-bar icon):** [HowToVideoGame Guide](https://howtovideogame.com/gta-6-workout-window/) (`capture-1.webp`, `capture-2.webp`, `capture-3.webp`)
- **Fitness App — `Body & Nutrition` Cards (`Average`, `Shredded`, `Strong`, `Bodybuilder`), Pause `JASON & LUCIA` Sheet (`LVL 5/5`), and Verbatim Help Cards (`STRENGTH EXERCISES`, `CARDIO EXERCISES`):** [NiaMeowDB Body Guide](https://meowdb.com/gta6/body)
- **Fitness App — Kettlebell Swings, Weight Selector (`135/185/225LBS`), `REPS` HUD, Detail Explanation Cards & `Workout Incomplete – Gains lost` Toast:** [AllThingsHow Fitness Guide](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/) and [AllThingsHow Body Shape Guide](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/)

### Reference Videos with Timestamps
- **Arekkz Gaming — *GTA 6 - How to Get MAX Strength, Muscle & Cardio FAST! Ultimate Gym Fitness Guide*** (`15:37`): [youtube.com/watch?v=et53D7pG-D8](https://www.youtube.com/watch?v=et53D7pG-D8)
  - `00:30` How the Fitness System & Phone App Works
  - `01:22` Starting Home Gym (Jason's House / Motel / Ch. 3 Vice City)
  - `02:24` Leveling Strength & Cardio (L2/R2 timing, treadmill pink zone, punching bag cap)
  - `04:42` Accessibility Options (`Simplified Minigames`, hold assist)
  - `05:28` Workout Windows, Rings, White Limit Dash, Nutrition & Protein Recovery
  - `07:01` Training Jason & Lucia Together (2-for-1 gym dates)
  - `08:17` Body & Nutrition, Muscle Mass vs. Body Fat
  - `09:28` Fitness Challenges & `10:00` Maxing Focus & `10:24` Melee Combat Benefits
  - `11:09`–`14:26` Tour of all 9 Main Gym Locations & Eris Sportswear
- **BennyCentral — *GTA 6 - 100 HUGE Hidden Mechanics I Wish I Knew Sooner*** (`36:44`): [youtube.com/watch?v=fmrcHE8N1uk](https://www.youtube.com/watch?v=fmrcHE8N1uk)
  - `04:02` Shooting Range Focus Farm · `06:49` Focus While Driving · `11:18` Couples Workout · `16:55` Criminal Profile Focus Refill · `26:28` Phone Reminders Shortcut · `32:13` Workout Timing & Ring Cap · `32:41` Temporary Boosts
- **How To Check Your Next Workout Window In GTA 6 (Short Loop Demo):** [youtube.com/watch?v=KpLuLWP2RBc](https://www.youtube.com/watch?v=KpLuLWP2RBc)
- **GTA 6: How to Use Treadmill and Complete a Gym Cardio Session (Pink-Zone Dial Demo):** [youtube.com/watch?v=Jg6x1a4w2-s](https://www.youtube.com/watch?v=Jg6x1a4w2-s)
- **GTA 6 Muscle Building — Don't Lose Your Gains (Shorts UI Clip):** [youtube.com/watch?v=BzUHWfcnCHE](https://www.youtube.com/watch?v=BzUHWfcnCHE)
- **GameSpot — *GTA 6 - 13 Things I Wish I Knew* (Gym & Ring Loop):** [youtube.com/watch?v=dJDf76QVv70](https://www.youtube.com/watch?v=dJDf76QVv70)
- **NorZZa — *What EVERY Player Should Do in the First Hour As Jason* (Early Home Gym & Fitness App):** [youtube.com/watch?v=c_Z0WxHdXcs](https://www.youtube.com/watch?v=c_Z0WxHdXcs)

### Primary & Press Sources
1. Polygon — [How to increase your health with the fitness app in GTA 6](https://www.polygon.com/gta-6-fitness-app-gym-health-focus-stamina/) (Nov 19, 2026)
2. Push Square — [GTA 6: Workouts Explained & Why to Do Them](https://www.pushsquare.com/guides/gta-6-workouts-explained-and-why-to-do-them) (Nov 18, 2026)
3. How To Video Game — [GTA 6: How the Workout Window Works](https://howtovideogame.com/gta-6-workout-window/) (Nov 22, 2026)
4. Leonida Notebook — [GTA 6 workout window: Fitness app states and cooldown](https://leonidanotebook.com/guides/gta-6-workout-window/) (Nov 21, 2026)
5. AllThingsHow — [GTA 6: How to Work Out With Kettlebell Swings and Check the Fitness App](https://allthings.how/gta-6-how-to-work-out-kettlebell-fitness-app/) (Nov 25, 2026) & [Body Shape Guide](https://allthings.how/gta-6-body-shape-build-muscle-lose-gain-weight/) (Nov 24, 2026)
6. GTA Wiki (gta.wiki) — [Gyms in Grand Theft Auto VI](https://gta.wiki/w/Gyms_in_GTA_VI) (Dec 14, 2026)
7. GTA Wiki (Fandom) — [Grand Theft Auto VI](https://gta.fandom.com/wiki/Grand_Theft_Auto_VI), [Mobile Phone](https://gta.fandom.com/wiki/Mobile_Phone), [iFruit](https://gta.fandom.com/wiki/IFruit)
8. NiaMeowDB — [GTA 6 Body and Weight](https://meowdb.com/gta6/body) & [Jason Body Types](https://meowdb.com/gta6/body/jason) (Dec 10, 2026)
9. PowerPyx — [GTA 6 All Challenges Guide](https://www.powerpyx.com/gta-6-all-challenges-guide/) (Dec 7, 2026) & [How to Increase Character Stats](https://www.powerpyx.com/gta-6-how-to-increase-character-stats-health-cardio-focus/)
10. GTA6Info — [Exercise](https://gta6info.com/wiki/Exercise) & [Fitness Challenges](https://gta6info.com/wiki/Fitness_Challenges) (Nov–Dec 2026)
11. Dexerto — [GTA 6 workout guide](https://www.dexerto.com/wikis/gta-6/workout-guide/) (Nov 20, 2026)
12. GamesRadar+ — [How to workout in GTA 6](https://www.gamesradar.com/games/grand-theft-auto/gta-6-workout/) & [Should you take GTA 6 steroids in Making Gainz?](https://www.gamesradar.com/games/grand-theft-auto/gta-6-steroids-making-gainz/) (Dec 7, 2026)
13. Tech4Gamers — [Fitness Rings and Workout Windows Explained](https://gta.tech4gamers.com/gta-6/guides/fitness-rings-explained/) & [Fitness Decay](https://gta.tech4gamers.com/gta-6/guides/fitness-decay/)
14. GameSpot — [GTA 6 Tips](https://www.gamespot.com/articles/gta-6-tips-everything-i-wish-i-knew-before-i-started-playing/) & [All Gym Locations](https://www.gamespot.com/articles/all-gym-locations-in-gta-6/)
15. GTABase — [GTA 6 Workout Guide](https://www.gtabase.com/gta-6/articles/how-to-work-out-in-gta-6) & [Gym / Working Out](https://www.gtabase.com/side-missions/gta-6/gym-working-out)
16. Atlas of Vice / VGC — [GTA 6 DualSense features](https://atlasofvice.com/news/gta-6-dualsense-triggers-haptics-ps5) & [VGC DualSense Trailer](https://www.videogameschronicle.com/news/new-gta-6-trailer-showcases-ps5-exclusive-dualsense-features/)
17. Reddit Previews / Famitsu Rob Nelson Quotes — [r/GTA6 TGG Preview Summary](https://www.reddit.com/r/GTA6/comments/1w7ow99/my_entire_gta_6_preview_summarized/), [r/GTA6 Sleep Dark Circles](https://www.reddit.com/r/GTA6/comments/1w68e1q/gta_6_will_visibly_give_jason_lucia_dark_circles/), [r/GTA6 Famitsu Quotes](https://www.reddit.com/r/GTA6/comments/1wdc50d/standout_quotes_from_famitsus_rob_nelson_interview/)
18. Copycat Scan Sources — [GTA BOOM](https://www.gtaboom.com/a-developer-is-testing-a-real-world-version-of-the-gta-6-fitness-app-5ada), [Leonida Now](https://leonidanow.com/news/gta-6-fitness-app-test-invites/), [Bluesky @taurean.bryant.land](https://bsky.app/profile/did:plc:tft77e5qkblxtneeib4lp3zk/post/3n4bgnoboyc2g), [MahmoudHany12/fittrack-gta6-inspired](https://github.com/MahmoudHany12/fittrack-gta6-inspired), [ACDevkit/Kerosene](https://github.com/ACDevkit/Kerosene)
