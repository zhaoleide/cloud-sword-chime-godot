shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_texture = false;

uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D emission_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_emission_texture = false;
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;

uniform vec4 shadow_tint : source_color = vec4(0.54, 0.64, 0.80, 1.0);
uniform vec4 rim_color : source_color = vec4(0.76, 0.96, 0.93, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.28;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float specular_strength : hint_range(0.0, 1.5) = 0.22;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.72;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hit_flash_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);

void fragment() {
	vec3 col = albedo_color.rgb;
	if (has_albedo_texture) {
		col *= texture(albedo_texture, UV).rgb;
	}
	vec3 emi = vec3(0.0);
	if (emission_strength > 0.001) {
		if (has_emission_texture) {
			emi = texture(emission_texture, UV).rgb * emission_color.rgb * emission_strength;
		} else {
			emi = emission_color.rgb * emission_strength;
		}
	}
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
	// 3-band stylized cel shading matched to npr_toon.gdshader
	float band1 = smoothstep(0.32, 0.38, lit_val);
	float band2 = smoothstep(0.64, 0.72, lit_val);
	vec3 shadow_col = shadow_tint.rgb * 0.44;
	vec3 mid_col = mix(shadow_tint.rgb * 0.82, vec3(0.76, 0.76, 0.74), 0.42);
	vec3 lit_col = vec3(0.88, 0.85, 0.80);
	vec3 ramp = mix(shadow_col, mix(mid_col, lit_col, band2), band1);
	DIFFUSE_LIGHT += ramp * (LIGHT_COLOR / PI) * 0.78;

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
