shader_type canvas_item;

uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float press_amount : hint_range(0.0, 1.0) = 0.0;
uniform float glitch_burst : hint_range(0.0, 1.0) = 0.0;
uniform float is_primary : hint_range(0.0, 1.0) = 0.0;
uniform float is_danger : hint_range(0.0, 1.0) = 0.0;
uniform float seed_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + vec2(seed_offset, seed_offset * 0.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float h = clamp(hover_amount, 0.0, 1.0);
	float p = clamp(press_amount, 0.0, 1.0);
	float g = clamp(glitch_burst, 0.0, 1.0);

	// 2-band horizontal chromatic glitch burst on hover/press
	float b1 = step(0.28, uv.y) * step(uv.y, 0.37);
	float b2 = step(0.68, uv.y) * step(uv.y, 0.76);
	float g_shift = (b1 - b2) * g * 0.028 * sin(TIME * 95.0 + seed_offset * 4.0);
	uv.x = clamp(uv.x + g_shift, 0.0, 1.0);

	// 45-degree chamfered industrial corners (top-left & bottom-right)
	float cut = 0.14;
	float aspect = 4.2;
	float tl_dist = uv.x * aspect + uv.y;
	float br_dist = (1.0 - uv.x) * aspect + (1.0 - uv.y);
	float mask_tl = smoothstep(cut * 0.92, cut * 1.08, tl_dist);
	float mask_br = smoothstep(cut * 0.92, cut * 1.08, br_dist);
	float shape_a = mask_tl * mask_br;

	// Corroded dark steel plate (#0a0d12) with grime edges & rust noise
	float n = hash21(floor(uv * vec2(140.0, 32.0)));
	float n_rust = hash21(floor(uv * vec2(36.0, 10.0)) + vec2(3.1, 7.4));
	float edge_x = min(uv.x, 1.0 - uv.x);
	float edge_y = min(uv.y, 1.0 - uv.y);
	float border_outer = max(step(edge_x, 0.008), step(edge_y, 0.036));
	float chamfer_line = (1.0 - smoothstep(cut * 1.04, cut * 1.24, tl_dist)) + (1.0 - smoothstep(cut * 1.04, cut * 1.24, br_dist));
	float border = clamp(border_outer + chamfer_line, 0.0, 1.0);
	float inner_line = clamp(step(abs(edge_y - 0.085), 0.012) + step(abs(edge_x - 0.018), 0.004), 0.0, 1.0);

	// Scanlines & corner rivets
	float scan = 0.92 + 0.08 * sin(uv.y * 86.0);
	vec2 r_tr = (uv - vec2(0.968, 0.19)) * vec2(aspect, 1.0);
	vec2 r_bl = (uv - vec2(0.032, 0.81)) * vec2(aspect, 1.0);
	float rivet = max(1.0 - smoothstep(0.04, 0.08, length(r_tr)), 1.0 - smoothstep(0.04, 0.08, length(r_bl)));

	// Base plate color & rust edge corrosion
	vec3 plate = vec3(0.039, 0.051, 0.071) * mix(0.82, 1.22, n);
	vec3 rust = vec3(0.18, 0.08, 0.05);
	float rust_edge = smoothstep(0.42, 0.85, n_rust) * (1.0 - smoothstep(0.0, 0.24, min(edge_x * 2.5, edge_y)));
	plate = mix(plate, rust, rust_edge * 0.42);
	plate *= scan;

	// Accent tinting (primary amber-crimson pulse, danger red, hover crimson glow)
	float pulse = 0.62 + 0.38 * sin(TIME * 2.4 + seed_offset);
	vec3 idle_border = mix(vec3(0.169, 0.192, 0.227), vec3(0.48, 0.24, 0.08), is_primary * pulse);
	idle_border = mix(idle_border, vec3(0.42, 0.10, 0.10), is_danger * 0.85);
	vec3 hot_border = mix(vec3(0.68, 0.10, 0.10), vec3(0.92, 0.56, 0.14), is_primary * 0.55);
	vec3 border_col = mix(idle_border, hot_border, max(h, p));

	// Crimson inner vignette on hover / press
	float vig = 1.0 - smoothstep(0.02, 0.48, min(edge_x * 2.2, edge_y));
	vec3 glow_tint = mix(vec3(0.62, 0.09, 0.09), vec3(0.75, 0.32, 0.06), is_primary * 0.35);
	plate += glow_tint * vig * (0.14 * is_primary * pulse + 0.45 * h + 0.32 * p);
	plate += vec3(0.65, 0.08, 0.08) * (b1 + b2) * g * 0.45;
	plate = mix(plate, vec3(0.18, 0.05, 0.05), p * 0.25);

	vec3 col = mix(plate, border_col, border);
	col = mix(col, border_col * 0.45, inner_line * 0.55);
	col = mix(col, vec3(0.36, 0.39, 0.42), rivet * 0.72);

	COLOR = vec4(col, shape_a * mix(0.90, 0.98, max(h, is_primary * 0.5)));
}
