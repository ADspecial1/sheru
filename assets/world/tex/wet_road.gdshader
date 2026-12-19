shader_type spatial;
// G20 puddles + rain rings: next_pass on the shared asphalt material (weather.gd), only while wet.
render_mode blend_mix, depth_draw_never, cull_back;
uniform float wet = 0.0;
uniform float rain = 0.0;
varying vec3 wp;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float far = 1.0 - smoothstep(30.0, 55.0, length(VERTEX));
	float puddle = smoothstep(0.52, 0.6, n(p * 0.22) * 0.7 + n(p * 0.9) * 0.3 + (wet - 1.0) * 0.4);
	// one expanding ring per 0.6 m cell, each with its own clock
	vec2 cell = floor(p / 0.6);
	float t = fract(TIME * 1.3 + h(cell));
	vec2 d = fract(p / 0.6) - 0.5 - (vec2(h(cell + 3.1), h(cell + 7.7)) - 0.5) * 0.4;
	float r = length(d);
	float ring = (1.0 - smoothstep(0.0, 0.05, abs(r - t * 0.3))) * (1.0 - t) * rain;
	vec3 nw = normalize(vec3(d / max(r, 0.01) * ring * 0.5, 1.0).xzy);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = mix(vec3(0.05, 0.055, 0.065), vec3(0.75, 0.8, 0.88), ring * 0.6);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = max(puddle * 0.8, ring * 0.45) * wet * far * step(0.5, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
}
