extends CharacterBody2D

signal hp_changed(current_hp, max_hp)

static var rewind_count: int = 0
static var tutorial_charge_sudah := false
const MAX_SCALING_REWINDS = 10

@export var health_bar: TextureProgressBar
@export var max_hp: int = 100
@export var max_sta: int = 100
@export var sword_damage: int = 25

@export_group("Pola Jarak")
@export var shoot_distance: float = 500.0
@export var advance_distance: float = 250.0
@export var hit_distance: float = 70.0
@export var dash_distance: float = 50.0
@export var advance_in_gap: bool = true

@export_group("Reaksi")
@export var laser_dodge_distance: float = 350.0
@export var block_trigger_distance: float = 200.0

@export_group("Charge Dash")
@export var charge_min_rewind: int = 6
@export var charge_min_distance: float = 180.0
@export var charge_max_distance: float = 400.0
@export var charge_cooldown: float = 6.0
@export var charge_time: float = 0.9
@export var charge_dash_speed: float = 1100.0
@export var charge_overshoot: float = 150.0  # lewat sejauh ini di belakang player
@export var charge_damage: int = 35  # sebelum scaling rewind
@export var charge_hit_width: float = 45.0
@export var charge_hit_height: float = 80.0
@export var perfect_block_window: float = 0.25  # detik
@export var ring_start_radius: float = 90.0
@export var ring_end_radius: float = 35.0
@export var parry_knockback_force: float = 450.0
@export var parry_shake_strength: float = 10.0  # pixel

@export var stun_duration: float = 1.5  # setelah perfect block
@export var stun_color: Color = Color(1.0, 0.9, 0.15)

@export_group("Scaling per Rewind")
@export var hp_scale_per_rewind: float = 0.25
@export var damage_scale_per_rewind: float = 0.15
@export var stamina_scale_per_rewind: float = 0.20

var current_hp: int
var current_sta: float
var sword_damage_now: int
var charge_damage_now: int
var regen_rate: float

const SPEED = 300.0
const JUMP_VELOCITY = -500.0
const DASH_SPEED = 1200.0
const DASH_DURASI = 0.25
const BLOCK_DURASI = 0.6

const DASH_STAMINA_COST = 30
const BLOCK_DRAIN_RATE = 50.0
const STAMINA_REGEN_RATE = 50.0
const STAMINA_REGEN_DELAY = 1.0
const BLOCK_MIN_STAMINA = 20.0

const SHOOT_COOLDOWN = 1.5
const HIT_COOLDOWN = 1.5
const DASH_COOLDOWN = 1.0
const JUMP_COOLDOWN = 0.8

# Frame animasi "dash" (hitungan dari 0, seperti di editor SpriteFrames)
const CHARGE_FRAME = 0
const DASH_FRAME = 1

const LASER_SCENE = preload("res://Scenes/enemy_laser.tscn")
const PLAYER_LASER_SCENE = preload("res://Scenes/player_laser.tscn")

enum Charge { NONE, CHARGING, DASHING, FINISH }

var is_attacking = false
var is_dashing = false
var is_blocking = false
var is_dead = false
var stamina_regen_timer: float = 0.0

var attack_start_ms := 0
var knockback_timer := 0.0
var parry_immune_until_ms := 0

var player: CharacterBody2D
var sight_range: float = 1000.0
var shoot_cd: float = 0.0
var hit_cd: float = 0.0
var dash_cd: float = 0.0
var jump_cd: float = 0.0
var block_timer: float = 0.0
var dash_dir: int = 1
var sword_has_hit = false
var gerak_terakhir := 0
var last_dash_ms := -1

var charge_state: Charge = Charge.NONE
var charge_cd: float = 0.0
var charge_timer: float = 0.0
var charge_travelled: float = 0.0
var charge_target: float = 0.0
var charge_resolved := false  # sudah kena / di-parry di dash ini
var charge_ring: Line2D
var stun_timer: float = 0.0
var aura_tween: Tween
var player_was_blocking := false
var player_block_start_ms := -100000

var step_timer := 0.0
const STEP_INTERVAL := 0.35
const MISS_CHECK_DELAY := 0.15

