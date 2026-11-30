extends Node

func _ready():
	var config = ConfigFile.new()
	if config.load("user://settings.cfg") != OK:
		return
	
	var volume = config.get_value("audio", "volume", 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	
	if config.get_value("video", "fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
