extends Node

var bgm_player: AudioStreamPlayer

var sfx_library = {
	"splash": ["res://Sounds/evangelion-laster-explosion_iSNc8rhs.mp3"],
	"laser": ["res://Sounds/evangelion-laster-explosion (mp3cut.net).mp3"],
	"time": ["res://Sounds/time-accelerate.mp3"],
	"enemy_attack": [
		"res://Sounds/07_human_atk_sword_1.wav",
		"res://Sounds/07_human_atk_sword_2.wav",
		"res://Sounds/07_human_atk_sword_3.wav"
	],
	"player_attack": [
		"res://Sounds/17_orc_atk_sword_1.wav",
		"res://Sounds/17_orc_atk_sword_3.wav"
	],
	"ui_hover": ["res://Sounds/sci_fi_hover.wav"],
	"ui_click": ["res://Sounds/sci_fi_select.wav"],
	"player_miss": [
		"res://Sounds/17_orc_atk_sword_1.wav",
		"res://Sounds/17_orc_atk_sword_3.wav"
	],
	"enemy_miss": [
		"res://Sounds/27_sword_miss_1.wav",
		"res://Sounds/27_sword_miss_2.wav",
		"res://Sounds/27_sword_miss_3.wav"
	],
	"dash": [
		"res://Sounds/15_human_dash_1.wav",
		"res://Sounds/15_human_dash_2.wav"
	],
	"parry": [
		"res://Sounds/10_human_special_atk_1.wav"
	],
	"walk": [
		"res://Sounds/16_human_walk_stone_1.wav",
		"res://Sounds/16_human_walk_stone_2.wav",
		"res://Sounds/16_human_walk_stone_3.wav"
	],
	"blocked": [
		"res://Sounds/10_human_special_atk_2.wav"
	],
	"jump": [
		"res://Sounds/12_human_jump_1.wav",
		"res://Sounds/12_human_jump_2.wav",
		"res://Sounds/12_human_jump_3.wav"
	],
	"enemy_death": ["res://Sounds/01. Death Groan (Male).wav"
	],
	"player_damage":[
		"res://Sounds/11_human_damage_1.wav",
		"res://Sounds/11_human_damage_2.wav",
		"res://Sounds/11_human_damage_3.wav"
	],
	"enemy_damage":[
		"res://Sounds/21_orc_damage_1.wav",
		"res://Sounds/21_orc_damage_2.wav",
		"res://Sounds/21_orc_damage_3.wav"
	]
}

func _ready():
	bgm_player = AudioStreamPlayer.new()
	add_child(bgm_player)

	for sound_name in sfx_library:
		for i in sfx_library[sound_name].size():
			sfx_library[sound_name][i] = load(sfx_library[sound_name][i])

func play_music(music_stream: AudioStream):
	if bgm_player.stream == music_stream and bgm_player.playing:
		return

	if music_stream is AudioStreamMP3:
		music_stream.loop = true

	bgm_player.stream = music_stream
	bgm_player.play()

func play_sfx(sound_name: String):
	var sfx_player = AudioStreamPlayer.new()
	sfx_player.stream = sfx_library[sound_name].pick_random()
	sfx_player.pitch_scale = randf_range(0.92, 1.08)
	sfx_player.finished.connect(sfx_player.queue_free)
	add_child(sfx_player)
	sfx_player.play()

func stop_music():
	bgm_player.stop()
