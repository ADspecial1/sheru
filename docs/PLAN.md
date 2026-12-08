# SHERU: KHOON KA TAAJ — MASTER PLAN (single source of truth)

> **Any AI agent (Claude, ChatGPT, Cursor, Copilot…) or human working on this repo: read §0–§3 first, then pick a task from §5.**
> Update this file in the same change as your work. This file is the hand-off between sessions and between agents.
> Human-readable status view: `docs/progress/` (start at its README). Refresh it when a task closes or a version ships.

---

## 0. Agent protocol (how to "transact" through this file)

1. **Read** §1 (snapshot), §2 (commands), §3 (rules/gotchas) before touching code.
2. **Claim** a task: change `[ ]` → `[~]` and append `(claimed: <agent>, <YYYY-MM-DD>)`.
3. **Do** the task. Small, verifiable steps. Never rename voice/audio file ids (game loads them by name).
4. **Verify** with the commands in §2 (parse check + autoplay render at minimum). Look at the frames.
5. **Close**: `[~]` → `[x]`, add one line to §7 Log: date · agent · task id · what changed · how verified.
6. **Blocked / need a human decision?** Put it in §6 Open questions, do not guess.
7. Unclear request from the user → write your interpretation into the task before starting.

Status keys: `[ ]` todo · `[~]` in progress · `[x]` done · `[!]` blocked (reason in §6)
Priority: **P0** breaks the game / looks broken · **P1** core quality · **P2** polish · **P3** later

---

## 1. Snapshot (v0.5, 2026-12-08)

- **Engine:** Godot 4.7.2, Mobile renderer, GDScript. Everything is built procedurally in code (no .tscn except `main.tscn`).
- **Target:** Android landscape, arm64. Package `com.sherugame.khoonkataaj`. Test phone: Mali-G57, ~37 FPS at `scaling_3d/scale=0.7`.
- **Flow:** menu → cutscene (dad Rana killed) → interlude (story + upgrade shop) → **versus** → fight (troops → boss, MK-style rounds/timer/finisher) → interlude … 6 stages = Chapter 1. Free roam is reachable from the menu.
- **Story:** `docs/STORY_MODE.md`. Sheru (lion) vs stepbrother Vikrant (tiger), stepmother Meera, father Rana "Bade Sarkar".
- **Works:** full loop on the phone, Hindi VO placeholders, synthesized SFX/music, MK-style HUD, VS screen, finisher "SHER KA FAISLA", BEDAAG JEET bonus.
- **Weakest areas (user feedback 2026-12-08):**
  1. 3D models + animation look primitive (capsule people). ← **main focus**
  2. Voice-over quality is bad (TTS placeholder, non-commercial licence).
  3. UI text is "okish". Needs a proper art pass.

### File map

| File | Role |
|---|---|
| `scripts/game.gd` | Autoload `Game`: save, upgrades, `goto(screen)`, debug args |
| `scripts/audio.gd` | Autoload `Audio`: `sfx()`, `voice()`, `announce()`, `music()` |
| `scripts/beast.gd` | `Beast.build(kind,…)`: procedural animal-people. Pivots `LegL LegR ArmL ArmR Head Tail` |
| `scripts/fighter.gd` | Fighter state machine (`S.IDLE…DAZED`), moves, AI, procedural `_pose()` |
| `scripts/fight.gd` | Fight director: waves, rounds, timer, finisher, camera, hit FX |
| `scripts/fight_hud.gd` | MK-style HUD + touch controls (all `_draw`) |
| `scripts/versus.gd` / `versus_ui.gd` | VS screen |
| `scripts/campaign.gd` | Stages, enemies, stats, story text |
| `scripts/cutscene.gd` / `cutscene_overlay.gd` | Intro cinematic (13 shots) |
| `scripts/menu*.gd`, `interlude*.gd` | Menu, stage/upgrade screen |
| `scripts/ui_kit.gd` | `UIKit`: colours, fonts, icons, buttons, portraits |
| `scripts/arena.gd` | Fight backgrounds |
| `scripts/freeroam.gd`, `player.gd`, `car.gd`, `camera_rig.gd`, `hud.gd` | Free roam mode |
| `tools/gen_audio.py` | SFX + music synthesis → `tools/out/*.wav` |
| `tools/gen_voices.py` | Placeholder Hindi TTS (Piper). `LINES` = master VO list |
| `assets/audio/{sfx,music,vo}/*.ogg` | Runtime audio, loaded by id |
| `assets/fonts/` | Teko (OFL), Material Icons (Apache-2.0) |

