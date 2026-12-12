# WORLD REVAMP: from doodle to "crazy finished" (decision file)

Owner brief (2026-12-12): rebuild everything in the open world so it looks finished and properly 3D. That covers buildings, farms, cars, NPCs, roads, trees, lamps, animals, a helicopter, and land sculpting. Sheru's mansion should look like a Disney palace. Naag (Shapua) and Bhalu each get their own home world with its own story. Many tree species, many kinds of people. "We have to be the craziest."

Status: **approved 2026-12-12** (all 5 answers yes; zero money, free tiers only). W0 done, W1 slice done (phone test owed). The decisions marked ❓ need the owner. Everything else is decided unless the owner says otherwise.
Code map: `graphify-out/GRAPH_REPORT.md` plus `graphify-out/merged-graph.json` (rebuild steps in §9).

---

## 1. Where we are (read from the code and a render, 2026-12-12)

- The world is built **procedurally in code**: `freeroam.gd` (3.8k lines), `villages.gd` (1.5k), `coast.gd` (1.2k), `palace.gd` (843), `street.gd`, `turf.gd`. It is mostly `box()` and cylinder primitives in flat colours, plus about 26 Kenney/Quaternius CC0 GLBs (buildings, cars) and the 10 TRELLIS hero cars.
- Look: flat pastel low-poly with no texture detail. The ground is flat everywhere. The mansion gate is boxes and cylinders.
- One continent about 6 km wide: City/Royal Heights (0,0), Hills, Fort, Harbour, Sher Nagar, Shapua (2100,1500), Bhalu (4450,0), plus 14 countryside hamlets.
- Hard limits already learned:
  - test phone Mali-G57 runs at about 37 FPS at `scaling_3d=0.7`;
  - the release APK is **190 MB**;
  - the Mac has 24 GB of free disk;
  - floating-point jitter past about 6 km;
  - "100x/200x map" was ruled out (memory: sheru-world-size).

## 2. The vision in one line

**"Bollywood fairytale India, toy-box finish."** Every place reads at a glance from a phone: bold silhouettes, rich colour, warm light, and something moving everywhere. Stylised and polished like an animated film, **not photoreal**. Photoreal would kill the phone and fight our cartoon animal heroes.

Three worlds, three moods:

| World | Mood | Signature landmarks |
|---|---|---|
| **Sher Nagar city + SINGH MAHAL** (Sheru) | white marble + gold, sunset glow, money | Disney-style palace: white domes with gold tips, a tall central spire with a lion crest, waterfall fountains, a grand staircase, gold lion statues, a lit-up gate. Fireworks + spotlights at night. Rooftop helipad. |
| **NAAG LOK** (Shapua, Naagraj's turf) | green-teal, misty, dangerous | Cobra-hood temple gate (5-headed hood arch), snake-coil stone bridges over swamp channels, baskets and been-players in the bazaar, mustard fields gone wild, a hidden den under a giant anthill (baambi), green lanterns. |
| **BHALU VAN** (Bhalu Gaon, Bhalu Sardar's turf) | deep forest, honey gold, cosy-rough | A fort built into a giant banyan tree, honey-hive towers, stilt huts on wooden walkways, a waterfall + pool, a log-and-rope "akhada" fight pit, a beehive mela at night with lanterns. |

Plus the countryside between them: sculpted hills, a river that feeds the lake, farms with real crop rows, wells, tractors, buffalo.

## 3. Decisions (D#)

**D1. Style = stylised film-toon, built by hand, not generated scenes.** Shapes are hand-built in Blender (through the Blender MCP), using simple bevels and trim-sheet textures. This is the same route as our characters and fits "elegant" (memory: sheru-art-direction).

**D2. Kits, not one-offs.** Each world gets a modular kit: walls, roofs, windows, doors, trims, props. Ten pieces make a hundred buildings. One shared **texture atlas per kit** (≤ 1024², ASTC/ETC2) means one material per kit, which keeps draw calls tiny.

**D3. Code places, Blender shapes.** The layout stays procedural in GDScript (it works, and it is how we hit "huge"). We swap `box()` for kit GLBs **district by district**. No big-bang rewrite: the game stays playable after every step.

**D4. Asset sources, in order:**
1. our own Blender kits;
2. Quaternius / Kenney CC0 (already approved);
3. Poly Haven CC0 for textures, HDRI sky and plants ❓ (it was approved for the world early on, then the rule narrowed; it is CC0, so it is safe);
4. free TRELLIS (HF Spaces, owner's 4 accounts) for hero props only, like the 10 cars.

Still banned: Sketchfab and other mixed-licence sources, and paid AI 3D. Blender MCP `generate_3d` costs credits, so it needs an owner OK first ❓.

**D5. Look pass first, because it is the cheapest big win.**
- New sky + clouds.
- Tonemap AgX + colour grade per world: gold city, teal Naag, amber Bhalu.
- Height fog in valleys, glow on gold.
- Vertex-colour AO baked into every kit piece.
- A toon ramp on world materials so they match the characters.
- Day/night already exists; night gets lights, lanterns and fireworks.

**D6. Land sculpt = a heightmap terrain in chunks.** Python generates a heightmap: hills, river valley, lake, Naag swamp lowland, Bhalu forest ridge. Godot builds chunked meshes plus a `HeightMapShape3D` for collision. Roads and building pads are flattened into the map. Chunks far away get lower LOD.

**D7. Variety through a few bases and many variants.**
- **Trees:** 8 species (neem, banyan, mango, peepal, palm, ashoka, pine, gulmohar in flower) × 3 sizes × colour jitter, placed with MultiMesh. Billboards past about 150 m.
- **People:** the existing animal rigs plus outfit/colour/accessory variants (kurta, saree, uniform, farmer, vendor, cop, kid). Skinned near the camera, cheap animated impostors far away. Crowds with simple schedules (walk, chat, sit, shop).
- **Animals:** cows, buffalo, dogs, goats, monkeys on rooftops, peacocks, bird flocks (particles), bees around Bhalu hives, snakes in Naag Lok.
- **Vehicles:** an auto-rickshaw, a bus, a truck, a tractor, a police jeep, bikes, plus the hero cars. **Helicopter:** an ambient one first (flies over the city, lands on the Singh Mahal helipad), then a flyable one.
- **Street life:** lamps (3 styles per world), hoardings, chai stalls, power lines, temples, wells, water tanks.

**D8. Performance is a gate, not a hope.** Every phase ships only if the Mali-G57 test phone holds **≥ 30 FPS** in its worst spot (`--demo=perf`).
- Correction (2026-12-12, measured): the existing city is already ~760–950 draws and ~0.7–0.8M tris per frame around the estate (Mac), so fixed caps like "250 draws" were wrong.
- The gate is relative: each phase logs its delta vs a kit-off baseline. W1 = +3% draws, +19% tris.
- Keep ≤ 1 shadowed light, `visibility_range` on everything, per-region streaming (the showroom already does this, see `_ensure_showroom`).

**D9. Size.** The APK is already 190 MB. Google Play allows 200 MB for the base download, and more only through **Play Asset Delivery** packs.
- Decision: textures as compressed atlases (KTX/ASTC), kits shared across districts.
- If needed, move the region kits into an install-time asset pack ❓.

**D10. Vertical slice before rollout.** Singh Mahal + its gate street + the new look + 3 tree species + terrain around the estate → phone test → owner sign-off. Only then roll out to the city and the two villages.

**D11. Story hooks are built into the places.**
- Naag Lok and Bhalu Van each get an entrance moment (a gate cinematic), a boss lair, 3 side quests and villagers with lines (Hindi VO).
- Taking over a world changes its look: banners swap, lights go gold.
- `turf.gd` claim visuals already have a hook for this.

## 4. What I will NOT do, and why

- Photoreal assets or 4K textures: the phone dies.
- A 100x bigger map: same reason as before. The world gets **denser and taller**, not wider: more stuff per square metre, plus vertical play (rooftops, helicopter).
- Replace everything in one go: too risky. We go district by district, each one phone-tested.

## 5. Phases (each = one PLAN.md task, phone-tested, owner-reviewed)

| # | Phase | Output | Size |
|---|---|---|---|
| W0 | **Look pass + measuring** | sky/AgX/grade/fog/glow, toon world material, perf harness per region, `tools/gd_graph.py` graph | S |
| W1 | **SINGH MAHAL vertical slice** | Disney palace exterior kit, gardens, fountains, gold lions, helipad, night fireworks, estate terrain, 3 tree species | L |
| W2 | **Nature + land** | heightmap terrain all over, river + lake, 8 tree species, grass, rocks, flowers | L |
| W3 | **City kit** | 3 building kits (old city, downtown, Royal Heights), curbed roads, 3 lamp types, hoardings, traffic + auto/bus | L |
| W4 | **NAAG LOK** | Shapua rebuilt: cobra temple gate, swamp channels, bazaar, den, story quests | L |
| W5 | **BHALU VAN** | banyan fort, hives, stilt walkways, waterfall, akhada, story quests | L |
| W6 | **Life** | people variants + crowds, animals, birds, bees, ambient → flyable helicopter | M |
| W7 | **Farms + countryside** | farm kit (houses, wells, tractors, buffalo, crop rows), hamlets re-skinned | M |

## 6. Owner decisions needed ❓

1. **Style check**: OK with "stylised animated-film" (not photoreal)? I'll show W1 renders before rolling out.
2. **Poly Haven CC0** for textures/HDRI/plants: yes or no?
3. **Blender MCP `generate_3d` credits** for a few hero props (lion statue, cobra gate): yes, no, or a limit?
4. **Size**: OK to go past 200 MB using a Play Asset Delivery pack if needed?
5. **Start point**: W0 + W1 (Singh Mahal first), as recommended?

## 7. Risks

- Draw calls spike in the city → kits share one atlas material + MultiMesh + HLOD.
- Terrain plus existing roads and buildings clash → terrain is flattened under roads and pads at generation time.
- Disk on the Mac (24 GB free) → keep Blender sources lean and delete rejected bakes.
- Scope creep → every phase has a done-definition and a phone FPS gate.

## 8. Done-definition per phase

- The parse check passes.
- An autoplay render with a contact sheet has been looked at.
- `--demo=perf` on the test phone shows ≥ 30 FPS.
- Before/after screenshots are in the log.
- The owner has seen it.

## 9. Code graph (graphify)

```bash
uv tool install graphifyy            # once
graphify update .                    # Python tools + docs (graphify has no GDScript parser)
python3 tools/gd_graph.py            # our 43 .gd scripts -> graphify-out/gd-graph.json
graphify merge-graphs graphify-out/graph.json graphify-out/gd-graph.json   # -> merged-graph.json
graphify god-nodes --graph graphify-out/merged-graph.json
```
Open `graphify-out/graph.html` to browse. The world code hubs are `freeroam.gd` → `coast.gd`, `villages.gd`, `palace.gd`, `street.gd`, `turf.gd`, `car.gd`, `Beast`.
