"""W2 terrain bake: features JSON (from the game) -> assets/world/terrain/height.f32 (+ a preview PNG).
  godot --path . -- --screen=freeroam --terrain-dump=/tmp/feat.json
  uv run --with numpy --with pillow python tools/bake_terrain.py /tmp/feat.json
Flat (= old countryside grass top) near roads, stops, hamlets/fields, region edges, the lake and the coast;
hills grow with the distance from all of those: soft rolling land near things, big ridges deep in open country.
"""
import json, os, struct, sys
import numpy as np

SEED = 2026
feat = json.load(open(sys.argv[1]))
STEP, FLAT = feat["step"], feat["flat"]
wx, wz, ww, wd = feat["world"]
W, D = int(ww / STEP) + 1, int(wd / STEP) + 1
xs = wx + np.arange(W) * STEP
zs = wz + np.arange(D) * STEP
X, Z = np.meshgrid(xs, zs)   # (D, W): rows = z


def rect_dist(x0, z0, x1, z1):
    dx = np.maximum(np.maximum(x0 - X, X - x1), 0)
    dz = np.maximum(np.maximum(z0 - Z, Z - z1), 0)
    return np.hypot(dx, dz)


def inside(x0, z0, x1, z1, inset=0.0):
    return (X > x0 + inset) & (X < x1 - inset) & (Z > z0 + inset) & (Z < z1 - inset)


dflat = np.full(X.shape, 1e9)
under = np.zeros(X.shape)   # < 0 where something else is the ground
for cx, cz, h in feat["regions"]:
    dflat = np.minimum(dflat, rect_dist(cx - h, cz - h, cx + h, cz + h))
    under[inside(cx - h, cz - h, cx + h, cz + h, 4.0)] = -0.6
lx, lz, lw, ld = feat["lake"]
dflat = np.minimum(dflat, rect_dist(lx, lz, lx + lw, lz + ld))
under[inside(lx, lz, lx + lw, lz + ld, 0.0)] = -6.0
for ax, az, bx, bz in feat["links"]:
    dflat = np.minimum(dflat, rect_dist(min(ax, bx), min(az, bz), max(ax, bx), max(az, bz)))
for sx, sz in feat["stops"]:
    dflat = np.minimum(dflat, np.maximum(np.hypot(X - sx, Z - sz) - 90.0, 0))
for kx, kz, r in feat["keep"]:
    dflat = np.minimum(dflat, np.maximum(np.hypot(X - kx, Z - kz) - r - 10.0, 0))
# SHER NADI: river corridor = flat valley floor; the bed is carved after the hills
def seg_dist(qx, qz, pts):
    best = np.full(qx.shape, 1e9)
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        vx, vz = bx - ax, bz - az
        t = np.clip(((qx - ax) * vx + (qz - az) * vz) / (vx * vx + vz * vz), 0, 1)
        best = np.minimum(best, np.hypot(qx - (ax + t * vx), qz - (az + t * vz)))
    return best


RIV = feat.get("river", [])
RH = feat.get("river_half", 14.0)
rdist = seg_dist(X, Z, RIV) if RIV else np.full(X.shape, 1e9)
if "spring" in feat:
    sx_, sz_, sr_ = feat["spring"]
    rdist = np.minimum(rdist, np.maximum(np.hypot(X - sx_, Z - sz_) - (sr_ - RH), 0))
dflat = np.minimum(dflat, np.maximum(rdist - RH - 20.0, 0))
edge = np.minimum.reduce([X - wx, wx + ww - X, Z - wz, wz + wd - Z])   # flat coast band
dflat = np.minimum(dflat, np.maximum(edge - 60.0, 0))

rng = np.random.default_rng(SEED)


def vnoise(cell):
    """Smooth value noise in [0,1] with lattice spacing `cell` metres."""
    gw, gd = int(ww / cell) + 3, int(wd / cell) + 3
    g = rng.random((gd, gw))
    fx, fz = (X - wx) / cell, (Z - wz) / cell
    ix, iz = fx.astype(int), fz.astype(int)
    tx, tz = fx - ix, fz - iz
    tx, tz = tx * tx * (3 - 2 * tx), tz * tz * (3 - 2 * tz)
    a = g[iz, ix] * (1 - tx) + g[iz, ix + 1] * tx
    b = g[iz + 1, ix] * (1 - tx) + g[iz + 1, ix + 1] * tx
    return a * (1 - tz) + b * tz


def fbm(cells, weights):
    return sum(vnoise(c) * w for c, w in zip(cells, weights)) / sum(weights)


