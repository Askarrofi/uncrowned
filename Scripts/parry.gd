extends Node

const PARRY_WINDOW_MS := 100
const HIT_GRACE := PARRY_WINDOW_MS / 1000.0
const HITSTOP_SCALE := 0.05
const HITSTOP_DURATION := 0.12
const ZOOM_AMOUNT := 1.15
const KNOCKBACK_FORCE := 700.0

const EXPLODE = preload("res://Scenes/spark.tscn")
const IMPACT_DURATION := 0.08
const IMPACT_THRESHOLD := 0.45
const IMPACT_LAYER := 1
const IMPACT_SHADER = """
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
"""

var lock_until_ms := 0
var impact_rect: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = IMPACT_LAYER
	add_child(layer)

	var shader := Shader.new()
	shader.code = IMPACT_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader

	impact_rect = ColorRect.new()
	impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	impact_rect.material = mat
	impact_rect.visible = false
	layer.add_child(impact_rect)


func try_parry(a: Node, b: Node) -> bool:
	var now := Time.get_ticks_msec()

	var stun_a = a.get("stun_timer")
	var stun_b = b.get("stun_timer")
	if (stun_a != null and stun_a > 0.0) or (stun_b != null and stun_b > 0.0):
		return false

	if now < lock_until_ms:
		return true

	if a.get("is_attacking") != true:
		return false

	if b.get("is_blocking") == true:
		lock_until_ms = now + 600
		_do_parry(a, b)
		return true

	if b.get("is_attacking") == true:
		if b.get("sword_has_hit") == true or b.get("attack_hit") == true:
			return true
		var ta = a.get("attack_start_ms")
		var tb = b.get("attack_start_ms")
		if ta == null or tb == null:
			return false
		if abs(ta - tb) <= PARRY_WINDOW_MS and _menghadap(a, b) and _menghadap(b, a):
			lock_until_ms = now + 600
			_do_parry(a, b)
			return true
		return ta > tb

	return false

func deal_damage(target: Node, amount: int, attacker: Node) -> void:
	var kena_ms := Time.get_ticks_msec()
	var lagi_dash: bool = target.get("is_dashing") == true
	await get_tree().create_timer(HIT_GRACE, true, false, true).timeout
	if not is_instance_valid(target):
		return
	if _sudah_mati(attacker):
		return
	var dash_ms = target.get("last_dash_ms")
	if lagi_dash or (dash_ms != null and dash_ms >= kena_ms):
		print("[PARRY] damage %d dihindari dengan dash (%s)" % [amount, target.name])
		return
	var imm = target.get("parry_immune_until_ms")
	if imm != null and Time.get_ticks_msec() < imm:
		return
	if target.get("is_blocking") == true:
		return
	target.take_damage(amount)
	Sound.play_sfx("hit")


func _sudah_mati(n) -> bool:
	if not is_instance_valid(n):
		return true
	if n.get("is_dead") == true:
		return true
	var hp = n.get("current_hp")
	return hp != null and hp <= 0


func _menghadap(dari: Node, ke: Node) -> bool:
	var sprite := dari.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		return true
	var selisih := _pusat(ke).x - _pusat(dari).x
	if absf(selisih) < 10.0:
		return true
	return (selisih < 0.0) == sprite.flip_h


func _pusat(n: Node) -> Vector2:
	var col := n.get_node_or_null("CollisionShape2D") as Node2D
	return col.global_position if col else (n as Node2D).global_position


func _do_parry(a: Node, b: Node) -> void:
	var dir_a: float = sign(a.global_position.x - b.global_position.x)
	if dir_a == 0:
		var spr_a = a.get_node_or_null("AnimatedSprite2D")
		dir_a = 1.0 if (spr_a and spr_a.flip_h) else -1.0
	if a.has_method("apply_knockback"):
		a.apply_knockback(dir_a, KNOCKBACK_FORCE)
	if b.has_method("apply_knockback"):
		b.apply_knockback(-dir_a, KNOCKBACK_FORCE)

	if a.has_method("on_parried"):
		a.on_parried()
	if b.has_method("on_parried"):
		b.on_parried()

	var fx := EXPLODE.instantiate()
	get_tree().current_scene.add_child(fx)
	if fx is Node2D:
		fx.global_position = _sword_contact_point(a, b)
		fx.z_index = 20
	if fx is GPUParticles2D or fx is CPUParticles2D:
		fx.restart()
		fx.emitting = true
	elif fx is AnimatedSprite2D:
		fx.play()
	get_tree().create_timer(1.5, true, false, true).timeout.connect(fx.queue_free)

	var cam := get_viewport().get_camera_2d()
	if cam:
		var base := cam.zoom
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_property(cam, "zoom", base * ZOOM_AMOUNT, 0.08)
		tw.tween_property(cam, "zoom", base, 0.3).set_trans(Tween.TRANS_QUAD)
		if cam.has_method("add_trauma"):
			cam.add_trauma(0.4)

	Sound.play_sfx("parry")

	var mat := impact_rect.material as ShaderMaterial
	mat.set_shader_parameter("threshold", IMPACT_THRESHOLD)
	impact_rect.visible = true
	for inv in [true, false]:
		mat.set_shader_parameter("invert", inv)
		await get_tree().create_timer(IMPACT_DURATION / 2.0, true, false, true).timeout
	impact_rect.visible = false

	Engine.time_scale = HITSTOP_SCALE
	await get_tree().create_timer(HITSTOP_DURATION, true, false, true).timeout
	Engine.time_scale = 1.0


func _sword_contact_point(a: Node, b: Node) -> Vector2:
	var sa = a.get_node_or_null("Sword/CollisionShape2D")
	var sb = b.get_node_or_null("Sword/CollisionShape2D")
	if sa != null and sb != null:
		return (sa.global_position + sb.global_position) / 2.0
	return (a.global_position + b.global_position) / 2.0
