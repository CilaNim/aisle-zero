shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool crt_enabled = true;
uniform bool fast_mode = false;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float grain_strength = 0.032;
uniform float dread_aberration : hint_range(0.0, 1.0) = 0.0;
uniform float signal_lost_amount : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float dist = length(centered * vec2(1.18, 1.02));
	vec3 col;

	// Fast 1-tap path during calm gameplay (no RGB shift or tear loop)
	if (dread_aberration < 0.01 && signal_lost_amount < 0.01) {
		col = texture(screen_texture, uv).rgb;
	} else {
		// Horizontal tear offsets driven by dread & signal loss
		float tear_strength = dread_aberration * 0.018 + signal_lost_amount * 0.055;
		if (tear_strength > 0.0005) {
			float band = floor(uv.y * 42.0 + fract(TIME * 21.0) * 18.0);
			float band_hash = hash12(vec2(band, floor(TIME * 24.0)));
			if (band_hash > 0.80) {
				uv.x = clamp(uv.x + (band_hash - 0.90) * 2.5 * tear_strength, 0.0, 1.0);
			}
		}

		// Radial RGB chromatic aberration shift
		float ca = dread_aberration * 0.012 * smoothstep(0.12, 0.85, dist);
		vec2 ca_dir = normalize(centered + vec2(0.0001)) * ca;
		float r = texture(screen_texture, clamp(uv + ca_dir, vec2(0.0), vec2(1.0))).r;
		float g = texture(screen_texture, uv).g;
		float b = texture(screen_texture, clamp(uv - ca_dir, vec2(0.0), vec2(1.0))).b;
		col = vec3(r, g, b);
	}

	if (!fast_mode) {
		// 36-level color quantization
		col = floor(col * 36.0 + 0.5) / 36.0;

		// Dynamic film grain
		float n = hash12(uv * vec2(1280.0, 720.0) + vec2(fract(TIME * 17.3) * 197.0, fract(TIME * 29.1) * 311.0)) - 0.5;
		col += vec3(n * grain_strength);

		// Thin horizontal scanlines when CRT filter is enabled
		if (crt_enabled) {
			float scan = sin(uv.y * 720.0 * 3.14159265) * 0.5 + 0.5;
			float scan_mask = mix(0.89, 1.0, scan);
			col *= scan_mask;
		}
	}

	// Dark vignette + red danger pulse + dread constriction
	float vig_inner = mix(0.38, 0.18, dread_aberration);
	float vignette = smoothstep(vig_inner, 0.86, dist);
	col *= mix(1.0, mix(0.42, 0.16, dread_aberration), vignette);

	float beat = 0.55 + 0.45 * sin(TIME * (4.0 + danger_pulse * 8.0));
	float red_amount = vignette * max(danger_pulse * beat * 0.65, dread_aberration * 0.78);
	col = mix(col, vec3(0.55, 0.03, 0.03), clamp(red_amount, 0.0, 0.82));

	// Analog VHS noise + blackout during capture signal loss
	if (signal_lost_amount > 0.001) {
		float static_n = hash12(vec2(floor(uv.x * 320.0), floor(uv.y * 180.0)) + vec2(TIME * 73.1, TIME * 41.7));
		float scan_bar = smoothstep(0.92, 1.0, sin(uv.y * 90.0 + TIME * 34.0));
		vec3 vhs = mix(vec3(static_n * 0.45), vec3(0.65, 0.08, 0.06), scan_bar * 0.5);
		col = mix(col, vhs, clamp(signal_lost_amount * 0.75, 0.0, 0.75));
		float blackout = smoothstep(0.35, 1.0, signal_lost_amount);
		col *= (1.0 - blackout);
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