# Posisi pedang dihitung dari editor, patokannya Sword.x = 25 saat hadap kanan
@onready var body_x: float = $CollisionShape2D.position.x
@onready var shape_x: float = $Sword.transform.basis_xform($Sword/CollisionShape2D.position).x
@onready var sword_reach: float = 25.0 + shape_x - body_x


func _ready() -> void:
	$CanvasLayer/Stage.add_stage(rewind_count + 1)
	Engine.time_scale = 1.0
	_apply_rewind_scaling()
	_print_stat()
	_efek_rewind()

	hp_changed.connect(health_bar.update_health)

	current_hp = max_hp
	current_sta = float(max_sta)

	$AnimatedSprite2D.flip_h = true
	_set_sword_side(-1)
	$AnimatedSprite2D.play("idle")

	player = get_parent().get_node_or_null("Player")

	$Sword/CollisionShape2D.set_deferred("disabled", true)
	if not $Sword.body_entered.is_connected(_on_sword_body_entered):
		$Sword.body_entered.connect(_on_sword_body_entered)

	hp_changed.emit(current_hp, max_hp)


func _apply_rewind_scaling() -> void:
	var n := float(mini(rewind_count, MAX_SCALING_REWINDS))

	max_hp = int(round(max_hp * (1.0 + hp_scale_per_rewind * n)))
	max_sta = int(round(max_sta * (1.0 + stamina_scale_per_rewind * n)))
	sword_damage_now = int(round(sword_damage * (1.0 + damage_scale_per_rewind * n)))
	charge_damage_now = int(round(charge_damage * (1.0 + damage_scale_per_rewind * n)))
	regen_rate = STAMINA_REGEN_RATE * (1.0 + stamina_scale_per_rewind * n)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_dead:
		velocity.x = 0
		move_and_slide()
		return

	_validate_player()
	_track_player_block()

	if stun_timer > 0.0:
		_process_stun(delta)
		return

	if knockback_timer > 0.0:
		knockback_timer -= delta
		velocity.x = move_toward(velocity.x, 0, 1500 * delta)
		move_and_slide()
		return

	_regen_stamina(delta)
	shoot_cd = maxf(shoot_cd - delta, 0.0)
	hit_cd = maxf(hit_cd - delta, 0.0)
	dash_cd = maxf(dash_cd - delta, 0.0)
	jump_cd = maxf(jump_cd - delta, 0.0)

	if charge_state != Charge.NONE:
		_process_charge(delta)
		return
	charge_cd = maxf(charge_cd - delta, 0.0)

	var direction := 0

	if _player_valid():
		var dist := global_position.distance_to(player.global_position)
		if dist < sight_range:
			if not is_attacking and not is_dashing:
				_face_player()
			if not _is_busy():
				direction = _decide(dist)

	# _decide bisa saja baru memulai charge
	if charge_state != Charge.NONE:
		velocity.x = 0
		gerak_terakhir = 0
		move_and_slide()
		return

	if is_dashing:
		velocity.x = dash_dir * DASH_SPEED
	elif is_blocking:
		velocity.x = 0 
		use_stamina(BLOCK_DRAIN_RATE * delta)
		block_timer -= delta
		if block_timer <= 0.0 or current_sta <= 0.0:
			is_blocking = false
			_log("selesai block | STA=%.0f" % current_sta)
	elif is_attacking:
		velocity.x = move_toward(velocity.x, 0, SPEED)
	else:
		if direction != 0:
			velocity.x = direction * SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)

	if direction != gerak_terakhir:
		gerak_terakhir = direction
		_log("berhenti" if direction == 0 else ("jalan kanan" if direction > 0 else "jalan kiri"))
	
	_update_animation(direction)

	if is_on_floor() and direction != 0 and not _is_busy():
		step_timer -= delta
		if step_timer <= 0.0:
			Sound.play_sfx("walk")
			step_timer = STEP_INTERVAL
	else:
		step_timer = 0.0

	move_and_slide()


