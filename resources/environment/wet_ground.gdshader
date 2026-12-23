shader_type spatial;
// Rain film laid over a dry floor as a material overlay: only adds reflections and highlights, so the
// floor keeps its own material. Vertical faces stay dry. High quality only.
render_mode blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled, specular_schlick_ggx;

#include "res://resources/environment/rain_ripples.gdshaderinc"
#include "res://resources/environment/screen_reflection.gdshaderinc"

uniform sampler2D puddle_noise : repeat_enable, filter_linear_mipmap;
uniform float puddle_scale = 0.045;
uniform float puddle_level : hint_range(0.0, 1.0) = 0.53;
uniform float film : hint_range(0.0, 1.0) = 0.3;
uniform float reflection_strength : hint_range(0.0, 2.0) = 0.9;
uniform float fade_distance = 42.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_distance * 0.5, fade_distance, dist);
	if (world_normal.y < 0.7 || fade <= 0.0) {
		discard;
	}
	float height = texture(puddle_noise, world_pos.xz * puddle_scale).r * 0.75 + texture(puddle_noise, world_pos.zx * puddle_scale * 4.3).r * 0.25;
	float puddle = smoothstep(puddle_level, puddle_level + 0.1, height);
	float wet = mix(film * smoothstep(puddle_level - 0.3, puddle_level, height), 1.0, puddle);

	vec2 slope = rain_ripples(world_pos.xz, TIME) * puddle * (1.0 - smoothstep(5.0, 16.0, dist)) * 0.16;
	slope += (texture(puddle_noise, world_pos.xz * 1.7).rg - 0.5) * mix(0.16, 0.01, puddle);
	vec3 normal = normalize(world_normal + vec3(slope.x, 0.0, slope.y));
	vec3 view_normal = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);

	float facing = clamp(dot(view_normal, VIEW), 0.0, 1.0);
	float fresnel = 0.035 + 0.965 * pow(1.0 - facing, 5.0);
	vec3 bounce = reflect(-VIEW, view_normal);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec4 mirror = trace_reflection(VERTEX, bounce, mix(3.0, 0.6, puddle), jitter, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);

	ALBEDO = vec3(0.0);
	NORMAL = view_normal;
	ROUGHNESS = mix(0.42, 0.07, puddle);
	SPECULAR = 0.5;
	EMISSION = mirror.rgb * mirror.a * fresnel * reflection_strength;
	ALPHA = wet * fade;
}
