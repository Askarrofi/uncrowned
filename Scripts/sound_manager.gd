extends Node

var bgm_player: AudioStreamPlayer

var sfx_library = {}

var sfx_to_load = {
	"splash": "res://Sounds/vine-boom.mp3",
	"hit": "res://Sounds/jixaw-metal-pipe-falling-sound.mp3",
}

func _ready():
	bgm_player = AudioStreamPlayer.new()
	add_child(bgm_player)

	for sound_name in sfx_to_load:
		sfx_library[sound_name] = load(sfx_to_load[sound_name])

func play_music(music_stream: AudioStream):
	if bgm_player.stream == music_stream and bgm_player.playing:
		return

	if music_stream is AudioStreamMP3:
		music_stream.loop = true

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

func stop_music():
	if bgm_player and bgm_player.playing:
		bgm_player.stop()
