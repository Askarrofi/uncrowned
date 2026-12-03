extends CanvasLayer

var rect: ColorRect
var changing := false
var rewind: Node
const time_rewind = preload("res://Scenes/time_rewind.tscn")
var time_music = load("res://Sounds/time-accelerate.mp3")


func _ready() -> void:
	layer = 100   # selalu di atas semua UI
	rect = ColorRect.new()
	rect.color = Color.BLACK
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.0
	
	rewind = time_rewind.instantiate()
	rect.add_child(rewind)
	add_child(rect)
	Sound.play_music(time_music)
	
func is_busy() -> bool:
	return changing

func change_scene(path: String, duration: float = 0.5) -> void:
	if changing:
		return
	changing = true
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().root.set_disable_input(true)

	# kalau pause menu terlanjur kebuka, tutup paksa
	get_tree().paused = false
	var pause_menu = get_tree().current_scene.get_node_or_null("PauseMenu")
	if pause_menu:
		pause_menu.hide()
		pause_menu.process_mode = Node.PROCESS_MODE_DISABLED   # nggak bisa dibuka lagi

	# tween tetap jalan walaupun game di-pause
	var t_out := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	t_out.tween_property(rect, "modulate:a", 1.0, duration)	
	await t_out.finished

	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame

	var t_in := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	t_in.tween_property(rect, "modulate:a", 0.0, duration)
	await t_in.finished

	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().root.set_disable_input(false)
	changing = false
	
func kunci_pause() -> void:
	var pause_menu = get_tree().current_scene.get_node_or_null("PauseMenu")
	if pause_menu:
		pause_menu.process_mode = Node.PROCESS_MODE_DISABLED
