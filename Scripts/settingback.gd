extends Button

func _ready():
	self.text = "BACK"
	self.flat = true
	self.add_theme_color_override("font_hover_color", Color.YELLOW)
	self.pressed.connect(_button_pressed)

func _button_pressed():
	owner._close()
