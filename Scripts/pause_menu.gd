extends CanvasLayer

@onready var resume_button = $CenterContainer/VBoxContainer/ResumeButton
@onready var mainmenu_button = $CenterContainer/VBoxContainer/MainMenu

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	resume_button.pressed.connect(resume)
	mainmenu_button.pressed.connect(mainmenu)
	for button in [resume_button, mainmenu_button]:
		button.mouse_entered.connect(Sound.play_sfx.bind("ui_hover"))
		button.pressed.connect(Sound.play_sfx.bind("ui_click"))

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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	FD.change_scene("res://Scenes/mainmenu.tscn")