shape = fbm([520, 260, 130, 65, 32], [1, 0.55, 0.3, 0.14, 0.07])
ridge = 1 - np.abs(2 * fbm([700, 350, 175], [1, 0.5, 0.25]) - 1)
shape = np.clip((0.65 * shape + 0.35 * ridge - 0.25) / 0.6, 0, 1) ** 1.3
mtn = vnoise(1600) ** 1.5
t = np.clip((dflat - 25.0) / 150.0, 0, 1)
ramp = t * t * (3 - 2 * t)
h = FLAT + ramp * (35.0 + 115.0 * mtn) * shape
bank = np.clip((rdist - (RH - 4.0)) / 10.0, 0, 1)   # 0 in the channel → 1 ten metres past its edge
h = np.where(rdist < RH + 6.0, -2.6 + (h + 2.6) * bank * bank * (3 - 2 * bank), h)
h = np.where(under < 0, under, h)

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "terrain", "height.f32")
with open(out, "wb") as f:
    f.write(struct.pack("<ii", W, D))
    f.write((h / STEP).astype("<f4").tobytes())
print(f"[bake] {W}x{D}  h {h.min():.2f}..{h.max():.2f}  hilly {np.mean(h > 1.0) * 100:.0f}%  -> {out}")
try:
    from PIL import Image
    v = np.clip(h / 80.0, 0, 1)
    rgb = np.stack([v * 255, (0.4 + 0.6 * v) * 255 * (h > 0), v * 255 + (h < 0) * 120], -1).astype(np.uint8)
    Image.fromarray(rgb[::2, ::2]).save(sys.argv[2] if len(sys.argv) > 2 else out.replace(".f32", "_preview.png"))
except ImportError:
    pass

# ------------------------------------------------------------------ W2 flora bake -> assets/world/nature/flora.bin
# Layout: int32 json_len, json header {near_cell, far_cell, blocks:[{kind, sp|shape, cell:[ix,iz], n, off}]},
# then float32 data. near blocks: 12 floats per tree (MultiMesh TRANSFORM_3D rows), one block per (species, 256 m cell);
# far blocks: 16 floats (+ RGBA tint), one block per (shape, 512 m cell), species size baked into the basis.
NEAR_CELL, FAR_CELL = 256.0, 512.0
SPECIES = {   # far shape, far scale (vs neem_far), far colour (mid leaf), scale range
    "neem": ("blob", (1.0, 1.0, 1.0), (0.180, 0.330, 0.096), (0.8, 1.25)),
    "mango": ("blob", (1.1, 0.9, 1.1), (0.084, 0.216, 0.072), (0.85, 1.2)),
    "peepal": ("blob", (1.33, 1.32, 1.33), (0.216, 0.360, 0.120), (0.85, 1.25)),
    "banyan": ("blob", (2.2, 1.13, 2.2), (0.132, 0.276, 0.090), (0.9, 1.3)),
    "gulmohar": ("blob", (1.5, 0.85, 1.5), (0.850, 0.120, 0.030), (0.85, 1.2)),
    "pine": ("cone", (1.0, 1.0, 1.0), (0.060, 0.180, 0.120), (0.8, 1.35)),
    "rock0": (None, None, None, (0.8, 3.0)), "rock1": (None, None, None, (0.8, 3.0)), "rock2": (None, None, None, (0.8, 3.0)),
}
frng = np.random.default_rng(SEED + 1)
SP = 10.0   # candidate spacing (m)
gx, gz = np.meshgrid(np.arange(wx + SP / 2, wx + ww, SP), np.arange(wz + SP / 2, wz + wd, SP))
px = (gx + frng.uniform(-4, 4, gx.shape)).ravel()
pz = (gz + frng.uniform(-4, 4, gz.shape)).ravel()
ix = np.clip(((px - wx) / STEP).astype(int), 0, W - 2)
iz = np.clip(((pz - wz) / STEP).astype(int), 0, D - 2)
ph = h[iz, ix]
pd = dflat[iz, ix]
slope = np.hypot(h[iz, ix + 1] - h[iz, ix], h[iz + 1, ix] - h[iz, ix]) / STEP
ok = (ph >= FLAT - 1e-3) & (edge[iz, ix] > 30)
# keep off roads / stops / hamlets+fields (their flat pads): need some distance from every flat feature except region edges
road = np.full(px.shape, 1e9)
for ax, az, bx, bz in feat["links"]:
    dx = np.maximum(np.maximum(min(ax, bx) - px, px - max(ax, bx)), 0)
    dz = np.maximum(np.maximum(min(az, bz) - pz, pz - max(az, bz)), 0)
    road = np.minimum(road, np.hypot(dx, dz))
for sx, sz in feat["stops"]:
    road = np.minimum(road, np.hypot(px - sx, pz - sz) - 85.0)
