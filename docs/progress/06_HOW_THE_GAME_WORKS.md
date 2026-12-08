# 6. How the game works (simple map)

Last updated: 2026-12-08

## The story in 3 lines

Sheru (lion) is the son of **Rana "Bade Sarkar"**, king of the city Rudrapur.
Karan (hyena king) kills Rana, helped by stepmother **Meera** (tigress) and her son **Vikrant** (tiger).
Sheru fights through the gangs to take back his father's crown. Full story: `docs/STORY_MODE.md`.

## Screen flow

```
          ┌──────────── Free roam (walk + drive) ◄── from menu
          │
MENU ──► CUTSCENE ──► INTERLUDE ──► VERSUS ──► FIGHT ──► back to INTERLUDE
       (dad killed)  (story text   (VS card)  (troops     (next stage)
                      + upgrades)              → boss)
                                    × 6 stages = Chapter 1
```

## Chapter 1 stages

| # | Stage | Enemies |
|---|---|---|
| 1 | GALI KE KUTTE | 3 hyenas |
| 2 | JACKAL GANG | 3 jackals (fast) |
| 3 | GODOWN KE HAATHI | 2 rhinos (heavy) |
| 4 | **BOSS: KARAN, Hyena King** | Karan (best of 3 rounds) |
| 5 | CHEETAH SQUAD | 2 leopard elites |
| 6 | **FINAL: VIKRANT, Khoon Ka Bhai** | Vikrant, with rage phase |

## Which file does what

| Part of the game | File(s) |
|---|---|
| Save, upgrades, switching screens | `scripts/game.gd` |
| Sounds, music, voices | `scripts/audio.gd` |
| Building the animal bodies (the "capsule people") | `scripts/beast.gd` |
| One fighter: moves, AI, poses | `scripts/fighter.gd` |
| The fight itself: waves, rounds, timer, finisher, camera | `scripts/fight.gd` |
| Health bars + touch buttons | `scripts/fight_hud.gd` |
| VS screen | `scripts/versus.gd`, `versus_ui.gd` |
| Stages, enemies, their stats | `scripts/campaign.gd` |
| Intro cinematic (13 shots) | `scripts/cutscene.gd`, `cutscene_overlay.gd` |
| Menu, story + upgrade screen | `scripts/menu*.gd`, `interlude*.gd` |
| Colours, fonts, buttons, icons | `scripts/ui_kit.gd` |
| Fight backgrounds | `scripts/arena.gd` |
| Free roam | `scripts/freeroam.gd`, `player.gd`, `car.gd`, `camera_rig.gd`, `hud.gd` |
| Make sound effects + music | `tools/gen_audio.py` |
| Make placeholder voices | `tools/gen_voices.py` |

Everything is built **in code**. There are almost no scene files or 3D model files yet.
That is why the characters look simple, and why Phase 3 (real models) matters.

## Tools used

| Tool | Use |
|---|---|
| Godot 4.7.2 (Mobile renderer) | Game engine |
| GDScript | Game code |
| Python + Piper | Sound + placeholder voice generation |
| ffmpeg | Convert audio, make screenshot sheets |
| adb | Install and test on the Android phone |

Exact commands: `docs/PLAN.md` §2.

## Rules to remember

- **Our own game.** Inspired by fighting-game styles, but no copied characters, art, names or code.
- Phone must stay at **30+ FPS** in fights.
- Voice file names are fixed. A new recording must keep the same name (e.g. `ann_ko.ogg`).
- Current voices are **non-commercial**: replace before selling.
