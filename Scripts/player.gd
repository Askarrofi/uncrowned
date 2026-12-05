extends CharacterBody2D

signal hp_changed(current_hp, max_hp)
signal sta_changed(current_sta, max_sta)

const SPEED = 500.0
const JUMP_VELOCITY = -500.0
const ATTACK_COOLDOWN := 0.2
const RANGE_COOLDOWN := 0.5
const STEP_INTERVAL := 0.35
const MISS_CHECK_DELAY := 0.15
const DASH_STAMINA_COST = 40.0
const BLOCK_DRAIN_RATE = 20.0
const STAMINA_REGEN_RATE = 50.0
const STAMINA_REGEN_DELAY = 1.0
const DASH_SPEED = 1000.0
const DASH_DURASI = 0.15
const LASER_SCENE = preload("res://Scenes/player_laser.tscn")

var is_attacking = false
var is_dashing = false
var attack_cooldown := 0.0
var range_cooldown := 0.0
var attack_start_ms := 0
var knockback_timer := 0.0
var parry_immune_until_ms := 0
var attack_hit := false
var step_timer := 0.0
var is_blocking = false
var stamina_regen_timer: float = 0.0

@export var health_bar: TextureProgressBar
@export var stamina_bar: TextureProgressBar
@export var max_hp: int = 100000
@export var max_sta: int = 100
var current_hp: int
var current_sta: float

func _ready():
	Engine.time_scale = 1.0
	hp_changed.connect(health_bar.update_health)
	sta_changed.connect(stamina_bar.update_stamina)
	current_hp = max_hp
	current_sta = float(max_sta)
	hp_changed.emit(current_hp, max_hp)
	sta_changed.emit(current_sta, max_sta)
	$AnimatedSprite2D.play("idle")
	$AnimatedSprite2D.flip_h = true

