# 5. Next steps, in order

Last updated: 2026-12-08

## Right now: things the AI can do without waiting for you

| Order | Task | Why first | Size |
|---|---|---|---|
| 1 | **F1** App icon | Tiny, removes export warning | small |
| 2 | **M1** Better movement for current bodies | Biggest visible improvement before real models arrive | medium |
| 3 | **M2** Model adapter | Lets real models plug in later without rewriting the fight code | medium |
| 4 | **M3** Animation name list | Tells the model maker exactly what to deliver | small |
| 5 | **V1–V3** Freeze script, recording rules, processing script | Voices can be swapped the day recordings arrive | medium |
| 6 | **M7** Better hit effects | Makes hits feel heavy | medium |

## Things you do (in parallel)

1. Answer **Q1** (models) and **Q2** (voices) in file 04. These two unlock the biggest quality jumps.
2. Send reference images for Sheru and Vikrant if you have them.
3. Play v0.5.1 on the phone and note touch problems (task F2).

## After your decisions

```
Q1 answered → M4 get model → M5 import → M6 Sheru in game → Vikrant → gangs
Q2 answered → record / generate voices → V4 timing → V5 remove old → release allowed
Q3 answered → U1 text rewrite → U2 font → U3 painted UI art
```

## Milestone targets

| Milestone | Contains | "Done" test |
|---|---|---|
| **v0.6** | F1, M1, M2, M3 | Contact sheet shows no clipping; game plays same with adapter |
| **v0.7** | First real Sheru model (M4–M6) | Sheru looks real on phone, 30+ FPS |
| **v0.8** | New voices (V*), UI text (U1–U2) | No placeholder voices left |
| **v0.9** | All characters real, UI art, tutorial, settings | Full Chapter 1 at final quality |
| **v1.0** | Release tasks (R*) | On Play Store test track |

## How every task is done (the protocol)

1. Claim it in `docs/PLAN.md` (`[ ]` → `[~]`).
2. Do the work.
3. Verify: parse check + auto-play render, look at the frames.
4. Mark done (`[x]`) and add a log line.
5. Update this progress folder.
