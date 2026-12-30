shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.14, 0.16, 0.19, 1.0);
uniform float base_roughness : hint_range(0.05, 1.0) = 0.85;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.65;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.45;
uniform float puddle_strength : hint_range(0.0, 1.0) = 0.0;
uniform float seam_grid_scale : hint_range(0.0, 4.0) = 0.0;
uniform float floor_dirt_height : hint_range(0.0, 3.0) = 0.55;
uniform float wear_scale : hint_range(0.05, 4.0) = 0.35;
uniform vec4 wear_tint : source_color = vec4(0.28, 0.17, 0.10, 1.0);
uniform float wear_strength : hint_range(0.0, 1.0) = 0.18;
uniform float decay_level : hint_range(0.0, 1.0) = 0.0;
uniform float bio_residue_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool high_detail = true;
uniform bool mobile_mode = false;
uniform bool mobile_fast_1sampler = false;

varying vec2 v_world_uv;
varying float v_is_floor;
varying float v_contact_ao;
varying float v_dirt_factor;
varying float v_bio_junction;
varying float v_clean_rough;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 an = abs(world_nrm);

	// Branchless triplanar UV selection in vertex stage (saves per-pixel ALU on mobile TBDR)
	float use_y = step(an.x, an.y) * step(an.z, an.y);
	float use_x = (1.0 - use_y) * step(an.z, an.x);
	float use_z = (1.0 - use_y) * (1.0 - use_x);
	v_world_uv = world_pos.xz * use_y + world_pos.zy * use_x + world_pos.xy * use_z;
	v_is_floor = step(0.7, world_nrm.y);
	float is_wall = 1.0 - step(0.7, an.y);

	// Contact AO at baseboard (< 0.42 m) and ceiling junction (> 6.05 m)
	float bot_t = clamp(world_pos.y / 0.42, 0.0, 1.0);
	float top_t = clamp((6.50 - world_pos.y) / 0.45, 0.0, 1.0);
	float bot_ao = mix(1.0, mix(0.62, 1.0, bot_t * bot_t), is_wall * step(world_pos.y, 0.42));
	float top_ao = mix(1.0, mix(0.68, 1.0, top_t * top_t), is_wall * step(6.05, world_pos.y));
	v_contact_ao = bot_ao * top_ao;

	// Progressive baseboard dampness factor (0.0 m on Shift 01 -> >= 1.35 m on Shift 10)
	float d = clamp(decay_level, 0.0, 1.0);
	float eff_dirt_h = max(0.001, mix(0.0, max(floor_dirt_height, 1.35), d));
	float h = clamp(world_pos.y / eff_dirt_h, 0.0, 1.0);
	v_dirt_factor = (1.0 - h) * (1.0 - h) * is_wall * step(0.01, eff_dirt_h * d);

	v_bio_junction = clamp(1.0 - (world_pos.y / 1.15), 0.0, 1.0) * step(world_pos.y, 1.15);
	v_clean_rough = mix(clamp(base_roughness * 0.86, 0.25, 0.85), 0.56, v_is_floor);
}

