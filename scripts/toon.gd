class_name Toon
## Converts a model's imported materials to the toon-PBR character shader (outline optional, off by default:
## clean-look pass 2026-12-12, the drawn edge read cheap),
## and drives the shared FX uniforms (hit flash, roar glow).

const SHADER := preload("res://assets/shaders/toon_character.gdshader")
const OUTLINE := preload("res://assets/shaders/outline.gdshader")
static var _hair: Shader = null


## Same look with cut-out alpha, both sides (Sheru's mane strands). Separate shader: alpha test on every character costs fill rate.
static func _hair_shader() -> Shader:
	if _hair == null:
		_hair = Shader.new()
		_hair.code = SHADER.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled, alpha_to_coverage;") \
			.replace("	ALBEDO = t.rgb;", "	ALBEDO = t.rgb * COLOR.rgb;") \
			.replace("	ROUGHNESS = roughness;", "	ALPHA = t.a;\n	ALPHA_SCISSOR_THRESHOLD = 0.35;\n	ALPHA_ANTIALIASING_EDGE = 0.25;\n	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));\n	ROUGHNESS = roughness;")
	return _hair


## Replace every surface material under `root` with a ShaderMaterial copy of it.
## Returns the created materials so callers can animate them with set_fx().
static func apply(root: Node, outline_px := 0.0, rim := Color(1.0, 0.85, 0.55)) -> Array:
	var outline: ShaderMaterial = null
	if outline_px > 0.0:
		outline = ShaderMaterial.new()
		outline.shader = OUTLINE
		outline.set_shader_parameter("width_px", outline_px)
	var made: Array = []
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:   # find_children skips the root itself (live garment swaps pass the mesh)
		meshes.append(root)
	for mi in meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var src = mi.get_active_material(s)
			var m := ShaderMaterial.new()
			m.shader = _hair_shader() if src is BaseMaterial3D and src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else SHADER
			m.set_shader_parameter("rim_color", rim)
			if src is BaseMaterial3D:
				if src.resource_name.begins_with("M_Sheru"):   # cream fur: warm shadows (the default lavender turned it grey)
					m.set_shader_parameter("shade_color", Color(0.76, 0.69, 0.62))
				m.set_shader_parameter("albedo", src.albedo_color)
				if src.albedo_texture:
					m.set_shader_parameter("albedo_tex", src.albedo_texture)
				m.set_shader_parameter("roughness", src.roughness)
				m.set_shader_parameter("metallic", src.metallic)
				if src.metallic_texture:  # glTF packs roughness (G) + metallic (B) in one image
					m.set_shader_parameter("orm_tex", src.metallic_texture)
					m.set_shader_parameter("use_orm", true)
				if src.normal_enabled and src.normal_texture:
					m.set_shader_parameter("normal_tex", src.normal_texture)
					m.set_shader_parameter("use_normal", true)
				if src.metallic > 0.5 and src.metallic_texture == null:  # (a baked map says itself where the metal is; suits glared like plastic)
					# gold, chains, frames: tight bright highlight
					m.set_shader_parameter("spec_size", 0.45)
					m.set_shader_parameter("spec_strength", 0.9)
			if outline:
				m.next_pass = outline
			mi.set_surface_override_material(s, m)
			made.append(m)
	return made


## Set one FX uniform ("flash" 0..1, "glow" 0..4) on all materials returned by apply().
static func set_fx(mats: Array, param: String, value: float) -> void:
	for m in mats:
		m.set_shader_parameter(param, value)