---

## 2. Commands (Windows, Git Bash)

```bash
G=/c/Users/aswan/Tools/godot/Godot_v4.7.2-stable_win64_console.exe
# parse check ("Identifier not found: Game/Audio" is EXPECTED here, autoloads aren't loaded)
$G --headless --path . --check-only -s scripts/fight.gd
# autoplay render (AI plays Sheru). Screens: menu cutscene interlude versus fight freeroam
$G --path . --write-movie OUT/f.png --fixed-fps 10 --quit-after 600 -- --screen=fight --stage=3 --auto --coins=0
#   (do NOT add --resolution with movie mode: it crops)
# contact sheet
ffmpeg -y -i OUT/f%08d.png -vf "select='not(mod(n\,20))',scale=480:-1,tile=4x6" -frames:v 1 OUT/sheet.png
# Android build + install + launch + screenshot
$G --headless --path . --export-debug "Android" build/sheru.apk
adb install -r build/sheru.apk
adb shell monkey -p com.sherugame.khoonkataaj -c android.intent.category.LAUNCHER 1
adb exec-out screencap -p > shot.png
# audio
python tools/gen_audio.py                                       # then ffmpeg → ogg (libvorbis)
C:/Users/aswan/Tools/piper-venv/Scripts/python tools/gen_voices.py [ids…]
```
With `--auto`, `fight.gd` prints `[fight] <phase> …` lines. Use them to assert flow.
Bump `version/code` and `version/name` in `export_presets.cfg` and the label in `menu_ui.gd` for each phone build.

---

## 3. Rules & gotchas (learned the hard way)

- **Originality:** our own characters, art, voice, UI. Inspired by genre conventions (MK-style HUD, Shadow-Fight-style waves) but **no copied assets, names, UI or code** from other games (incl. "Sheru Bhai Life Simulator", Mortal Kombat).
- **Model orientation:** `Beast` models face **-Z**. Back is +Z. Fighters are rotated by `_apply_facing`.
  - `ArmX.rotation.x > 0` = swing forward.
  - `ArmL.rotation.z > 0` = inward.
  - Tail must point to +Z: `Tail.rotation.x = -0.9`. It was +0.9 and stuck out in front (fixed in v0.5).
- **GDScript:**
  - Calling custom members on a var typed `Node3D`/`Control` is a parse error. Keep cross-script refs **untyped**.
  - Under a CanvasLayer use `get_viewport_rect().size`, not `size`.
- **Time:**
  - Hitstop and slow-mo use `Engine.time_scale`. Always restore it to 1.0, and `Game._goto` resets it.
  - `fight.gd` phase timers use real time: `delta / time_scale`.
- **Audio ids are an API.** Keep file names when replacing VO (`assets/audio/vo/<id>.ogg`).
- **Licences:**
  - `vo/` is CC BY-NC-SA (Piper Hindi), **non-commercial**. It must be replaced before any monetised release (task V*).
  - Fonts are OFL / Apache, which is fine.
- **Perf budget:** phone ≥ 30 FPS in fight. Keep at most 2 shadowed lights, ≤ ~60k tris per character, textures ≤ 1024².

---

## 4. Vision / quality bar

Mobile 2.5D story-fighter. Feel target: **weighty hits, readable silhouettes, cinematic Hindi-film drama**.
Characters: stylised anthropomorphic big cats in suits, plus gangs (hyena, jackal, rhino, leopard).
"Done" for a character means:
- a skinned mesh with a face, mane/fur, clothes and **real animations**: idle, walk, punch ×3, kick, block, hit, knockdown, get-up, dazed, roar, win and KO;
- it reads at phone size;
- it runs at 30+ FPS.

---

## 5. Workstreams & tasks

### M — 3D models & animation (P0/P1, main focus)

**Strategy:**
- Keep the game code **model-agnostic** behind a `CharacterModel` adapter.
- The procedural `Beast` stays as the fallback.
- Real models come in as **GLB with a humanoid skeleton**. That lets one animation library be retargeted to every character.

