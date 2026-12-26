// Toon-PBR character shader: soft 2-band light, soft highlight, subtle rim light,
// hit flash + roar glow, KAPDA outfit recolour (mask). Clean-look pass 2026-12-12: no outline, low gloss. Set per material; driven from code via set_shader_parameter.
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
uniform float band_softness : hint_range(0.001, 0.5) = 0.25;   // soft light falloff, not a cel cut
// highlight
uniform float spec_size : hint_range(0.0, 1.0) = 0.25;
uniform float spec_strength : hint_range(0.0, 4.0) = 0.2;
uniform float metal_spec : hint_range(0.0, 4.0) = 0.9;   // gold/chains: still shiny, no blown-out blob
// rim light (bright edge on the side facing a light) + always-on back glow
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 4.0) = 0.35;
uniform float back_glow : hint_range(0.0, 2.0) = 0.0;
// gameplay FX
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.1, 1.0);
uniform float glow : hint_range(0.0, 4.0) = 0.0;

// metals keep part of their diffuse so toon gold reads yellow, not black (full metal still drives the highlight)
uniform float metal_mirror : hint_range(0.0, 1.0) = 0.35;
// clean look: cloth/fur are matte (baked roughness × 0.7 came out 0.1-0.4 = plastic sheen from the sky reflection)
uniform float cloth_rough_min : hint_range(0.0, 1.0) = 0.82;
uniform float cloth_specular : hint_range(0.0, 1.0) = 0.2;
// KAPDA outfits (stores.gd): mask R = suit, B = gold trim (tools/make_sheru_mask.py). Shading kept via luminance.
uniform float age : hint_range(0.0, 1.0) = 0.0;   // Dada ji: fur goes silver (eyes, nose and scar keep their colour)
uniform bool use_outfit = false;
uniform sampler2D outfit_mask : hint_default_black, filter_linear_mipmap;
uniform vec4 outfit_suit : source_color = vec4(0.94, 0.94, 0.95, 1.0);
uniform bool gold_on = true;
uniform vec4 trim_off_color : source_color = vec4(0.12, 0.12, 0.13, 1.0);   // gold trim off → black
// fabric (tools/make_fabric.py: R twill, G pinstripe, B paisley/buti, A sparkle), suit mask only; G mask = trim zones
uniform sampler2D fabric_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float fab_scale = 14.0;
uniform vec4 fab_w = vec4(1.0, 0.0, 0.0, 0.0);              // twill, stripe, all-over motif, sparkle
uniform vec4 stripe_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 motif_color : source_color = vec4(0.95, 0.72, 0.3, 1.0);
uniform vec4 trim_color : source_color = vec4(0.95, 0.72, 0.3, 1.0);
uniform float trim_amt = 0.0;     // embroidery strength in trim zones (pattern = motif channel)
uniform float trim_solid = 0.0;   // solid border fill under the embroidery (sherwani)
uniform float trim_satin = 0.0;   // satin lapels/cuffs: smooth + sheen
uniform float suit_rough = 0.85;
uniform float velvet = 0.0;
uniform float silk = 0.0;
uniform float lame = 0.0;
// G1c modular 3D wardrobe: COLOR.r=primary cloth, COLOR.g=accent/trim, COLOR.b=gold/metal, COLOR.a=AO, 0=w_dark
uniform bool use_wardrobe = false;
uniform vec4 w_dark : source_color = vec4(0.08, 0.08, 0.09, 1.0);
uniform vec4 w_accent : source_color = vec4(0.75, 0.56, 0.22, 1.0);
uniform vec4 w_gold : source_color = vec4(0.96, 0.76, 0.32, 1.0);
uniform float w_accent_metal = 0.0;
uniform bool use_suit_map = false;   // tailored suit (tools/sheru_suit.py): UV2 texture, R shade, G leather/accent, B gold
uniform sampler2D suit_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 w_shirt : source_color = vec4(0.0);   // a = 1: own colour for the shirt panel (its strip of the suit map)
uniform float w_dark_rough = 0.28;

varying float fres;
varying float suitv;   // outfit cloth: no hard toon highlight (dark suits showed grey blobs)
varying float metal;

