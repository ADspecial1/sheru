shader_type canvas_item;
// One step of the wave equation. RG = height now, BA = height before, each 16 bits (8-bit targets work on every phone).
render_mode blend_disabled, unshaded;
uniform sampler2D last : filter_nearest, repeat_disable;
uniform vec2 shift = vec2(0.0);   // the field follows the player: texels moved since the last step
uniform vec4 push[12];            // x, y (texels), radius (texels), strength
uniform int pushes = 0;
float un(vec2 v) { return (v.x * 255.0 * 256.0 + v.y * 255.0) / 65535.0 * 2.0 - 1.0; }
vec2 pk(float h) { float v = floor(clamp(h * 0.5 + 0.5, 0.0, 1.0) * 65535.0 + 0.5); return vec2(floor(v / 256.0), mod(v, 256.0)) / 255.0; }
vec4 at(ivec2 p) {
	ivec2 s = textureSize(last, 0);
	return p.x < 0 || p.y < 0 || p.x >= s.x || p.y >= s.y ? vec4(0.50196, 0.0, 0.50196, 0.0) : texelFetch(last, p, 0);
}
void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy) + ivec2(shift);
	vec4 c = at(p);
	float h = un(c.rg), o = un(c.ba);
	float lap = un(at(p + ivec2(1, 0)).rg) + un(at(p - ivec2(1, 0)).rg) + un(at(p + ivec2(0, 1)).rg) + un(at(p - ivec2(0, 1)).rg) - 4.0 * h;
	float n = (2.0 * h - o + lap * 0.16) ;
	n = mix(n, h, 0.02) * 0.988;
	vec2 q = FRAGCOORD.xy;
	for (int i = 0; i < pushes; i++) {
		float d = length(q - push[i].xy) / push[i].z;
		n += push[i].w * exp(-d * d * 2.0);
	}
	vec2 e = min(q, vec2(textureSize(last, 0)) - q);
	n *= smoothstep(0.0, 14.0, min(e.x, e.y));   // the edge swallows waves
	if (abs(n) < 0.0004) n = 0.0;
	COLOR = vec4(pk(n), pk(h));
}
