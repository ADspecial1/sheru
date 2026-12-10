# 4. Decisions only you can make

Last updated: 2026-12-08

These choices **block work**. The AI will not guess them. Answer in chat, or write the answer
under each question here and in `docs/PLAN.md` §6.

---

## Q1: Where do the 3D character models come from? ✅ ANSWERED 2026-12-08

**Answer:** Free pipeline. One shared humanoid "base fighter" body in a suit, built in Blender via MCP.
Animal heads/hands/tails per character added later (AI generation, then cleanup).
Rig + animations from Mixamo. Stylised toon look. Export .glb to Godot via the M2 adapter.
Blender add-on: Poly Haven only (CC0, safe for a paid game). Sketchfab, Poly Pizza and AI generators stay off for now.
Tasks: MB1–MB7 in `docs/PLAN.md` §5.

Original question, for the record:

| Option | Cost | Quality | Speed | Notes |
|---|---|---|---|---|
| **A. Buy or commission** (Sketchfab, ArtStation, Fiverr) | ₹₹ to ₹₹₹ | Best, consistent | Medium | Must check licence allows commercial games |
| **B. AI-generate** (Meshy, Tripo, Rodin) then clean in Blender | ₹ (subscriptions) | Medium, can be messy | Fast | Cleanup + rigging work still needed |
| **C. Make by hand in Blender** | Free | Depends on skill | Slow | Only if you or a friend models |

All options then get a skeleton from **Mixamo** (free) so one set of animations works on every character.

Also tell us: **budget?** and **do you have concept art / reference images for Sheru and Vikrant?**

**Recommendation:** B for a fast first Sheru to test on the phone, then A for the final hero characters.

---

## Q2: Voices: real actors or paid AI voice? ⛔ blocks V tasks and release

| Option | Cost | Quality | Notes |
|---|---|---|---|
| **A. Real Hindi voice actors** (Fiverr, Voices.com, local studio) | ₹₹ to ₹₹₹ (~10 characters × 42 lines) | Best emotion | Slower; needs direction |
| **B. Paid TTS** (Azure hi-IN, ElevenLabs Hindi) | ₹ (monthly plan) | Good, less emotion | Must check terms allow use inside a game |

Also: should Sheru sound like a **young hero** or a **mature gangster**?

**Important:** the current voices are **non-commercial**. The game **cannot be sold or have ads** until they are replaced.

**Recommendation:** B now for all lines (cheap, fast), A later only for key cutscene lines.

---

## Q3: Hindi text on screen: how should it look? ⛔ blocks U1, U2

- **A.** Romanised Hinglish, like now: "SHER KA FAISLA"
- **B.** Devanagari: "शेर का फ़ैसला"
- **C.** Toggle in settings (most work)

**Recommendation:** A for big HUD words (fits the MK style), with C added later.

---

## Q4: Age rating target?

Affects blood and how brutal finishers look. Current plan: **no blood**, sparks and shockwaves, so it stays teen-friendly (12+).
Confirm this is OK.

---

## Q5 (new): Which story plan is the real one?

- `docs/STORY_MODE.md` plans **5 acts, 30 missions** with driving, racing, stealth and choices.
- The game today is **Chapter 1 = 6 fight stages** (gangs → Karan → leopards → Vikrant).

Options:
- **A.** Fighting game first (current build). Story missions later as extras.
- **B.** Go back to the story-mission plan (more free-roam work).

**Recommendation:** A. The fight loop works and is the strongest part. Keep the story doc as the long-term plan.
