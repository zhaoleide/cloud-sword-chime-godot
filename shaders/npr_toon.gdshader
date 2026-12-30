shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 albedo_color : source_color = vec4(0.82, 0.85, 0.80, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.38, 0.48, 0.65, 1.0);
uniform vec4 rim_color : source_color = vec4(0.70, 0.94, 0.90, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.16;
uniform float rim_power : hint_range(1.0, 8.0) = 3.6;
uniform float specular_strength : hint_range(0.0, 1.5) = 0.18;
uniform int detail_mode = 0;
uniform float detail_scale : hint_range(0.1, 20.0) = 1.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.78;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hit_flash_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = albedo_color.rgb;
	if (detail_mode == 1) {
		// Courtyard flagstones with derivative AA to eliminate walking shimmer
		vec2 p = v_world_pos.xz * detail_scale * 0.28;
		vec2 cell = floor(p);
		vec2 f = fract(p);
		vec2 edge = min(f, 1.0 - f);
		float d = min(edge.x, edge.y);
		float fw = max(fwidth(p.x), fwidth(p.y));
		float seam = 1.0 - smoothstep(0.025, 0.025 + max(0.015, fw * 1.4), d);
		float tone = hash21(cell) * 0.09 - 0.045;
		float grain = sin(v_world_pos.x * 1.6 + v_world_pos.z * 1.1) * 0.015;
		col = clamp(col + vec3(tone + grain), vec3(0.0), vec3(1.0));
		col = mix(col, col * vec3(0.66, 0.70, 0.70), seam * 0.78);
	} else if (detail_mode == 2) {
		// Glazed roof tile flutes
		float u = (v_world_pos.x + v_world_pos.z * 0.15) * detail_scale * 2.2;
		float ridge = abs(fract(u) - 0.5) * 2.0;
		float fw = fwidth(u);
		float flute = smoothstep(0.18, 0.18 + max(0.18, fw * 1.5), ridge);
		float course = smoothstep(0.0, 0.14, fract(v_world_pos.y * 2.4));
		col *= mix(0.72, 1.06, flute * 0.72 + course * 0.28);
	} else if (detail_mode == 3) {
		// Warm timber deck planks
		vec2 p = vec2(v_world_pos.x * 0.36, v_world_pos.z * 1.35) * detail_scale;
		vec2 cell = floor(p);
		vec2 f = fract(p);
		float fw_y = fwidth(p.y);
		float seam_y = 1.0 - smoothstep(0.03, 0.03 + max(0.02, fw_y * 1.5), min(f.y, 1.0 - f.y));
		float stagger = mod(cell.y, 2.0) * 0.5;
		float fx = fract(p.x + stagger);
		float fw_x = fwidth(p.x);
		float seam_x = 1.0 - smoothstep(0.015, 0.015 + max(0.015, fw_x * 1.5), min(fx, 1.0 - fx));
		float variation = hash21(cell) * 0.11 - 0.055;
		col = clamp(col + vec3(variation, variation * 0.7, variation * 0.4), vec3(0.0), vec3(1.0));
		col = mix(col, col * 0.52, max(seam_y, seam_x * 0.85));
	}
	vec3 emi = emission_color.rgb * emission_strength;
	col = mix(col, hit_flash_color.rgb, hit_flash * 0.72);
	emi += hit_flash_color.rgb * (hit_flash * 1.35);
	ALBEDO = col;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	EMISSION = emi;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float atten = clamp(ATTENUATION, 0.0, 1.0);
	float lit_val = clamp((ndl * 0.5 + 0.5) * mix(0.28, 1.0, atten), 0.0, 1.0);
	// 3-band stylized Genshin cel shading (rich midtones, crisp shadows, zero clipping)
	float band1 = smoothstep(0.32, 0.38, lit_val);
	float band2 = smoothstep(0.64, 0.72, lit_val);
	vec3 shadow_col = shadow_tint.rgb * 0.44;
	vec3 mid_col = mix(shadow_tint.rgb * 0.82, vec3(0.76, 0.76, 0.74), 0.42);
	vec3 lit_col = vec3(0.86, 0.83, 0.78);
	vec3 ramp = mix(shadow_col, mix(mid_col, lit_col, band2), band1);
	DIFFUSE_LIGHT += ramp * (LIGHT_COLOR / PI) * 0.76;

	// Crisp stylized specular highlight
	vec3 h = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, h), 0.0), 48.0);
	float crisp_spec = smoothstep(0.50, 0.60, spec) * atten * specular_strength;
	SPECULAR_LIGHT += (LIGHT_COLOR / PI) * crisp_spec * 0.65;

	// Subtle cool rim glow on silhouettes
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), rim_power);
	float rim = smoothstep(0.42, 0.66, fres) * rim_strength * (0.30 + 0.70 * band1);
	SPECULAR_LIGHT += rim_color.rgb * rim * 0.55;
}
