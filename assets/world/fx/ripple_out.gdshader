shader_type canvas_item;
// Heights -> slope (RG) + foam (B) that the sea shader can filter.
render_mode blend_disabled, unshaded;
uniform sampler2D last : filter_nearest, repeat_disable;
float un(vec2 v) { return (v.x * 255.0 * 256.0 + v.y * 255.0) / 65535.0 * 2.0 - 1.0; }
float at(ivec2 p) { return un(texelFetch(last, clamp(p, ivec2(0), textureSize(last, 0) - 1), 0).rg); }
void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy);
	float dx = at(p + ivec2(1, 0)) - at(p - ivec2(1, 0)), dy = at(p + ivec2(0, 1)) - at(p - ivec2(0, 1));
	COLOR = vec4(dx * 1.6 + 0.50196, dy * 1.6 + 0.50196, clamp((abs(at(p)) - 0.16) * 2.4 + length(vec2(dx, dy)) * 1.2 - 0.12, 0.0, 1.0), 1.0);
}
