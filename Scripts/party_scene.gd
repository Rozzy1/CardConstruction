extends Control
var party_card = preload("res://Scenes/party_card_scene.tscn")

func _ready()->void:
	if Globals.player_hand:
		for i in Globals.player_hand.size():
			var Party_card = party_card.instantiate()
			Party_card.size = 1.2
			Party_card.position = Vector2(222 * i, 100)
			add_child(Party_card)
