extends AnimatedSprite2D

var direction := Vector2.ZERO

func _ready() -> void:
	Sound.play_sfx("splash")
	if direction.x != 0:
		flip_h = direction.x < 0
	if not animation_finished.is_connected(_on_animation_finished):
		animation_finished.connect(_on_animation_finished)
	play()

func _on_animation_finished() -> void:
	queue_free()