- [x] **M0** Fix tail clipping in front of legs (`beast.gd`, `rotation.x = -0.9`). v0.5.1
- [ ] **M1 (P0)** Quick procedural polish while real models are pending:
  - stop arms clipping through the torso on block and roar;
  - add idle breathing and weight shift;
  - make walk use opposite arm/leg swing;
  - make hit reaction snap the head back;
  - make knockdown fall and get up instead of a pop;
  - add a tail sway lag (spring) in `fighter.gd::_pose`.
  - **Accept:** contact sheet of idle/walk/punch/block/hit/KO shows no clipping.
- [ ] **M2 (P0)** `CharacterModel` adapter, new file `scripts/character_model.gd`.
  - API: `play(state_name: String, speed := 1.0)`, `set_facing(dir)`, `hit_flash(t)`, `get_hand_pos(side)`.
  - Two backends:
    - `ProceduralBackend` wraps today's `Beast` + `_pose`.
    - `GlbBackend` loads `res://assets/characters/<kind>/<kind>.glb` with an `AnimationTree`.
  - `fighter.gd` calls only the adapter.
  - **Accept:** game plays identically with the procedural backend.
- [ ] **M3 (P1)** Animation contract: these state → clip names must exist in every GLB:
  `idle walk_fwd walk_back punch1 punch2 uppercut kick block hit_light hit_heavy knockdown getup dazed roar win ko dodge`.
  Root motion off; clips in place; 30 fps; humanoid bone names (Mixamo/Godot `SkeletonProfileHumanoid`).
- [ ] **M4 (P1)** Model source decision (see §6 Q1). Pipeline options:
  - (a) **Commission or buy** stylised lion/tiger character models (Sketchfab or ArtStation, *check licence = commercial OK*).
  - (b) **AI 3D gen** (Meshy / Tripo / Rodin) → clean up in Blender → rig.
  - (c) **Blender by hand** from concept art.
  - Then: auto-rig with **Mixamo** (free, royalty-free in games; works for bipedal animal-people) or Blender Rigify → retarget the animation library → export GLB.
- [ ] **M5 (P1)** Import pipeline doc + script: `tools/import_character.md`, Godot import settings (skeleton retarget to `SkeletonProfileHumanoid`, LOD, compress), folder layout `assets/characters/<kind>/{<kind>.glb, textures/, LICENSE.txt}`.
- [ ] **M6 (P1)** First real character: **Sheru**. Then Vikrant, then the gang base meshes (one hyena mesh recoloured per gang, etc).
- [ ] **M7 (P2)** Hit FX upgrade: impact decals, dust on knockdown, blood-free "sparks + shockwave" (keeps an age rating friendly), camera hit-zoom on heavy hits.
- [ ] **M8 (P2)** Unique finisher per boss (Karan, Vikrant) as authored animations.
- [ ] **M9 (P2)** Arenas: replace box buildings with modular kit pieces (GLB), baked lighting where possible.

### V — Voice-over (P1; P0 before monetised release)

**Decision needed (§6 Q2):**
- (a) **Real voice actors.** Best quality. Hindi VA on Fiverr/Voices.com or a local studio. ~10 characters × 42 lines.
- (b) **Commercial-licence TTS**, e.g. Azure Neural TTS `hi-IN` (Madhur, Swara…) or ElevenLabs Hindi on a paid plan. Check the TOS allows in-game use.

- [ ] **V1** Freeze the script: the table below is the **casting + recording sheet**. Edit lines here first, then mirror them into `tools/gen_voices.py::LINES`.
- [ ] **V2** Recording spec:
  - mono 48 kHz WAV, one file per id, named `<id>.wav`;
  - 3 takes for barks;
  - no music, light room tone.
- [ ] **V3** Post: `tools/process_vo.py` (new) normalises to −16 LUFS (announcer −14), trims silence, applies the character FX chain (reuse `process()` from `gen_voices.py`) and encodes OGG q5 → `assets/audio/vo/<id>.ogg`.
- [ ] **V4** Lip/beat sync: cutscene shot length already = voice length + 0.6s (`cutscene.gd`). Verify after swap.
- [ ] **V5** Update `assets/audio/README.md` licence table; delete the Piper placeholders.
- [ ] **V6 (P2)** Add more barks: 3 per enemy type (hit, taunt, KO) + Sheru combo lines; random pick, no repeat twice.

