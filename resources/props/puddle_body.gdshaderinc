// Shared by both puddle shaders; PUDDLE_MIRROR adds reflections of what the camera sees.
#include "res://resources/environment/rain_ripples.gdshaderinc"
#ifdef PUDDLE_MIRROR
#include "res://resources/environment/screen_reflection.gdshaderinc"
#endif

uniform vec4 water_color : source_color = vec4(0.022, 0.028, 0.038, 1.0);
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float depth_alpha : hint_range(0.0, 1.0) = 0.36;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 slope = vec2(0.0);
	if (rain > 0.0) {
		slope = rain_ripples(world_pos.xz, TIME) * rain * 0.2 * (1.0 - smoothstep(5.0, 16.0, length(VERTEX)));
	}
	// A slow swell keeps the highlights alive indoors.
	slope += vec2(sin(world_pos.x * 5.0 + TIME * 0.7), cos(world_pos.z * 4.3 - TIME * 0.6)) * 0.006;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x, 1.0, slope.y)), 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = water_color.rgb;
	METALLIC = 0.0;
	SPECULAR = 0.95;
	ROUGHNESS = 0.05;
	ALPHA = COLOR.a * mix(depth_alpha, 0.96, fresnel);
#ifdef PUDDLE_MIRROR
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec4 mirror = trace_reflection(VERTEX, reflect(-VIEW, NORMAL), 0.4, jitter, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	EMISSION = mirror.rgb * mirror.a * (0.06 + 0.94 * fresnel);
#endif
}
