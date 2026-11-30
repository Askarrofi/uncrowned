extends Label

@export var min_alpha := 0.2
@export var duration := 0.8

func _ready():
	var tween = create_tween().set_loops()
	tween.tween_property(self, "modulate:a", min_alpha, duration)
	tween.tween_property(self, "modulate:a", 1.0, duration)
