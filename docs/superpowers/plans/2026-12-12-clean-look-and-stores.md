# Clean look + KAPDA/KHANA stores: implementation plan

> For agentic workers: execute task by task. The owner said "dive in", so execution is native, in this session.

**Goal:** Characters lose the outline and the plastic gloss. Sheru gains saved outfits from a city boutique, and city food heals him.
**Architecture:**
- toon shader/defaults tuned;
- mask-based suit recolour in the shader, fed by `Beast.glb()` for kind "lion";
- new `stores.gd` (world buildings + logic, gun-shop pattern) + `stores_ui.gd` (panel, life_ui pattern);
- a few hook lines in freeroam/hud/game.

**Tech:** Godot 4.7 GDScript, PIL for the mask.
**Spec:** `docs/superpowers/specs/2026-12-12-clean-look-and-stores-design.md`

## Global constraints

- Money only via `fr.money` (life.gd syncs it into Game.cash).
- Saved state: `Game.outfit: String` (default `"safed"`), `Game.outfits_owned: Array` (default `["safed"]`).
- No `class_name Shop`; that is the real-money IAP autoload.
- Hooks in held files stay short, and the owners get a message first (PLAN §0b).
- Phone: no new lights and no extra passes. Removing the outline pass *saves* one draw per surface.
- Renders only after oversight clears them. Back up/restore save.cfg around each render.

## Review focus

1. Old save.cfg without the new keys → Sheru loads in the white suit and can still buy.
2. Wearing an outfit in free roam, then starting a fight / VS / menu → the same outfit shows (all go through `Beast.glb("lion")`).
3. Buying with not enough cash → "PAISE KAM HAIN!", no money change, nothing owned.
4. Eating at full health → still allowed (it's food), but the panel warns "PET BHARA HAI" and charges nothing. The speed boost doesn't stack beyond 3 min.
5. `--rich` test money → purchases work and owned items save (life.gd skips the cash sync only).

### Task 1: Clean character look + outfit shader

**Files:**
- `assets/shaders/toon_character.gdshader`
- `scripts/toon.gd`
- `scripts/beast.gd` (line 28 area)
- `assets/characters/sheru/sheru_outfit_mask.png` (made by `tools/make_sheru_mask.py`, done + verified on the mesh)

**Shader changes:**
- Defaults: `rim_strength` 1.4→0.35, `spec_strength` 0.5→0.2, `back_glow` 0.25→0.0, `band_softness` 0.08→0.25.
- New uniforms: `outfit_mask` (sampler2D, hint_default_black), `use_outfit` (bool), `outfit_suit` (vec4), `outfit_gold` (vec4, default the gold colour) and `gold_on` (bool, default true).
- Recolour: `albedo = mix(albedo, outfit_suit.rgb * lum(albedo)/0.93, mask.r)`. When `!gold_on`, mix toward a dark/silver tone by `mask.b`.

**toon.gd:**
- `apply(root, outline_px := 0.0, …)`: `next_pass` is set only if `outline_px > 0`.
- Metal branch `spec_strength` becomes 0.9.

**beast.gd:**
- `Toon.apply(m, 0.0, …)`, and drop the `back_glow` 0.1.
- For gk == "sheru", call `Stores.outfit_apply(mats)`: a static that reads `Game.outfit` and sets the uniforms.

**Verify:** parse check; then (render clearance) before/after frames of fight + versus + freeroam.

### Task 2: Stores (KAPDA + KHANA)

**Files:**
- Create: `scripts/stores.gd` (`class_name Stores`, extends Node)
- Create: `scripts/stores_ui.gd`
- Hooks:
  - `freeroam.gd`: preload, setup, `_on_button` route, pill flag in `_process`, 2 map POIs;
  - `hud.gd`: one pill;
  - `game.gd`: 2 vars + save/load lines.

**Interfaces (`stores.gd`):**
- `const OUTFITS := {id: {"name", "price", "suit": Color, "gold": bool}}`, ordered cheap → dear, `"safed"` first at price 0. The 8 outfits are the ones in the spec.
- `const FOOD := {id: {"name", "price", "heal": float, "boost": float secs}}`: chai 20/0.1, samosa 30/0.15, vada pav 40/0.2, thali 250/0.5/60 s, biryani 400/0.7/90 s, shahi feast 500000/1.0/180 s.
- `const KAPDA_POS := Vector3(340, 0, -105)`, `const BHOJAN_POS := Vector3(340, 0, 110)`, half extents `Vector2(9, 7)`.
- `setup(fr)` builds both shops (`fr._static_box`, `Beast.part`, Label3D signs like `guns._build_shop`).
- `at() -> String`: returns `"kapda"`, `"khana"` or `""`.
- `buy_outfit(id) -> bool`: checks/deducts `fr.money`, appends to owned, wears it, saves.
- `wear(id)`: sets `Game.outfit`, saves, re-applies the outfit to `fr.player.model`.
- `eat(id) -> bool`: the single place for the food effect. It heals `fr.player.health`, then sets `boost_t = min(boost_t + boost, 180)`.
- `run_mult() -> float`: 1.2 while `boost_t > 0`.
- `static outfit_apply(mats: Array)`.

**Interfaces (`stores_ui.gd`):**
- `open(kind)`, `close()`, and the signal `action(id, arg)`.
- KAPDA: list on the left (name, price / OWNED / WEARING). On the right, a big suit-colour swatch with a gold-trim chip, plus a BUY / WEAR button.
- KHANA: a list of cards with price + "+HEALTH" + boost secs, with an EAT button.

**Self-check `--auto --demo=stores` (freeroam `_demo` branch):**
1. Teleport to KAPDA, `money = 10 Cr`, buy "kaala".
2. Assert `Game.outfit == "kaala"`, `"kaala" in Game.outfits_owned` and money down by the price.
3. Teleport to BHOJAN, `health = 0.3`, eat "thali".
4. Assert `health ≈ 0.8` and `boost_t > 0`.
5. Then `money = 0`; `buy_outfit("sona")` is false and money is unchanged.
6. Print `[stores] ok` or `[stores] FAIL <what>`.

### Task 3: Close-out
- Fix PLAN A3 (new mask script; the old bake script is lost).
- Add a §7 log line.
- Remove the §0b row.
- Report to oversight with files + frames.
