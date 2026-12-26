shader_type spatial;
// One full-screen pass over the solid world (gfx.gd shows it only when it has something to do):
//  - motion blur: every pixel is put back where it was one frame ago; pixels inside a moving car's box use that
//    car's own movement, so passing traffic smears and the car you drive stays sharp;
//  - sun shafts: bright sky pulled away from the sun, cut by whatever stands in front of it.
// Smoke, water spray and signs with see-through pixels are drawn after it.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform mat4 now_vp;
uniform mat4 old_vp;
uniform vec3 origin;          // both matrices are relative to this point (big world, small numbers)
uniform float blur = 0.0;     // 0 = off
uniform int cars = 0;
uniform mat4 car_inv[6];
uniform mat4 car_old[6];
uniform vec3 car_half[6];
uniform vec2 sun_uv;
uniform float shafts = 0.0;
uniform vec3 shaft_col = vec3(1.0, 0.8, 0.5);

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

vec2 to_uv(vec4 c) { return c.xy / c.w * vec2(0.5, -0.5) + 0.5; }

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (blur > 0.0) {
		float d = max(textureLod(depth_tex, SCREEN_UV, 0.0).r, 0.0002);
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz - origin;
		vec3 o = w;
		for (int i = 0; i < cars; i++) {
			vec3 l = (car_inv[i] * vec4(w, 1.0)).xyz;
			if (all(lessThan(abs(l), car_half[i]))) {
				o = (car_old[i] * vec4(l, 1.0)).xyz;
				break;
			}
		}
		vec4 oc = old_vp * vec4(o, 1.0);
		if (oc.w > 0.1) {
			vec2 m = (to_uv(now_vp * vec4(w, 1.0)) - to_uv(oc)) * blur;
			float len = length(m);
			m *= min(1.0, 0.035 / max(len, 0.00001));
			if (len > 0.0008) {
				for (int i = 0; i < 6; i++) {
					c += textureLod(screen, clamp(SCREEN_UV + m * ((float(i) + noise) / 6.0 - 0.5), 0.001, 0.999), 0.0).rgb;
				}
				c /= 7.0;
			}
		}
	}
	if (shafts > 0.0) {
		vec2 s = (sun_uv - SCREEN_UV) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		vec2 st = (sun_uv - SCREEN_UV) * 0.92 / 14.0;
		vec2 p = SCREEN_UV + st * noise;
		float sum = 0.0, w = 1.0;
		for (int i = 0; i < 14; i++) {
			if (p.x > 0.0 && p.y > 0.0 && p.x < 1.0 && p.y < 1.0) {
				sum += step(textureLod(depth_tex, p, 0.0).r, 0.00001) * w;
			}
			p += st;
			w *= 0.93;
		}
		c += shaft_col * (sum / 9.2) * shafts * smoothstep(1.5, 0.0, length(s));
	}
	ALBEDO = c;
}
