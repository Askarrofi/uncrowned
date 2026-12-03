extends Control

var main_music = load("res://Sounds/23. Nameless Song.mp3")

func _ready() -> void:
	Sound.play_music(main_music)

func _process(delta: float) -> void:
	pass


func _on_start_game_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")


func _on_setting_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")


func _on_credit_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")


func _on_exit_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")

func _on_start_game_pressed() -> void:
	Sound.play_sfx("ui_click")


func _on_setting_pressed() -> void:
	Sound.play_sfx("ui_click")


func _on_credit_pressed() -> void:
	Sound.play_sfx("ui_click")


func _on_exit_pressed() -> void:
	Sound.play_sfx("ui_click")
