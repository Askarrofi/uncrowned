extends Node

func _ready():
	var config = ConfigFile.new()
	if config.load("user://settings.cfg") != OK:
		return
	
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(config.get_value("audio", "music", 0.4)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(config.get_value("audio", "sfx", 1.0)))
	
	if config.get_value("video", "fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
