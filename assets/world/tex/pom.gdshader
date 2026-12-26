shader_type spatial;
// Roads, brick, planks, concrete: world-space tiling (like the old triplanar material, strongest axis only) with parallax
// occlusion mapping: near the camera the eye ray is marched through the height map, so cracks and joints have depth.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_tex : hint_default_white, filter_linear_mipmap, repeat_enable;   // RG normal, B height
uniform vec4 albedo : source_color = vec4(1.0);
uniform float tile = 4.0;       // metres per repeat
uniform float depth = 0.03;     // metres from the top to the bottom of a joint
uniform float roughness = 0.85;
uniform float specular = 0.5;
uniform bool relief = true;
global uniform float relief_on;   // 0 on weak phones (gfx.gd)
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(wn), a = abs(n), T, B;
	vec2 uv;
	if (a.y >= a.x && a.y >= a.z) {
		uv = wp.xz; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		uv = vec2(wp.z, -wp.y); T = vec3(0.0, 0.0, 1.0); B = vec3(0.0, -1.0, 0.0);
	} else {
		uv = vec2(wp.x, -wp.y); T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, -1.0, 0.0);
	}
	uv /= tile;
	vec2 gx = dFdx(uv), gy = dFdy(uv);
	float dist = length(VERTEX);
	float ao = 1.0;
	float k = relief && relief_on > 0.5 ? 1.0 - smoothstep(9.0, 16.0, dist) : 0.0;
	if (k > 0.0) {
		vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
		vec2 step_uv = -vec2(dot(v, T), dot(v, B)) / max(abs(dot(v, n)), 0.22) * depth * k / tile / 10.0;
		float ray = 1.0, h = textureGrad(relief_tex, uv, gx, gy).b, ph = h;
		for (int i = 0; i < 10 && h < ray; i++) {
			uv += step_uv;
			ray -= 0.1;
			ph = h;
			h = textureGrad(relief_tex, uv, gx, gy).b;
		}
		float after = h - ray, before = ray + 0.1 - ph;   // where the ray crossed between the last two steps
		if (after + before > 0.0001 && ray < 1.0) {
			uv -= step_uv * clamp(after / (after + before), 0.0, 1.0);
		}
		ao = mix(1.0, 0.62 + 0.38 * h, k);
	}
	vec4 t = textureGrad(albedo_tex, uv, gx, gy);
	ALBEDO = t.rgb * albedo.rgb * ao;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	if (relief && relief_on > 0.5 && dist < 45.0) {
		vec2 m = (textureGrad(relief_tex, uv, gx, gy).rg * 2.0 - 1.0) * (1.0 - smoothstep(20.0, 45.0, dist));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + T * m.x + B * m.y), 0.0)).xyz);
	}
}
