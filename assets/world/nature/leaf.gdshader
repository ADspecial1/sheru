shader_type spatial;
// Real leaf branches (tools/make_leaves.py) on cards (tools/make_trees.py): cut-out alpha, normals pointing out of the
// crown, sunlight glowing through the leaves (BACKLIGHT), wind. Same near / far split as tree.gdshader.
render_mode cull_disabled;
global uniform vec3 view_pos;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float near_end = 130.0;
uniform bool far_mode = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform float through = 0.75;      // how much sun comes through a leaf
varying vec3 wpos;
varying float tone;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o.xz, view_pos.xz);
	float h = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float thin = far_mode ? clamp((d - 550.0) / 700.0, 0.0, 0.75) : 0.0;
	if ((far_mode ? d < near_end : d >= near_end) || h < thin) {
		VERTEX = vec3(0.0);
	} else if (!far_mode) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float gust = 0.6 + 0.4 * sin(TIME * 0.5 + w.x * 0.02);
		float k = COLOR.g * gust;
		VERTEX.xz += vec2(sin(TIME * 1.3 + o.x * 0.2 + w.y * 0.25), cos(TIME * 1.1 + o.z * 0.2)) * 0.07 * k;   // the bough
		VERTEX += vec3(sin(TIME * 4.3 + w.x * 2.1 + w.y), sin(TIME * 5.1 + w.z * 2.3), cos(TIME * 4.7 + w.y * 1.9)) * 0.022 * k;   // the leaves
	}
	tone = 0.88 + 0.24 * h;   // no two trees alike
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV);
	float cd = distance(wpos, CAMERA_POSITION_WORLD);
	if (cd < 4.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > (cd - 1.5) / 2.5) {
		discard;   // the follow camera goes through leaves
	}
	float shadeK = far_mode ? 0.85 : COLOR.r;
	vec3 c = far_mode ? COLOR.rgb * (0.25 + 2.0 * dot(t.rgb, vec3(0.3, 0.59, 0.11))) : t.rgb * tint * tone;
	ALBEDO = c * shadeK;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;   // both sides use the crown's normal
	BACKLIGHT = c * through * vec3(1.15, 1.1, 0.5) * shadeK;
	ROUGHNESS = 0.7;
	SPECULAR = 0.12;   // more turns the crowns grey with sky
	AO = shadeK;
	AO_LIGHT_AFFECT = 0.35;
	// far mip levels average the gaps away: lift alpha so distant crowns stay full
	vec2 px = UV * vec2(textureSize(tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
