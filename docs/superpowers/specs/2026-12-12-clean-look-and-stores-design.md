# Clean look + in-game stores: design (DRAFT, waiting for owner approval)

Session: "GTA-style game graphics and store". Date: 2026-12-12. Status: **draft**. One answer from the owner is still open (§4.3).

## 1. Intent

The owner wants Sheru to look and feel like a studio game, with GTA's bright, clean, readable look, so it is good enough to show investors.
Two complaints, in the owner's words:
- "outline glossness unnecessarily": characters have a visible outline and too much shine.
- There's no "real charm": no stores where Sheru buys clothes and food "genuinely", like in GTA.

## 2. Goals / non-goals / anti-goals

**Goals**
- Characters look clean and premium: no drawn outline, soft natural highlights, no plastic gloss. This applies everywhere (fight, VS, free roam, cutscenes).
- World shops: walk in, browse, pay with in-game cash, and get a real, visible result.
  - **KAPDA** (clothes): Sheru's suit changes colour/style and stays changed after a save.
  - **KHANA** (food): eat at dhabas and food stalls.

**Non-goals**
- New character models or animations.
- Real-money purchases (Shop/Play Billing stays as is).
- World geometry fixes (flora, hedges, gardens), which belong to the world-overhaul session.

**Anti-goals** (count as failure even if they "work")
- A second wallet.
- Shops that are only a menu with no world presence.
- Any FPS loss on the phone (Mali-G57 target ≥ 30).
- Breaking the white-suit + gold art direction as the default look.

## 3. Constraints

- **Shared tree.** Take PLAN.md §0b locks before editing. `freeroam.gd`, `game.gd`, `palace.gd` and `hud.gd` are held by the world-overhaul session, so hooks there are a few lines, agreed with it first.
- **Money.** Every free-roam money change goes through `fr.money`: check `fr.money >= price`, then `fr.money -= price`, the same as life_ui.gd/businesses.
  - life.gd:124-132 syncs `fr.money` into `Game.cash` every 5 s (it skips this with `--rich`). Never write `Game.cash` directly.
  - Owned items go in new saved Game vars.
- **Saves.** Purchases persist through `Game.save_game()/load_game()` and stay compatible with existing save.cfg files (new keys get defaults).
- **Shader scope.** `scripts/toon.gd` + `assets/shaders/{toon_character,outline}.gdshader` touch every character. Verify with before/after renders of fight + VS + freeroam.
- **Renders.** Rendering waits for oversight to clear the queue. Back up and restore save.cfg around every render run.

## 4. Design

### 4.1 Clean look (characters)

- **Outline.** Remove the outline: `Toon.apply`'s `outline_px` default becomes 0.0 and it skips `next_pass` when that's 0. Its only caller is `beast.gd:28`, which passes 1.1, so change that to 0 as well. This also halves character draw calls, a phone win.
  - Keep the `outline_px` parameter (default 0) so a caller can opt back in.
  - `outline.gdshader` stays in the repo, unused.
- **Gloss.** In `toon_character.gdshader`:
  - lower the defaults to `rim_strength` ~0.35, `spec_strength` ~0.2 and `back_glow` 0;
  - soften `band_softness` (~0.25) so shading reads as soft light, not a cel cut.
  - Gold/metal stays shiny but tighter. In `toon.gd`, the metal branch uses `spec_strength` ~0.9.
- **Still works.** Hit `flash` and roar `glow` FX are unchanged.
- **Approach.** Tune the numbers on before/after frames, not by guessing.

### 4.2 KAPDA store (clothes)

- **Where.** One boutique "SHER KAPDA HOUSE" in the city plus a kapda stall in each village. Placement is agreed with the world-overhaul session; I hand it a `Stores.spawn(parent, pos, kind)` call.
- **Interaction.** Inside a trigger radius a HUD pill shows "KAPDE". Tapping it opens a store panel drawn like `garage_ui.gd`: a list on the left, a big rotating preview of Sheru on the right, and a price + BUY/WEAR button.
- **Items.** About 8 outfits, all material recolours of Sheru's existing GLB (suit colour, shirt/tie colour, gold trim on/off):
  - SAFED SHER (default, free)
  - KAALA RAJA (black + gold)
  - LAAL BADSHAH (maroon)
  - NEELA NAWAB (royal blue)
  - SONA (gold suit)
  - KHAKI DON
  - SHAADI SHERWANI (cream + gold)
  - RAAT KA RAJA (midnight)

  Prices run from ₹50 K to ₹5 Cr.
