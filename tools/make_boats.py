# Jet ski, centre-console boat and cruise ship after the owner's pictures (art/boats_concept/), lofted hulls (nose = +Y in Blender = -Z in Godot, water line z = 0).
# Run: Blender -b -P tools/make_boats.py  -> assets/world/cars/{jetski,speedboat,cruise}.glb. Material names pick the finish (car.gd showroom).
import bpy, os, math
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/world/cars")
COL = {"White": (0.9, 0.9, 0.92), "Blue": (0.55, 0.015, 0.02), "DarkOrange": (0.01, 0.025, 0.08), "Rim": (1.0, 0.62, 0.16), "Seat": (0.02, 0.02, 0.024),
	"Cream": (0.72, 0.62, 0.48), "Windows": (0.03, 0.05, 0.08), "Rubber": (0.03, 0.03, 0.03), "Teak": (0.3, 0.14, 0.05)}


def mat(n):
	m = bpy.data.materials.get(n)
	if not m:
		m = bpy.data.materials.new(n); m.use_nodes = True
		b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
		b.inputs["Base Color"].default_value = (*COL[n], 1)
		b.inputs["Metallic"].default_value = 0.8 if n == "Rim" else 0.0
		if n == "Lit":
			b.inputs["Emission Color"].default_value = (*COL[n], 1); b.inputs["Emission Strength"].default_value = 0.6
		b.inputs["Roughness"].default_value = 0.3 if n in ("White", "Blue", "Body", "Orange", "Rim", "Windows", "Pool") else 0.75
	return m


def finish(o, m, sub=0, bevel=0.0):
	o.data.materials.append(mat(m))
	for p in o.data.polygons: p.use_smooth = True
	if bevel:
		x = o.modifiers.new("b", "BEVEL"); x.width = bevel; x.segments = 3
	if sub:
		x = o.modifiers.new("s", "SUBSURF"); x.levels = sub
	return o


def loft(rings, m, sub=2, caps=True):   # rings: right half [(x, z)...] at y, mirrored
	vs, fs = [], []
	full = []
	for y, half in rings:
		r = [(x, y, z) for x, z in half] + [(-x, y, z) for x, z in reversed(half) if x > 1e-4]
		full.append(len(r)); vs += r
	n = full[0]
	for i in range(len(rings) - 1):
		for j in range(n - 1):
			a = i * n + j
			fs.append((a, a + 1, a + n + 1, a + n))
	if caps:
		fs.append(tuple(range(n))); fs.append(tuple(reversed(range(len(vs) - n, len(vs)))))
	me = bpy.data.meshes.new("m"); me.from_pydata(vs, [], fs); me.validate()
	o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
	bpy.context.view_layer.objects.active = o
	bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
	bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
	return finish(o, m, sub)


def box(at, size, m, rot=(0, 0, 0), bevel=0.05):
	bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
	o = bpy.context.object; o.scale = size
	bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
	return finish(o, m, 0, min(bevel, min(size) * 0.45))


def tube(a, b, r, m, n=14):
	from mathutils import Vector
	a, b = Vector(a), Vector(b)
	bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, vertices=n, location=(a + b) / 2, rotation=(b - a).to_track_quat("Z", "Y").to_euler())
	return finish(bpy.context.object, m, 0, r * 0.25)


def hull(st, m):   # st: y, half width, keel z, chine z, gunwale z
	return loft([(y, [(w, g), (w * 0.97, (g + c) / 2), (w * 0.8, c), (w * 0.35, (k + c) / 2), (0, k)]) for y, w, k, c, g in st], m)


def stripe(st, m, up, thick):   # rub rail along the gunwale
	return loft([(y, [(w + 0.012, g - thick), (w + 0.035, g), (w + 0.012, g + thick), (0, g + up)]) for y, w, k, c, g in st], m, 1)


