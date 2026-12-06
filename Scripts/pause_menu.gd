extends CanvasLayer

@onready var resume_button = $CenterContainer/VBoxContainer/ResumeButton
@onready var mainmenu_button = $CenterContainer/VBoxContainer/MainMenu

const enemy = preload("res://Scripts/enemy.gd") 

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	resume_button.pressed.connect(resume)
	mainmenu_button.pressed.connect(mainmenu)

func _input(event):
	if FT.is_busy():
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()

func toggle_pause():
	set_paused(not get_tree().paused)

func set_paused(paused: bool):
	get_tree().paused = paused
	visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN

func resume():
	set_paused(false)

func mainmenu():
	get_tree().paused = false
	enemy.rewind_count = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	FD.change_scene("res://Scenes/mainmenu.tscn")


func _on_resume_button_pressed() -> void:
	Sound.play_sfx("ui_click")


func _on_main_menu_pressed() -> void:
	Sound.play_sfx("ui_click")


func _on_resume_button_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")


func _on_main_menu_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")
