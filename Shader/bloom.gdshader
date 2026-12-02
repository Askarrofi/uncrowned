shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(1.0, 0.65, 0.2, 1.0);
uniform float glow_strength : hint_range(0.0, 20.0) = 4.0;

void fragment() {
	COLOR.rgb += COLOR.rgb * glow_color.rgb * glow_strength;
}