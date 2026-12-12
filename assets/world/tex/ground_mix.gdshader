// Village ground (W-grownup): CC0 grass / dry earth / sand blended by two octaves of world-space noise,
// so a big flat plain reads as worn land, not one ochre sheet. Flat ground only (world xz UVs).
shader_type spatial;
render_mode cull_back;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;   // 0..1 seamless noise
uniform float tile = 6.0;          // metres per texture repeat
uniform float patch = 140.0;       // metres per big noise patch
uniform vec3 grass_tint : source_color = vec3(0.78, 0.86, 0.52);
uniform vec3 earth_tint : source_color = vec3(0.62, 0.48, 0.34);
uniform vec3 sand_tint : source_color = vec3(0.86, 0.78, 0.62);

varying vec2 wxz;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = wxz / tile;
	vec3 g = texture(grass_tex, uv).rgb * grass_tint;
	vec3 s = texture(sand_tex, uv * 0.7).rgb;
	float big = texture(noise_tex, wxz / patch).r;
	float small = texture(noise_tex, wxz / (patch * 0.17) + 0.37).r;
	float n = big * 0.7 + small * 0.3;
	float earth = smoothstep(0.52, 0.66, n);          // dry worn patches
	float sandy = smoothstep(0.7, 0.82, n);           // bare sandy spots inside them
	vec3 col = mix(g, s * earth_tint, earth);
	col = mix(col, s * sand_tint, sandy);
	col *= 0.9 + 0.2 * small;                         // low-frequency colour break-up
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
