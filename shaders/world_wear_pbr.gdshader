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

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(v_world_nrm);
	vec2 w_uv;
	if (an.y >= an.x && an.y >= an.z) {
		w_uv = v_world_pos.xz;
	} else if (an.x >= an.z) {
		w_uv = v_world_pos.zy;
	} else {
		w_uv = v_world_pos.xy;
	}

	float d = clamp(decay_level, 0.0, 1.0);
	vec4 orm1 = texture(orm_tex, w_uv * wear_scale);
	float n1 = orm1.a;
	float baked_ao = mix(0.76, 1.0, orm1.r);

	// Clean bright epoxy/concrete on Shift 01 (d == 0.0) -> dark weathered surface by Shift 10 (d == 1.0)
	float eff_grime = grime_strength * d;
	vec3 clean_col = base_color.rgb * 1.24;
	vec3 aged_col = base_color.rgb * mix(1.0, 0.62, d);
	vec3 col = mix(clean_col, aged_col, d);
	col *= mix(1.0 - eff_grime * 0.36, 1.0 + eff_grime * 0.14, n1);

	float clean_rough = (an.y > 0.7) ? 0.56 : clamp(base_roughness * 0.86, 0.25, 0.85);
	float rough = mix(clean_rough, clamp(base_roughness * mix(0.84, 1.12, orm1.g) + d * 0.08, 0.05, 0.96), d);
	float metal = base_metallic;
	float contact_ao = baked_ao;

	// Free corner contact AO at floor baseboard (< 0.42 m) and ceiling junction (> 6.05 m)
	if (an.y < 0.7) {
		if (v_world_pos.y < 0.42) {
			float bot_t = clamp(v_world_pos.y / 0.42, 0.0, 1.0);
			contact_ao *= mix(0.62, 1.0, bot_t * bot_t);
		}
		if (v_world_pos.y > 6.05) {
			float top_t = clamp((6.50 - v_world_pos.y) / 0.45, 0.0, 1.0);
			contact_ao *= mix(0.68, 1.0, top_t * top_t);
		}
	}

	// Crisp concrete slab / panel seams (clean at d==0.0, darker and grittier as d rises)
	if (seam_grid_scale > 0.001) {
		vec2 g = fract(w_uv * seam_grid_scale);
		vec2 edge = min(g, 1.0 - g);
		float seam = 1.0 - smoothstep(0.004, 0.020, min(edge.x, edge.y));
		float bevel = (1.0 - smoothstep(0.020, 0.055, min(edge.x, edge.y))) * 0.09;
		col *= (1.0 - seam * mix(0.22, 0.52, d) + bevel);
		contact_ao *= (1.0 - seam * 0.18);
		rough = clamp(rough + seam * mix(0.05, 0.16, d), 0.05, 1.0);
	}

	// Progressive baseboard dampness & grime AO gradient (0.0 m on S01 -> 1.35 m on S10)
	float eff_dirt_h = mix(0.0, max(floor_dirt_height, 1.35), d);
	if (eff_dirt_h > 0.01 && v_world_pos.y < eff_dirt_h && an.y < 0.7) {
		float h = clamp(v_world_pos.y / eff_dirt_h, 0.0, 1.0);
		float damp = (1.0 - h) * (1.0 - h);
		col *= mix(1.0, 0.42, damp * eff_grime * 1.2);
		rough = mix(rough, max(0.26, rough * 0.58), damp * eff_grime);
	}

	if (high_detail) {
		float n2 = texture(orm_tex, w_uv * (wear_scale * 2.75) + vec2(0.37, 0.61)).a;
		vec3 nrm_sample = texture(normal_tex, w_uv * (wear_scale * 1.65)).rgb;
		float cur_depth = normal_depth * mix(0.24, 1.18, d);

		// Progressive rust / scuff / wear patches (zero on Shift 01)
		float eff_wear = wear_strength * d;
		float wear_mask = smoothstep(0.55 - d * 0.08, 0.87 - d * 0.06, n1 * 0.62 + n2 * 0.38) * eff_wear;
		col = mix(col, wear_tint.rgb, wear_mask);
		rough = clamp(rough + (n2 - 0.5) * 0.22 * d + wear_mask * 0.16, 0.05, 1.0);

		// Second-octave cracks and deep corrosion lines when decay_level > 0.35
		if (d > 0.35) {
			float c_t = smoothstep(0.35, 1.0, d);
			float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
			float crack = smoothstep(0.85 - c_t * 0.08, 0.96, ridge) * c_t;
			col *= (1.0 - crack * 0.60);
			rough = clamp(rough + crack * 0.18, 0.05, 1.0);
			cur_depth += crack * 0.48;
		}

		// Wet puddles & oil slicks on upward floor surfaces (zero on Shift 01 -> crisp specular reflections later)
		float eff_puddle = puddle_strength * d;
		if (eff_puddle > 0.01 && v_world_nrm.y > 0.7) {
			float p_field = n1 * 0.60 + n2 * 0.40;
			float puddle_mask = smoothstep(0.54 - eff_puddle * 0.20, 0.72 - eff_puddle * 0.12, p_field);
			col *= mix(1.0, 0.68, puddle_mask * eff_puddle);
			rough = mix(rough, 0.10, clamp(puddle_mask * eff_puddle * 1.2, 0.0, 1.0));
			metal = mix(metal, max(metal, 0.18), puddle_mask * eff_puddle * 0.55);
			cur_depth *= (1.0 - puddle_mask * 0.90);
		}

		// Dark glossy organic bio-vein residue near floor/wall junctions on late shifts
		if (d > 0.65 && bio_residue_strength > 0.01 && v_world_pos.y < 1.15) {
			float junction = clamp(1.0 - (v_world_pos.y / 1.15), 0.0, 1.0);
			float vein = smoothstep(0.70, 0.90, (1.0 - abs(n1 * 2.0 - 1.0)) * 0.65 + n2 * 0.35);
			float bio_m = vein * junction * bio_residue_strength * smoothstep(0.65, 1.0, d);
			col = mix(col, vec3(0.08, 0.018, 0.02), bio_m * 0.85);
			rough = mix(rough, 0.14, bio_m);
		}

		NORMAL_MAP = nrm_sample;
		NORMAL_MAP_DEPTH = cur_depth;
	}

	// Subtle cool blue-steel shading cast under AgX for warm/cold horror contrast
	col = mix(col * vec3(0.95, 0.98, 1.04), col, smoothstep(0.06, 0.38, dot(col, vec3(0.299, 0.587, 0.114))));

	ALBEDO = col * contact_ao;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.46, 0.78, 1.0 - rough);
	AO = contact_ao;
	AO_LIGHT_AFFECT = 0.42;
}