func _physics_process(delta: float) -> void:
	if attack_cooldown > 0.0:
		attack_cooldown -= delta
	if range_cooldown > 0.0:
		range_cooldown -= delta

	if not is_dashing and not is_blocking:
		if stamina_regen_timer > 0:
			stamina_regen_timer -= delta
		elif current_sta < max_sta:
			current_sta += STAMINA_REGEN_RATE * delta
			current_sta = clamp(current_sta, 0.0, float(max_sta))
			sta_changed.emit(current_sta, max_sta)

	if not is_on_floor():
		velocity += get_gravity() * delta

	if knockback_timer > 0.0:
		knockback_timer -= delta
		velocity.x = move_toward(velocity.x, 0, 1500 * delta)
		move_and_slide()
		return

	if Input.is_action_just_pressed("dash") and not is_dashing and not is_attacking and not is_blocking:
		if current_sta >= DASH_STAMINA_COST:
			use_stamina(DASH_STAMINA_COST)
			is_dashing = true
			Sound.play_sfx("dash")
			$AnimatedSprite2D.play("dash")
			var enemies = _get_enemies()
			for e in enemies:
				add_collision_exception_with(e)
			await get_tree().create_timer(DASH_DURASI).timeout
			for e in enemies:
				if is_instance_valid(e):
					remove_collision_exception_with(e)
			is_dashing = false

	if Input.is_action_just_pressed("up") and is_on_floor() and not is_blocking:
		Sound.play_sfx("jump")
		velocity.y = JUMP_VELOCITY

	if Input.is_action_just_pressed("ui_down") and not is_on_floor():
		velocity.y = 0

	var direction := Input.get_axis("ui_left", "ui_right")

	if direction > 0:
		$AnimatedSprite2D.flip_h = false
		$Sword.position.x = 25
	elif direction < 0:
		$AnimatedSprite2D.flip_h = true
		$Sword.position.x = -175

	if Input.is_action_just_pressed("left_click") and is_on_floor() and not is_attacking and not is_blocking and attack_cooldown <= 0.0:
		is_attacking = true
		attack_hit = false
		attack_start_ms = Time.get_ticks_msec()
		$Sword/CollisionShape2D.disabled = false
		$AnimatedSprite2D.play("attack")
		await get_tree().create_timer(MISS_CHECK_DELAY).timeout
		if not attack_hit:
			Sound.play_sfx("player_miss")
		await $AnimatedSprite2D.animation_finished
		$Sword/CollisionShape2D.disabled = true
		is_attacking = false
		attack_cooldown = ATTACK_COOLDOWN

	if Input.is_action_pressed("right_click") and is_on_floor() and not is_attacking and not is_dashing:
		if current_sta > 0:
			is_blocking = true
			velocity.x = 0
			$AnimatedSprite2D.play("block")
			use_stamina(BLOCK_DRAIN_RATE * delta)
		else:
			is_blocking = false
	else:
		is_blocking = false

	if Input.is_action_just_pressed("Fire") and is_on_floor() and not is_attacking and not is_blocking and range_cooldown <= 0.0:
		is_attacking = true
		$AnimatedSprite2D.play("attack")

		var laser = LASER_SCENE.instantiate()
		var dir = -1 if $AnimatedSprite2D.flip_h else 1
		laser.direction = Vector2(dir, 0)
		laser.global_position = self.global_position + Vector2(dir * 70, 50)
		Sound.play_sfx("laser")

		get_parent().add_child(laser)
		await $AnimatedSprite2D.animation_finished
		is_attacking = false
		range_cooldown = RANGE_COOLDOWN

	if not is_attacking and not is_blocking:
		if not is_on_floor():
			$AnimatedSprite2D.play("jump")
		else:
			if direction != 0:
				$AnimatedSprite2D.play("run")
			else:
				$AnimatedSprite2D.play("idle")

	if is_dashing:
		var arah_hadap = -1 if $AnimatedSprite2D.flip_h else 1
		velocity.x = arah_hadap * DASH_SPEED
	else:
		if direction and not is_blocking:
			velocity.x = direction * SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)

	if is_on_floor() and direction != 0 and not is_attacking and not is_blocking and not is_dashing:
		step_timer -= delta
		if step_timer <= 0.0:
			Sound.play_sfx("walk")
			step_timer = STEP_INTERVAL
	else:
		step_timer = 0.0

	move_and_slide()

func _get_enemies() -> Array:
	var result: Array = []
	for n in get_parent().find_children("*", "CharacterBody2D", true, false):
		if n != self and n.has_method("mati"):
			result.append(n)
	return result

func apply_knockback(dir: float, force: float) -> void:
	velocity.x = dir * force
	velocity.y = -150.0
	knockback_timer = 0.25

func on_parried() -> void:
	attack_hit = true
	parry_immune_until_ms = Time.get_ticks_msec() + 600
	$Sword/CollisionShape2D.set_deferred("disabled", true)

func _on_sword_body_entered(body: Node2D) -> void:
	if attack_hit:
		return
	if Parry.try_parry(self, body):
		attack_hit = true
		return
	if body.has_method("take_damage"):
		attack_hit = true
		if body.get("is_blocking") == true:
			Sound.play_sfx("blocked")
		else:
			Sound.play_sfx("player_attack")
		Parry.deal_damage(body, 50, self)

func take_damage(amount: int):
	if Time.get_ticks_msec() < parry_immune_until_ms:
		return
	if is_blocking:
		return

	current_hp -= amount
	current_hp = clamp(current_hp, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)

	$AnimatedSprite2D.modulate = Color.RED
	await get_tree().create_timer(0.1).timeout
	$AnimatedSprite2D.modulate = Color.WHITE

	if current_hp <= 0:
		die()

func use_stamina(amount: float):
	current_sta -= amount
	current_sta = clamp(current_sta, 0.0, float(max_sta))
	sta_changed.emit(current_sta, max_sta)
	stamina_regen_timer = STAMINA_REGEN_DELAY

func die():
	print("Player telah mati!")
	queue_free()
	FD.change_scene("res://Scenes/death.tscn")
