shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 glow_color : source_color = vec4(0.616, 0.302, 1.0, 0.92);
uniform vec3 uv_light_pos = vec3(0.0);
uniform vec3 uv_light_dir = vec3(0.0, 0.0, -1.0);
uniform float uv_active = 0.0;
uniform float max_dist = 11.5;
uniform float cone_cos = 0.8829; // cos(28 deg)

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (uv_active < 0.5) {
		ALPHA = 0.0;
		ALBEDO = glow_color.rgb;
	} else {
		vec3 to_p = v_world_pos - uv_light_pos;
		float d = length(to_p);
		vec3 dir_n = to_p / max(0.001, d);
		float alignment = dot(dir_n, normalize(uv_light_dir));
		float dist_fade = 1.0 - smoothstep(max_dist * 0.45, max_dist, d);
		float cone_fade = smoothstep(cone_cos, min(0.995, cone_cos + 0.065), alignment);
		float vis = dist_fade * cone_fade;
		ALBEDO = glow_color.rgb * (0.75 + 0.85 * vis);
		ALPHA = glow_color.a * vis;
	}
}
