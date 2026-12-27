shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 carapace_color : source_color = vec4(0.043, 0.051, 0.067, 1.0);
uniform vec4 tissue_color : source_color = vec4(0.114, 0.051, 0.055, 1.0);
uniform vec4 mask_color : source_color = vec4(0.302, 0.314, 0.337, 1.0);
uniform float tissue_bias : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_energy : hint_range(0.0, 4.0) = 0.2;
uniform int surface_part = 0;
uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.32, 0.42, 0.56, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.55;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec2 uv_p = v_obj_pos.xy * 2.1 + vec2(v_obj_pos.z * 0.9, v_obj_pos.z * -0.6);
	float n1 = texture(detail_noise, uv_p).r;
	float n2 = texture(detail_noise, uv_p * 2.9 + vec2(0.19, 0.43)).r;
	float beat = 0.78 + 0.22 * sin(TIME * 3.8 + v_obj_pos.y * 2.8);

	vec3 col = carapace_color.rgb;
	float rough = 0.58;
	float metal = 0.45;
	float spec = 0.52;
	float nrm_d = 0.80;
	vec3 emis = vec3(0.0);

	if (surface_part == 1) {
		// Wet crimson muscle fibers & pulsing veins
		float vein = smoothstep(0.68, 0.92, (1.0 - abs(n2 * 2.0 - 1.0)) * 0.7 + n1 * 0.3);
		col = mix(tissue_color.rgb * mix(0.7, 1.25, n1), vec3(0.30, 0.025, 0.025), vein * 0.75);
		rough = 0.14;
		metal = 0.05;
		spec = 0.88;
		nrm_d = 0.65;
		emis = vec3(0.82, 0.04, 0.03) * pulse_energy * vein * beat * 0.65;
	} else if (surface_part == 2) {
		// Faded cracked bone-gray enamel face mask (#4d5056) with rust chips & blood seams
		float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
		float fracture = smoothstep(0.80, 0.93, ridge * 0.75 + n1 * 0.25);
		float rust_chip = smoothstep(0.66, 0.84, n1 * 0.6 + n2 * 0.4);
		col = mask_color.rgb * mix(0.76, 1.16, n1);
		col = mix(col, vec3(0.24, 0.13, 0.08), rust_chip * 0.45);
		col = mix(col, vec3(0.22, 0.028, 0.024), fracture * 0.85);
		rough = mix(0.46, 0.22, fracture);
		metal = mix(0.18, 0.04, fracture);
		spec = mix(0.60, 0.82, fracture);
		nrm_d = mix(0.55, 1.05, fracture);
		emis = vec3(0.45, 0.02, 0.02) * pulse_energy * fracture * 0.22 * beat;
	} else if (surface_part == 3) {
		// Glossy wet dark optical dead lenses
		col = vec3(0.02, 0.015, 0.022);
		rough = 0.06;
		metal = 0.22;
		spec = 0.96;
		nrm_d = 0.12;
		emis = vec3(0.32, 0.02, 0.02) * clamp(pulse_energy * 0.35, 0.05, 1.2) * beat;
	} else {
		// Part 0: Scorched cracked carapace with organic seams
		float crack = smoothstep(0.62, 0.82, n1 * 0.55 + n2 * 0.45);
		float tissue_mask = clamp(max(crack * 0.72, tissue_bias), 0.0, 1.0);
		col = mix(carapace_color.rgb * mix(0.75, 1.18, n1), tissue_color.rgb * mix(0.8, 1.25, n2), tissue_mask);
		rough = mix(0.62, 0.16, tissue_mask);
		metal = mix(0.48, 0.06, tissue_mask);
		spec = mix(0.52, 0.85, tissue_mask);
		nrm_d = mix(0.85, 0.55, tissue_mask);
		float glow_mask = tissue_mask * smoothstep(0.35, 0.88, n2);
		emis = vec3(0.72, 0.04, 0.03) * pulse_energy * glow_mask * beat;
	}

	// Cold grazing Fresnel silhouette rim so UNIT-00 reads ominously in darkness
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.5);
	emis += rim_color.rgb * fresnel * rim_strength * (surface_part == 1 ? 0.55 : 0.95);

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL_MAP = texture(normal_tex, uv_p * 1.4).rgb;
	NORMAL_MAP_DEPTH = nrm_d;
	EMISSION = emis;
}
