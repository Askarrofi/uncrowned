extends AnimatedSprite2D

func _ready():
	material = material.duplicate()

	var durasi := sprite_frames.get_frame_count("default") / (sprite_frames.get_animation_speed("default") * speed_scale)

	create_tween().tween_property(
		material, "shader_parameter/glow_strength", 1.0, durasi
	).from(8.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_animation_finished():
	hide()
	queue_free()
