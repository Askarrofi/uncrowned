shader_type canvas_item;

// ---------- MAHKOTA EMAS ----------
uniform vec4 gold_color : source_color = vec4(1.0, 0.85, 0.1, 1.0);
uniform float gold_strength : hint_range(0.0, 1.0) = 0.85;
uniform float gold_hue_min : hint_range(0.0, 1.0) = 0.07;
uniform float gold_hue_max : hint_range(0.0, 1.0) = 0.20;
uniform float gold_sat_min : hint_range(0.0, 1.0) = 0.35;
uniform float shine_speed = 0.4;
uniform float shine_width : hint_range(0.01, 0.5) = 0.08;
uniform float shine_strength : hint_range(0.0, 1.0) = 0.6;
// 1.0 = emas biasa tanpa bloom, di atas 1.0 = mahkota ikut bersinar
uniform float gold_intensity : hint_range(0.5, 4.0) = 1.0;

// ---------- GARIS NEON (BLOOM) ----------
uniform vec4 neon_color : source_color = vec4(0.0, 1.0, 0.95, 1.0);
uniform float neon_intensity : hint_range(1.0, 10.0) = 4.0;
uniform float cyan_hue_min : hint_range(0.0, 1.0) = 0.42;
uniform float cyan_hue_max : hint_range(0.0, 1.0) = 0.58;
uniform float cyan_sat_min : hint_range(0.0, 1.0) = 0.30;
uniform float pulse_speed = 2.0;
uniform float pulse_amount : hint_range(0.0, 0.6) = 0.2;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 hsv = rgb2hsv(tex.rgb);
	vec3 col = tex.rgb;

	// 1) mahkota emas + kilau bergerak
	float gold_mask = step(gold_hue_min, hsv.x) * step(hsv.x, gold_hue_max) * step(gold_sat_min, hsv.y) * tex.a;
	vec3 gold = gold_color.rgb * (0.55 + hsv.z * 0.6);
	float pos = fract(TIME * shine_speed) * 1.6 - 0.3;
	float shine = smoothstep(shine_width, 0.0, abs((UV.x + UV.y * 0.3) - pos));
	gold += vec3(shine * shine_strength);
	gold *= gold_intensity;
	col = mix(col, gold, gold_mask * gold_strength);

	// 2) garis cyan neon (nilai > 1.0 supaya kena bloom)
	float cyan_mask = step(cyan_hue_min, hsv.x) * step(hsv.x, cyan_hue_max) * step(cyan_sat_min, hsv.y) * tex.a;
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
	col = mix(col, neon_color.rgb * neon_intensity * pulse, cyan_mask);

	COLOR = vec4(col, tex.a);
}