void fragment() {
	vec4 orm1 = texture(orm_tex, v_world_uv * wear_scale);
	if (mobile_fast_1sampler) {
		float fast_ao = v_contact_ao * mix(0.78, 1.0, orm1.r);
		float has_seam_f = step(0.001, seam_grid_scale);
		vec2 gf = fract(v_world_uv * max(seam_grid_scale, 0.001));
		vec2 ef = min(gf, 1.0 - gf);
		float sf = (1.0 - smoothstep(0.004, 0.022, min(ef.x, ef.y))) * has_seam_f;
		vec3 fast_col = base_color.rgb * mix(0.92, 1.12, orm1.a) * (1.0 - sf * 0.28);
		fast_col *= mix(1.0, 0.50, v_dirt_factor * grime_strength * clamp(decay_level, 0.0, 1.0));
		ALBEDO = fast_col * fast_ao;
		ROUGHNESS = 0.85;
		METALLIC = base_metallic;
		SPECULAR = 0.40;
		AO = 1.0;
		AO_LIGHT_AFFECT = 0.0;
	} else {
	float d = clamp(decay_level, 0.0, 1.0);
	float n1 = orm1.a;
	float contact_ao = v_contact_ao * mix(0.76, 1.0, orm1.r);

	// Clean dry concrete on Shift 01 -> weathered dark surface by Shift 10
	float eff_grime = grime_strength * d;
	vec3 col = mix(base_color.rgb * 1.24, base_color.rgb * mix(1.0, 0.62, d), d);
	col *= mix(1.0 - eff_grime * 0.36, 1.0 + eff_grime * 0.14, n1);

	float rough = mix(v_clean_rough, clamp(base_roughness * mix(0.84, 1.12, orm1.g) + d * 0.08, 0.05, 0.96), d);
	float metal = base_metallic;

	// Branchless concrete slab seams
	float has_seam = step(0.001, seam_grid_scale);
	vec2 g = fract(v_world_uv * max(seam_grid_scale, 0.001));
	vec2 edge = min(g, 1.0 - g);
	float seam_d = min(edge.x, edge.y);
	float seam = (1.0 - smoothstep(0.004, 0.020, seam_d)) * has_seam;
	float bevel = (1.0 - smoothstep(0.020, 0.055, seam_d)) * 0.09 * has_seam;
	col *= (1.0 - seam * mix(0.22, 0.52, d) + bevel);
	contact_ao *= (1.0 - seam * 0.18);
	rough = clamp(rough + seam * mix(0.05, 0.16, d), 0.05, 1.0);

	// Branchless baseboard dampness
	col *= mix(1.0, 0.42, v_dirt_factor * eff_grime * 1.2);
	rough = mix(rough, max(0.26, rough * 0.58), v_dirt_factor * eff_grime);

	// High-detail pass (strictly 1 extra normal sample; branchless inside fragment)
	if (high_detail) {
		float n2 = orm1.g;
		vec3 nrm_sample = texture(normal_tex, v_world_uv * (wear_scale * 1.65)).rgb;
		float cur_depth = normal_depth * mix(0.24, 1.18, d);

		// Rust / scuff wear patches
		float wear_mask = smoothstep(0.55 - d * 0.08, 0.87 - d * 0.06, n1 * 0.62 + n2 * 0.38) * (wear_strength * d);
		col = mix(col, wear_tint.rgb, wear_mask);
		rough = clamp(rough + (n2 - 0.5) * 0.22 * d + wear_mask * 0.16, 0.05, 1.0);

		// Deep corrosion cracks (fade smoothly past d = 0.35)
		float c_t = smoothstep(0.35, 1.0, d);
		float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
		float crack = smoothstep(0.85 - c_t * 0.08, 0.96, ridge) * c_t;
		col *= (1.0 - crack * 0.60);
		rough = clamp(rough + crack * 0.18, 0.05, 1.0);
		cur_depth += crack * 0.48;

		// Reflective wet puddles on floor (zero on Shift 01)
		float eff_puddle = puddle_strength * d * v_is_floor;
		float p_mask = smoothstep(0.54 - eff_puddle * 0.20, 0.72 - eff_puddle * 0.12, n1 * 0.60 + n2 * 0.40) * step(0.01, eff_puddle);
		col *= mix(1.0, 0.68, p_mask * eff_puddle);
		rough = mix(rough, 0.10, clamp(p_mask * eff_puddle * 1.2, 0.0, 1.0));
		metal = mix(metal, max(metal, 0.18), p_mask * eff_puddle * 0.55);
		cur_depth *= (1.0 - p_mask * 0.90);

		// Organic bio-vein residue near junctions on late shifts
		float bio_t = smoothstep(0.65, 1.0, d) * bio_residue_strength * v_bio_junction;
		float vein = smoothstep(0.70, 0.90, (1.0 - abs(n1 * 2.0 - 1.0)) * 0.65 + n2 * 0.35);
		float bio_m = vein * bio_t;
		col = mix(col, vec3(0.08, 0.018, 0.02), bio_m * 0.85);
		rough = mix(rough, 0.14, bio_m);

		NORMAL_MAP = nrm_sample;
		NORMAL_MAP_DEPTH = cur_depth;
	}

	// Cool blue-steel shadow cast under AgX
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col * vec3(0.95, 0.98, 1.04), col, smoothstep(0.06, 0.38, luma));

	ALBEDO = col * contact_ao;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.46, 0.78, 1.0 - rough);
	if (mobile_mode) {
		AO = 1.0;
		AO_LIGHT_AFFECT = 0.0;
	} else {
		AO = contact_ao;
		AO_LIGHT_AFFECT = 0.42;
	}
	}
}
