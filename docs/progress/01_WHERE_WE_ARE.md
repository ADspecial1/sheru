# 1. Where we are right now

Last updated: 2026-12-08 · Current build: **v0.5.1** (Android version code 6)

## The progress bar

```
Prototype     Playable loop    Real art        Real voice      Polish        Release
 v0.1-0.4        v0.5           (models)         (VO)          (UI, FX)      (Play Store)
[##########] [##########]    [..........]    [..........]   [#.........]  [..........]
   DONE          DONE        NOT STARTED      NOT STARTED     STARTED       NOT STARTED
                   ^
                YOU ARE HERE
```

**In one sentence:** the game *works* from start to end of Chapter 1 on the phone,
but it still *looks and sounds* like a prototype.

## What works today (tested on the phone)

| Area | State |
|---|---|
| Game flow | Menu → intro cutscene → story + upgrade shop → VS screen → fight → back to story. Loops for 6 stages. |
| Chapter 1 | 6 stages: Hyena gang → Jackal gang → Rhino bouncers → **Boss Karan** → Leopard squad → **Final boss Vikrant** (with rage phase) |
| Fighting | Punch combos, kick, block, dodge, roar (DAHAAD), enemy AI with different personalities per enemy |
| Mortal-Kombat-style rules | Rounds (bosses are best of 3), 60-second timer, finisher "SHER KA FAISLA", combo counter, "BEDAAG JEET" (flawless) bonus |
| HUD and screens | Slanted health bars, timer, round crests, VS screen, menu, upgrade shop |
| Sound | Synthesized hit/roar/coin sounds, menu + fight music, 42 Hindi voice lines (placeholder) |
| Free roam | Walk around a city block, drive a car. Reached from the menu. |
| Phone build | APK builds, installs and runs at ~37 FPS on the test phone (Mali-G57) |

## What is weak (your feedback, 2026-12-08)

| # | Problem | Why | Fix plan |
|---|---|---|---|
| 1 | **Characters look primitive** (capsule people) | All bodies are built from simple shapes in code (`beast.gd`), no real 3D model | Tasks **M1–M6**. Needs your decision Q1. **Main focus.** |
| 2 | **Voice is bad** | It is free robot TTS (Piper). Also its licence is **non-commercial**: we cannot sell the game with it | Tasks **V1–V6**. Needs your decision Q2. |
| 3 | **UI text is "okish"** | Plain font, flat shapes, no painted art | Tasks **U1–U3**. Needs decision Q3. |

## Small issues found while making this folder

- `project.godot` still says `config/version="0.1"`, but the phone build says 0.5.1. Harmless; fix at next build.
- The story doc (`docs/STORY_MODE.md`) plans **5 acts, 30 missions** with driving, racing and choices.
  The game today builds Chapter 1 as **6 fight stages** instead. That is fine for now, but we should
  agree which plan is the real one (added to file 04 as Q5).
- No app icon yet (task F1).

## Numbers

| Thing | Count |
|---|---|
| Code files (GDScript) | 22 files, about 4,700 lines |
| Voice lines | 42 (placeholder) |
| Fight stages | 6 (Chapter 1) |
| Tasks in plan | 33 total · 1 done · 0 in progress · 32 to do |
| Decisions waiting on you | 5 |
