shader_type spatial;
// Intro skyscrapers: glass floors, lit rooms in clusters, dark service floors, corner fins and a glowing crown.
render_mode specular_schlick_ggx;
uniform vec3 lit : source_color = vec3(1.0, 0.8, 0.45);
uniform vec3 accent : source_color = vec3(1.0, 0.6, 0.1);
uniform float power = 1.0;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
varying vec3 sz;
varying flat float id;

float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	lp = VERTEX;
	sz = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	id = h(floor(MODEL_MATRIX[3].xz * 0.37) + 3.1);
}

void fragment() {
	bool sx = abs(wn.x) > 0.5;
	float across = sx ? lp.z : lp.x;                 // -0.5..0.5 along the wall
	float w = sx ? sz.z : sz.x;
	vec2 cell = vec2((across + 0.5) * floor(w / 2.4), wp.y / 3.4);
	vec2 c = floor(cell);
	vec2 f = fract(cell);
	float bay = id > 0.5 ? 0.06 : 0.16;              // wide glass or slim windows
	float aa = clamp(fwidth(cell.y) * 1.2, 0.02, 0.5);
	float win = smoothstep(bay, bay + aa, f.x) * smoothstep(1.0 - bay, 1.0 - bay - aa, f.x)
		* smoothstep(0.22, 0.22 + aa, f.y) * smoothstep(0.92, 0.92 - aa, f.y);
	float room = h(vec2(floor(c.x / 2.0) + id * 91.0, c.y + (sx ? 17.0 : 0.0)));   // two bays share one room
	float on = step(0.66, room) * (0.45 + 0.55 * h(c + id));
	float service = step(0.5, mod(c.y, 11.0));       // every 11th floor is dark
	float side = 1.0 - step(0.5, abs(wn.y));
	float fin = smoothstep(0.482, 0.49, abs(across)) * side;
	float crown = smoothstep(1.6, 1.0, abs((0.5 - lp.y) * sz.y - 3.0)) * side;
	vec3 glass = mix(vec3(0.012, 0.016, 0.03), vec3(0.04, 0.045, 0.08), f.y * win);
	ALBEDO = glass;
	ROUGHNESS = mix(0.7, 0.18, win * side);
	METALLIC = 0.2;
	vec3 room_col = mix(lit, vec3(0.75, 0.88, 1.0), step(0.86, h(c.yx + 7.0)));
	float scan = smoothstep(5.0, 0.0, abs(wp.y - fract(TIME * 0.35 + id) * 230.0)) * side;   // light running up the walls
	EMISSION = (accent * scan * 0.7 + room_col * on * win * service * side * 1.5 + accent * (fin * 1.1 + crown * 2.6)) * power;
}
