extends Node

@onready var bgm_player = $BGMPlayer

var sfx_library = {}
var sfx_to_load = {
#"jump": "res://audio/jump.wav",
#"coin": "res://audio/coin.wav",
#"ui_click": "res://Audio/ui_click.wav",
#"ui_hover": "res://Audio/ui_hover.wav",
}

func _ready():
	for sound_name in sfx_to_load:
		sfx_library[sound_name] = load(sfx_to_load[sound_name])

func play_music(music_stream: AudioStream):
	bgm_player.stream = music_stream
	bgm_player.play()


func play_sfx(sound_name: String):
	if not sfx_library.has(sound_name):
		print("Error: SFX not found: " + sound_name)
		return

	var sfx_player = AudioStreamPlayer.new()
	sfx_player.stream = sfx_library[sound_name]
	sfx_player.connect("finished", sfx_player.queue_free)
	add_child(sfx_player)
	sfx_player.play()
