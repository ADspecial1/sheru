"""Smooth shading for the car bodies: rewrites only the NORMAL data of flat-shaded "Body" meshes in assets/world/cars/*.glb.
Corners at the same spot share a normal when their faces meet at less than CREASE degrees; real edges stay sharp.
Shape, texture, size and names stay byte for byte. Safe to run twice (smooth bodies are skipped).
Run: python -I tools/smooth_cars.py   (needs numpy)"""
import glob, json, os, struct
import numpy as np
CREASE = 42.0
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "cars")


def smooth(P, idx):
    """per-corner normals, area weighted, creased"""
    tri = P[idx].astype(np.float64)
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    L = np.linalg.norm(fn, axis=1, keepdims=True)
    un = fn / np.maximum(L, 1e-20)
    span = np.ptp(P, axis=0).max()
    _, key = np.unique(np.round(P / (span * 1e-5)).astype(np.int64), axis=0, return_inverse=True)
    key = key.reshape(-1)[idx].reshape(-1)
    face = np.repeat(np.arange(len(idx)), 3)
    order = np.argsort(key, kind="stable")
    cuts = np.flatnonzero(np.diff(key[order])) + 1
    out = np.zeros((len(face), 3))
    cos = np.cos(np.radians(CREASE))
    for g in np.split(order, cuts):
        f = face[g]
        out[g] = ((un[f] @ un[f].T) > cos).astype(float) @ fn[f]
    n = np.linalg.norm(out, axis=1, keepdims=True)
    return np.where(n > 1e-20, out / np.maximum(n, 1e-20), un[face]), un[face]


if __name__ == "__main__":
    for path in sorted(glob.glob(os.path.join(ROOT, "*.glb"))):
        d = bytearray(open(path, "rb").read())
        jl = struct.unpack_from("<I", d, 12)[0]
        j = json.loads(d[20:20 + jl])
        base = 20 + jl + 8
        def view(a, comp, n):
            a = j["accessors"][a]; b = j["bufferViews"][a["bufferView"]]
            assert b.get("byteStride", 0) in (0, np.dtype(comp).itemsize * n), "interleaved"
            return np.frombuffer(d, comp, a["count"] * n, base + b.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)
        for node in j["nodes"]:
            if "mesh" not in node or not node.get("name", "").startswith("Body"):
                continue
            for pr in j["meshes"][node["mesh"]]["primitives"]:
                at = pr["attributes"]
                if "extensions" in pr or "indices" not in pr or "NORMAL" not in at:
                    print(os.path.basename(path), "skipped: other format"); continue
                P = view(at["POSITION"], "<f4", 3); N = view(at["NORMAL"], "<f4", 3)
                ct = {5123: "<u2", 5125: "<u4"}[j["accessors"][pr["indices"]]["componentType"]]
                idx = view(pr["indices"], ct, 1).reshape(-1, 3).astype(np.int64)
                flat = (np.einsum("ij,ij->i", N[idx[:, 0]], N[idx[:, 1]]) > 0.9999).mean()
                if flat < 0.9 or len(np.unique(idx)) < idx.size * 0.95:
                    print("%-16s already smooth (%.0f%% flat)" % (os.path.basename(path), flat * 100)); continue
                new, _ = smooth(P, idx)
                M = N.copy(); M[idx.reshape(-1)] = new.astype("<f4")
                assert np.isfinite(M).all() and abs(np.linalg.norm(M, axis=1) - 1).max() < 1e-3
                a = j["accessors"][at["NORMAL"]]; b = j["bufferViews"][a["bufferView"]]
                o = base + b.get("byteOffset", 0) + a.get("byteOffset", 0)
                raw = M.tobytes(); del P, N
                d = bytearray(bytes(d[:o]) + raw + bytes(d[o + len(raw):]))
                open(path, "wb").write(d)
                print("%-16s SMOOTHED %d triangles" % (os.path.basename(path), len(idx)))
