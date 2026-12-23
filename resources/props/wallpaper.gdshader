shader_type spatial;
// Faded striped wallpaper with a small ornament and damp stains, laid out in world space.

uniform vec3 light_stripe : source_color = vec3(0.5, 0.45, 0.32);
uniform vec3 dark_stripe : source_color = vec3(0.36, 0.33, 0.235);
uniform vec3 ornament_color : source_color = vec3(0.55, 0.42, 0.2);
uniform float stripe_width = 0.16;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float side = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	float stripe = side / stripe_width;
	float wide = smoothstep(0.46, 0.5, abs(fract(stripe * 0.5) - 0.5) * 2.0);
	vec3 color = mix(dark_stripe, light_stripe, wide);
	color = mix(color, ornament_color, (1.0 - smoothstep(0.03, 0.06, abs(fract(stripe) - 0.5) - 0.44)) * 0.35);
	// Rhombic flower in the middle of every light stripe.
	vec2 cell = vec2(fract(stripe * 0.5) - 0.5, fract(world_pos.y / 0.34 + 0.5 * floor(stripe * 0.5)) - 0.5);
	cell = abs(cell) * vec2(stripe_width * 2.0, 0.34);
	float flower = cell.x * 1.4 + cell.y;
	float petals = (1.0 - smoothstep(0.056, 0.062, flower)) * smoothstep(0.03, 0.036, flower) + (1.0 - smoothstep(0.013, 0.018, flower));
	color = mix(color, ornament_color, petals * (1.0 - wide) * 0.8);
	float damp = texture(stains, vec2(side, world_pos.y) * 0.22).r;
	ALBEDO = color * mix(0.5, 1.12, smoothstep(0.22, 0.62, damp));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
