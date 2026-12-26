shader_type spatial;
// The far mountain range on the northern horizon (range built by scripts/gfx.gd): snow on the tops, blue air below.
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
uniform vec3 air = vec3(0.74, 0.83, 0.95);     // fog colour of the hour
uniform vec3 sun_col = vec3(1.0, 0.9, 0.75);
uniform vec3 to_sun = vec3(-0.45, 0.6, 0.65);
uniform float bright = 1.0;
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap;
varying float up;
varying vec3 n;
varying vec3 p;
void vertex() { up = UV.y; n = NORMAL; p = VERTEX; }
void fragment() {
	float l = clamp(dot(normalize(n), normalize(to_sun)), 0.0, 1.0);
	vec2 q = vec2(atan(p.x, -p.z) * 60.0, p.y * 0.42);
	float crag = texture(rock_tex, q * vec2(0.055, 0.11)).g * 0.6 + texture(rock_tex, q * vec2(0.17, 0.3)).g * 0.4;
	float snow = smoothstep(0.55, 0.68, up + (0.45 - crag) * 0.7 + (l - 0.5) * 0.12);
	vec3 rock = mix(vec3(0.16, 0.19, 0.25), vec3(0.27, 0.27, 0.29), crag);
	vec3 c = mix(rock, vec3(0.86, 0.9, 0.97), snow) * (vec3(0.42, 0.5, 0.64) + sun_col * l * 0.85) * bright;
	ALBEDO = mix(air * 0.92, c, 0.62 * smoothstep(-0.02, 0.42, up));   // haze thickens towards the foot
	ALPHA = smoothstep(0.0, 0.1, up);
}