func _decide(dist: float) -> int:
	
	if _bertumpuk() and current_sta >= DASH_STAMINA_COST:
		var menjauh := int(sign(global_position.x - player.global_position.x))
		if menjauh == 0:
			menjauh = -_facing()
		_log("bertumpuk, dash menjauh")
		_ai_dash(menjauh)
		return 0

	if _can_charge(dist):
		_start_charge()
		return 0

	if jump_cd <= 0.0 and _laser_incoming():
		_ai_jump()

	if player.get("is_attacking") == true and dist <= block_trigger_distance and rewind_count > 2:
		if _ai_block():
			return 0

	if dist < dash_distance and dash_cd <= 0.0 and current_sta >= DASH_STAMINA_COST:
		_ai_dash(_facing() * (1 if randf() < 0.5 else -1))
		return 0

	if dist < hit_distance:
		if hit_cd <= 0.0:
			_ai_hit()
		return 0

	if dist > shoot_distance:
		if shoot_cd <= 0.0:
			_ai_shoot()
		return 0

	if dist > advance_distance or advance_in_gap:
		return _dir_to_player()

	return 0


func _is_busy() -> bool:
	return is_attacking or is_dashing or is_blocking or charge_state != Charge.NONE


# ===== CHARGE DASH =====

func _can_charge(dist: float) -> bool:
	return (rewind_count >= charge_min_rewind
		and charge_cd <= 0.0
		and is_on_floor()
		and dist >= charge_min_distance
		and dist <= charge_max_distance
		and abs(player.global_position.y - global_position.y) <= charge_hit_height)


func _start_charge() -> void:
	charge_state = Charge.CHARGING
	charge_timer = 0.0
	charge_resolved = false
	velocity.x = 0
	_face_player()
	_set_dash_frame(CHARGE_FRAME)

	charge_ring = Line2D.new()
	charge_ring.closed = true
	charge_ring.position = $CollisionShape2D.position
	charge_ring.z_index = 5
	add_child(charge_ring)
	_update_ring(0.0)
	_log("mulai charge dash")
	if not tutorial_charge_sudah:
		_tampilkan_tutorial()


# Muncul sekali saja, game berhenti sampai player klik di mana saja
func _tampilkan_tutorial() -> void:
	tutorial_charge_sudah = true
	var mouse_lama := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var gelap := ColorRect.new()
	gelap.color = Color(0, 0, 0, 0.7)
	layer.add_child(gelap)
	gelap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var tengah := CenterContainer.new()
	tengah.mouse_filter = Control.MOUSE_FILTER_IGNORE  # klik tembus ke latar gelap
	layer.add_child(tengah)
	tengah.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var kotak := VBoxContainer.new()
	kotak.add_theme_constant_override("separation", 30)
	kotak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tengah.add_child(kotak)

	var font := preload("res://Assets/Font/BROKEN PIXELS.ttf")
	var teks := Label.new()
	teks.text = "Saat enemy melakukan charge attack,\nlakukan block pada waktu yang tepat"
	teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	teks.add_theme_font_override("font", font)
	teks.add_theme_font_size_override("font_size", 28)
	kotak.add_child(teks)

	var petunjuk := Label.new()
	petunjuk.text = "Klik di mana saja untuk lanjut"
	petunjuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	petunjuk.add_theme_font_override("font", font)
	petunjuk.add_theme_font_size_override("font_size", 18)
	petunjuk.modulate.a = 0.0
	kotak.add_child(petunjuk)

	# jeda sebentar supaya tidak tertutup karena player masih klik menyerang
	await get_tree().create_timer(0.8).timeout
	petunjuk.modulate.a = 0.7
	gelap.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			get_tree().paused = false
			Input.mouse_mode = mouse_lama
			layer.queue_free()
	)


func _process_charge(delta: float) -> void:
	match charge_state:
		Charge.CHARGING:
			velocity.x = 0
			_face_player()
			charge_timer += delta
			var progress := clampf(charge_timer / charge_time, 0.0, 1.0)
			_update_ring(progress)
			move_and_slide()
			if progress >= 1.0:
				_release_charge()

		Charge.DASHING:
			var before: Vector2 = $CollisionShape2D.global_position
			velocity.x = dash_dir * charge_dash_speed
			move_and_slide()
			var after: Vector2 = $CollisionShape2D.global_position
			charge_travelled += abs(after.x - before.x)
			charge_timer += delta

			_check_charge_hit(before, after)
			if charge_state != Charge.DASHING:
				return  # baru saja di-parry

			var batas_waktu := charge_target / charge_dash_speed + 0.1
			if charge_travelled >= charge_target or is_on_wall() or charge_timer >= batas_waktu:
				_finish_charge()

		Charge.FINISH:
			velocity.x = move_toward(velocity.x, 0, 4000 * delta)
			move_and_slide()
			charge_timer += delta
			if not $AnimatedSprite2D.is_playing() or charge_timer >= 1.0:
				_end_charge()


