shader_type spatial;
// Billboard puff of dust or mist: a noisy ball that thins out over the life of the particle.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec4 tint : source_color = vec4(0.42, 0.4, 0.38, 0.5);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying float age;
varying float seed;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	float size = length(MODEL_MATRIX[0].xyz) * mix(0.35, 1.0, sqrt(age));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float cloud = texture(noise, UV * 0.6 + vec2(seed, seed * 1.7)).r;
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (1.0 - smoothstep(0.1, 1.0, r + (cloud - 0.5) * 0.9)) * (1.0 - age) * (1.0 - age);
}