def strip(rings, f0, f1, m, off=0.012):   # a painted band on a lofted deck: between fractions f0..f1 of the half ring, both sides
	def at(half, f):
		k = min(int(f * (len(half) - 1)), len(half) - 2); u = f * (len(half) - 1) - k
		return tuple(half[k][i] + (half[k + 1][i] - half[k][i]) * u for i in (0, 1))
	for s in (-1, 1):
		vs, fs = [], []
		for n, (y, half) in enumerate(rings):
			g0, g1 = (f0[n], f1[n]) if isinstance(f0, (list, tuple)) else (f0, f1)
			for f in (g0, (g0 + g1) / 2, g1):
				x, z = at(half, f); vs.append((s * (x + off * 0.6), y, z + off))
		for i in range(len(rings) - 1):
			for j in (0, 1):
				q = (i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3); fs.append(q if s > 0 else q[::-1])
		me = bpy.data.meshes.new("s"); me.from_pydata(vs, [], fs); o = bpy.data.objects.new("s", me); bpy.context.collection.objects.link(o)
		finish(o, m); x = o.modifiers.new("t", "SOLIDIFY"); x.thickness = 0.012; x.offset = -1


def jetski():
	COL.update(White=(0.86, 0.87, 0.89), Blue=(0.01, 0.17, 0.62), Body=(0.012, 0.012, 0.015), Seat=(0.035, 0.036, 0.04), Trim=(0.02, 0.02, 0.022))
	st = [(-1.7, 0.52, -0.1, 0.04, 0.34), (-1.4, 0.58, -0.17, 0.0, 0.35), (-0.6, 0.62, -0.24, 0.0, 0.37), (0.2, 0.61, -0.26, 0.02, 0.4), (0.9, 0.5, -0.2, 0.09, 0.46), (1.4, 0.3, -0.03, 0.22, 0.53), (1.75, 0.08, 0.28, 0.4, 0.58)]
	hull(st, "White")
	stripe(st, "Trim", 0.0, 0.045)
	stripe([(y, w + 0.008, k, c, g - 0.055) for y, w, k, c, g in st[:5]], "Blue", 0.0, 0.016)
	for s in (-1, 1):   # bumpers: bow corner, stern sponson
		box((s * 0.55, 0.75, 0.36), (0.09, 0.95, 0.1), "Trim", (0.1, 0, s * 0.27), 0.03); box((s * 0.61, 0.42, 0.35), (0.03, 0.4, 0.04), "Blue", (0.05, 0, s * 0.12), 0.01)
		box((s * 0.6, -1.15, 0.16), (0.08, 0.62, 0.09), "Trim", (0, 0, 0), 0.03)
	rear = [(-1.68, [(0.5, 0.35), (0.42, 0.42), (0.32, 0.43), (0.22, 0.44), (0, 0.45)]), (-1.35, [(0.57, 0.36), (0.5, 0.45), (0.36, 0.45), (0.24, 0.5), (0, 0.52)]),
		(-1.05, [(0.59, 0.37), (0.54, 0.47), (0.36, 0.44), (0.26, 0.74), (0, 0.8)]), (-0.5, [(0.61, 0.38), (0.56, 0.49), (0.37, 0.43), (0.25, 0.7), (0, 0.76)]),
		(0.0, [(0.6, 0.4), (0.56, 0.54), (0.38, 0.45), (0.25, 0.72), (0, 0.78)]), (0.4, [(0.57, 0.43), (0.54, 0.62), (0.43, 0.68), (0.27, 0.85), (0, 0.92)])]
	loft(rear, "White")
	strip(rear[2:6], 0.62, 0.74, "Blue"); strip(rear[2:5], 0.05, 0.2, "Trim", 0.014)
	nose = [(0.25, [(0.585, 0.42), (0.54, 0.56), (0.42, 0.68), (0.26, 0.92), (0, 1.0)]), (0.62, [(0.55, 0.45), (0.5, 0.62), (0.4, 0.8), (0.25, 0.97), (0, 1.03)]), (1.0, [(0.45, 0.48), (0.41, 0.62), (0.33, 0.77), (0.2, 0.88), (0, 0.92)]),
		(1.4, [(0.29, 0.54), (0.26, 0.62), (0.21, 0.7), (0.13, 0.75), (0, 0.77)]), (1.72, [(0.08, 0.59), (0.07, 0.61), (0.05, 0.63), (0.03, 0.64), (0, 0.64)])]
	loft(nose, "Body")
	strip(nose[:4], [0.42, 0.5, 0.6, 0.74], [0.5, 0.6, 0.7, 0.82], "Blue"); strip(nose[1:4], [0.2, 0.26, 0.3], [0.27, 0.36, 0.42], "Blue")
	loft([(0.66, [(0.24, 1.0), (0.2, 1.13), (0, 1.17)]), (0.86, [(0.23, 0.95), (0.18, 1.06), (0, 1.1)]), (1.2, [(0.16, 0.84), (0.11, 0.89), (0, 0.91)])], "Body")   # hood scoop
	for s in (-1, 1):
		box((s * 0.4, 0.62, 0.92), (0.24, 0.32, 0.07), "Trim", (0.25, s * 0.35, s * -0.45), 0.03); box((s * 0.42, 0.6, 0.96), (0.2, 0.05, 0.025), "Blue", (0.25, s * 0.35, s * -0.45), 0.008)   # mirrors
	for y, z, l in ((-1.18, 0.95, 0.42), (-0.72, 0.9, 0.5), (-0.18, 0.84, 0.66)):   # three-step seat
		loft([(y - l / 2, [(0.2, z - 0.22), (0.23, z - 0.07), (0.15, z + 0.06), (0, z + 0.07)]), (y - l * 0.2, [(0.24, z - 0.22), (0.27, z - 0.08), (0.17, z), (0, z)]),
			(y + l * 0.25, [(0.23, z - 0.24), (0.25, z - 0.1), (0.16, z - 0.03), (0, z - 0.03)]), (y + l * 0.58, [(0.18, z - 0.24), (0.2, z - 0.1), (0.13, z - 0.02), (0, z - 0.01)])], "Seat")
	loft([(0.2, [(0.13, 0.95), (0.12, 1.1), (0, 1.16)]), (0.36, [(0.15, 0.95), (0.13, 1.2), (0, 1.26)]), (0.58, [(0.13, 0.95), (0.1, 1.1), (0, 1.14)])], "Trim")   # steering
	box((0, 0.36, 1.27), (0.13, 0.17, 0.03), "Blue", (0.5, 0, 0), 0.01)
	for s in (-1, 1):
		tube((0, 0.36, 1.2), (s * 0.26, 0.3, 1.25), 0.028, "Trim"); tube((s * 0.24, 0.305, 1.25), (s * 0.46, 0.22, 1.24), 0.034, "Rubber"); tube((s * 0.27, 0.36, 1.25), (s * 0.42, 0.33, 1.25), 0.01, "Rim", 8)
	tube((0, -1.62, 0.06), (0, -1.86, 0.06), 0.1, "Rubber", 18)
	tube((-0.24, -1.42, 0.82), (0.24, -1.42, 0.82), 0.024, "Trim")