func _release_charge() -> void:
	_remove_ring()
	charge_state = Charge.DASHING
	charge_timer = 0.0
	charge_travelled = 0.0
	dash_dir = _facing()  # arah dikunci di sini

	var jarak := charge_min_distance
	if _player_valid():
		jarak = abs(player.global_position.x - global_position.x)
		add_collision_exception_with(player)  # tembus player
	charge_target = jarak + charge_overshoot

	_set_dash_frame(DASH_FRAME)
	Sound.play_sfx("dash")
	_log("charge dash! arah %d" % dash_dir)


# Cek seluruh area yang dilewati pada frame ini, jadi tidak "tembus" saat cepat
func _check_charge_hit(before: Vector2, after: Vector2) -> void:
	if charge_resolved or not _player_valid():
		return

	var target: Vector2 = player.global_position
	var shape := player.get_node_or_null("CollisionShape2D") as Node2D
	if shape:
		target = shape.global_position

	if target.x < minf(before.x, after.x) - charge_hit_width:
		return
	if target.x > maxf(before.x, after.x) + charge_hit_width:
		return
	if abs(target.y - after.y) > charge_hit_height:
		return

	charge_resolved = true
	if _is_perfect_block():
		_charge_parried()
		return

	if player.get("is_dashing") == true:
		_log("charge dash dihindari dengan dash")
		return

	_log("charge dash kena player")
	Sound.play_sfx("enemy_attack")
	# Block biasa (ditahan terlalu lama) tidak mempan terhadap skill ini
	var sedang_block: bool = player.get("is_blocking") == true
	if sedang_block:
		player.set("is_blocking", false)
	player.call("take_damage", charge_damage_now)
	if sedang_block and is_instance_valid(player):
		player.set("is_blocking", true)


func _track_player_block() -> void:
	if not _player_valid():
		return
	var blocking: bool = player.get("is_blocking") == true
	if blocking and not player_was_blocking:
		player_block_start_ms = Time.get_ticks_msec()
	player_was_blocking = blocking


func _is_perfect_block() -> bool:
	_track_player_block()  # ambil input block terbaru di frame ini
	if player.get("is_blocking") != true:
		return false
	var umur := Time.get_ticks_msec() - player_block_start_ms
	return umur <= int(perfect_block_window * 1000.0)


func _charge_parried() -> void:
	_log("charge dash di-perfect block!")
	var arah_mundur := float(-dash_dir)
	_end_charge()
	apply_knockback(arah_mundur, parry_knockback_force)
	_start_stun()
	Sound.play_sfx("blocked")
	_popup_teks("PERFECT!", Color.GOLD)
	_camera_shake(parry_shake_strength, 0.3)


func _finish_charge() -> void:
	charge_state = Charge.FINISH
	charge_timer = 0.0
	velocity.x = 0
	if _player_valid():
		remove_collision_exception_with(player)

	is_attacking = true
	attack_start_ms = Time.get_ticks_msec()
	$AnimatedSprite2D.play("attack")
	# Tebasan penutup hanya bisa melukai kalau dash-nya tadi tidak kena
	sword_has_hit = charge_resolved
	if not sword_has_hit:
		$Sword/CollisionShape2D.set_deferred("disabled", false)


func _end_charge() -> void:
	_remove_ring()
	charge_state = Charge.NONE
	charge_cd = charge_cooldown
	hit_cd = HIT_COOLDOWN
	is_attacking = false
	$Sword/CollisionShape2D.set_deferred("disabled", true)
	if _player_valid() and not is_dead:
		remove_collision_exception_with(player)


func _start_stun() -> void:
	stun_timer = stun_duration
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	sprite.play("idle")
	sprite.pause()
	sprite.frame = 0
	# denyut warna rewind dihentikan dulu supaya kuningnya tidak tercampur
	if aura_tween:
		aura_tween.pause()
	sprite.self_modulate = Color.WHITE
	sprite.modulate = stun_color
	_log("stun %.1f detik" % stun_duration)


