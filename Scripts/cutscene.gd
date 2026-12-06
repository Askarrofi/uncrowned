extends Node2D
 
const enemy = preload("res://Scripts/enemy.gd")
const Dialog1 = preload("res://Dialogue/instance1.dialogue")

# Isi di Inspector: drag node Hero, Robot, dan Camera2D dari panel Scene.
@onready var hero: Node2D = $Enemyactor
@onready var robot: Node2D = $Playeractor
@onready var kamera: Camera2D = $Camera2D
@export var kamera_y := 523.0
@export var zoom_akhir := Vector2(1.02, 1.02)
@export var posisi_akhir := Vector2(576.0, 324.0)

var rewind: int:
	get:
		return enemy.rewind_count

func _ready() -> void:
	$AnimationPlayer.play("cutscene")
	await $AnimationPlayer.animation_finished
	
	while FT.is_busy():
		await get_tree().process_frame


	await _dialog(Dialog1)
	await zoom_keluar()          
	
	SM.change_scene("res://Scenes/arena.tscn")
	
 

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

func zoom_keluar(zoom_tujuan: Vector2 = zoom_akhir, posisi_tujuan: Vector2 = posisi_akhir, durasi: float = 1.0) -> void:
	if kamera == null:
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(kamera, "zoom", zoom_tujuan, durasi) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(kamera, "global_position", posisi_tujuan, durasi) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
