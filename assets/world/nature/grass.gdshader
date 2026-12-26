shader_type spatial;
// Grass tufts round the camera (scripts/grass.gd): wind, sun through the blades, shrink away at the edge of the patch.
render_mode cull_disabled, shadows_disabled;
global uniform vec3 view_pos;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying float tone;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float k = 1.0 - smoothstep(20.0 + h * 6.0, 34.0, distance(o.xz, view_pos.xz));
	VERTEX *= k;
	float up = 1.0 - UV.y;
	VERTEX.x += (sin(TIME * 1.9 + o.x * 0.35 + o.z * 0.2) * 0.10 + sin(TIME * 5.0 + o.x * 2.0) * 0.03) * up * up * k;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));   // lit like the ground it grows from
	tone = (0.8 + 0.4 * h) * mix(0.62, 1.15, up);
	UV.x = (UV.x + floor(h * 2.99)) / 3.0;
}
void fragment() {
	vec4 t = texture(tex, UV);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = t.rgb * tone;
	BACKLIGHT = t.rgb * vec3(0.5, 0.5, 0.2) * tone;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
