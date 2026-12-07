extends CharacterBody2D

signal hp_changed(current_hp, max_hp)

static var rewind_count: int = 0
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

@export_group("Scaling per Rewind")
@export var hp_scale_per_rewind: float = 0.25
@export var damage_scale_per_rewind: float = 0.15
@export var stamina_scale_per_rewind: float = 0.20

var current_hp: int
var current_sta: float
var sword_damage_now: int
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

const LASER_SCENE = preload("res://Scenes/enemy_laser.tscn")
const PLAYER_LASER_SCENE = preload("res://Scenes/player_laser.tscn")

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
	regen_rate = STAMINA_REGEN_RATE * (1.0 + stamina_scale_per_rewind * n)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_dead:
		velocity.x = 0
		move_and_slide()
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

	var direction := 0
	_validate_player()

	if _player_valid():
		var dist := global_position.distance_to(player.global_position)
		if dist < sight_range:
			if not is_attacking and not is_dashing:
				_face_player()
			if not _is_busy():
				direction = _decide(dist)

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
	return is_attacking or is_dashing or is_blocking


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
	$AnimatedSprite2D.modulate = Color.WHITE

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
	if rewind_count >= 9:
		warna = Color(1.0, 0.85, 0.2)
		jumlah = 80
	elif rewind_count >= 6:
		warna = Color(0.7, 0.25, 1.0)
		jumlah = 50
	elif rewind_count >= 3:
		warna = Color(0.25, 0.6, 1.0)
		jumlah = 25
	elif rewind_count >= 1:
		warna = Color.WHEAT
		jumlah = 10
	else:
		return

	# warna badan berdenyut
	var sprite := $AnimatedSprite2D
	var terang := Color.WHITE.lerp(warna, 0.6) * 1.3
	terang.a = 1.0
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "self_modulate", terang, 0.6)
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.6)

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
