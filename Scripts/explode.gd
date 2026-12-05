extends AnimatedSprite2D

func _ready():
	Sound.play_sfx("splash")

func _on_animation_finished():
	queue_free()
