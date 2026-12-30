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
uniform float horror_stage : hint_range(0.0, 1.0) = 0.0;
uniform int surface_part = 0;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.36, 0.46, 0.60, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.48;

varying vec2 v_uv_p;
varying float v_tear_edge;
varying float v_beat;
varying float v_fiber_wave;

void vertex() {
	v_uv_p = VERTEX.xy * 2.2 + vec2(VERTEX.z * 1.15, VERTEX.z * -0.78);
	v_tear_edge = smoothstep(-0.04, -0.105, VERTEX.x) * smoothstep(0.14, 0.24, VERTEX.y) * smoothstep(0.36, 0.28, VERTEX.y);
	v_beat = 0.78 + 0.22 * sin(TIME * (3.8 + horror_stage * 2.8) + VERTEX.y * 2.6);
	v_fiber_wave = VERTEX.y * 42.0;
}

void fragment() {
	vec4 orm1 = texture(orm_tex, v_uv_p);
	float n1 = orm1.a;
	float n2 = orm1.g;
	float ao = mix(0.68, 1.0, orm1.r);

	// Part selectors via branchless weights (TBDR-friendly on mobile Vulkan/Metal)
	float p_f = float(surface_part);
	float w0 = 1.0 - step(0.5, abs(p_f - 0.0));
	float w1 = 1.0 - step(0.5, abs(p_f - 1.0));
	float w2 = 1.0 - step(0.5, abs(p_f - 2.0));
	float w3 = 1.0 - step(0.5, abs(p_f - 3.0));
	float w4 = 1.0 - step(0.5, abs(p_f - 4.0));

	// 0: Forged dark rusted steel frame, ribs & carapace
	float rust_m = smoothstep(0.52, 0.84, (1.0 - n1) * 0.55 + n2 * 0.45);
	float chip = smoothstep(0.76, 0.94, n2);
	float t_m = clamp(tissue_bias * (1.0 - orm1.r), 0.0, 0.65);
	vec3 col0 = mix(carapace_color.rgb * mix(0.74, 1.24, n1), rust_color.rgb * mix(0.8, 1.18, n2), rust_m * 0.72);
	col0 = mix(col0, vec3(0.46, 0.48, 0.50), chip * 0.22);
	col0 = mix(col0, tissue_color.rgb, t_m);
	col0 = mix(col0, vec3(0.20, 0.025, 0.02), horror_stage * (1.0 - orm1.r) * 0.42);
	float rough0 = mix(mix(0.42, 0.68, rust_m), 0.20, t_m);
	float metal0 = mix(mix(0.62, 0.28, rust_m * 0.65), 0.05, t_m);
	float spec0 = mix(0.60, 0.86, t_m);
	float nrm0 = mix(0.72, 1.12, rust_m);
	vec3 emis0 = vec3(0.72, 0.04, 0.03) * pulse_energy * t_m * v_beat * (0.45 + horror_stage * 0.55);

	// 1: Wet dark-crimson muscle fibers & pulsing organic veins
	float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
	float vein = smoothstep(0.62, 0.90, ridge * 0.68 + n1 * 0.32);
	float fiber = smoothstep(0.35, 0.78, sin(v_fiber_wave + n1 * 4.5) * 0.5 + 0.5);
	vec3 col1 = mix(tissue_color.rgb * mix(0.68, 1.24, n1), vec3(0.38, 0.04, 0.04), vein * 0.72) * mix(0.84, 1.08, fiber);
	float rough1 = mix(0.14, 0.24, 1.0 - vein * 0.65);
	vec3 emis1 = vec3(0.82, 0.05, 0.035) * pulse_energy * (vein * 0.75 + 0.25) * v_beat * (0.55 + horror_stage * 0.95);

	// 2: Cracked dirty bone-ivory skull with dark fissures & bloody break edge
	float fracture = smoothstep(0.80, 0.94, ridge * 0.78 + n1 * 0.22);
	float grime = smoothstep(0.42, 0.82, (1.0 - n1) * 0.65 + (1.0 - orm1.r) * 0.35);
	vec3 col2 = mask_color.rgb * mix(0.76, 1.12, n1);
	col2 = mix(col2, vec3(0.30, 0.25, 0.20), grime * 0.48);
	col2 = mix(col2, vec3(0.14, 0.11, 0.10), fracture * 0.82);
	float blood_stain = smoothstep(0.30, 0.78, n2) * clamp(v_tear_edge + (1.0 - orm1.r) * 0.65, 0.0, 1.0);
	col2 = mix(col2, vec3(0.24, 0.022, 0.02), blood_stain * (0.45 + horror_stage * 0.45));
	float rough2 = mix(mix(0.52, 0.78, grime * 0.85), 0.24, v_tear_edge * 0.55);
	float spec2 = mix(0.46, 0.76, v_tear_edge * 0.5);
	float nrm2 = mix(0.62, 1.15, fracture);

	// 3: Chrome hydraulic piston rods & rivets
	float wear = smoothstep(0.68, 0.92, (1.0 - n2) * 0.6 + (1.0 - n1) * 0.4);
	vec3 col3 = mix(chrome_color.rgb * mix(0.90, 1.12, n1), vec3(0.28, 0.22, 0.18), wear * 0.28);
	float rough3 = mix(0.22, 0.40, wear);

	// 4: Glossy black optical camera lenses in left eye socket
	vec3 col4 = lens_color.rgb;
	float lens_flicker = mix(1.0, 0.35 + 1.45 * step(0.42, fract(sin(TIME * 21.7) * 43758.5453)), smoothstep(0.48, 0.55, horror_stage));
	vec3 emis4 = vec3(0.24, 0.025, 0.025) * clamp(pulse_energy * 0.28, 0.03, 0.85) * v_beat * lens_flicker;

	vec3 col = col0 * w0 + col1 * w1 + col2 * w2 + col3 * w3 + col4 * w4;
	float rough = rough0 * w0 + rough1 * w1 + rough2 * w2 + rough3 * w3 + 0.05 * w4;
	float metal = metal0 * w0 + 0.04 * w1 + 0.08 * w2 + 0.88 * w3 + 0.35 * w4;
	float spec = spec0 * w0 + 0.90 * w1 + spec2 * w2 + 0.86 * w3 + 0.98 * w4;
	float nrm_d = nrm0 * w0 + 0.88 * w1 + nrm2 * w2 + 0.22 * w3 + 0.08 * w4;
	vec3 emis = emis0 * w0 + emis1 * w1 + emis4 * w4;

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.6);
	float rim_w = 0.85 * w0 + 0.45 * w1 + 0.35 * w2 + 0.85 * (w3 + w4);
	emis += rim_color.rgb * fresnel * rim_strength * rim_w;

	ALBEDO = col * ao;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = clamp(metal, 0.0, 1.0);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	NORMAL_MAP = texture(normal_tex, v_uv_p * 1.4).rgb;
	NORMAL_MAP_DEPTH = nrm_d;
	EMISSION = emis;
}
