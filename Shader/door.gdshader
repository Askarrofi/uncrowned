shader_type canvas_item;

// Hapus "//" di baris bawah kalau mau efek cahayanya lebih menyala (Additive)
// render_mode blend_add;

group_uniforms Bentuk_Pintu;
uniform float left_height : hint_range(0.0, 1.0) = 0.7;   // Tinggi sisi kiri
uniform float right_height : hint_range(0.0, 1.0) = 1.0;  // Tinggi sisi kanan
uniform float edge_softness : hint_range(0.0, 0.1) = 0.01; // Kehalusan pinggiran atas (0 = tajam)

group_uniforms Gradien_Cahaya;
uniform vec4 bright_color : source_color = vec4(0.573, 0.710, 0.557, 0.80); // #92B58E
uniform vec4 dim_color : source_color = vec4(0.247, 0.400, 0.263, 0.20);  // Bagian redup
uniform float gradient_angle : hint_range(0.0, 360.0) = 0.0;            // Arah gradien (derajat)
uniform float gradient_power : hint_range(0.2, 4.0) = 1.2;              // Kecepatan meredup
uniform int color_steps : hint_range(0, 32) = 0;                        // 0 = halus, >0 = gradien patah-patah (pixel art)

void fragment() {
	// 1. Bentuk trapesium (atap miring dari kiri ke kanan, bawah rata)
	float current_height = mix(left_height, right_height, UV.x);
	float top_y = 1.0 - current_height;
	
	float mask = edge_softness <= 0.0001
		? step(top_y, UV.y)
		: smoothstep(top_y, top_y + edge_softness, UV.y);

	// 2. Hitung arah gradien cahaya
	float rad = radians(gradient_angle);
	vec2 dir = vec2(cos(rad), sin(rad));
	float grad = clamp(dot(UV - vec2(0.5), dir) + 0.5, 0.0, 1.0);
	grad = pow(grad, gradient_power);

	// Opsional: bikin gradien bertingkat biar nyatu sama pixel art
	if (color_steps > 0) {
		grad = floor(grad * float(color_steps)) / float(color_steps);
	}

	// 3. Gabungkan warna terang -> redup dan potong sesuai bentuk pintu
	vec4 final_color = mix(bright_color, dim_color, grad);
	final_color.a *= mask;

	COLOR = final_color;
}