shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.78, 0.06, 0.06, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	float edge = smoothstep(0.38, 0.98, dist);
	COLOR = vec4(vignette_color.rgb, vignette_color.a * edge * intensity);
}