def speedboat():
	COL.update(White=(0.88, 0.88, 0.87), Blue=(0.008, 0.03, 0.13), Body=(0.012, 0.012, 0.016), Seat=(0.7, 0.69, 0.66), Rim=(0.72, 0.74, 0.78), Trim=(0.05, 0.05, 0.06))
	st = [(-3.4, 1.12, -0.36, -0.02, 0.8), (-2.2, 1.24, -0.42, 0.0, 0.84), (-0.4, 1.28, -0.44, 0.05, 0.94), (1.1, 1.16, -0.38, 0.17, 1.08), (2.3, 0.82, -0.14, 0.42, 1.24), (3.2, 0.4, 0.28, 0.74, 1.36), (3.8, 0.06, 0.95, 1.12, 1.44)]
	hull(st, "White")
	loft([(y, [(w + 0.012, g - 0.04), (w * 0.985 + 0.014, (g + c) / 2), (w * 0.86 + 0.02, c + 0.1), (w * 0.84, c + 0.08)]) for y, w, k, c, g in st], "Blue", 2, False)   # navy sides
	stripe(st, "White", 0.0, 0.05)
	stripe([(y, w + 0.03, k, c, g - 0.03) for y, w, k, c, g in st], "Rim", 0.0, 0.014)
	fl = 0.3
	loft([(-3.38, [(1.11, 0.81), (1.04, 0.88), (0.8, 0.88), (0.76, 0.86), (0, 0.86)]), (-2.9, [(1.18, 0.83), (1.1, 0.9), (0.9, 0.91), (0.86, 0.88), (0, 0.88)]), (-2.8, [(1.19, 0.83), (1.11, 0.91), (0.95, 0.92), (0.92, fl), (0, fl)]),
		(-0.4, [(1.27, 0.95), (1.19, 1.02), (1.02, 1.03), (0.98, fl), (0, fl)]), (1.1, [(1.15, 1.09), (1.07, 1.16), (0.9, 1.17), (0.85, fl + 0.05), (0, fl + 0.05)]), (2.3, [(0.8, 1.25), (0.73, 1.32), (0.56, 1.33), (0.5, fl + 0.3), (0, fl + 0.3)]),
		(2.45, [(0.75, 1.27), (0.68, 1.34), (0.52, 1.35), (0.4, 1.36), (0, 1.38)]), (3.2, [(0.39, 1.37), (0.34, 1.43), (0.25, 1.44), (0.15, 1.45), (0, 1.46)]), (3.77, [(0.05, 1.45), (0.04, 1.47), (0.03, 1.47), (0.02, 1.47), (0, 1.47)])], "White")
	for s in (-1, 1):   # side pads, bow seats, bow rail
		box((s * 0.95, -1.0, 0.82), (0.05, 2.6, 0.14), "Blue", bevel=0.02); box((s * 0.6, 1.55, 0.62), (0.34, 1.3, 0.22), "Seat", (0, 0, s * 0.22), 0.07)
		pts = [(s * 1.08, 0.6, 1.14), (s * 1.02, 0.9, 1.38), (s * 0.85, 1.9, 1.52), (s * 0.45, 2.9, 1.62), (s * 0.14, 3.4, 1.62)]
		for i in range(4): tube(pts[i], pts[i + 1], 0.018, "Rim", 8)
		for q in (2, 3): tube(pts[q], (pts[q][0], pts[q][1], pts[q][2] - 0.22), 0.014, "Rim", 8)
	box((0, 2.05, 0.7), (0.7, 0.3, 0.2), "Seat", bevel=0.07)
	# console with screen, wheel, windscreen and hoop
	loft([(-0.35, [(0.4, fl), (0.42, 0.9), (0.36, 1.2), (0, 1.2)]), (0.05, [(0.42, fl), (0.42, 0.95), (0.36, 1.42), (0, 1.44)]), (0.5, [(0.4, fl), (0.38, 0.8), (0.3, 1.3), (0, 1.32)]), (0.72, [(0.34, fl), (0.32, 0.6), (0.25, 0.8), (0, 0.82)])], "White", 1)
	box((0, -0.2, 1.33), (0.5, 0.02, 0.24), "Windows", (-0.62, 0, 0), 0.008); box((0.1, -0.35, 1.08), (0.4, 0.02, 0.12), "Trim", (-0.4, 0, 0), 0.006)
	bpy.ops.mesh.primitive_torus_add(major_radius=0.18, minor_radius=0.018, major_segments=24, minor_segments=8, location=(-0.12, -0.52, 1.12), rotation=(0.95, 0, 0)); finish(bpy.context.object, "Trim")
	tube((-0.12, -0.52, 1.12), (-0.12, -0.35, 1.0), 0.025, "Trim"); tube((-0.29, -0.52, 1.12), (0.05, -0.52, 1.12), 0.012, "Rim", 8)
	import math as M
	arc = lambda y, z, w, d: [(w * M.sin(a), y + d * M.cos(a), z) for a in [k * M.pi / 12 for k in range(-6, 7)]]
	lo, hi = arc(0.05, 1.42, 0.38, 0.32), arc(-0.12, 1.98, 0.3, 0.24)
	me = bpy.data.meshes.new("w"); me.from_pydata(lo + hi, [], [(i, i + 1, 14 + i, 13 + i) for i in range(12)]); o = bpy.data.objects.new("w", me); bpy.context.collection.objects.link(o); finish(o, "Windows"); o.modifiers.new("t", "SOLIDIFY").thickness = 0.02
	for i in range(12): tube(hi[i], hi[i + 1], 0.02, "Rim", 8)
	for s in (-1, 1): tube((s * 0.4, -0.02, 1.2), (s * 0.3, -0.12, 1.98), 0.022, "Rim", 10)
	box((0, -1.25, 0.62), (0.95, 0.5, 0.62), "White", bevel=0.05)   # leaning post, two seats
	for s in (-1, 1):
		box((s * 0.26, -1.2, 0.99), (0.44, 0.46, 0.14), "Seat", bevel=0.05); box((s * 0.26, -1.42, 1.3), (0.42, 0.1, 0.5), "Seat", (0.12, 0, 0), 0.045)
		tube((s * 0.49, -1.42, 0.9), (s * 0.49, -1.47, 1.45), 0.016, "Rim", 8)
	box((0, -2.55, 0.58), (1.7, 0.5, 0.2), "Seat", bevel=0.07); box((0, -2.76, 0.82), (1.7, 0.12, 0.34), "Seat", bevel=0.05)
	# outboard: big rounded cowl, leg, fin, propeller
	loft([(-4.32, [(0.16, 0.95), (0.24, 1.2), (0.2, 1.5), (0, 1.54)]), (-4.05, [(0.27, 0.88), (0.35, 1.2), (0.28, 1.68), (0, 1.74)]), (-3.7, [(0.28, 0.88), (0.35, 1.2), (0.27, 1.62), (0, 1.68)]), (-3.48, [(0.2, 0.92), (0.25, 1.15), (0.18, 1.4), (0, 1.44)])], "Body")
	loft([(-4.15, [(0.05, -0.55), (0.1, 0.2), (0.2, 0.92), (0, 0.93)]), (-3.85, [(0.1, -0.55), (0.16, 0.2), (0.24, 0.92), (0, 0.93)]), (-3.6, [(0.04, -0.5), (0.1, 0.2), (0.18, 0.92), (0, 0.93)])], "Trim", 1)
	box((0, -3.95, -0.08), (0.4, 0.6, 0.03), "Trim", bevel=0.01); tube((0, -3.6, -0.45), (0, -4.2, -0.45), 0.1, "Trim"); box((0, -3.45, 0.55), (0.45, 0.25, 0.5), "Trim")
	for k in range(3):
		a = k * M.tau / 3; box((0.13 * M.cos(a), -4.25, -0.45 + 0.13 * M.sin(a)), (0.2, 0.03, 0.11), "Rim", (0.5, -a, 0), 0.01)
	for s in (-1, 1): box((s * 0.33, -3.9, 1.2), (0.02, 0.3, 0.5), "Rim", (0.25, 0, 0), 0.008)


