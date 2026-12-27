shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 line_color : source_color = vec4(0.85, 0.56, 0.16, 0.36);
uniform float scroll_speed = 1.25;
uniform float dash_frequency = 2.0;
uniform float intensity_scale : hint_range(0.0, 1.0) = 1.0;
uniform float visibility_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float total_length = 1.0;

void fragment() {
	float dist = UV.x;
	float v = abs(UV.y * 2.0 - 1.0); // 0 in center, 1 at ribbon edges

	// Subtle directional chevron arrows scrolling toward the goal
	float chevron_coord = (dist * dash_frequency) - TIME * scroll_speed - v * 0.42;
	float phase = fract(chevron_coord);
	float chevron = smoothstep(0.06, 0.18, phase) * (1.0 - smoothstep(0.40, 0.54, phase));
	float edge_mask = 1.0 - smoothstep(0.45, 0.95, v);

	// Smooth taper at start and end of ribbon
	float start_fade = smoothstep(0.0, 0.75, dist);
	float end_fade = 1.0 - smoothstep(max(0.2, total_length - 0.65), max(0.7, total_length), dist);

	// Distance fade relative to camera so line NEVER flashes near viewport
	float camera_fade = smoothstep(1.5, 2.8, length(VERTEX));

	float alpha = line_color.a * chevron * edge_mask * start_fade * end_fade * camera_fade * intensity_scale * visibility_alpha;
	ALBEDO = line_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.45);
}
