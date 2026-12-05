extends Button

func _ready():
	add_theme_color_override("font_hover_color", Color.YELLOW)

	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = Color("e74c3c")
	add_theme_stylebox_override("hover", hover_style)

	pressed.connect(_button_pressed)

func _button_pressed():
	SM.change_scene("res://Scenes/credit.tscn")
