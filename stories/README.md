# Story packs (Sheru Control Panel → game)

A story pack is JSON. Publish it from the Control Panel (Firestore `stories/{id}`, field `json`),
or put it in `stories/` for a built-in pack. In the game the story plays itself in order (MISSIONS shows progress).

```json
{"title": "...", "missions": [{"title": "...", "hint": "...", "reward": 100000, "steps": [ ... ]}]}
```

Steps run in order (`do`):

| do | fields | finishes when |
|---|---|---|
| `say` | `who`, `text`, `secs` (default 4) | after `secs` |
| `goto` | `place` or `x`,`z`; `text` | Sheru is within 7 m (gold ring + GPS route) |
| `npc` | `kind`, `name`, `place` or `x`,`z` | at once (character stays until the story ends) |
| `fight` | `gang` (`lakkadbaggha`, `geedad`, `gainda`), `text` | that whole gang is down |
| `drive` | `text` | Sheru is in a car |
| `wait` | `secs` | after `secs` |
| `money` | `amount` | at once |
| `night` / `day` / `sunset` | – | at once |
| `zara` | `act`: `meet`, `follow`, `home`, `dil` (+`amount`, `why`) | at once |

Places: `palace`, `pool`, `taaj` (Crown Tower), `dealer`, `thana`, `docks`, `lakkadbaggha` (Hyena Gang), `geedad` (Jackal Gang), `gainda` (Rhino Gang), `zara`, `beach`, `pier`.

All text is English. The game plays packs as one storyline in order: built-in chapters (sample, zara, ameeri, raat_ka_raja), then published panel stories; each mission starts at a pink MISSION marker after Act 1.
Kinds: `lion`, `tiger`, `old_lion`, `leopard`, `jackal`, `hyena`, `rhino`, `karan`.
