# 3. Task board (easy view)

Last updated: 2026-12-08 · Master copy with full details: `docs/PLAN.md` §5

Legend: ✅ done · 🟡 in progress · ⬜ to do · ⛔ blocked (waiting on a decision)
Priority: **P0** looks broken / must fix · **P1** core quality · **P2** polish · **P3** later

## Summary

| Workstream | Total | Done | To do | Blocked by |
|---|---|---|---|---|
| M: 3D models & animation | 10 | 1 | 9 | Q1 (for M4, M6) |
| V: Voice-over | 6 | 0 | 6 | Q2 |
| U: UI / text | 7 | 0 | 7 | Q3 (for U1, U2) |
| F: Fixes | 6 | 0 | 6 | none |
| R: Release | 4 | 0 | 4 | V tasks |
| **All** | **33** | **1** | **32** | |

---

## M: 3D models & animation (main focus)

| ID | Pri | Status | Task in simple words | Can start? |
|---|---|---|---|---|
| M0 | P0 | ✅ | Tail was sticking out in front. Fixed. | done |
| M1 | P0 | ⬜ | Make simple bodies move better: no arms through body, breathing, opposite arm/leg walk, head snaps back on hit, real fall + get up, tail sways | **yes, now** |
| M2 | P0 | ⬜ | "Adapter" file so the game can swap simple body ↔ real 3D model | **yes, now** |
| M3 | P1 | ⬜ | Fixed list of animation names every model must have | yes |
| M4 | P1 | ✅ | Choose how to get models → free Blender base-fighter pipeline (Q1) | done |
| MB1 | P0 | ✅ | Base fighter body in a suit, blockout in Blender | done |
| MB2 | P1 | 🟡 | Refine body → export GLB → test Mixamo rig | refine done; export next |
| MB3 | P1 | ⬜ | Rigged body into Godot via adapter, 30+ FPS on phone | after MB2, M2 |
| MB4 | P1 | ⬜ | Toon shader + outline in Godot | after MB3 |
| MB5 | P1 | 🟡 | Animal heads: Sheru (first pass done), Vikrant, Karan, then gangs | in progress |
| MB6 | P1 | ⬜ | ~25 Mixamo fight animations, then boss moves | after MB2 |
| MB7 | P2 | ⬜ | Blender portraits for VS screen / UI | after MB5 |
| M5 | P1 | ⬜ | Import guide + folder layout for models | after M3 |
| M6 | P1 | ⬜ | First real model: Sheru, then Vikrant, then gangs | after M2, M4, M5 |
| M7 | P2 | ⬜ | Better hit effects: sparks, shockwave, dust, camera zoom | yes |
| M8 | P2 | ⬜ | Unique finisher per boss | after M6 |
| M9 | P2 | ⬜ | Better arena buildings and lighting | yes |

## V: Voice-over

| ID | Pri | Status | Task | Can start? |
|---|---|---|---|---|
| V1 | P1 | ⬜ | Freeze the 42-line script (table in PLAN.md) | **yes, now** |
| V2 | P1 | ⬜ | Recording rules (48 kHz mono WAV, 3 takes for shouts) | yes |
| V3 | P1 | ⬜ | Script that cleans + converts recordings into the game | yes |
| V4 | P1 | ⛔ | Check cutscene timing after new voices | after new voices |
| V5 | P1 | ⛔ | Remove old robot voices, update licence list | after new voices |
| V6 | P2 | ⬜ | More fight shouts (3 per enemy), random, no repeats | after Q2 |

## U: UI / text

| ID | Pri | Status | Task | Can start? |
|---|---|---|---|---|
| U1 | P1 | ⛔ | Rewrite all on-screen text in one punchy style; put all text in one file | after Q3 (partly now) |
| U2 | P1 | ⛔ | Hindi (Devanagari) font | after Q3 |
| U3 | P1 | ⬜ | Painted portraits, textured bars, VS background | yes (needs art) |
| U4 | P2 | ⬜ | Character roster screen | yes |
| U5 | P2 | ⬜ | Pause menu + settings (volume, buttons, vibration) | yes |
| U6 | P2 | ⬜ | Tutorial for stage 1 | yes |
| U7 | P2 | ⬜ | Phone vibration on hits | yes |

## F: Fixes / tech debt

| ID | Pri | Status | Task | Can start? |
|---|---|---|---|---|
| F1 | P0 | ⬜ | App icon (512×512) | **yes, now** |
| F2 | P1 | ⬜ | Test touch controls on the real phone | yes (needs you + phone) |
| F3 | P1 | ⬜ | Bug: a second fight started by itself after defeat in one test | yes |
| F4 | P2 | ⬜ | "Resources still in use" warning at exit | yes |
| F5 | P2 | ⬜ | Difficulty balance with upgrades | yes |
| F6 | P2 | ⬜ | Add version number to save file | yes |

## R: Release

| ID | Pri | Status | Task |
|---|---|---|---|
| R1 | P3 | ⬜ | Release signing key (kept out of the repo) |
| R2 | P3 | ⛔ | Replace all non-commercial assets, check licences (needs V done) |
| R3 | P3 | ⬜ | Store page, privacy policy, age rating |
| R4 | P3 | ⬜ | AAB build + Play Console internal testing |

## Dependency map

```
Q1 decision ──► M4 ──┐
M3 ──► M5 ───────────┼──► M6 (Sheru real model) ──► M8 (boss finishers)
M2 adapter ──────────┘
M1 (polish now, independent)

Q2 decision ──► V6, new recordings ──► V4, V5 ──► R2 ──► Release
V1 ──► V2 ──► V3 ─────────┘

Q3 decision ──► U1, U2
```
