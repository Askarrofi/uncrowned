extends Node2D

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

@export var frame_langkah: Array[int] = [0, 5]  # frame saat kaki menapak
@export var suara_langkah := "walk"

func _ready() -> void:
	anim.frame_changed.connect(_on_frame_changed)

func start_anim(animation: String, speed: float = 1.0):
	anim.speed_scale = speed
	anim.play(animation)

func stop_anim():
	anim.stop()

func anim_flip(value: bool = true):
	anim.flip_h = value

func sfx(nama: String):
	Sound.play_sfx(nama)
	
func _on_frame_changed() -> void:
	if anim.animation == "run" and anim.frame in frame_langkah:
		Sound.play_sfx(suara_langkah)

# Tampilkan 1 frame tertentu dan diam di situ.
func tampil_frame(nama: String, nomor: int) -> void:
	if not anim.sprite_frames.has_animation(nama):
		push_warning("tampil_frame: animasi '%s' tidak ada" % nama)
		return
	var jumlah := anim.sprite_frames.get_frame_count(nama)
	if nomor < 0 or nomor >= jumlah:
		push_warning("tampil_frame: frame %d di luar batas (0-%d)" % [nomor, jumlah - 1])
		return
	anim.play(nama)
	anim.pause()                          # hentikan, jangan lanjut jalan
	anim.set_frame_and_progress(nomor, 0.0)


# Ambil gambar (Texture2D) dari 1 frame, tanpa mengubah tampilan.
func ambil_frame(nama: String, nomor: int) -> Texture2D:
	if not anim.sprite_frames.has_animation(nama):
		return null
	return anim.sprite_frames.get_frame_texture(nama, nomor)