void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo;
	ALBEDO = t.rgb;
	float trim = 0.0;
	float suit = 0.0;
	float thread_metal = 0.0;    // gold zari / lamé: drives the metal highlight in light()
	float suit_r = suit_rough;
	float dark_zone = 0.0;
	if (use_wardrobe) {
		float p = clamp(COLOR.r, 0.0, 1.0);
		float g = clamp(COLOR.g, 0.0, 1.0);
		float b = clamp(COLOR.b, 0.0, 1.0);
		float ao = clamp(COLOR.a, 0.45, 1.0);
		if (use_suit_map) {
			vec3 sm = texture(suit_map, UV2).rgb;
			b = sm.b;
			g = sm.g * (1.0 - b);
			p = 1.0 - max(g, b);
			ao = clamp(ao * sm.r, 0.35, 1.0);
		}
		dark_zone = clamp(1.0 - max(p, max(g, b)), 0.0, 1.0);
		vec4 fb = texture(fabric_tex, UV * fab_scale);
		float fine = texture(fabric_tex, UV * fab_scale * 2.2).b;
		vec3 c_pri = outfit_suit.rgb;
		if (use_suit_map && w_shirt.a > 0.5 && UV2.y > 0.066 && UV2.y < 0.119) {
			c_pri = w_shirt.rgb;
		}
		c_pri *= 1.0 + (fb.r - 0.5) * 0.32 * fab_w.x;
		c_pri = mix(c_pri, stripe_color.rgb, fb.g * fab_w.y);
		c_pri = mix(c_pri, motif_color.rgb, fine * fab_w.z);
		float fv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		c_pri *= mix(1.0, mix(0.62, 1.25, fv * fv), velvet);
		float emb = clamp(trim_solid + fine * trim_amt, 0.0, 1.0);
		vec3 c_acc = mix(w_accent.rgb, trim_color.rgb * (0.72 + 0.28 * fine), emb);
		vec3 col = mix(w_dark.rgb, c_pri, p);
		col = mix(col, c_acc, g);
		col = mix(col, w_gold.rgb, b);
		ALBEDO = col * ao;
		suit = max(p, g * (1.0 - w_accent_metal));
		thread_metal = max(b * 0.92, p * (fb.a * fab_w.w * 0.9 + lame * 0.35) + g * max(w_accent_metal, emb * 0.7));
		suit_r = mix(suit_rough, 0.55, max(silk, g * trim_satin));
		suit_r = mix(suit_r, w_dark_rough, dark_zone);
		suit_r = mix(suit_r, 0.25, b);
	} else if (use_outfit) {
		vec3 m = texture(outfit_mask, UV).rgb;
		vec4 fb = texture(fabric_tex, UV * fab_scale);
		float fine = texture(fabric_tex, UV * fab_scale * 2.5).b;   // embroidery motif at thread scale
		suit = m.r;
		float lum = dot(t.rgb, vec3(0.299, 0.587, 0.114)) / 0.93;   // baked suit white ≈ 0.93: folds/AO survive
		vec3 col = outfit_suit.rgb * lum;
		col *= 1.0 + (fb.r - 0.5) * 0.3 * fab_w.x;                   // weave
		col = mix(col, stripe_color.rgb * lum, fb.g * fab_w.y);      // pinstripe
		col = mix(col, motif_color.rgb * lum, fine * fab_w.z);       // all-over buti / brocade
		float fv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		col *= mix(1.0, mix(0.62, 1.25, fv * fv), velvet);             // velvet: dark facing, fuzzy bright edges
		float tz = m.g;
		float emb = tz * clamp(trim_solid + fine * trim_amt, 0.0, 1.0);
		col = mix(col, trim_color.rgb * (0.6 + 0.4 * lum), emb);     // zari embroidery / brocade border
		thread_metal = (emb * 0.8 + fb.a * fab_w.w * 0.9 + lame * 0.35) * suit;
		suit_r = mix(suit_rough, 0.55, max(silk, tz * trim_satin));
		ALBEDO = mix(ALBEDO, col, suit);
		trim = gold_on ? 0.0 : m.b;
		ALBEDO = mix(ALBEDO, trim_off_color.rgb * lum, trim);
	}
	if (age > 0.0) {
		float al = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		float sat = (max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)) - min(ALBEDO.r, min(ALBEDO.g, ALBEDO.b))) / max(max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 0.01);
		float fur = 1.0 - smoothstep(0.62, 0.80, sat);
		ALBEDO = mix(ALBEDO, vec3(0.93, 0.95, 1.0) * mix(al, sqrt(al) * 0.86, 0.45), age * fur * 0.88);
	}
	ROUGHNESS = roughness;
	METALLIC = metallic;
	if (use_orm) {
		vec4 o = texture(orm_tex, UV);
		ROUGHNESS *= o.g;
		METALLIC *= o.b;
	}
	METALLIC *= 1.0 - trim;
	METALLIC = max(METALLIC, thread_metal);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	metal = METALLIC;
	suitv = suit;   // silk gets its sheen from SPECULAR only
	ROUGHNESS = mix(max(ROUGHNESS, cloth_rough_min), ROUGHNESS, metal);
	ROUGHNESS = mix(ROUGHNESS, suit_r, max(suit, max(dark_zone, float(use_wardrobe))));
	SPECULAR = mix(mix(cloth_specular, 0.5, metal), 0.08 + 0.12 * silk, suit);   // dark suits showed sky blobs
	SPECULAR = mix(SPECULAR, 0.38, dark_zone);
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
	float s = smoothstep(1.0 - sz, 1.0 - sz + 0.2, pow(max(dot(NORMAL, h), 0.0), gloss / 8.0)) * lit;
	// rough cloth must not get a big glossy band (the lobe widens as gloss drops): fade with roughness
	s *= 1.0 - 0.85 * ROUGHNESS * (1.0 - metal);
	s *= 1.0 - suitv * (1.0 - metal);
	vec3 spec_tint = mix(vec3(1.0), ALBEDO, metal);
	SPECULAR_LIGHT += spec_tint * s * mix(spec_strength, metal_spec, metal) * LIGHT_COLOR / PI;
	// rim: strongest at silhouette edges that face the light
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power) * smoothstep(-0.2, 0.4, ndl) * ATTENUATION;
	SPECULAR_LIGHT += rim_color.rgb * rim * rim_strength * LIGHT_COLOR / PI;
}
