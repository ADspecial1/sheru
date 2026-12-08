# 2. Roadmap: the full journey

Last updated: 2026-12-08

The game is built in **phases**. Each phase has a goal and a clear "done" test.

```
PHASE 1   PHASE 2      PHASE 3         PHASE 4       PHASE 5        PHASE 6
Prototype Playable  →  Looks good   →  Sounds good → Feels good  →  Release
 DONE      DONE        NEXT (main)     (parallel)    (polish)       (Play Store)
```

---

## Phase 1: Prototype (v0.1 to v0.4) ✅ DONE

- Goal: prove the game runs on a phone.
- Built: project setup, Android export, free roam with car, first fight mode, intro cutscene, sounds, placeholder Hindi voices.

## Phase 2: Playable loop (v0.5) ✅ DONE

- Goal: one full chapter you can play start to finish.
- Built: MK-style HUD, rounds, timer, finisher, VS screen, 6 stages, 2 bosses.
- Proof: AI auto-player cleared stage 0 with finisher and stage 3 over 2 rounds; installed on phone.

## Phase 3: Looks good (3D models + animation) ⏳ NEXT, MAIN FOCUS

- Goal: characters look like real stylised lions/tigers in suits, with real animations.
- Steps:
  1. **M1** Make the current simple bodies move better (no arms through body, breathing, proper fall and get-up). *Can start now.*
  2. **M2** Build an "adapter" so the game can use either the simple body **or** a real 3D model. *Can start now.*
  3. **M3** Write the list of animations every model must have (idle, walk, punch, kick, block, hit, KO …).
  4. **M4** Decide where models come from (buy / AI-generate / make in Blender). ⛔ *Waits on your decision Q1.*
  5. **M5** Import pipeline: how a model file gets into the game.
  6. **M6** First real character: **Sheru**. Then Vikrant, then the gangs.
  7. **M7–M9** Better hit effects, unique boss finishers, better arenas.
- Done when: Sheru looks like a real character on the phone, at 30+ FPS.

## Phase 4: Sounds good (voice-over) ⏳ CAN RUN IN PARALLEL

- Goal: good Hindi voices that we are **legally allowed to sell**.
- Steps: freeze the script (V1) → recording rules (V2) → processing script (V3) → check cutscene timing (V4) → remove old voices (V5) → more fight shouts (V6).
- ⛔ Waits on your decision Q2 (real actors or paid TTS).

## Phase 5: Feels good (UI + fixes + polish)

- UI: better text and one writing style (U1), Hindi font (U2), painted portraits and frames (U3), roster screen, pause/settings, tutorial, phone vibration (U4–U7).
- Fixes: app icon (F1), touch testing on phone (F2), a strange auto-replay bug (F3), small cleanups (F4–F6).

## Phase 6: Release

- Release signing key, licence check of every asset, store page, privacy policy, age rating, Play Console test track (R1–R4).
- ⛔ Cannot release until Phase 4 replaces the non-commercial voices.

---

## Bigger story roadmap (from STORY_MODE.md)

| Release | Content | State |
|---|---|---|
| v0.1 Prototype | Sheru, movement, camera, roar, car, city block | ✅ done |
| v0.5 Episode 1 | Act 1 | 🟡 Built as 6 fight stages, not the 5 story missions in the doc (see Q5) |
| v1.0 Launch | Acts 1–2 + Boss Karan + free roam basics | ⬜ not started |
| Updates | One act every 4–6 weeks (5 acts total) | ⬜ later |
