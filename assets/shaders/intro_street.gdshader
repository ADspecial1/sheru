shader_type spatial;
// Wet night street for the intro: neon light smeared along the road, broken up by rain rings. No real reflections (cheap).
render_mode unshaded;
varying vec3 wp;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = wp.xz / 1.6;                       // rain rings
	vec2 id = floor(g);
	float age = fract(TIME * 1.3 + h(id) * 7.0);
	float dist = length(fract(g) - 0.5);
	float near = smoothstep(70.0, 10.0, length(wp - CAMERA_POSITION_WORLD));
	float ring = smoothstep(0.06, 0.0, abs(dist - age * 0.45)) * (1.0 - age) * near;
	float x = wp.x + sin(wp.z * 0.35 + TIME * 1.5) * 0.35 + ring;
	float z = floor(wp.z / 18.0);
	float side = step(0.0, x);
	float smear = 0.55 + 0.45 * sin(wp.z * 0.11 + h(vec2(z, side)) * 2.0);
	vec3 neon = mix(vec3(0.02, 0.62, 0.7), vec3(0.95, 0.06, 0.36), side);
	float edge = smoothstep(3.0, 22.0, abs(x)) * smoothstep(60.0, 24.0, abs(x));
	float lines = 0.45 + 0.55 * smoothstep(0.3, 0.75, sin(x * 1.7) * 0.5 + 0.5);
	ALBEDO = vec3(0.008, 0.012, 0.03) + neon * edge * smear * lines * 0.42 + vec3(0.35, 0.6, 0.75) * ring * 0.5;
}
