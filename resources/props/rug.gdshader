shader_type spatial;
// Woven carpet: border stripes, a lattice of diamonds and worn patches.

uniform vec3 base_color : source_color = vec3(0.16, 0.035, 0.035);
uniform vec3 pattern_color : source_color = vec3(0.34, 0.24, 0.12);
uniform vec3 dark_color : source_color = vec3(0.035, 0.04, 0.06);
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 rim = min(UV, 1.0 - UV) * vec2(1.5, 1.0);
	float border = min(rim.x, rim.y);
	vec2 lattice = abs(fract(UV * vec2(9.0, 6.0)) - 0.5);
	float diamond = lattice.x + lattice.y;
	vec3 color = mix(base_color, pattern_color, (1.0 - smoothstep(0.0, 0.03, abs(diamond - 0.36))));
	color = mix(color, dark_color, (1.0 - smoothstep(0.1, 0.14, diamond)));
	color = mix(dark_color, color, smoothstep(0.075, 0.085, border));
	color = mix(color, pattern_color, (1.0 - smoothstep(0.004, 0.012, abs(border - 0.055))));
	float weave = 0.86 + 0.14 * sin(UV.x * 900.0) * sin(UV.y * 600.0);
	ALBEDO = color * weave * mix(0.55, 1.15, texture(wear, UV * 0.8).r);
	ROUGHNESS = 0.97;
	SPECULAR = 0.1;
}
