extends Node2D
signal end_player_turn

@export var isfriendlyslot : bool
@export var cardflippingtime : float = 0.2
@onready var descriptiontext = $DescriptionPanel/DescriptionText
@onready var descriptionpanel = $DescriptionPanel
@onready var card_name = $CardName
@onready var card_health = $CardHealth
@onready var animation_player = $AnimationPlayer
@onready var card_flip_timer = $Timer
@onready var enemy_card_slot = $"../enemyCardSlot"
@onready var card_texture = $CardImage
var current_enemy_moves : Array = []
var Card_name : String
var physical_card
# Called when the node enters the scene tree for the first time.
func _ready():
	card_flip_timer.wait_time = cardflippingtime
	animation_player.play("card_flip")
	if isfriendlyslot == false:
		enemy_card_slot.card_in_play.connect(change_to_new_card)
		enemy_card_slot.card_not_in_play.connect(remove_card_data)
	for i in 4:
		var move = get_node("Move"+str(i+1))
		move.add_theme_stylebox_override("focus", StyleBoxEmpty.new()) #gets rid of the button outline when you click on a button
	for child in self.get_children():
		var parent_material = material.duplicate()
		parent_material.set_shader_parameter("blink_intensity", 1)
		if child.has_method("material"):
			child.material = parent_material

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta):
	pass

func change_to_new_card(card):
	update_card_visuals(card)
	flip_card_animation("forward")

func update_card_visuals(card):
	if !card:
		print("card not found")
		return
	physical_card = card
	Card_name = card.card_info.card_name
	card_name.text = card.card_info.card_name
	card_health.text = str(card.card_info.current_health) + "/" + str(card.card_info.Max_Health)
	#Loops through the cards combatactions and then sets the internal moveset along with the card names
	for i in card.card_info.combat_actions.size():
		current_enemy_moves.append(card.card_info.combat_actions[i])
		var move = get_node("Move"+str(i+1))
		if card.card_info.combat_actions[i]:
			move.text = current_enemy_moves[i].Name
		else:
			move.text = ""
	if card.card_info.cardtexture:
		card_texture.texture = ImageTexture.create_from_image(card.card_info.cardtexture)

func flip_card_animation(direction):
	if direction == "forward":
		animation_player.play_backwards("card_flip")
	else:
		animation_player.play("card_flip")

func _on_move_1_mouse_entered():
	display_description_panel(0)
func _on_move_2_mouse_entered():
	display_description_panel(1)
func _on_move_3_mouse_entered():
	display_description_panel(2)
func _on_move_4_mouse_entered():
	display_description_panel(3)

func _on_move_1_mouse_exited():
	remove_description_panel()
func _on_move_2_mouse_exited():
	remove_description_panel()
func _on_move_3_mouse_exited():
	remove_description_panel()
func _on_move_4_mouse_exited():
	remove_description_panel()

func remove_description_panel():
	$DescriptionPanel.visible = false

func display_description_panel(movehovered):
	if current_enemy_moves.size() > movehovered:
		descriptionpanel.visible = true
		descriptiontext.text = current_enemy_moves[movehovered].Description
		var descriptiontext_tween = get_tree().create_tween()
		descriptiontext.visible_ratio = 0
		descriptiontext_tween.tween_property(descriptiontext,"visible_ratio",1,0.5)


func _on_move_1_pressed():
	if current_enemy_moves.size() >= 1:
		end_players_turn(1)
func _on_move_2_pressed():
	if current_enemy_moves.size() >= 2:
		end_players_turn(2)
func _on_move_3_pressed():
	if current_enemy_moves.size() >= 3:
		end_players_turn(3)
func _on_move_4_pressed():
	if current_enemy_moves.size() >= 4:
		end_players_turn(4)

func end_players_turn(move_pressed):
	remove_description_panel()
	for i in 4:
		var move = get_node("Move"+str(i+1))
		move.disabled = true
	end_player_turn.emit(current_enemy_moves[move_pressed-1])

func remove_card_data():
	flip_card_animation("forward")
	card_flip_timer.start()
	await card_flip_timer.timeout
	current_enemy_moves.clear()
	card_name.text = ""
	card_health.text = ""
	card_texture.texture = null
	for i in 4:
		var move = get_node("Move"+str(i+1))
		move.text = ""
