extends Sprite2D


func _ready() -> void:
	fade_in(1)
	
func fade_in(duration := 0.5):
	modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, duration)
