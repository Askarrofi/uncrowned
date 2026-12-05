extends Button

var setting_instance = null
var tween: Tween

func _ready():
	self.add_theme_color_override("font_hover_color", Color.YELLOW)
	
	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = Color("e74c3c")
	self.add_theme_stylebox_override("hover", hover_style)
	
	self.pressed.connect(_button_pressed)
	self.mouse_entered.connect(_on_hover.bind(true))
	self.mouse_exited.connect(_on_hover.bind(false))

func _on_hover(hovering: bool):
	pivot_offset = size / 2
	
	if tween:
		tween.kill()
	tween = create_tween()
	var target = Vector2(1.08, 1.08) if hovering else Vector2.ONE
	tween.tween_property(self, "scale", target, 0.12)
	
func _button_pressed():
	if is_instance_valid(setting_instance):
		return
	setting_instance = load("res://Scenes/setting.tscn").instantiate()
	get_tree().current_scene.add_child(setting_instance)
