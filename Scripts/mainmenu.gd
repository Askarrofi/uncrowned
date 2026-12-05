extends Control

var main_music = load("res://Sounds/23. Nameless Song.mp3")

func _ready() -> void:
	Sound.play_music(main_music)
	for button in [
		$"Container/VBoxContainer/StartGame",
		$"Container/VBoxContainer/Setting",
		$"Container/VBoxContainer/Credit",
		$"Container/VBoxContainer/Exit",
	]:
		button.mouse_entered.connect(Sound.play_sfx.bind("ui_hover"))
		button.pressed.connect(Sound.play_sfx.bind("ui_click"))
