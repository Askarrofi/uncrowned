extends Node2D

var level_music = load("res://Sounds/22. Gwyn, Lord of Cinder.mp3")

func _ready():
	Sound.play_music(level_music)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
