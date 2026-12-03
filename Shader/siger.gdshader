shader_type canvas_item;
render_mode unshaded;

uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.1, 1.0);
uniform float glow_strength : hint_range(1.0, 10.0, 0.1) = 3.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Hanya garis kuning yang diambil
	float yellow = clamp(min(tex.r, tex.g) - tex.b, 0.0, 1.0);
	float mask = smoothstep(0.05, 0.6, yellow) * tex.a;
	// Warna di atas HDR Threshold (1.0) akan menyala
	COLOR = vec4(glow_color.rgb * glow_strength, mask);
}