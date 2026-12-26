shader_type spatial;
// Spinning wheel: a disc just outside the tyre that smears the picture behind it round the hub (car.gd _spin_blur).
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float turn = 0.0;   // how far it turns while the shutter is open, radians
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 14; i++) {
		float a = turn * (float(i) / 13.0 - 0.5);
		vec4 p = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * at.xy, at.z, 1.0);
		vec2 uv = p.xy / p.w * 0.5 + 0.5;
		c += textureLod(screen, uv, 0.0).rgb;
	}
	ALBEDO = c / 14.0;
	ALPHA = smoothstep(1.0, 0.88, r) * smoothstep(0.05, 0.35, turn);
}
