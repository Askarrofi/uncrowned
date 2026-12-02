extends AnimatedSprite2D

@export var glow_awal := 8.0
@export var glow_akhir := 1.0
var _anim_done := false
var _audio_done := false

func _ready():
	#Sound.play_sfx("splash")
	material = material.duplicate()

	var durasi := sprite_frames.get_frame_count("default") / (sprite_frames.get_animation_speed("default") * speed_scale)

	animation_finished.connect(queue_free)
	play("default")
	
	create_tween().tween_property(
		material, "shader_parameter/glow_strength", glow_akhir, durasi
	).from(glow_awal).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
func _on_animation_finished():
	_anim_done = true
	hide()
	_try_free()

func _on_splash_finished():
	_audio_done = true
	_try_free()

func _try_free():
	if _anim_done and _audio_done:
		queue_free()
