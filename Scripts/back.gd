extends Button

func _ready():
	text = "BACK"
	flat = true
	add_theme_color_override("font_hover_color", Color.YELLOW)

	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = Color("e74c3c")
	add_theme_stylebox_override("hover", hover_style)

	pressed.connect(_button_pressed)

func _button_pressed():
	SM.go_back()

func _on_pressed() -> void:
	Sound.play_sfx("ui_click")

func _on_mouse_entered() -> void:
	Sound.play_sfx("ui_hover")
