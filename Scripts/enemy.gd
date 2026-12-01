extends CharacterBody2D
class_name BossEnemy

# === PRESERVED DARI ENEMY ASLI ===
var posisi_awal: Vector2
@export var time_rewind_scene: PackedScene
@onready var camera = $"../Camera2D"
# =================================

# === SINYAL ===
signal hp_changed(current_hp, max_hp)
signal sta_changed(current_sta, max_sta)
signal enemy_died

# === ITERASI REWIND ===
# static = nilainya bertahan walau scene di-reload (selama game belum ditutup)
static var rewind_count: int = 0
const MAX_SCALING_REWINDS = 10

# === STAT DASAR (nilai di Inspector = stat pada iterasi ke-0) ===
@export var health_bar: TextureProgressBar
@export var max_hp: int = 100
@export var max_sta: int = 100
@export var sword_damage: int = 25
@export var laser_damage: int = 15 # Hanya berlaku jika scene laser punya variabel "damage"

@export_group("Pola Jarak")
## Jarak lebih dari ini: tembak laser
@export var shoot_distance: float = 500.0
## Jarak lebih dari ini: maju mendekat
@export var advance_distance: float = 250.0
## Jarak kurang dari ini: tebas pedang
@export var hit_distance: float = 100.0
## Jarak kurang dari ini: dash (ke depan atau ke belakang, acak)
@export var dash_distance: float = 50.0
## Jarak hit_distance sampai advance_distance: true = tetap maju, false = diam menunggu
@export var advance_in_gap: bool = true

@export_group("Reaksi")
## Laser player yang mendekat sampai jarak ini -> musuh melompat
@export var laser_dodge_distance: float = 350.0
## Player menyerang pada jarak sampai ini -> musuh block
@export var block_trigger_distance: float = 200.0

@export_group("Scaling per Rewind")
## +25% HP per iterasi
@export var hp_scale_per_rewind: float = 0.25
## +15% damage per iterasi
@export var damage_scale_per_rewind: float = 0.15
## +20% stamina (dan kecepatan regen) per iterasi
@export var stamina_scale_per_rewind: float = 0.20

var current_hp: int
var current_sta: float

# Nilai akhir setelah scaling
var rewind_level: int = 0
var sword_damage_now: int
var laser_damage_now: int
var regen_rate: float

# === KONSTANTA ===
const SPEED = 300.0
const JUMP_VELOCITY = -500.0
const DASH_SPEED = 1200.0
const DASH_DURASI = 0.25
const BLOCK_DURASI = 0.6

const DASH_STAMINA_COST = 30.0
const BLOCK_DRAIN_RATE = 20.0
const STAMINA_REGEN_RATE = 50.0
const STAMINA_REGEN_DELAY = 1.0
const BLOCK_MIN_STAMINA = 20.0

# Jeda antar aksi (detik) agar pola tidak spam
const SHOOT_COOLDOWN = 1.5
const HIT_COOLDOWN = 0.8
const DASH_COOLDOWN = 1.0
const JUMP_COOLDOWN = 0.8

const LASER_SCENE = preload("res://Scenes/laser.tscn")

# === STATE ===
var is_attacking = false
var is_dashing = false
var is_blocking = false
var is_dead = false
var stamina_regen_timer: float = 0.0

# === PARRY ===
var attack_start_ms := 0 # \\update
var knockback_timer := 0.0 # \\update
var parry_immune_until_ms := 0 # \\update
var stun_timer := 0.0 # \\update
# =============

# === VARIABEL AI ===
var player: CharacterBody2D
var sight_range: float = 1000.0
var shoot_cd: float = 0.0
var hit_cd: float = 0.0
var dash_cd: float = 0.0
var jump_cd: float = 0.0
var block_timer: float = 0.0
var dash_dir: int = 1
var sword_has_hit = false

# === SFX LANGKAH ===
var step_timer := 0.0
const STEP_INTERVAL := 0.35
const MISS_CHECK_DELAY := 0.15    # detik setelah ayunan dimulai untuk cek kena/meleset


func _ready() -> void:
	Engine.time_scale = 1.0 # \\update
	_apply_rewind_scaling()

	if health_bar != null:
		hp_changed.connect(health_bar.update_health)

	current_hp = max_hp
	current_sta = float(max_sta)

	$AnimatedSprite2D.flip_h = true
	$AnimatedSprite2D.play("idle")
	posisi_awal = global_position

	player = get_parent().get_node_or_null("Player")

	if has_node("Sword"):
		if has_node("Sword/CollisionShape2D"):
			$Sword/CollisionShape2D.set_deferred("disabled", true)
		if not $Sword.body_entered.is_connected(_on_sword_body_entered):
			$Sword.body_entered.connect(_on_sword_body_entered)

	hp_changed.emit(current_hp, max_hp)
	sta_changed.emit(current_sta, max_sta)

	print("Boss iterasi rewind ke-%d | HP %d | DMG %d | STA %d" % [rewind_level, max_hp, sword_damage_now, max_sta])


