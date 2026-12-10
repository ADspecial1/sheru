// Toon-PBR character shader: soft 2-band light, stylised highlight, MK-style rim light,
// hit flash + roar glow. Set per material; driven from code via set_shader_parameter.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
// baked maps (glTF ORM: G = roughness, B = metallic) + tangent normal map
uniform bool use_orm = false;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform bool use_normal = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;
// lighting bands
uniform vec4 shade_color : source_color = vec4(0.74, 0.72, 0.8, 1.0); // multiplier on the dark side (lifted: characters read brighter)
uniform float band_threshold : hint_range(-1.0, 1.0) = 0.0;
uniform float band_softness : hint_range(0.001, 0.5) = 0.08;
// highlight
uniform float spec_size : hint_range(0.0, 1.0) = 0.25;
uniform float spec_strength : hint_range(0.0, 4.0) = 0.5;
// rim light (bright edge on the side facing a light) + always-on back glow
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 4.0) = 1.4;
uniform float back_glow : hint_range(0.0, 2.0) = 0.25;
// gameplay FX
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.1, 1.0);
uniform float glow : hint_range(0.0, 4.0) = 0.0;

// metals keep part of their diffuse so toon gold reads yellow, not black (full metal still drives the highlight)
uniform float metal_mirror : hint_range(0.0, 1.0) = 0.35;

varying float fres;
varying float metal;

void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo;
	ALBEDO = t.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	if (use_orm) {
		vec4 o = texture(orm_tex, UV);
		ROUGHNESS *= o.g;
		METALLIC *= o.b;
	}
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	metal = METALLIC;
	METALLIC *= metal_mirror;
	fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color.rgb * fres * back_glow + glow_color.rgb * glow * (0.35 + fres) + flash_color.rgb * flash;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(band_threshold - band_softness, band_threshold + band_softness, ndl);
	float lit = band * ATTENUATION;
	// omni/spot: whole contribution fades with distance, else every lamp in the arena floods the dark side
	float fall = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	DIFFUSE_LIGHT += mix(shade_color.rgb, vec3(1.0), LIGHT_IS_DIRECTIONAL ? lit : band) * fall * LIGHT_COLOR / PI;
	// stylised highlight: hard-edged blinn lobe, tinted by albedo when metallic (gold)
	vec3 h = normalize(LIGHT + VIEW);
	float gloss = mix(8.0, 160.0, 1.0 - ROUGHNESS);
	float sz = mix(spec_size, max(spec_size, 0.45), metal);
	float s = smoothstep(1.0 - sz, 1.0 - sz + 0.05, pow(max(dot(NORMAL, h), 0.0), gloss / 8.0)) * lit;
	// rough cloth must not get a big glossy band (the lobe widens as gloss drops): fade with roughness
	s *= 1.0 - 0.85 * ROUGHNESS * (1.0 - metal);
	vec3 spec_tint = mix(vec3(1.0), ALBEDO, metal);
	SPECULAR_LIGHT += spec_tint * s * mix(spec_strength, max(spec_strength, 1.6), metal) * LIGHT_COLOR / PI;
	// rim: strongest at silhouette edges that face the light
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power) * smoothstep(-0.2, 0.4, ndl) * ATTENUATION;
	SPECULAR_LIGHT += rim_color.rgb * rim * rim_strength * LIGHT_COLOR / PI;
}
