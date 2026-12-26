shader_type spatial;
// W2 trees (scripts/flora.gd). Each tree is drawn once: near MultiMeshes keep trees closer than near_end to the
// player camera, far MultiMeshes keep the rest (tinted by instance colour). The camera comes from the global
// view_pos (set every frame), so the shadow pass makes the same choice as the main pass.
global uniform vec3 view_pos;
uniform vec3 albedo : source_color = vec3(1.0);
uniform float near_end = 130.0;
uniform bool far_mode = false;
uniform bool tinted = false;
uniform bool sway = true;
uniform bool barky = false;                          // trunk: bark.jpg by its UVs, vertex colour = shade / wind
uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float shade = 1.0;   // far leaves: dark/mid/light facet
varying vec3 wpos;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o.xz, view_pos.xz);
	float thin = far_mode ? clamp((d - 550.0) / 700.0, 0.0, 0.75) : 0.0;   // distant woods thin out (the haze hides it)
	if ((far_mode ? d < near_end : d >= near_end) || fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) < thin) {
		VERTEX = vec3(0.0);   // collapse: the other LOD draws this tree
	} else if (barky && !far_mode) {
		VERTEX.xz += vec2(sin(TIME * 1.3 + o.x * 0.2 + VERTEX.y * 0.25), cos(TIME * 1.1 + o.z * 0.2)) * 0.07 * COLOR.g;
	} else if (sway && !barky && VERTEX.y > 2.0) {
		float s = sin(TIME * 1.4 + o.x * 0.21 + o.z * 0.17) * 0.012 * (VERTEX.y - 2.0);
		VERTEX.xz += vec2(s, s * 0.6);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// the follow camera has no collision with flora: leaves dissolve (dither) when it comes within 4 m.
	// CAMERA_POSITION_WORLD is the sun in the shadow pass, so shadows stay whole.
	float cd = distance(wpos, CAMERA_POSITION_WORLD);
	if (cd < 4.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > (cd - 1.5) / 2.5) {
		discard;
	}
	ALBEDO = albedo * shade * (tinted ? COLOR.rgb : vec3(1.0));
	if (barky) {
		vec3 b = texture(bark_tex, UV).rgb;
		ALBEDO = b * albedo * (far_mode ? 1.0 : COLOR.r);
		float e = dot(b, vec3(0.33));   // bumps from the bark itself
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
		vec3 r1 = cross(py, NORMAL), r2 = cross(NORMAL, px);
		float det = dot(px, r1);
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(e) * r1 + dFdy(e) * r2) * 0.05 * smoothstep(25.0, 8.0, length(VERTEX)));
	}
	ROUGHNESS = 0.9;
}
