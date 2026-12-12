shader_type spatial;
// W2 countryside terrain: one shared grid mesh per chunk, height from the baked map (terrain.gd).
// Grass (same texture/tint/tile as the old flat countryside) → rock on steep slopes, drier on high ground,
// big soft colour patches so the land doesn't look tiled. Outside the map (sea) the grid sinks out of sight.

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform vec2 org;        // world x,z of texel (0,0)
uniform vec2 texels;     // map size in texels
uniform float step_m = 8.0;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_tint = vec3(0.68, 0.86, 0.55);
uniform vec3 dry_tint = vec3(0.86, 0.84, 0.52);
uniform vec3 rock_tint = vec3(0.78, 0.72, 0.66);

varying vec3 wpos;

float H(vec2 p) {
	vec2 t = (p - org) / step_m;   // texel coordinates
	if (t.x < 0.0 || t.y < 0.0 || t.x > texels.x - 1.0 || t.y > texels.y - 1.0) {
		return -30.0;   // past the coast: under the sea
	}
	return textureLod(hmap, (t + 0.5) / texels, 0.0).r * step_m;   // map stores height / step
}

float macro(vec2 p) {   // cheap smooth value-ish noise from sines (no extra texture)
	return 0.5 + 0.25 * sin(p.x * 0.0041 + sin(p.y * 0.0027) * 2.0) + 0.25 * sin(p.y * 0.0053 + sin(p.x * 0.0031) * 2.0);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y = H(wpos.xz);
	wpos.y = VERTEX.y;
}

void fragment() {
	float e = step_m;
	float hl = H(wpos.xz - vec2(e, 0.0));
	float hr = H(wpos.xz + vec2(e, 0.0));
	float hd = H(wpos.xz - vec2(0.0, e));
	float hu = H(wpos.xz + vec2(0.0, e));
	vec3 n = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 tex = texture(grass_tex, wpos.xz / 6.0).rgb;
	float m = macro(wpos.xz);
	vec3 lush = mix(vec3(0.15, 0.34, 0.07), vec3(0.24, 0.44, 0.10), m);   // stylised green under the texture detail
	vec3 g = mix(lush, tex * grass_tint, 0.35) * mix(0.9, 1.08, m);
	vec3 dry = mix(vec3(0.42, 0.40, 0.16), tex * dry_tint, 0.35);
	g = mix(g, dry, smoothstep(30.0, 90.0, wpos.y) * 0.6);
	g = mix(vec3(0.55, 0.47, 0.32) * (0.8 + 0.4 * tex.g), g, smoothstep(-1.4, -0.35, wpos.y));   // sandy river bed below the waterline
	vec3 r = texture(rock_tex, wpos.xz / 9.0).rgb * rock_tint;
	float slope = 1.0 - n.y;
	ALBEDO = mix(g, r, smoothstep(0.22, 0.42, slope));
	ROUGHNESS = 0.95;
}