#### VO script (id · character · line · direction)

| id | char | line | direction |
|---|---|---|---|
| cut_narr | narrator | हर बड़े घर की एक कहानी होती है... कुछ पैसों से बनते हैं, कुछ खून से। | deep, slow, trailer |
| cut_rana1 | rana | शेरू... यह ताज सिर्फ़ ताक़त से नहीं, ईमान से पहना जाता है। | old king, warm, proud |
| cut_sheru1 | sheru | आप हो ना, पापा। मुझे किस बात का डर? | young, confident, smiling |
| cut_karan1 | karan | बड़े सरकार... आपका वक़्त ख़त्म हुआ। | sly, cold |
| cut_rana2 | rana | सिंह निवास में घुसे हो? हिम्मत तो देखो! | angry roar |
| cut_sheru2 | sheru | पापा! पीछे! | panic shout |
| cut_karan2 | karan | पीछे देखना भूल गए, बड़े सरकार। | whisper, cruel |
| cut_rana3 | rana | घर... बचा लेना... मेरे शेर। | dying, breathy |
| cut_sheru3 | sheru | बदला! | primal scream |
| ann_lado | announcer | लड़ो! | huge, arena |
| ann_ko | announcer | नॉकआउट! | huge |
| ann_boss | announcer | बॉस फ़ाइट! | huge |
| ann_next | announcer | अगला दुश्मन! | hype |
| ann_win | announcer | जीत गए! | hype |
| ann_lose | announcer | हार गए। | low |
| ann_passed | announcer | मिशन पूरा! | hype |
| ann_round1 | announcer | पहला राउंड! | huge |
| ann_round2 | announcer | दूसरा राउंड! | huge |
| ann_round3 | announcer | आख़िरी राउंड! | huge, tense |
| ann_khatam | announcer | ख़त्म करो! | menacing, slow |
| ann_faisla | announcer | शेर का फ़ैसला! | epic |
| ann_timeup | announcer | समय ख़त्म! | sharp |
| ann_bedaag | announcer | बेदाग़ जीत! | impressed |
| ann_sheru_jeeta | announcer | शेरू जीता! | epic |
| sheru_le | sheru | ले! | grunt-shout |
| sheru_hat | sheru | चल हट! | dismissive |
| sheru_bas | sheru | बस इतना ही? | cocky |
| sheru_roar | sheru | अब देख शेर की दहाड़! | build-up → roar |
| sheru_win | sheru | पापा... यह आपके लिए। | emotional, quiet |
| sheru_lose | sheru | अभी... ख़त्म नहीं हुआ। | hurt, determined |
| hyena_intro | hyena | हे हे हे... आजा शेरू! | giggling thug |
| jackal_intro | jackal | पकड़ के दिखा, शेरू! | quick, taunting |
| rhino_intro | rhino | तुझे कुचल दूँगा! | huge, slow |
| karan_intro | karan | तेरा बाप भी ऐसे ही घूरता था... फिर गिरा। | sly, cruel |
| leopard_intro | leopard | विक्रांत भैया का हुक्म है। आगे नहीं जाएगा। | cold soldier |
| vikrant_intro | vikrant | तू मेरा भाई था, शेरू... पर ताज सिर्फ़ एक के सर पे होगा। | calm menace |
| vikrant_rage | vikrant | ताज सिर्फ़ मेरे सर पे होगा! | explosive |
| vik_greet | vikrant | पहले शहर घूम ले, शेरू। फिर बात करेंगे। | smug |
| vik_roar | vikrant | दहाड़ से ताज नहीं मिलता, शेरू। | mocking |
| vik_back | vikrant | वापस आ गया, शेरू? अब सब कुछ बदलेगा। | ominous |
| sheru_shabash | announcer | शाबाश, शेर! | hype |
| sheru_stunt | announcer | क्या स्टंट है! | hype |

### U — UI / text (P1)

MK-style principles already in place: slanted mirrored bars, timer shield, round crests, segmented meter, announcer band, VS screen.

