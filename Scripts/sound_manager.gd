extends Node

@onready var bgm_player = "res://Sounds/"

var sfx_library = {}
var sfx_to_load = {
"splash": "res://Sounds/vine-boom.mp3",
"hit": "res://Sounds/jixaw-metal-pipe-falling-sound.mp3",
"bgm": "res://Sounds/22. Gwyn, Lord of Cinder.mp3"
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
