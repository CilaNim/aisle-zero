shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 carapace_color : source_color = vec4(0.196, 0.184, 0.176, 1.0);
uniform vec4 rust_color : source_color = vec4(0.302, 0.200, 0.141, 1.0);
uniform vec4 tissue_color : source_color = vec4(0.239, 0.078, 0.090, 1.0);
uniform vec4 mask_color : source_color = vec4(0.702, 0.678, 0.635, 1.0);
uniform vec4 chrome_color : source_color = vec4(0.549, 0.573, 0.604, 1.0);
uniform vec4 lens_color : source_color = vec4(0.031, 0.039, 0.051, 1.0);
uniform float tissue_bias : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_energy : hint_range(0.0, 4.0) = 0.22;
uniform int surface_part = 0;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.36, 0.46, 0.60, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.48;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec2 uv_p = v_obj_pos.xy * 2.2 + vec2(v_obj_pos.z * 1.15, v_obj_pos.z * -0.78);
	vec4 orm1 = texture(orm_tex, uv_p);
	vec4 orm2 = texture(orm_tex, uv_p * 2.75 + vec2(0.23, 0.41));
	float n1 = orm1.a;
	float n2 = orm2.a;
	float ao = mix(0.68, 1.0, orm1.r);
	float beat = 0.78 + 0.22 * sin(TIME * 3.8 + v_obj_pos.y * 2.6);

	vec3 col = carapace_color.rgb;
	float rough = 0.54;
	float metal = 0.62;
	float spec = 0.58;
	float nrm_d = 0.85;
	vec3 emis = vec3(0.0);

	if (surface_part == 1) {
		// Wet dark-crimson muscle fibers & pulsing organic veins (#3d1417)
		float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
		float vein = smoothstep(0.62, 0.90, ridge * 0.68 + n1 * 0.32);
		float fiber = smoothstep(0.35, 0.78, sin(v_obj_pos.y * 42.0 + n1 * 4.5) * 0.5 + 0.5);
		col = mix(tissue_color.rgb * mix(0.68, 1.24, n1), vec3(0.38, 0.04, 0.04), vein * 0.72);
		col *= mix(0.84, 1.08, fiber);
		rough = mix(0.14, 0.24, 1.0 - vein * 0.65);
		metal = 0.04;
		spec = 0.90;
		nrm_d = 0.88;
		emis = vec3(0.82, 0.05, 0.035) * pulse_energy * (vein * 0.75 + 0.25) * beat * 0.55;
	} else if (surface_part == 2) {
		// Cracked dirty bone-ivory skull (#b3ada2) with dark fissures & bloody break edge
		float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
		float fracture = smoothstep(0.80, 0.94, ridge * 0.78 + n1 * 0.22);
		float grime = smoothstep(0.42, 0.82, (1.0 - n1) * 0.65 + (1.0 - orm1.r) * 0.35);
		// Left temple (-X) tear border gets wet crimson stain
		float tear_edge = smoothstep(-0.04, -0.105, v_obj_pos.x) * smoothstep(0.14, 0.24, v_obj_pos.y) * smoothstep(0.36, 0.28, v_obj_pos.y);
		col = mask_color.rgb * mix(0.76, 1.12, n1);
		col = mix(col, vec3(0.30, 0.25, 0.20), grime * 0.48);
		col = mix(col, vec3(0.14, 0.11, 0.10), fracture * 0.82);
		col = mix(col, vec3(0.28, 0.035, 0.03), tear_edge * smoothstep(0.35, 0.75, n2) * 0.78);
		rough = mix(0.52, 0.78, grime * 0.85);
		rough = mix(rough, 0.24, tear_edge * 0.55);
		metal = 0.08;
		spec = mix(0.46, 0.76, tear_edge * 0.5);
		nrm_d = mix(0.62, 1.15, fracture);
	} else if (surface_part == 3) {
		// Chrome hydraulic piston rods & rivets (#8c929a)
		float wear = smoothstep(0.68, 0.92, (1.0 - n2) * 0.6 + (1.0 - n1) * 0.4);
		col = mix(chrome_color.rgb * mix(0.90, 1.12, n1), vec3(0.28, 0.22, 0.18), wear * 0.28);
		rough = mix(0.22, 0.40, wear);
		metal = 0.88;
		spec = 0.86;
		nrm_d = 0.22;
	} else if (surface_part == 4) {
		// Glossy black optical camera lenses in left eye socket (#080a0d)
		col = lens_color.rgb;
		rough = 0.05;
		metal = 0.35;
		spec = 0.98;
		nrm_d = 0.08;
		emis = vec3(0.24, 0.025, 0.025) * clamp(pulse_energy * 0.28, 0.03, 0.85) * beat;
	} else {
		// Part 0: Forged dark rusted steel frame, ribs & carapace (#322f2d + #4d3324)
		float rust_m = smoothstep(0.52, 0.84, (1.0 - n1) * 0.55 + n2 * 0.45);
		float chip = smoothstep(0.76, 0.94, n2);
		float tissue_m = clamp(tissue_bias * (1.0 - orm1.r), 0.0, 0.65);
		col = mix(carapace_color.rgb * mix(0.74, 1.24, n1), rust_color.rgb * mix(0.8, 1.18, n2), rust_m * 0.72);
		col = mix(col, vec3(0.46, 0.48, 0.50), chip * 0.22);
		col = mix(col, tissue_color.rgb, tissue_m);
		rough = mix(0.42, 0.68, rust_m);
		rough = mix(rough, 0.20, tissue_m);
		metal = mix(0.62, 0.28, rust_m * 0.65);
		metal = mix(metal, 0.05, tissue_m);
		spec = mix(0.60, 0.86, tissue_m);
		nrm_d = mix(0.72, 1.12, rust_m);
		emis = vec3(0.72, 0.04, 0.03) * pulse_energy * tissue_m * beat * 0.45;
	}

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.6);
	float rim_w = (surface_part == 1) ? 0.45 : ((surface_part == 2) ? 0.35 : 0.85);
	emis += rim_color.rgb * fresnel * rim_strength * rim_w;

	ALBEDO = col * ao;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = clamp(metal, 0.0, 1.0);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	NORMAL_MAP = texture(normal_tex, uv_p * 1.4).rgb;
	NORMAL_MAP_DEPTH = nrm_d;
	EMISSION = emis;
}
