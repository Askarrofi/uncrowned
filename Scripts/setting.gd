extends CanvasLayer

const PATH = "user://settings.cfg"

@onready var root = $Setting
@onready var volume_slider = $Setting/Panel/VBoxContainer/HBoxContainer/HSlider
@onready var fullscreen_check = $Setting/Panel/VBoxContainer/HBoxContainer2/Fullscreen
@onready var back_btn = $Setting/Panel/Back

func _ready():
	var config = ConfigFile.new()
	if config.load(PATH) == OK:
		volume_slider.value = config.get_value("audio", "volume", 1.0)
		fullscreen_check.button_pressed = config.get_value("video", "fullscreen", false)
	else:
		volume_slider.value = 1.0
	
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	back_btn.pressed.connect(_close)
	
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.2)

func _on_volume_changed(value: float):
	AudioServer.set_bus_volume_db(0, linear_to_db(value))
	_save()

func _on_fullscreen_toggled(on: bool):
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_save()

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		_close()

func _close():
	var tween = create_tween()
	tween.tween_property(root, "modulate:a", 0.0, 0.15)
	tween.tween_callback(queue_free)

func _save():
	var config = ConfigFile.new()
	config.set_value("audio", "volume", volume_slider.value)
	config.set_value("video", "fullscreen", fullscreen_check.button_pressed)
	config.save(PATH)


func _on_back_pressed() -> void:
	Sound.play_sfx("ui_click")


func _on_back_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")
