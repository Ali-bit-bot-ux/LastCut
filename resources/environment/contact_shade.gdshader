shader_type spatial;
// Ambient occlusion for the Mobile renderer, which has none: darkens corners and the ground under things.
// A full-screen quad that reads the depth buffer and lays black over the picture. High quality only.
render_mode unshaded, blend_mix, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float radius = 0.55;
uniform float strength : hint_range(0.0, 2.0) = 0.85;
uniform float fade_distance = 30.0;

const int SAMPLES = 12;

vec3 view_position(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, textureLod(depth_texture, uv, 0.0).r, 1.0);
	return view.xyz / view.w;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	vec3 center = view_position(SCREEN_UV, INV_PROJECTION_MATRIX);
	float dist = -center.z;
	float shade = 0.0;
	if (dist < fade_distance) {
		// The flatter side of each axis is the same surface; the other may be behind an edge.
		vec3 right = view_position(SCREEN_UV + vec2(pixel.x, 0.0), INV_PROJECTION_MATRIX) - center;
		vec3 left = center - view_position(SCREEN_UV - vec2(pixel.x, 0.0), INV_PROJECTION_MATRIX);
		vec3 below = view_position(SCREEN_UV + vec2(0.0, pixel.y), INV_PROJECTION_MATRIX) - center;
		vec3 above = center - view_position(SCREEN_UV - vec2(0.0, pixel.y), INV_PROJECTION_MATRIX);
		vec3 dx = abs(right.z) < abs(left.z) ? right : left;
		vec3 dy = abs(below.z) < abs(above.z) ? below : above;
		vec3 normal = normalize(cross(dx, dy));
		if (dot(normal, center) > 0.0) {
			normal = -normal;
		}
		// Things held in front of the camera get a proportionally smaller radius.
		float reach = radius * clamp(dist * 0.8, 0.08, 1.0);
		vec2 spread = reach * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * 0.5 / dist;
		spread = min(spread, vec2(0.18));
		float turn = 6.2831853 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		for (int i = 0; i < SAMPLES; i++) {
			float part = (float(i) + 0.5) / float(SAMPLES);
			float angle = turn + float(i) * 2.3999632;
			vec3 delta = view_position(SCREEN_UV + vec2(cos(angle), sin(angle)) * sqrt(part) * spread, INV_PROJECTION_MATRIX) - center;
			float length_sq = dot(delta, delta);
			float falloff = max(1.0 - length_sq / (reach * reach), 0.0);
			shade += max(dot(delta, normal) - 0.012 * dist * 0.35 - 0.004, 0.0) / (sqrt(length_sq) + 0.001) * falloff;
		}
		shade = clamp(shade / float(SAMPLES) * 2.4 * strength, 0.0, 0.85) * (1.0 - smoothstep(fade_distance * 0.4, fade_distance, dist));
	}
	// Black with alpha: the Mobile renderer scales every unshaded color, so a multiplied one would dim the picture.
	ALBEDO = vec3(0.0);
	ALPHA = shade;
}
