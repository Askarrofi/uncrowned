extends Area2D

var speed = 1000.0
var direction = Vector2.ZERO

@export var explode_scene: PackedScene
@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	await get_tree().create_timer(2.0, false).timeout
	queue_free()

func _process(delta: float) -> void:
	if direction.x != 0:
		anim.flip_h = direction.x < 0
	position += direction * speed * delta

func explode() -> void:
	if explode_scene != null:
		var explosion = explode_scene.instantiate()
		explosion.direction = direction  # kirim arah, sebelum add_child
		explosion.global_position = global_position
		get_tree().current_scene.add_child(explosion)
	queue_free()

func _on_body_entered(body: Node2D) -> void:
	if has_meta("shooter") and body == get_meta("shooter"):
		return  # tembus penembaknya sendiri
	if body.has_method("take_damage"):
		body.take_damage(10)
	explode()