# ---- cruise ship: 170 m, beam 24; the open lido deck (z 24) between y -34 and 26 is what scripts/boat.gd gives colliders
def cruise():
	COL.update(White=(0.86, 0.87, 0.88), Blue=(0.01, 0.022, 0.075), Red=(0.55, 0.02, 0.03), Teak=(0.42, 0.24, 0.12), Windows=(0.015, 0.025, 0.035), Lit=(0.75, 0.55, 0.3), Orange=(0.85, 0.2, 0.02), Trim=(0.05, 0.05, 0.06), Rim=(0.7, 0.72, 0.75), Pool=(0.02, 0.42, 0.6))
	bx = lambda at, size, m, rot=(0, 0, 0): box(at, size, m, rot, 0.0)
	st = [(-84, 9.5, 0.5, 2.5, 8.2), (-70, 11.8, -2.2, 0.0, 8.0), (-30, 12, -3, -1.2, 8.0), (30, 12, -3, -1.2, 8.0), (52, 10.4, -3, -0.6, 8.5), (68, 6.6, -2.8, 0.6, 9.4), (80, 2.6, -1.0, 3.6, 10.3), (87, 0.35, 5.5, 8.0, 10.9)]
	hull(st, "Blue")
	loft([(y, [(w + 0.06, g + 0.9), (w + 0.1, g - 0.2), (w * 0.99 + 0.08, g - 1.9), (w * 0.97, g - 2.0)]) for y, w, k, c, g in st], "White", 1, False)
	loft([(y, [(w * 0.93 + 0.1, 2.0), (w * 0.92 + 0.12, 1.75), (w * 0.9, 1.7)]) for y, w, k, c, g in st[1:6]], "Red", 1, False)
	loft([(70, [(1.6, -1.2), (2.0, -2.2), (1.2, -3.2), (0, -3.4)]), (82, [(1.5, -1.3), (1.9, -2.3), (1.1, -3.2), (0, -3.4)]), (88, [(0.5, -2.0), (0.6, -2.3), (0.4, -2.6), (0, -2.7)])], "Blue", 1)   # bulb
	loft([(y, [(w * 0.97, g + 0.05), (w * 0.5, g + 0.08), (0, g + 0.1)]) for y, w, k, c, g in st], "Teak", 0, False)
	wid = lambda y: 11.6 if y < 34 else 11.6 - (y - 34) ** 2 * 0.012   # superstructure narrows to the bow
	def deck(y0, y1, z, h, m, inset=0.0, step=3.0):   # a slab with the ship's plan shape
		n = max(2, int((y1 - y0) / 6)); ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
		R = [(wid(y) - inset, y) for y in ys]; c = R + [(-x, y) for x, y in reversed(R)]
		if y1 > 30:   # rounded front
			w = wid(y1) - inset; f = [(w * math.cos(a), y1 + w * 0.45 * math.sin(a)) for a in [k * math.pi / 10 for k in range(1, 10)]]; c = R + f + [(-x, y) for x, y in reversed(R)]
		N = len(c); me = bpy.data.meshes.new("d"); me.from_pydata([(x, y, z) for x, y in c] + [(x, y, z + h) for x, y in c], [], [tuple(range(N))[::-1], tuple(range(N, 2 * N))] + [(i, (i + 1) % N, N + (i + 1) % N, N + i) for i in range(N)])
		o = bpy.data.objects.new("d", me); bpy.context.collection.objects.link(o); o.data.materials.append(mat(m)); return o
	F = 2.6
	deck(-72, 50, 8.0, 3.1, "White", 2.2)                                  # promenade, set back behind the lifeboats
	for lv in range(5):                                                    # balcony floors
		z = 11.0 + lv * F; front = 47 - lv * 2.2; back = -74 + lv * 1.5
		deck(back, front, z, 0.28, "White"); deck(back + 1, front - 1, z + 0.28, F - 0.28 - (0.32 if lv == 4 else 0.0), "Windows", 1.5)   # the lido is laid on the last one
		deck(back, front, z + 0.95, 0.09, "Rim", 0.02)                         # rail line
		n = int((36 - back) / 3.2)
		for s in (-1, 1):
			for k in range(n): bx((s * 10.85, back + 2 + k * 3.2, z + F / 2), (1.4, 0.16, F), "White")
			for k in range(0, n, 3): bx((s * 10.07, back + 3.6 + k * 3.2, z + 1.3), (0.06, 1.5, 1.7), "Lit")
	deck(-68, 40, 24.0 - 0.3, 0.3, "Teak", 0.05)                             # lido deck
	deck(26.5, 38, 24.0, 3.0, "Windows", 0.8); deck(26, 39, 27.0, 0.35, "White"); deck(27, 36, 27.35, 2.3, "White", 1.6); deck(27.2, 36.2, 28.1, 0.9, "Windows", 1.5); deck(26.6, 37, 29.65, 0.3, "White", 1.0)   # bridge block
	deck(-66, -34.5, 24.0, 3.0, "Windows", 0.8); deck(-67, -34, 27.0, 0.35, "White"); deck(-64, -40, 27.35, 2.4, "White", 2.0); deck(-65, -39, 29.75, 0.3, "White", 1.2)          # aft block
	for s in (-1, 1): bx((s * 14.2, 33, 24.6), (5.2, 3.2, 2.4), "Windows"); bx((s * 14.2, 33, 25.95), (5.4, 3.6, 0.3), "White"); bx((s * 14.2, 33, 23.3), (5.4, 3.6, 0.3), "White")   # bridge wings
	for s in (-1, 1):                                                       # lido rails
		for z in (24.55, 25.1): tube((s * 11.45, -34, z), (s * 11.45, 26, z), 0.05, "Rim", 6)
		for k in range(21): tube((s * 11.45, -34 + k * 3, 24), (s * 11.45, -34 + k * 3, 25.1), 0.04, "Rim", 6)
		for k in range(8):                                                   # lifeboats on davits
			y = -52 + k * 11.5
			loft([(y - 4, [(0.5, 9.7), (0.7, 9.2), (0.3, 8.7), (0, 8.7)]), (y - 2.4, [(1.25, 10.1), (1.35, 9.3), (0.7, 8.4), (0, 8.3)]), (y + 2.4, [(1.25, 10.1), (1.35, 9.3), (0.7, 8.4), (0, 8.3)]), (y + 4, [(0.5, 9.7), (0.7, 9.2), (0.3, 8.7), (0, 8.7)])], "Orange", 1).location.x = s * 11.6
			loft([(y - 3.2, [(0.6, 9.9), (0.4, 10.3), (0, 10.4)]), (y - 1.8, [(1.15, 10.0), (0.9, 10.8), (0, 11.0)]), (y + 1.8, [(1.15, 10.0), (0.9, 10.8), (0, 11.0)]), (y + 3.2, [(0.6, 9.9), (0.4, 10.3), (0, 10.4)])], "Orange", 1).location.x = s * 11.6
			for d in (-2.8, 2.8): bx((s * 11.4, y + d, 10.6), (3.4, 0.22, 0.3), "White"); bx((s * 9.9, y + d, 9.5), (0.3, 0.3, 2.4), "White")
		for k in range(34):                                                  # portholes
			if k % 9 != 8: bx((s * 11.82, -60 + k * 3.1, 4.6), (0.3, 0.7, 0.5), "Lit" if k % 4 == 1 else "Windows")
	# pool, loungers, bar and DJ stage (y -6 is the dance floor)
	bx((0, 12, 24.15), (11, 15, 0.3), "White"); bx((0, 12, 24.2), (9.4, 13.4, 0.26), "Pool")
	for s in (-1, 1):
		for k in range(7): bx((s * 8.3, 5 + k * 2.6, 24.35), (2.0, 0.75, 0.12), "Seat"); bx((s * 9.2, 5 + k * 2.6, 24.6), (0.6, 0.75, 0.1), "Seat", (0, s * -0.7, 0))
	# funnel, masts, domes
	loft([(-58, [(3.0, 27.3), (2.4, 32), (1.7, 37), (0, 37)]), (-50, [(3.2, 27.3), (2.6, 32), (1.9, 38), (0, 38)]), (-44, [(2.6, 27.3), (2.0, 31), (1.0, 34), (0, 34)])], "White", 0)
	for k in range(9): bx((0, -53.6 + k * 0.35, 31.5 + k * 0.62), (5.9 - k * 0.24, 9.0 - k * 0.5, 0.2), "Trim")
	bx((0, -53.5, 38.2), (3.4, 5.5, 1.0), "Trim")
	bx((0, 31, 32), (1.6, 2.4, 4.6), "White", (-0.15, 0, 0)); bx((0, 31.4, 34.6), (7, 0.5, 0.3), "White"); tube((0, 31.6, 34), (0, 31.8, 39.5), 0.16, "White", 8); bx((0, 31.8, 36.6), (4.2, 0.35, 0.3), "White")
	for x, y, z, r in ((4.6, 29, 31.3, 1.3), (-4.6, 29, 31.3, 1.3), (5, -42, 31.4, 1.3), (-5, -42, 31.4, 1.3), (6, -62, 28.8, 1.2)):
		bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=r, location=(x, y, z + r * 0.6)); finish(bpy.context.object, "White"); tube((x, y, z - 1.6), (x, y, z), 0.4, "White", 8)
	tube((0, 87, 11), (0, 87.4, 16), 0.1, "White", 6)
	for z, y0, w in ((10.2, 60, 8.5),):                                      # helipad ring on the foredeck
		bpy.ops.mesh.primitive_torus_add(major_radius=4.2, minor_radius=0.12, major_segments=32, minor_segments=6, location=(0, 62, 9.35)); finish(bpy.context.object, "White")
	for a, b in (((0, 87.4, 16), (0, 31.8, 39.4)), ((0, 31.8, 39.4), (0, -50, 38.5))): tube(a, b, 0.05, "Trim", 5)


for name, fn in (("jetski", jetski), ("speedboat", speedboat), ("cruise", cruise)):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	fn()
	bpy.ops.object.select_all(action="SELECT")
	bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
	bpy.ops.object.convert(target="MESH"); bpy.ops.object.join()
	o = bpy.context.object; o.name = name
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	print("BOAT", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris", [round(x, 2) for x in o.dimensions])
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)
