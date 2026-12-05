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

	rewind = time_rewind.instantiate()
	rect.add_child(rewind)
	add_child(rect)

func is_busy() -> bool:
	return changing

func change_scene(path: String, duration: float = 0.5) -> void:
	if changing:
		return
	changing = true
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().root.set_disable_input(true)
	Sound.stop_music()
	Sound.play_sfx("time")
	rewind.play("time_rewind")
	var spin := create_tween().set_ignore_time_scale(true)
	spin.tween_property(rewind, "speed_scale", 3.5, 1.8).from(1.0)
	spin.tween_property(rewind, "speed_scale", 3.5, 1.2)
	spin.tween_property(rewind, "speed_scale", 0.5, 1.2)
	spin.tween_property(rewind, "speed_scale", 0.5, 1.4)
	spin.tween_property(rewind, "speed_scale", 3.0, 2.0)
	spin.tween_property(rewind, "speed_scale", 0.0, 1.25)

	get_tree().paused = false
	var pause_menu = get_tree().current_scene.get_node_or_null("PauseMenu")
	if pause_menu:
		pause_menu.hide()
		pause_menu.process_mode = Node.PROCESS_MODE_DISABLED

	var t_out := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	t_out.tween_property(rect, "modulate:a", 1.0, duration)
	await t_out.finished
	await get_tree().create_timer(Sound.sfx_library["time"][0].get_length() - 2.0 * duration).timeout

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
