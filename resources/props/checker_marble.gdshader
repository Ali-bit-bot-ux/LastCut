shader_type spatial;
// Polished two-tone marble tiles laid out in world space, so any box can be a floor without UVs.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 dark_color : source_color = vec3(0.028, 0.03, 0.036);
uniform vec3 light_color : source_color = vec3(0.42, 0.4, 0.36);
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform float tile_size = 1.25;
uniform float seam = 0.012;
uniform float polish = 0.16;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tile = world_pos.xz / tile_size;
	vec2 cell = floor(tile);
	float parity = mod(cell.x + cell.y, 2.0);
	float vein = texture(veins, world_pos.xz * 0.17 + cell * 0.37).r;
	vec3 color = mix(dark_color, light_color, parity);
	color *= mix(0.72, 1.18, vein);
	vec2 edge = min(fract(tile), 1.0 - fract(tile)) * tile_size;
	float joint = smoothstep(0.0, seam, min(edge.x, edge.y));
	ALBEDO = color * mix(0.35, 1.0, joint);
	ROUGHNESS = mix(0.75, polish + vein * 0.1, joint);
	SPECULAR = 0.6;
}