func _process_stun(delta: float) -> void:
	stun_timer -= delta
	knockback_timer = maxf(knockback_timer - delta, 0.0)
	velocity.x = move_toward(velocity.x, 0, 1500 * delta)
	move_and_slide()
	if stun_timer <= 0.0:
		_end_stun()


func _end_stun() -> void:
	stun_timer = 0.0
	$AnimatedSprite2D.modulate = Color.WHITE
	if aura_tween:
		aura_tween.play()
	_log("stun selesai")


func _set_dash_frame(index: int) -> void:
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	var terakhir := sprite.sprite_frames.get_frame_count("dash") - 1
	sprite.play("dash")
	sprite.pause()
	sprite.frame = mini(index, terakhir)


func _update_ring(progress: float) -> void:
	if not is_instance_valid(charge_ring):
		return
	var radius := lerpf(ring_start_radius, ring_end_radius, progress)
	var titik := PackedVector2Array()
	for i in 48:
		titik.append(Vector2.RIGHT.rotated(TAU * i / 48.0) * radius)
	charge_ring.points = titik
	charge_ring.width = lerpf(1.5, 3.0, progress)
	# putih -> merah = makin dekat dash
	charge_ring.default_color = Color.WHITE.lerp(Color(1.0, 0.15, 0.15), progress)


func _remove_ring() -> void:
	if is_instance_valid(charge_ring):
		charge_ring.queue_free()
	charge_ring = null