# === SCALING PER ITERASI REWIND ===
func _apply_rewind_scaling() -> void:
	rewind_level = mini(rewind_count, MAX_SCALING_REWINDS)
	var n := float(rewind_level)

	max_hp = int(round(max_hp * (1.0 + hp_scale_per_rewind * n)))
	max_sta = int(round(max_sta * (1.0 + stamina_scale_per_rewind * n)))
	sword_damage_now = int(round(sword_damage * (1.0 + damage_scale_per_rewind * n)))
	laser_damage_now = int(round(laser_damage * (1.0 + damage_scale_per_rewind * n)))
	regen_rate = STAMINA_REGEN_RATE * (1.0 + stamina_scale_per_rewind * n)


func _physics_process(delta: float) -> void:
	# 1. GRAVITASI
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_dead:
		velocity.x = 0
		move_and_slide()
		return

	# 1b. KNOCKBACK (AI diabaikan sebentar)
	if knockback_timer > 0.0: # \\update
		knockback_timer -= delta # \\update
		velocity.x = move_toward(velocity.x, 0, 1500 * delta) # \\update
		move_and_slide() # \\update
		return # \\update

	# 1c. STUN
	if stun_timer > 0.0: # \\update
		stun_timer -= delta # \\update
		velocity.x = move_toward(velocity.x, 0, 500 * delta) # \\update
		if not is_attacking: # \\update
			$AnimatedSprite2D.play("idle") # \\update
		if stun_timer <= 0.0: # \\update
			$AnimatedSprite2D.modulate = Color.WHITE # \\update
		move_and_slide() # \\update
		return # \\update

	# 2. REGEN STAMINA & COOLDOWN
	_regen_stamina(delta)
	shoot_cd = maxf(shoot_cd - delta, 0.0)
	hit_cd = maxf(hit_cd - delta, 0.0)
	dash_cd = maxf(dash_cd - delta, 0.0)
	jump_cd = maxf(jump_cd - delta, 0.0)

	# 3. KEPUTUSAN (pola sederhana berdasarkan jarak)
	var direction := 0
	_validate_player()

	if _player_valid():
		var dist := global_position.distance_to(player.global_position)
		if dist < sight_range:
			if not is_attacking and not is_dashing:
				_face_player()
			if not _is_busy():
				direction = _decide(dist)

	# 4. EKSEKUSI PERGERAKAN
	if is_dashing:
		velocity.x = dash_dir * DASH_SPEED
	elif is_blocking:
		velocity.x = 0
		use_stamina(BLOCK_DRAIN_RATE * delta)
		block_timer -= delta
		if block_timer <= 0.0 or current_sta <= 0.0:
			is_blocking = false
	elif is_attacking:
		velocity.x = move_toward(velocity.x, 0, SPEED)
	else:
		if direction != 0:
			velocity.x = direction * SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)

	# 5. ANIMASI
	_update_animation(direction)

	# 6. SFX LANGKAH KAKI
	if is_on_floor() and direction != 0 and not _is_busy():
		step_timer -= delta
		if step_timer <= 0.0:
			Sound.play_sfx("walk")
			step_timer = STEP_INTERVAL
	else:
		step_timer = 0.0

	move_and_slide()


# === POLA UTAMA ===
# Urutan prioritas: reaksi (lompat / block) -> pola jarak
# Mengembalikan arah jalan (-1, 0, 1)
func _decide(dist: float) -> int:
	# Player menembak -> melompat (musuh tetap lanjut ke pola jarak)
	if jump_cd <= 0.0 and _laser_incoming():
		_ai_jump()

	# Player memukul -> block
	if _player_is_attacking() and dist <= block_trigger_distance:
		if _ai_block():
			return 0

	# Dekat sekali -> dash (kalau stamina & cooldown memungkinkan), kalau tidak tebas
	if dist < dash_distance and dash_cd <= 0.0 and current_sta >= DASH_STAMINA_COST:
		_ai_dash(_facing() * (1 if randf() < 0.5 else -1)) # acak: maju atau mundur
		return 0

	# Dekat -> tebas
	if dist < hit_distance:
		if hit_cd <= 0.0:
			_ai_hit()
		return 0

	# Jauh -> tembak
	if dist > shoot_distance:
		if shoot_cd <= 0.0:
			_ai_shoot()
		return 0

	# Menengah -> maju
	if dist > advance_distance or advance_in_gap:
		return _dir_to_player()

	return 0