- **How the recolour works.** `sheru.glb` has ONE material (`M_Sheru_Baked`) with one baked albedo atlas covering fur + suit + shirt + gold, so a plain tint would recolour the fur too.
  - Bake a 1024² **outfit mask** (R = suit, G = shirt/tie, B = gold trim) from `art/models/sheru.blend`'s original material slots. It sits next to the albedo, in the same UV layout.
  - Bake headless only (`blender -b`), never in the live Blender another session uses.
  - The original `tools/bake_sheru.py` is lost (not on disk or in git). Write a new `tools/bake_sheru_mask.py`:
    - it reads copies of the `.blend` and never saves back;
    - the bake target is most likely `art/models/sheru_game.blend`;
    - its outputs go next to `art/textures/sheru/`.
  - Verify the UV layout by overlaying the mask on `sheru_sheru_albedo.png` before use.
  - Fix the PLAN A3 line to point at the new script and note the old one was lost.
  - `toon_character.gdshader` gets `outfit_mask` / `use_outfit` / `outfit_suit` / `outfit_shirt` / `gold_on` uniforms that recolour by mask only (luminance-preserving, so baked folds/AO survive).
  - White suit is the default (`use_outfit = false`).
- **Ownership.** Bought outfits are owned forever and you can switch between them freely in the store.
- **Save.** `Game.outfits_owned` and `Game.outfit` go in save.cfg.
- **Where it shows.** Free roam, fights, VS and cutscenes, everywhere Sheru's GLB is built (`Beast.glb("lion")` applies `Stores.outfit_tint()`).

### 4.3 KHANA (food) — **open: waiting for the owner**

What eating does is the owner's call:
- **(a) Flavour only:** a cheap eat animation plus a voice bark.
- **(b) Heals** (default if the owner says "dive in"): restores the existing `player.health` (0..1, no new stat) and gives a short stamina/run boost (+20% run for 60 s).
- **(c) Hunger meter:** slowly drains and must be kept up.

Menu: chai ₹20, samosa ₹30, vada pav ₹40, thali ₹250, biryani ₹400, shahi feast ₹5 L (full heal + 3 min boost). It is sold at the existing coast.STOPS dhabas and village tapris, with the same pill → panel flow as KAPDA (a list with food icons, no preview).

### 4.4 Code shape

- **New `scripts/stores.gd`.** No `class_name Shop` (that name and the `Shop` autoload are real-money IAP); it uses `class_name Stores`. The food effect lives in one function, `_eat(fr, item)`, so the owner's answer changes one place. It holds:
  - item tables;
  - `spawn()` (counter, awning, sign, trigger Area3D);
  - the store panel;
  - `buy(fr, item)`, which checks/deducts `fr.money`, records ownership in Game and saves, plays an SFX and shows a toast.
- **Hooks in other files, each a few lines:**
  - freeroam: spawn calls + pill routing;
  - hud: a pill id;
  - game: 2 save keys;
  - beast.gd: the outfit tint.
- **Self-check.** `--auto --demo=stores` walks to each store, buys one item and asserts that cash went down and the saved outfit changed. It prints `[stores] ok`.

## 5. Approaches considered

- **Shops as menus only** (phone app "SHOPPING"). Cheapest, but it fails the "genuine like GTA" ask. Rejected.
- **Separate 3D models per outfit.** Looks best, but it's heavy (a GLB per outfit), slow to build and bad for APK size. Rejected for now; recolours can grow into model swaps later.
- **Chosen:** world shop places + one panel + material recolours. Real world presence, cheap on the phone.

## 6. Left to the builder

- Exact colours.
- Shop sign art.
- Panel layout details (must match the UIKit style).
- SFX choice from the existing `assets/audio/sfx` set.