func _camera_shake(kekuatan: float, durasi: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	# Kalau kameramu sudah punya sistem trauma sendiri, itu yang dipakai
	if cam.has_method("add_trauma"):
		cam.call("add_trauma", 0.4)
		return
	var asal := cam.offset
	var tween := cam.create_tween()
	tween.tween_method(func(trauma: float):
		var geser := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		cam.offset = asal + geser * kekuatan * trauma * trauma
	, 1.0, 0.0, durasi)
	tween.tween_callback(func(): cam.offset = asal)


# ===== AKHIR CHARGE DASH =====

func _validate_player() -> void:
	if player != null and not is_instance_valid(player):
		player = null
	if player == null:
		player = get_parent().get_node_or_null("Player")


func _player_valid() -> bool:
	return player != null and is_instance_valid(player)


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


func _log(pesan: String) -> void:
	print("[%.2f] [MUSUH] %s" % [Time.get_ticks_msec() / 1000.0, pesan])


func _print_stat() -> void:
	print("===== STAT MUSUH | stage %d (rewind %d) =====" % [rewind_count + 1, rewind_count])
	print("HP           : %d" % max_hp)
	print("Stamina      : %d" % max_sta)
	print("Regen stamina: %.1f /detik" % regen_rate)
	print("Damage pedang: %d" % sword_damage_now)
	if rewind_count >= charge_min_rewind:
		print("Charge dash  : %d damage" % charge_damage_now)
	if rewind_count > MAX_SCALING_REWINDS:
		print("(scaling mentok di rewind %d)" % MAX_SCALING_REWINDS)
	print("=============================================")


func _set_sword_side(dir: int) -> void:
	$Sword.position.x = body_x + dir * sword_reach - shape_x


func _face(dir: int) -> void:
	if dir == 0:
		return
	$AnimatedSprite2D.flip_h = dir < 0
	_set_sword_side(signi(dir))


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


func _laser_incoming() -> bool:
	for n in get_parent().get_children():
		if not (n is Node2D):
			continue
		if n.scene_file_path != PLAYER_LASER_SCENE.resource_path:
			continue
		var d = n.get("direction")
		if typeof(d) != TYPE_VECTOR2:
			continue
		var rel: float = global_position.x - n.global_position.x
		if d.x * rel <= 0.0:
			continue
		if abs(rel) > laser_dodge_distance or abs(n.global_position.y - global_position.y) > 140.0:
			continue
		return true
	return false


func _ai_jump() -> void:
	if not is_on_floor() or is_blocking:
		return
	Sound.play_sfx("jump")
	velocity.y = JUMP_VELOCITY
	jump_cd = JUMP_COOLDOWN
	_log("lompat")


func _ai_hit() -> void:
	if not is_on_floor() or _is_busy():
		return
	is_attacking = true
	attack_start_ms = Time.get_ticks_msec()
	hit_cd = HIT_COOLDOWN
	sword_has_hit = false
	$Sword/CollisionShape2D.set_deferred("disabled", false)
	_log("serang pedang")
	$AnimatedSprite2D.play("attack")
	await get_tree().create_timer(MISS_CHECK_DELAY).timeout
	if not sword_has_hit:
		_log("serangan meleset")
		Sound.play_sfx("enemy_miss")
	await $AnimatedSprite2D.animation_finished
	$Sword/CollisionShape2D.set_deferred("disabled", true)
	is_attacking = false


func _ai_shoot() -> void:
	if not is_on_floor() or _is_busy():
		return
	is_attacking = true
	shoot_cd = SHOOT_COOLDOWN
	_face_player()
	$AnimatedSprite2D.play("range")
	
	await get_tree().create_timer(0.2).timeout
	if is_dead:
		return
	var laser = LASER_SCENE.instantiate()
	var dir = _facing()
	laser.direction = Vector2(dir, 0)
	laser.global_position = self.global_position + Vector2(dir * 40, 38)
	laser.set_meta("shooter", self)  # supaya laser tahu siapa penembaknya
	laser.add_to_group("laser_musuh")
	get_parent().add_child(laser)
	Sound.play_sfx("laser")
	_log("tembak laser arah %d" % dir)

	await $AnimatedSprite2D.animation_finished
	is_attacking = false


func _ai_block() -> bool:
	if not is_on_floor() or _is_busy() or current_sta < BLOCK_DRAIN_RATE:
		return false
	is_blocking = true
	block_timer = BLOCK_DURASI
	_log("mulai block | STA=%.0f" % current_sta)
	velocity.x = 0
	$AnimatedSprite2D.play("block")
	return true


func _ai_dash(dir: int) -> void:
	if _is_busy() or current_sta < DASH_STAMINA_COST:
		return
	use_stamina(DASH_STAMINA_COST)
	dash_cd = DASH_COOLDOWN
	dash_dir = dir
	is_dashing = true
	last_dash_ms = Time.get_ticks_msec()
	Sound.play_sfx("dash")
	_log("dash arah %d | STA=%.0f" % [dir, current_sta])
	$AnimatedSprite2D.play("dash")
	add_collision_exception_with(player)
	await get_tree().create_timer(DASH_DURASI).timeout
	if is_instance_valid(player):
		remove_collision_exception_with(player)
	is_dashing = false
	if is_instance_valid(player) and not is_dead:
		remove_collision_exception_with(player)


func apply_knockback(dir: float, force: float) -> void:
	# Selama charge dash boss tidak bisa diganggu (kecuali perfect block)
	if charge_state != Charge.NONE:
		return
	velocity.x = dir * force
	velocity.y = -150.0
	knockback_timer = 0.25
	_log("kena knockback")


func on_parried() -> void:
	_log("serangan kena parry")
	parry_immune_until_ms = Time.get_ticks_msec() + 600
	sword_has_hit = true
	$Sword/CollisionShape2D.set_deferred("disabled", true)


func _on_sword_body_entered(body: Node2D) -> void:
	if is_dead or body == self or sword_has_hit:
		return
	if Parry.try_parry(self, body):
		_log("parry vs %s" % body.name)
		sword_has_hit = true
		return
	if body.has_method("take_damage"):
		sword_has_hit = true
		_log("pedang kena %s%s" % [body.name, " (diblok)" if body.get("is_blocking") == true else ""])
		if body.get("is_blocking") == true:
			Sound.play_sfx("blocked")
		else:
			Sound.play_sfx("enemy_attack")
		Parry.deal_damage(body, sword_damage_now, self)


func use_stamina(amount: float) -> void:
	current_sta -= amount
	current_sta = clamp(current_sta, 0.0, float(max_sta))
	stamina_regen_timer = STAMINA_REGEN_DELAY

func _popup_teks(teks: String, warna: Color) -> void:
	var label := Label.new()
	label.text = teks
	label.add_theme_font_override("font", preload("res://Assets/Font/BROKEN PIXELS.ttf"))
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", warna)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 30
	label.position = position + Vector2(-60, -30)  # di atas kepala
	label.size = Vector2(120, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_parent().add_child(label)

	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 50, 0.6)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(label.queue_free)

func take_damage(amount: int) -> void:
	if is_dead:
		return

	if Time.get_ticks_msec() < parry_immune_until_ms:
		_log("damage %d diabaikan (kebal parry)" % amount)
		return

	if is_blocking:
		_log("damage %d diblok" % amount)
		_popup_teks("BLOCKED", Color.WHITE)
		return

	current_hp -= amount
	current_hp = clamp(current_hp, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)

	_log("kena damage %d | HP=%d/%d" % [amount, current_hp, max_hp])
	if current_hp <= 0:
		mati()
		return
	Sound.play_sfx("enemy_damage")
	$AnimatedSprite2D.modulate = Color.RED
	await get_tree().create_timer(0.1).timeout
	$AnimatedSprite2D.modulate = stun_color if stun_timer > 0.0 and not is_dead else Color.WHITE

func _bertumpuk() -> bool:
	if not _player_valid():
		return false
	var hasil := KinematicCollision2D.new()
	for arah in [Vector2.UP, Vector2.DOWN]:
		if test_move(global_transform, arah * 6.0, hasil) and hasil.get_collider() == player:
			return true
	return false
	
func _efek_rewind() -> void:
	var warna: Color
	var jumlah: int
	jumlah = rewind_count * 5
	if rewind_count >= 9:
		warna = Color(1.0, 0.85, 0.2)
	elif rewind_count >= 6:
		warna = Color(0.7, 0.25, 1.0)
	elif rewind_count >= 3:
		warna = Color(0.25, 0.6, 1.0)
	elif rewind_count >= 1:
		warna = Color.WHEAT
	else:
		return

	# warna badan berdenyut
	var sprite := $AnimatedSprite2D
	var terang := Color.WHITE.lerp(warna, 0.6) * 1.3
	terang.a = 1.0
	aura_tween = create_tween().set_loops()
	aura_tween.tween_property(sprite, "self_modulate", terang, 0.6)
	aura_tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.6)

	# partikel aura di belakang badan
	var aura := CPUParticles2D.new()
	aura.name = "Aura"
	aura.position = $CollisionShape2D.position
	aura.amount = jumlah
	aura.lifetime = 0.8
	aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	aura.emission_sphere_radius = 40.0
	aura.direction = Vector2.UP
	aura.spread = 25.0
	aura.gravity = Vector2(0, -150)
	aura.initial_velocity_min = 20.0
	aura.initial_velocity_max = 60.0
	aura.scale_amount_min = 3.0
	aura.scale_amount_max = 7.0
	aura.color = warna
	add_child(aura)
	move_child(aura, 0)  # digambar di belakang sprite

