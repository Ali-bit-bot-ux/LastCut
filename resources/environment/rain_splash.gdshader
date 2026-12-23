shader_type spatial;
// Ring that a drop leaves on the ground: grows and fades over the life of the particle.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec4 ring_color : source_color = vec4(0.5, 0.6, 0.78, 0.4);
uniform float far_fade = 17.0;

varying float age;
varying float visibility;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	visibility = 1.0 - smoothstep(far_fade * 0.5, far_fade, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

void fragment() {
	float dist = length(UV - 0.5) * 2.0;
	float ring = (1.0 - smoothstep(0.0, 0.2, abs(dist - age * 0.8))) + (1.0 - smoothstep(0.0, 0.3, dist)) * (1.0 - smoothstep(0.0, 0.3, age)) * 1.6;
	ALBEDO = ring_color.rgb;
	ALPHA = ring_color.a * ring * (1.0 - age) * visibility;
}