for kx, kz, r in feat["keep"]:
    road = np.minimum(road, np.hypot(px - kx, pz - kz) - r - 4.0)
if RIV:
    road = np.minimum(road, seg_dist(px, pz, RIV) - RH - 2.0)
ok &= road > 12.0


def sample(nz):
    return nz[iz, ix]


forest = sample(0.6 * vnoise(420) + 0.4 * vnoise(160))
r = frng.random(px.shape)
dense = forest > 0.56
pick = ok & ((dense & (r < 0.85)) | (~dense & (r < 0.045)))
rock = ok & (slope > 0.32) & (frng.random(px.shape) < 0.35)
sp = np.full(px.shape, "", dtype=object)
u = frng.random(px.shape)
low = ph < 30
sp[pick] = "neem"
sp[pick & (u < 0.35)] = "mango"
sp[pick & (u >= 0.35) & (u < 0.55)] = "peepal"
sp[pick & (ph > 45)] = "pine"
sp[pick & (ph > 30) & (ph <= 45) & (u < 0.5)] = "pine"
sp[pick & low & (u > 0.93)] = "gulmohar"
sp[pick & ~dense & low & (u > 0.82) & (u <= 0.93)] = "banyan"
sp[rock & ~pick] = np.array(["rock0", "rock1", "rock2"], dtype=object)[frng.integers(0, 3, px.shape)][rock & ~pick]
yaw = frng.uniform(0, 2 * np.pi, px.shape)
blocks, chunks, off = [], [], 0
ncx = ((px - wx) // NEAR_CELL).astype(int)
ncz = ((pz - wz) // NEAR_CELL).astype(int)
fcx = ((px - wx) // FAR_CELL).astype(int)
fcz = ((pz - wz) // FAR_CELL).astype(int)
scale = np.ones(px.shape)
for name, (shape, fs, col, (s0, s1)) in SPECIES.items():
    m = sp == name
    scale[m] = frng.uniform(s0, s1, m.sum())
c, s = np.cos(yaw), np.sin(yaw)
y = ph - 0.15


def near_rows(sel):
    k = scale[sel]
    return np.stack([c[sel] * k, 0 * k, s[sel] * k, px[sel], 0 * k, k, 0 * k, y[sel], -s[sel] * k, 0 * k, c[sel] * k, pz[sel]], -1)


for name in SPECIES:
    m = sp == name
    keys = sorted(set(zip(ncx[m], ncz[m])))
    for kx, kz in keys:
        sel = m & (ncx == kx) & (ncz == kz)
        a = near_rows(sel).astype("<f4")
        blocks.append({"kind": "near", "sp": name, "cell": [int(kx), int(kz)], "n": int(sel.sum()), "off": off})
        chunks.append(a.tobytes())
        off += a.size
for shape in ("blob", "cone"):
    m = np.zeros(px.shape, bool)
    for name, (shp, fs, col, _) in SPECIES.items():
        if shp == shape:
            m |= sp == name
    for kx, kz in sorted(set(zip(fcx[m], fcz[m]))):
        sel = m & (fcx == kx) & (fcz == kz)
        k = scale[sel]
        fsx = np.array([SPECIES[n][1][0] for n in sp[sel]])
        fsy = np.array([SPECIES[n][1][1] for n in sp[sel]])
        fsz = np.array([SPECIES[n][1][2] for n in sp[sel]])
        colr = np.array([SPECIES[n][2] for n in sp[sel]])
        a = np.stack([c[sel] * fsx * k, 0 * k, s[sel] * fsz * k, px[sel], 0 * k, fsy * k, 0 * k, y[sel], -s[sel] * fsx * k, 0 * k, c[sel] * fsz * k, pz[sel],
                      colr[:, 0], colr[:, 1], colr[:, 2], np.ones_like(k)], -1).astype("<f4")
        blocks.append({"kind": "far", "shape": shape, "cell": [int(kx), int(kz)], "n": int(sel.sum()), "off": off})
        chunks.append(a.tobytes())
        off += a.size
head = json.dumps({"near_cell": NEAR_CELL, "far_cell": FAR_CELL, "org": [wx, wz], "blocks": blocks}).encode()
fout = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "nature", "flora.bin")
with open(fout, "wb") as f:
    f.write(struct.pack("<i", len(head)))
    f.write(head)
    f.write(b"\0" * ((4 - (4 + len(head)) % 4) % 4))
    for ch in chunks:
        f.write(ch)
counts = {n: int((sp == n).sum()) for n in SPECIES}
print(f"[bake] flora {sum(counts.values())} ({counts}) in {len(blocks)} blocks -> {fout}")