func mati() -> void:
	if is_dead:
		return
	is_dead = true
	FT.kunci_pause()
	get_tree().call_group("laser_musuh", "queue_free")
	
	if charge_state != Charge.NONE:
		_end_charge()
	stun_timer = 0.0
	is_attacking = false
	is_dashing = false
	is_blocking = false
	velocity = Vector2.ZERO
	
	var aura := get_node_or_null("Aura") as CPUParticles2D
	if aura:
		aura.emitting = false
		
	set_deferred("collision_layer", 0)  # mayat tidak bisa ditabrak atau kena serang
	if _player_valid():
		add_collision_exception_with(player)  # tidak nyangkut di atas player
	$AnimatedSprite2D.modulate = Color.RED
	await get_tree().create_timer(0.1).timeout
	$AnimatedSprite2D.modulate = Color.WHITE
	$AnimatedSprite2D.play("death")
	while not is_on_floor():
		await get_tree().physics_frame
	Sound.play_sfx("enemy_death")
	
	if rewind_count <= MAX_SCALING_REWINDS:
		rewind_count += 1
	_log("mati | rewind sekarang %d" % rewind_count)

	await get_tree().create_timer(2.0).timeout
	# hide()  # aktifkan kalau mau boss hilang setelah 3 detik
	if rewind_count < 10:
		FT.change_scene("res://Scenes/cutscene.tscn", 3)
	elif rewind_count >= MAX_SCALING_REWINDS:
		FD.change_scene("res://Scenes/wincutscene.tscn")
	else:
		FT.change_scene("res://Scenes/cutscene2.tscn", 3)
