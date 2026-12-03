extends Node
# Autoload: daftarkan di Project Settings > Globals > Autoload dengan nama "Parry" # \\update

const PARRY_WINDOW_MS := 300      # selisih maksimal waktu mulai serangan # \\update
const DEBUG := true               # tampilkan alasan parry gagal di Output # \\update
const HIT_GRACE := PARRY_WINDOW_MS / 1000.0            # jeda (detik) sebelum damage masuk, untuk memberi kesempatan parry # \\update
const HITSTOP_SCALE := 0.05 # \\update
const HITSTOP_DURATION := 0.12     # dalam detik nyata # \\update
const ZOOM_AMOUNT := 1.15 # \\update
const KNOCKBACK_FORCE := 700.0 # \\update
const STUN_DURATION := 1.0             # lama stun bawaan, dipakai kalau kamu memanggil apply_stun() # \\update

const EXPLODE_PATH := "res://Scenes/spark.tscn"   # scene percikan api saat parry # \\update
const IMPACT_DURATION := 0.08   # lama impact frame (detik nyata) # \\update
const IMPACT_THRESHOLD := 0.45  # makin besar, makin banyak area jadi hitam # \\update
const IMPACT_LAYER := 1         # layer di atas dunia game; naikkan kalau UI juga mau ikut hitam putih # \\update
const IMPACT_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float threshold = 0.45;
uniform bool invert = false;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float v = step(threshold, l);
	if (invert) {
		v = 1.0 - v;
	}
	COLOR = vec4(vec3(v), 1.0);
}
""" # \\update

var lock_until_ms := 0 # \\update
var impact_rect: ColorRect # \\update


func _ready() -> void: # \\update
	var layer := CanvasLayer.new() # \\update
	layer.layer = IMPACT_LAYER # \\update
	add_child(layer) # \\update

	var shader := Shader.new() # \\update
	shader.code = IMPACT_SHADER # \\update
	var mat := ShaderMaterial.new() # \\update
	mat.shader = shader # \\update

	impact_rect = ColorRect.new() # \\update
	impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT) # \\update
	impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE # \\update
	impact_rect.material = mat # \\update
	impact_rect.visible = false # \\update
	layer.add_child(impact_rect) # \\update


# Dipanggil saat pedang mengenai lawan. true = ini parry, jangan beri damage. # \\update
func try_parry(a: Node, b: Node) -> bool: # \\update
	var now := Time.get_ticks_msec() # \\update

	# karakter yang sedang stun harus bisa dipukul, jadi jangan dianggap parry # \\update
	var stun_a = a.get("stun_timer") # \\update
	var stun_b = b.get("stun_timer") # \\update
	if (stun_a != null and stun_a > 0.0) or (stun_b != null and stun_b > 0.0): # \\update
		return false # \\update

	# pedang kedua karakter bisa memicu hampir bersamaan, anggap sudah di-parry # \\update
	if now < lock_until_ms: # \\update
		return true # \\update

	if a.get("is_attacking") != true or b.get("is_attacking") != true: # \\update
		if DEBUG: # \\update
			print("PARRY gagal: %s is_attacking=%s | %s is_attacking=%s" % [a.name, a.get("is_attacking"), b.name, b.get("is_attacking")]) # \\update
		return false # \\update

	var ta = a.get("attack_start_ms") # \\update
	var tb = b.get("attack_start_ms") # \\update
	if ta == null or tb == null: # \\update
		if DEBUG: # \\update
			print("PARRY gagal: variabel attack_start_ms tidak ditemukan di salah satu karakter") # \\update
		return false # \\update
	if abs(ta - tb) > PARRY_WINDOW_MS: # \\update
		if DEBUG: # \\update
			print("PARRY gagal: selisih waktu %d ms (maks %d ms)" % [abs(ta - tb), PARRY_WINDOW_MS]) # \\update
		return false # \\update

	# parry hanya sah kalau keduanya saling berhadapan
	if not (_menghadap(a, b) and _menghadap(b, a)):
		if DEBUG:
			print("PARRY gagal: tidak saling berhadapan")
		return false

	if DEBUG: # \\update
		print("PARRY berhasil! selisih %d ms" % abs(ta - tb)) # \\update

	lock_until_ms = now + 600 # \\update
	_do_parry(a, b) # \\update
	return true # \\update


# Damage ditunda sebentar. Kalau parry terjadi dalam jeda ini, damage dibatalkan. # \\update
# Damage juga batal kalau penyerang sudah mati selama jeda.
func deal_damage(target: Node, amount: int, on_hit: Callable = Callable(), attacker: Node = null) -> void: # \\update
	await get_tree().create_timer(HIT_GRACE, true, false, true).timeout # \\update
	if not is_instance_valid(target): # \\update
		return # \\update
	if is_instance_valid(attacker) and _sudah_mati(attacker):
		return
	var imm = target.get("parry_immune_until_ms") # \\update
	if imm != null and Time.get_ticks_msec() < imm: # \\update
		if DEBUG: # \\update
			print("Damage dibatalkan karena parry") # \\update
		return # \\update
	target.take_damage(amount) # \\update
	if on_hit.is_valid(): # \\update
		on_hit.call() # \\update


# is_dead atau HP habis (HP habis dicek juga karena mati() bisa dipanggil belakangan)
func _sudah_mati(n: Node) -> bool:
	if n.get("is_dead") == true:
		return true
	var hp = n.get("current_hp")
	return hp != null and hp <= 0


func _menghadap(dari: Node, ke: Node) -> bool:
	var sprite := dari.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		return true
	var selisih := _pusat(ke).x - _pusat(dari).x
	if absf(selisih) < 10.0:   # nyaris menumpuk, anggap berhadapan
		return true
	return (selisih < 0.0) == sprite.flip_h


# posisi tengah badan (CollisionShape2D), cadangan: posisi node
func _pusat(n: Node) -> Vector2:
	var col := n.get_node_or_null("CollisionShape2D") as Node2D
	return col.global_position if col else (n as Node2D).global_position


func _do_parry(a: Node, b: Node) -> void: # \\update
	# knockback saling menjauh # \\update
	var dir_a: float = sign(a.global_position.x - b.global_position.x) # \\update
	if dir_a == 0: # \\update
		var spr_a = a.get_node_or_null("AnimatedSprite2D") # \\update
		dir_a = 1.0 if (spr_a and spr_a.flip_h) else -1.0 # \\update
	if a.has_method("apply_knockback"): # \\update
		a.apply_knockback(dir_a, KNOCKBACK_FORCE) # \\update
	if b.has_method("apply_knockback"): # \\update
		b.apply_knockback(-dir_a, KNOCKBACK_FORCE) # \\update

	# matikan pedang & beri kebal singkat supaya tidak ada yang kena damage # \\update
	if a.has_method("on_parried"): # \\update
		a.on_parried() # \\update
	if b.has_method("on_parried"): # \\update
		b.on_parried() # \\update

	# percikan api di titik kedua pedang bertemu # \\update
	_spawn_explode(_sword_contact_point(a, b)) # \\update

	_camera_effects() # \\update


# Titik tengah antara collision pedang kedua karakter (kalau tidak ada, tengah antar karakter) # \\update
func _sword_contact_point(a: Node, b: Node) -> Vector2: # \\update
	var sa = a.get_node_or_null("Sword/CollisionShape2D") # \\update
	var sb = b.get_node_or_null("Sword/CollisionShape2D") # \\update
	if sa != null and sb != null: # \\update
		return (sa.global_position + sb.global_position) / 2.0 # \\update
	return (a.global_position + b.global_position) / 2.0 # \\update


func _spawn_explode(pos: Vector2) -> void: # \\update
	var scene := load(EXPLODE_PATH) as PackedScene # \\update
	if scene == null: # \\update
		if DEBUG: # \\update
			print("Scene explode tidak ditemukan di: ", EXPLODE_PATH) # \\update
		return # \\update

	var fx := scene.instantiate() # \\update
	get_tree().current_scene.add_child(fx) # \\update
	if fx is Node2D: # \\update
		fx.global_position = pos # \\update
		fx.z_index = 20   # di atas karakter # \\update

	# nyalakan efeknya (sesuai jenis node root scene explode) # \\update
	if fx is GPUParticles2D or fx is CPUParticles2D: # \\update
		fx.restart() # \\update
		fx.emitting = true # \\update
	elif fx is AnimatedSprite2D: # \\update
		fx.play() # \\update

	# cadangan: hapus otomatis kalau efeknya belum menghapus diri sendiri # \\update
	get_tree().create_timer(1.5, true, false, true).timeout.connect(fx.queue_free) # \\update


# zoom, getar kamera, suara, dan hit stop (dipakai parry) # \\update
func _camera_effects() -> void: # \\update
	# zoom sedikit lalu kembali # \\update
	var cam := get_viewport().get_camera_2d() # \\update
	if cam: # \\update
		var base := cam.zoom # \\update
		var tw := create_tween().set_ignore_time_scale(true) # \\update
		tw.tween_property(cam, "zoom", base * ZOOM_AMOUNT, 0.08) # \\update
		tw.tween_property(cam, "zoom", base, 0.3).set_trans(Tween.TRANS_QUAD) # \\update
		if cam.has_method("add_trauma"): # \\update
			cam.add_trauma(0.4) # \\update

	Sound.play_sfx("parry") # \\update

	# impact frame + hit stop # \\update
	impact_frame() # \\update
	trigger_hitstop() # \\update


func impact_frame(duration: float = IMPACT_DURATION) -> void: # \\update
	if impact_rect == null: # \\update
		return # \\update
	var mat := impact_rect.material as ShaderMaterial # \\update
	mat.set_shader_parameter("threshold", IMPACT_THRESHOLD) # \\update
	impact_rect.visible = true # \\update
	# dua kedip singkat: terbalik dulu, lalu normal (hitam putih) # \\update
	for inv in [true, false]: # \\update
		mat.set_shader_parameter("invert", inv) # \\update
		await get_tree().create_timer(duration / 2.0, true, false, true).timeout # \\update
	impact_rect.visible = false # \\update


func trigger_hitstop(duration: float = HITSTOP_DURATION) -> void: # \\update
	Engine.time_scale = HITSTOP_SCALE # \\update
	# argumen ke-4 (true) wajib agar timer tetap berjalan saat time_scale melambat # \\update
	await get_tree().create_timer(duration, true, false, true).timeout # \\update
	Engine.time_scale = 1.0 # \\update
