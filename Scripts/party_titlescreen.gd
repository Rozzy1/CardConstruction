extends Button


func _on_pressed() -> void:
	#if Globals.player_hand:
		get_tree().change_scene_to_file("res://Scenes/party_scene.tscn")