- [ ] **U1 (P1)** Copy pass: one voice for all on-screen Hinglish.
  - Short, punchy, Bollywood-mass.
  - Kill "okish" lines.
  - Centralise all strings in a new `scripts/strings.gd` (`S.get("key")`) so they can be translated (Hindi Devanagari / English).
- [ ] **U2 (P1)** Font: add a Devanagari display font (OFL, e.g. "Rozha One" / "Teko" has Devanagari, check) so Hindi can show in Devanagari, not only romanised.
- [ ] **U3 (P1)** Real art for UI:
  - painted character portraits (replace flat `UIKit.portrait`);
  - textured bar frames;
  - a VS-screen background plate.
  - Use 9-slice PNGs in `assets/ui/`.
- [ ] **U4 (P2)** Character select / roster screen (locked/unlocked silhouettes).
- [ ] **U5 (P2)** Pause menu + settings: music/SFX/voice sliders, button layout editor, vibration.
- [ ] **U6 (P2)** Tutorial overlay for stage 1 (hold BACHAO, combo MAAR×3, DAHAAD when meter full, FAISLA prompt).
- [ ] **U7 (P2)** Haptics on hit/KO (`Input.vibrate_handheld`).

### F — Fixes / tech debt

- [ ] **F1 (P0)** Project icon missing (export warning). Add `icon.png` 512², set `application/config/icon`.
- [ ] **F2 (P1)** Touch-test on device:
  - the finisher button is reachable within 4s;
  - multi-touch move + punch;
  - the pause button is not hit by accident.
- [ ] **F3 (P1)** One movie test ran a second fight after the defeat screen with no input. Investigate (mouse→touch emulation in a windowed run?). Confirm on the phone that it doesn't happen.
- [ ] **F4 (P2)** "resources still in use at exit": free static caches in `UIKit`/`Beast` on exit. Harmless now.
- [ ] **F5 (P2)** Difficulty pass with upgrades.
  - With 0 upgrades the auto-player loses to Karan, which is intended.
  - Verify a skilled human can clear stage 3 with ~2 upgrades.
- [ ] **F6 (P2)** Save versioning (`save.cfg` has no version key).

### R — Release (P3)

- [ ] **R1** Release keystore (not the debug one). Keep it out of the repo.
- [ ] **R2** Replace all non-commercial assets (V*), audit `assets/**/LICENSE`.
- [ ] **R3** Store listing, privacy policy, age rating (no blood → teen-friendly).
- [ ] **R4** AAB export, Play Console internal testing track.

---

## 6. Open questions (need the user / a human)

- **Q1 (blocks M4/M6):** Model source: buy/commission, AI-generate + clean up, or hand-model in Blender? What budget? Is there a concept-art reference for Sheru/Vikrant?
- **Q2 (blocks V*):** Real voice actors or commercial TTS? Budget? Should Sheru sound young-hero or mature-gangster?
- **Q3:** Hindi on-screen text in Devanagari, romanised Hinglish (current), or a toggle?
- **Q4:** Age-rating target (affects blood/finisher style).
- **Q5:** `STORY_MODE.md` plans 5 acts / 30 missions (driving, racing, choices). The build has Chapter 1 as 6 fight stages. Which plan is the real one? (Recommended: fight-first, story missions later.)

---

## 7. Log (newest first)

- 2026-12-08 · Claude · docs · Added `docs/progress/` (status, roadmap, task board, decisions, next steps, game map, changelog) for the user. Added Q5. Noted `project.godot` `config/version` still "0.1" vs build 0.5.1. Docs only, no code change.
- 2026-12-08 · Claude · M0 · Tail pointed to -Z (front) because of `rotation.x=+0.9`; set to -0.9 in `beast.gd`. Verified by VS + fight renders.
- 2026-12-08 · Claude · v0.5 · MK-style fight HUD, rounds (boss best of 3), 60s timer, finisher (DAZED → FAISLA), combo counter, BEDAAG JEET, VS screen. Verified by autoplay stage 0 (finisher → victory) and stage 3 (2 rounds), plus a phone install.
- earlier · Claude · v0.1–v0.4 · Prototype, free roam, HUD, fight mode + cutscene, audio + Hindi VO placeholders.
