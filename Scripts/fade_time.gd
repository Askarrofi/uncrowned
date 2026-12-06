extends CanvasLayer

var rect: ColorRect
var changing := false
var rewind: Node
const time_rewind = preload("res://Scenes/time_rewind.tscn")


func _ready() -> void:
	layer = 100
	rect = ColorRect.new()
	rect.color = Color.BLACK
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.0

	add_child(rect)

func is_busy() -> bool:
	return changing
	
func _hapus_rewind() -> void:
	if is_instance_valid(rewind):
		rewind.queue_free()
	rewind = null

func change_scene(path: String, duration: float = 0.5) -> void:
	if changing:
		return
	changing = true
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().root.set_disable_input(true)
	Sound.play_sfx("time")
	_hapus_rewind()
	rewind = time_rewind.instantiate()
	rect.add_child(rewind)

	get_tree().paused = false
	var pause_menu = get_tree().current_scene.get_node_or_null("PauseMenu")
	if pause_menu:
		pause_menu.hide()
		pause_menu.process_mode = Node.PROCESS_MODE_DISABLED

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
	_hapus_rewind()

	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().root.set_disable_input(false)
	changing = false

func kunci_pause() -> void:
	var pause_menu = get_tree().current_scene.get_node_or_null("PauseMenu")
	if pause_menu:
		pause_menu.process_mode = Node.PROCESS_MODE_DISABLED
