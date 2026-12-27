shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 shaft_color : source_color = vec4(0.72, 0.85, 0.81, 0.038);
uniform float fade_min = 2.0;
uniform float fade_max = 3.8;
uniform float intensity_mult = 1.0;

void fragment() {
	float fresnel = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.2);
	float v_fade = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.18, UV.y);
	float cam_fade = smoothstep(fade_min, fade_max, length(VERTEX));
	float alpha = shaft_color.a * fresnel * v_fade * cam_fade * intensity_mult;
	ALBEDO = shaft_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.045);
}
