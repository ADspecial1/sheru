shader_type spatial;
// Hot air behind the exhausts while boosting: bends the picture behind it, a little warm. Drawn before the flames.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float power = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float m = smoothstep(1.0, 0.25, length(q)) * power;
	vec2 w = vec2(sin(UV.y * 34.0 - TIME * 21.0 + sin(UV.x * 17.0 + TIME * 6.0) * 1.7), cos(UV.x * 27.0 + TIME * 17.0 + sin(UV.y * 21.0 - TIME * 9.0)));
	ALBEDO = textureLod(screen, SCREEN_UV + w * 0.0065 * m, 0.0).rgb * mix(vec3(1.0), vec3(1.06, 1.0, 0.95), m);
	ALPHA = clamp(m * 3.0, 0.0, 1.0);
}
