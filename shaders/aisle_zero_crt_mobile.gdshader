shader_type canvas_item;
render_mode blend_mix;

// Zero-copy mobile overlay: pure alpha blend vignette and edge pulse (no screen copy or tile resolve)
uniform bool crt_enabled = true;
uniform bool fast_mode = false;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float grain_strength = 0.032;
uniform float dread_aberration : hint_range(0.0, 1.0) = 0.0;
uniform float signal_lost_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = UV - 0.5;
	float dist = length(centered * vec2(1.18, 1.02));

	float vig_inner = mix(0.42, 0.18, dread_aberration);
	float vig = smoothstep(vig_inner, 0.90, dist);
	float vig_alpha = vig * mix(0.46, 0.78, dread_aberration);

	float scan_alpha = 0.0;
	if (crt_enabled && !fast_mode) {
		float scan = sin(UV.y * 540.0 * 3.14159265) * 0.5 + 0.5;
		scan_alpha = (1.0 - scan) * 0.08;
	}

	float beat = 0.55 + 0.45 * sin(TIME * (4.0 + danger_pulse * 8.0));
	float red_amt = clamp(vig * max(danger_pulse * beat * 0.68, dread_aberration * 0.82), 0.0, 0.78);

	float blackout = smoothstep(0.25, 1.0, signal_lost_amount);
	float base_alpha = clamp(vig_alpha + scan_alpha, 0.0, 0.85);
	float final_alpha = clamp(max(max(base_alpha, red_amt), blackout), 0.0, 1.0);

	vec3 base_col = vec3(0.012, 0.016, 0.024);
	vec3 red_col = vec3(0.62, 0.04, 0.04);
	vec3 out_col = mix(base_col, red_col, clamp(red_amt / max(final_alpha, 0.001), 0.0, 1.0));
	out_col = mix(out_col, vec3(0.0), blackout);

	COLOR = vec4(out_col, final_alpha);
}
