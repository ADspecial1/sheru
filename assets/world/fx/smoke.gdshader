shader_type spatial;
// Tyre smoke that reads as a volume: every puff is a lit cloud (its own normals), sun-side bright, belly dark,
// thickest in the middle, and it lies on the road instead of cutting into it.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D puff : filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.5, 0.6, 0.6);        // towards the sun (gfx.gd)
uniform vec3 sun_col = vec3(1.0, 0.95, 0.88);
uniform vec3 sky_col = vec3(0.55, 0.6, 0.68);
varying float ground;
varying flat float spin;
varying flat vec2 cell;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	spin = float(INSTANCE_ID) * 2.399 + INSTANCE_CUSTOM.y * 0.8;
	cell = vec2(float(INSTANCE_ID % 2), float((INSTANCE_ID / 2) % 2));
	vec3 p = o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	ground = p.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec2 q = UV - 0.5;
	float c = cos(spin), s = sin(spin);
	vec2 r = vec2(q.x * c - q.y * s, q.x * s + q.y * c);
	vec3 t = texture(puff, (clamp(r + 0.5, 0.01, 0.99) + cell) * 0.5).rgb;
	vec2 m = t.rg * 2.0 - 1.0;
	m = vec2(m.x * c + m.y * s, -m.x * s + m.y * c);   // normal back to screen axes
	vec3 l = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	vec3 n = normalize(vec3(m, 0.55));
	float lit = clamp(dot(n, l) * 0.6 + 0.45, 0.0, 1.0);
	float rim = pow(clamp(dot(normalize(VIEW), -l), 0.0, 1.0), 4.0) * (1.0 - t.b);   // sun shining through the edges
	ALBEDO = COLOR.rgb * (sky_col * 0.75 + sun_col * (lit * 0.55 + rim * 0.6));
	ALPHA = t.b * COLOR.a * step(length(q), 0.5);
}
