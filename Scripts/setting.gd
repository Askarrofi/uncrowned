extends CanvasLayer

const PATH = "user://settings.cfg"

@onready var root = $Setting
@onready var music_slider = $Setting/Panel/VBoxContainer/HBoxContainer/HSlider
@onready var sfx_slider = $Setting/Panel/VBoxContainer/HBoxContainer3/HSlider2
@onready var fullscreen_check = $Setting/Panel/VBoxContainer/HBoxContainer2/Fullscreen
@onready var back_btn = $Setting/Panel/Back

func _ready():
	var config = ConfigFile.new()
	if config.load(PATH) == OK:
		music_slider.value = config.get_value("audio", "music", 0.4)
		sfx_slider.value = config.get_value("audio", "sfx", 1.0)
		fullscreen_check.button_pressed = config.get_value("video", "fullscreen", false)
	else:
		music_slider.value = 0.4
		sfx_slider.value = 1.0

	_apply_volumes()
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	back_btn.pressed.connect(_close)
	back_btn.pressed.connect(Sound.play_sfx.bind("ui_click"))
	back_btn.mouse_entered.connect(Sound.play_sfx.bind("ui_hover"))

	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.2)

func _apply_volumes():
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(music_slider.value))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(sfx_slider.value))

func _on_music_changed(value: float):
	_apply_volumes()
	_save()

func _on_sfx_changed(value: float):
	_apply_volumes()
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
	config.set_value("audio", "music", music_slider.value)
	config.set_value("audio", "sfx", sfx_slider.value)
	config.set_value("video", "fullscreen", fullscreen_check.button_pressed)
	config.save(PATH)
