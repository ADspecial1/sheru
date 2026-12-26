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
uniform sampler2D rock_relief : hint_default_white, filter_linear_mipmap, repeat_enable;
global uniform float relief_on;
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
#ifndef OWN_MESH
	VERTEX.y = H(wpos.xz);
	wpos.y = VERTEX.y;
#endif
}

void fragment() {
#ifdef OWN_MESH
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
#else
	float e = step_m;
	float hl = H(wpos.xz - vec2(e, 0.0));
	float hr = H(wpos.xz + vec2(e, 0.0));
	float hd = H(wpos.xz - vec2(0.0, e));
	float hu = H(wpos.xz + vec2(0.0, e));
	vec3 n = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 tex = texture(grass_tex, wpos.xz / 6.0).rgb;
	float m = macro(wpos.xz);
	vec3 lush = mix(vec3(0.085, 0.19, 0.04), vec3(0.15, 0.27, 0.06), m);   // stylised green under the texture detail
	vec3 g = mix(lush, tex * grass_tint, 0.35) * mix(0.9, 1.08, m);
	vec3 dry = mix(vec3(0.29, 0.27, 0.11), tex * dry_tint, 0.35);
	g = mix(g, dry, smoothstep(30.0, 90.0, wpos.y) * 0.6);
	g = mix(vec3(0.55, 0.47, 0.32) * (0.8 + 0.4 * tex.g), g, smoothstep(-1.4, -0.35, wpos.y));   // sandy river bed below the waterline
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(20.0, 90.0, dist);
	g *= mix(1.0, 0.45 + 1.5 * tex.g, close * 0.75);   // blades and gaps show near the feet
	float slope = 1.0 - n.y;
	float ragged = (texture(rock_tex, wpos.xz / 31.0).g - 0.4) * 0.16;   // rock breaks through the grass unevenly
	float rk = smoothstep(0.10, 0.22, slope + ragged + smoothstep(55.0, 120.0, wpos.y) * 0.06);
	if (rk > 0.0) {
		vec3 a = n * n;   // cliffs: the rock is laid on from the side, not stretched from above
		vec3 r = texture(rock_tex, wpos.zy / 9.0).rgb * a.x + texture(rock_tex, wpos.xz / 9.0).rgb * a.y + texture(rock_tex, wpos.xy / 9.0).rgb * a.z;
		r *= rock_tint * (0.82 + 0.18 * sin(wpos.y * 0.9 + 3.0 * macro(wpos.xz * 6.0)));   // strata
		g = mix(g, r, rk);
		if (relief_on > 0.5 && dist < 70.0) {
			vec2 b = (texture(rock_relief, wpos.xz / 9.0).rg * a.y + texture(rock_relief, wpos.zy / 9.0).rg * a.x + texture(rock_relief, wpos.xy / 9.0).rg * a.z) * 2.0 - 1.0;
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + vec3(b.x, 0.0, b.y) * rk * 0.9 * (1.0 - dist / 70.0)), 0.0)).xyz);
		}
	}
	ALBEDO = g;
	ROUGHNESS = 0.95;
}
