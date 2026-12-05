extends Node

var scene_history: Array[String] = []

func change_scene(target_scene_path: String) -> void:
	if get_tree().current_scene:
		scene_history.append(get_tree().current_scene.scene_file_path)
	get_tree().change_scene_to_file(target_scene_path)

func go_back() -> void:
	if scene_history.is_empty():
		return
	get_tree().change_scene_to_file(scene_history.pop_back())
