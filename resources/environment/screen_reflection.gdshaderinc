// Short ray march through the depth buffer: what the camera already sees, mirrored on wet ground.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

float scene_view_z(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return view.z / view.w;
}

// rgb: reflected color, a: how much of it can be trusted.
vec4 trace_reflection(vec3 origin, vec3 direction, float blur, float jitter, mat4 projection, mat4 inverse_projection) {
	float stride = 0.16;
	float travelled = stride * (0.4 + jitter);
	for (int i = 0; i < 22; i++) {
		vec3 point = origin + direction * travelled;
		if (point.z > -0.05) {
			break;
		}
		vec4 clip = projection * vec4(point, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float behind = scene_view_z(uv, inverse_projection) - point.z;
		if (behind > 0.0 && behind < stride * 2.2 + 0.12) {
			// One refinement step back to the surface.
			vec4 exact = projection * vec4(origin + direction * (travelled - stride * 0.5), 1.0);
			uv = mix(uv, exact.xy / exact.w * 0.5 + 0.5, 0.5);
			vec2 border = smoothstep(vec2(0.0), vec2(0.09), uv) * (1.0 - smoothstep(vec2(0.91), vec2(1.0), uv));
			float far_fade = 1.0 - smoothstep(12.0, 24.0, travelled);
			return vec4(textureLod(screen_texture, uv, blur).rgb, border.x * border.y * far_fade);
		}
		travelled += stride;
		stride *= 1.21;
	}
	return vec4(0.0);
}
