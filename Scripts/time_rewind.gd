extends AnimatedSprite2D

const DURASI := 4      # lama muter (detik)
const PUTARAN := 12       # berapa kali animasi diulang
const FRAME_JAM_12 := 0  # nomor frame saat jarum pas di angka 12

func _ready() -> void:
	stop()
	var jumlah := sprite_frames.get_frame_count(animation)
	var total := PUTARAN * jumlah + FRAME_JAM_12

	var tween := create_tween()
	tween.tween_method(
		func(v: float): frame = int(v) % jumlah,
		0.0, float(total), DURASI
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
