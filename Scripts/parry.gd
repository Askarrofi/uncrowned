extends Node
# Autoload: daftarkan di Project Settings > Globals > Autoload dengan nama "Parry" # \\update

const PARRY_WINDOW_MS := 400      # selisih maksimal waktu mulai serangan # \\update
const DEBUG := true               # tampilkan alasan parry gagal di Output # \\update
const HIT_GRACE := 0.2            # jeda (detik) sebelum damage masuk, untuk memberi kesempatan parry # \\update
const SLOWMO_SCALE := 0.2 # \\update
const SLOWMO_DURATION := 0.35     # dalam detik nyata # \\update
const ZOOM_AMOUNT := 1.15 # \\update
const KNOCKBACK_FORCE := 700.0 # \\update

var lock_until_ms := 0 # \\update


# Dipanggil saat pedang mengenai lawan. true = ini parry, jangan beri damage. # \\update
func try_parry(a: Node, b: Node) -> bool: # \\update
	var now := Time.get_ticks_msec() # \\update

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

	if DEBUG: # \\update
		print("PARRY berhasil! selisih %d ms" % abs(ta - tb)) # \\update

	lock_until_ms = now + 600 # \\update
	_do_parry(a, b) # \\update
	return true # \\update


# Damage ditunda sebentar. Kalau parry terjadi dalam jeda ini, damage dibatalkan. # \\update
func deal_damage(target: Node, amount: int, on_hit: Callable = Callable()) -> void: # \\update
	await get_tree().create_timer(HIT_GRACE, true, false, true).timeout # \\update
	if not is_instance_valid(target): # \\update
		return # \\update
	var imm = target.get("parry_immune_until_ms") # \\update
	if imm != null and Time.get_ticks_msec() < imm: # \\update
		if DEBUG: # \\update
			print("Damage dibatalkan karena parry") # \\update
		return # \\update
	target.take_damage(amount) # \\update
	if on_hit.is_valid(): # \\update
		on_hit.call() # \\update


func _do_parry(a: Node, b: Node) -> void: # \\update
	# knockback saling menjauh # \\update
	var dir_a: float = sign(a.global_position.x - b.global_position.x) # \\update
	if dir_a == 0: # \\update
		dir_a = 1.0 # \\update
	if a.has_method("apply_knockback"): # \\update
		a.apply_knockback(dir_a, KNOCKBACK_FORCE) # \\update
	if b.has_method("apply_knockback"): # \\update
		b.apply_knockback(-dir_a, KNOCKBACK_FORCE) # \\update

	# matikan pedang & beri kebal singkat supaya tidak ada yang kena damage # \\update
	if a.has_method("on_parried"): # \\update
		a.on_parried() # \\update
	if b.has_method("on_parried"): # \\update
		b.on_parried() # \\update

	# zoom sedikit lalu kembali # \\update
	var cam := get_viewport().get_camera_2d() # \\update
	if cam: # \\update
		var base := cam.zoom # \\update
		var tw := create_tween().set_ignore_time_scale(true) # \\update
		tw.tween_property(cam, "zoom", base * ZOOM_AMOUNT, 0.08) # \\update
		tw.tween_property(cam, "zoom", base, 0.3).set_trans(Tween.TRANS_QUAD) # \\update
		if cam.has_method("add_trauma"): # \\update
			cam.add_trauma(0.4) # \\update

	Sound.play_sfx("hit")  # ganti dengan SFX parry kalau ada # \\update

	# slow motion; argumen ke-4 true = timer tidak ikut melambat # \\update
	Engine.time_scale = SLOWMO_SCALE # \\update
	await get_tree().create_timer(SLOWMO_DURATION, true, false, true).timeout # \\update
	Engine.time_scale = 1.0 # \\update