# === HELPER ===
func _is_busy() -> bool:
	return is_attacking or is_dashing or is_blocking


func _validate_player() -> void:
	if player != null and not is_instance_valid(player):
		player = null
	if player == null:
		player = get_parent().get_node_or_null("Player")


func _player_valid() -> bool:
	return player != null and is_instance_valid(player)


func _player_is_attacking() -> bool:
	return _player_valid() and player.get("is_attacking") == true


func _dir_to_player() -> int:
	if not _player_valid():
		return 0
	var dx: float = player.global_position.x - global_position.x
	return int(sign(dx)) if abs(dx) > 12.0 else 0


func _regen_stamina(delta: float) -> void:
	if not is_dashing and not is_blocking:
		if stamina_regen_timer > 0:
			stamina_regen_timer -= delta
		elif current_sta < max_sta:
			current_sta += regen_rate * delta
			current_sta = clamp(current_sta, 0.0, float(max_sta))
			sta_changed.emit(current_sta, max_sta)


func _face(dir: int) -> void:
	if dir > 0:
		$AnimatedSprite2D.flip_h = false
		if has_node("Sword"): $Sword.position.x = 25
	elif dir < 0:
		$AnimatedSprite2D.flip_h = true
		if has_node("Sword"): $Sword.position.x = -175


func _face_player() -> void:
	var d := _dir_to_player()
	if d != 0:
		_face(d)


func _facing() -> int:
	return -1 if $AnimatedSprite2D.flip_h else 1


func _update_animation(direction: int) -> void:
	if is_attacking or is_blocking or is_dashing:
		return
	if not is_on_floor():
		$AnimatedSprite2D.play("jump")
	elif direction != 0:
		$AnimatedSprite2D.play("run")
	else:
		$AnimatedSprite2D.play("idle")


# Ada laser (dari player) yang mengarah ke musuh dan sudah dekat?
func _laser_incoming() -> bool:
	for n in get_parent().get_children():
		if n == self or n == player or not (n is Node2D):
			continue
		if n.scene_file_path != LASER_SCENE.resource_path:
			continue
		var d = n.get("direction")
		if typeof(d) != TYPE_VECTOR2:
			continue
		var rel: float = global_position.x - n.global_position.x
		if d.x * rel <= 0.0:
			continue # laser menjauh (milik musuh sendiri)
		if abs(rel) > laser_dodge_distance or abs(n.global_position.y - global_position.y) > 140.0:
			continue
		return true
	return false


# === AKSI ===
func _ai_jump() -> void:
	if not is_on_floor() or is_blocking:
		return
	Sound.play_sfx("jump")
	velocity.y = JUMP_VELOCITY
	jump_cd = JUMP_COOLDOWN


func _ai_hit() -> void:
	if not is_on_floor() or _is_busy():
		return
	is_attacking = true
	attack_start_ms = Time.get_ticks_msec() # \\update
	hit_cd = HIT_COOLDOWN
	sword_has_hit = false
	if has_node("Sword/CollisionShape2D"):
		$Sword/CollisionShape2D.set_deferred("disabled", false)
	$AnimatedSprite2D.play("attack")
	await get_tree().create_timer(MISS_CHECK_DELAY).timeout   # saat pedang lewat
	if not sword_has_hit:
		Sound.play_sfx("enemy_miss")   # meleset
	await $AnimatedSprite2D.animation_finished
	if has_node("Sword/CollisionShape2D"):
		$Sword/CollisionShape2D.set_deferred("disabled", true)
	is_attacking = false


func _ai_shoot() -> void:
	if not is_on_floor() or _is_busy():
		return
	is_attacking = true
	shoot_cd = SHOOT_COOLDOWN
	_face_player()
	$AnimatedSprite2D.play("attack2")

	var laser = LASER_SCENE.instantiate()
	var dir = _facing()
	laser.direction = Vector2(dir, 0)
	if "damage" in laser:
		laser.damage = laser_damage_now
	laser.global_position = self.global_position + Vector2(dir * 70, 50)
	get_parent().add_child(laser)

	await $AnimatedSprite2D.animation_finished
	is_attacking = false


