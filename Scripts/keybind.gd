extends Control
@export var delay := 0.5

var can_press := false

func _ready():
	await get_tree().create_timer(delay).timeout
	can_press = true

func _input(event):
	if not can_press:
		return
	
	var is_key = event is InputEventKey and event.pressed and not event.echo
	var is_click = event is InputEventMouseButton and event.pressed
	
	if is_key or is_click:
		get_viewport().set_input_as_handled()
		can_press = false
		Sound.stop_music()
		FD.change_scene("res://Scenes/cutscene.tscn")
