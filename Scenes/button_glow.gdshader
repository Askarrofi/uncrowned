shader_type canvas_item;

uniform float glow_strength : hint_range(0.0, 8.0) = 0.3;
uniform float threshold : hint_range(0.0, 1.0) = 0.4;

uniform vec4 cyan_color : source_color = vec4(0.0, 1.0, 0.95, 1.0);
uniform float cyan_intensity : hint_range(1.0, 15.0) = 6.0;
uniform float bloom_radius : hint_range(0.0, 10.0) = 3.0;
uniform float bloom_strength : hint_range(0.0, 5.0) = 1.5;

// 1.0 kalau pikselnya cyan/teal, termasuk yang gelap
float cek_cyan(vec3 c) {
	float selisih = min(c.g, c.b) - c.r;
	return step(0.15, c.g) * smoothstep(0.2, 0.35, selisih / max(c.g, 0.001));
}

void fragment() {
	vec3 asli = COLOR.rgb;
	float cyan = cek_cyan(asli) * step(0.1, COLOR.a);

	// Glow bingkai dan teks merah
	float terang = max(asli.r, max(asli.g, asli.b));
	float mask = smoothstep(threshold, threshold + 0.15, terang);
	COLOR.rgb += asli * glow_strength * mask;

	// Inti cyan, nilai di atas 1.0 supaya kena bloom WorldEnvironment
	COLOR.rgb = mix(COLOR.rgb, cyan_color.rgb * cyan_intensity, cyan);

	// Bloom di sekitar cyan
	float halo = 0.0;
	for (int r = 1; r <= 3; r++) {
		float jarak = bloom_radius * float(r) / 3.0;
		for (int i = 0; i < 12; i++) {
			float sudut = TAU * float(i) / 12.0;
			vec2 p = UV + vec2(cos(sudut), sin(sudut)) * jarak * TEXTURE_PIXEL_SIZE;
			vec4 s = texture(TEXTURE, p);
			halo += cek_cyan(s.rgb) * s.a * float(4 - r);
		}
	}
	halo /= 72.0; // total bobot: 12 x (3 + 2 + 1)
	COLOR.rgb += cyan_color.rgb * halo * bloom_strength * (1.0 - cyan);
}