# Mengembalikan true kalau block berhasil dimulai
func _ai_block() -> bool:
	if not is_on_floor() or _is_busy() or current_sta < BLOCK_MIN_STAMINA:
		return false
	is_blocking = true
	block_timer = BLOCK_DURASI
	velocity.x = 0
	$AnimatedSprite2D.play("attack2") # Animasi block (sama seperti player)
	return true


func _ai_dash(dir: int) -> void:
	if _is_busy() or current_sta < DASH_STAMINA_COST:
		return
	use_stamina(DASH_STAMINA_COST)
	dash_cd = DASH_COOLDOWN
	dash_dir = dir
	is_dashing = true
	Sound.play_sfx("dash")
	$AnimatedSprite2D.play("dash")
	# Tembus HANYA player saat dash (lantai & tembok tetap solid)
	var dash_target = player
	if dash_target != null and is_instance_valid(dash_target):
		add_collision_exception_with(dash_target)
	await get_tree().create_timer(DASH_DURASI).timeout
	if dash_target != null and is_instance_valid(dash_target):
		remove_collision_exception_with(dash_target)
	is_dashing = false


# === KNOCKBACK (dipanggil oleh Parry) ===
func apply_knockback(dir: float, force: float) -> void: # \\update
	velocity.x = dir * force # \\update
	velocity.y = -150.0 # \\update
	knockback_timer = 0.25 # \\update


func apply_stun(duration: float) -> void: # \\update
	stun_timer = duration # \\update
	is_blocking = false # \\update
	if has_node("Sword/CollisionShape2D"): # \\update
		$Sword/CollisionShape2D.set_deferred("disabled", true) # \\update
	$AnimatedSprite2D.modulate = Color(1.0, 0.9, 0.3) # \\update

func on_parried() -> void: # \\update
	parry_immune_until_ms = Time.get_ticks_msec() + 600 # \\update
	sword_has_hit = true # \\update
	if has_node("Sword/CollisionShape2D"): # \\update
		$Sword/CollisionShape2D.set_deferred("disabled", true) # \\update


# === DAMAGE KE PLAYER ===
func _on_sword_body_entered(body: Node2D) -> void:
	if is_dead or body == self or sword_has_hit:
		return
	if Parry.try_parry(self, body): # \\update
		sword_has_hit = true # \\update
		return # \\update
	if body.has_method("take_damage"):
		sword_has_hit = true
		if body.get("is_blocking") == true:
			Sound.play_sfx("blocked")        # diblok, langsung bunyi
		else:
			Sound.play_sfx("enemy_attack")   # kena
		Parry.deal_damage(body, sword_damage_now, _hit_feedback, self) # \\update


func _hit_feedback() -> void: # \\update
	#if camera != null and camera.has_method("add_trauma"): # \\update
		#camera.add_trauma(0.5) # \\update
	pass   # belum ada sfx "hit" di Sound; tambahkan entri "hit" lalu panggil Sound.play_sfx("hit") di sini


# === SISTEM PENGURANGAN STAT ===
func use_stamina(amount: float) -> void:
	current_sta -= amount
	current_sta = clamp(current_sta, 0.0, float(max_sta))
	sta_changed.emit(current_sta, max_sta)
	stamina_regen_timer = STAMINA_REGEN_DELAY


func take_damage(amount: int) -> void:
	if is_dead:
		return

	if Time.get_ticks_msec() < parry_immune_until_ms: # \\update
		return # \\update

	if is_blocking:
		return # Serangan diblok

	current_hp -= amount
	current_hp = clamp(current_hp, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)

	$AnimatedSprite2D.modulate = Color.RED
	await get_tree().create_timer(0.1).timeout
	$AnimatedSprite2D.modulate = Color.WHITE

	if current_hp <= 0:
		mati()


# === FUNGSI MATI ASLI MUSUH ===
func time_rewind() -> void:
	if time_rewind_scene != null:
		var time_rewind = time_rewind_scene.instantiate()
		get_tree().current_scene.add_child(time_rewind)


func mati() -> void:
	if is_dead:
		return
	is_dead = true
	enemy_died.emit()

	is_attacking = false
	is_dashing = false
	is_blocking = false
	if has_node("Sword/CollisionShape2D"):
		$Sword/CollisionShape2D.set_deferred("disabled", true)

	# Boss mati = 1 iterasi rewind. Stat naik saat boss spawn lagi (dibaca di _ready)
	rewind_count += 1
	print("Boss mati -> rewind_count = ", rewind_count)

	hide()
	$CollisionShape2D.set_deferred("disabled", true)

	await get_tree().create_timer(1.0).timeout
	FT.change_scene("res://Scenes/cutscene2.tscn", 3)
