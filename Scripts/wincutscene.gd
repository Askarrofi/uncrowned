extends Node2D
 
const enemy = preload("res://Scripts/enemy.gd")
const Dialog1 = preload("res://Dialogue/win.dialogue")

# Isi di Inspector: drag node Hero, Robot, dan Camera2D dari panel Scene.
@onready var hero: Node2D = $Enemyactor
@onready var robot: Node2D = $Playeractor
@onready var kamera: Camera2D = $Camera2D
@export var kamera_y := 523.0

var rewind: int:
	get:
		return enemy.rewind_count

func _ready() -> void:
	while FT.is_busy():
		await get_tree().process_frame
	await _dialog(Dialog1)

	FD.change_scene("res://Scenes/win.tscn")
	
 

func _dialog(resource: DialogueResource, judul := "start") -> void:
	DialogueManager.show_dialogue_balloon(resource, judul, [self])
	await DialogueManager.dialogue_ended


# ===== dipanggil dari file dialog (do ...) =====

func fokus_kamera(target: Node2D, durasi: float = 0.8) -> void:
	if kamera == null or target == null:
		push_warning("fokus_kamera: kamera atau target belum diisi")
		return
	var tujuan := Vector2(target.global_position.x, kamera_y)
	var tween := create_tween()
	tween.tween_property(kamera, "global_position", tujuan, durasi) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

func goyang_kamera(kekuatan: float = 0.5) -> void:
	if kamera != null and kamera.has_method("add_trauma"):
		kamera.add_trauma(kekuatan)
		Sound.play_sfx("parry")  # ganti dengan suara yang cocok, atau hapus baris ini


# do animasi(robot, "attack")  /  do animasi(hero, "run", 1.5)
func animasi(target: Node2D, nama: String, kecepatan: float = 1.0) -> void:
	if target == null or not target.has_method("start_anim"):
		push_warning("animasi: target kosong atau bukan actor")
		return
	target.start_anim(nama, kecepatan)


# do balik(robot)  = hadap kiri (flip nyala)  /  do balik(robot, false) = normal
func balik(target: Node2D, nilai: bool = true) -> void:
	if target == null or not target.has_method("anim_flip"):
		push_warning("balik: target kosong atau bukan actor")
		return
	target.anim_flip(nilai)

# do frame(hero, "attack", 2)
func frame(target: Node2D, nama: String, nomor: int) -> void:
	if target == null or not target.has_method("tampil_frame"):
		push_warning("frame: target kosong atau bukan actor")
		return
	target.tampil_frame(nama, nomor)
