shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform vec4 shallow_color : source_color = vec4(0.10, 0.44, 0.48, 0.94);
uniform vec4 deep_color : source_color = vec4(0.03, 0.14, 0.25, 0.98);
uniform vec4 foam_color : source_color = vec4(0.76, 0.90, 0.91, 0.92);
uniform float shore_edge_x = 26.0;
uniform float wave_speed = 1.15;

varying vec3 v_world_pos;

float wave_noise(vec2 p) {
	float w1 = sin(p.x * 0.18 + TIME * wave_speed) * cos(p.y * 0.16 - TIME * wave_speed * 0.7);
	float w2 = sin((p.x * 0.31 - p.y * 0.22) + TIME * wave_speed * 1.35) * 0.5;
	float w3 = cos((p.x * 0.09 + p.y * 0.29) - TIME * wave_speed * 0.55) * 0.35;
	return (w1 + w2 + w3) / 1.85;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave_noise(wp.xz) * 0.14;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist_shore = max(0.0, v_world_pos.x - shore_edge_x + sin(v_world_pos.z * 0.08) * 3.8);
	float depth_t = smoothstep(0.0, 42.0, dist_shore);
	float w = wave_noise(v_world_pos.xz * 1.45);
	vec3 base = mix(shallow_color.rgb, deep_color.rgb, depth_t);

	// Soft moving jade-white wave crests
	float crest = smoothstep(0.46, 0.80, w);
	base = mix(base, vec3(0.42, 0.72, 0.76), crest * 0.30);

	// Shoreline animated foam bands
	float foam_wave = sin(dist_shore * 1.35 - TIME * 2.1 + w * 2.2) * 0.5 + 0.5;
	float shore_foam = (1.0 - smoothstep(0.0, 6.2, dist_shore)) * smoothstep(0.32, 0.78, foam_wave + (1.0 - smoothstep(0.0, 1.8, dist_shore)));
	base = mix(base, foam_color.rgb, shore_foam * 0.75);

	// Subtle Fresnel sky reflection
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
	base = mix(base, vec3(0.36, 0.62, 0.72), fres * 0.30);

	ALBEDO = base;
	ROUGHNESS = 0.28;
	METALLIC = 0.05;
	SPECULAR = 0.45;
	ALPHA = mix(0.90, 0.98, depth_t);
}
