
extends Node

const Damage_Move_Degrees: int = 15
const Damage_Move_Movement: int = 100
const Base_Status_Time: int = 3

var current_player_move: base_move
var current_enemy_move: base_move
var number_of_turns_taken: int = 0

@onready var enemy_card_slot = $"../enemyCardSlot"
@onready var player_card_slot = $"../FriendlyCardSlot"
@onready var enemy_hand = $"../enemyHand"
@onready var card_manager = $"../CardManager"
@onready var playerdisplay = $"../FriendlyPlayedCard"
@onready var enemydisplay = $"../enemyPlayedCard"
@onready var playerhand = $"../PlayerHand"
@onready var battletextdisplay = $BattleTextDisplay/RichTextLabel
@onready var enemydecisionmaker = $enemyDecisionMaker
@onready var carddisplaymanager = $CardDisplayManager

var enemy: base_enemy
var card_damage_tween_time: float = 0.2

var battle_event_queue: Array = []
var is_processing_events: bool = false

var enemydiedthisturn: bool = false
var playerdiedthisturn: bool = false

var battle_finished: bool = false
var pending_damage: Dictionary = {}
var fainting_cards: Dictionary = {}


func _ready():
	$"../FriendlyPlayedCard".end_player_turn.connect(end_player_turn)
	enemy = Globals.current_enemy


func _process(_delta):
	pass


func end_player_turn(player_move):
	if battle_finished:
		return
	current_player_move = player_move
	play_enemy_turn()


func play_enemy_turn():
	if battle_finished:
		return
	if enemy_card_slot.is_card_in_slot == false:
		if enemy_hand.enemy_hand.is_empty():
			player_won()
			return
		place_enemy_card_in_slot(enemy_hand.enemy_hand[0])
		enemy_hand.remove_card_from_hand(enemy_hand.enemy_hand[0])
		enemy_hand.update_hand_positions()
		await enemy_card_slot.card_in_play
		if battle_finished:
			return
	if enemy_card_slot.card_in_slot == null:
		return
	if player_card_slot.card_in_slot == null:
		return
	var enemy_card_info: base_card = enemy_card_slot.card_in_slot.card_info
	var player_card_info: base_card = player_card_slot.card_in_slot.card_info
	current_enemy_move = enemydecisionmaker.decide_on_move(
		enemy_card_info,
		player_card_info,
		enemy_hand.enemy_hand
	)
	if current_enemy_move == null:
		return
	start_battle_turn(enemy_card_info, player_card_info)


func start_battle_turn(enemy_card_info, player_card_info):
	if battle_finished:
		return
	playerdiedthisturn = false
	enemydiedthisturn = false
	pending_damage.clear()
	fainting_cards.clear()
	queue_battle_event("", [func(): $BattleTextDisplay.visible = true], 0.0)
	resolve_attack_phase(
		playerdisplay,
		enemydisplay,
		player_card_info,
		enemy_card_info,
		current_player_move,
		true,
		func(): start_enemy_phase(enemy_card_info, player_card_info)
	)
	process_battle_events()


func start_enemy_phase(enemy_card_info, player_card_info):
	if battle_finished:
		return
	if enemydiedthisturn or playerdiedthisturn:
		queue_battle_event("", [
			func(): $BattleTextDisplay.visible = false,
			func(): start_player_turn()
		], 0.0)
		return
	if current_enemy_move == null:
		queue_battle_event("", [func(): start_player_turn()], 0.0)
		return
	resolve_attack_phase(
		enemydisplay,
		playerdisplay,
		enemy_card_info,
		player_card_info,
		current_enemy_move,
		false,
		func():
			queue_battle_event("", [
				func(): $BattleTextDisplay.visible = false,
				func(): start_player_turn()
			], 0.0)
	)
	process_battle_events()


func start_player_turn():
	if battle_finished:
		return
	current_player_move = null
	current_enemy_move = null
	card_manager.can_drag_cards = true
	number_of_turns_taken += 1
	playerdisplay.start_player_turn()
	player_card_slot.check_card_status()
	enemy_card_slot.check_card_status()
	check_if_player_lost()
	if battle_finished:
		return
	if enemy_hand.enemy_hand.is_empty() and not enemy_card_slot.is_card_in_slot:
		playerdisplay.disable_player_moves()
		player_won()


func place_enemy_card_in_slot(enemy_card):
	if enemy_card == null:
		return
	var tween = get_tree().create_tween()
	tween.tween_property(enemy_card, "position", enemy_card_slot.position, 0.2)
	await tween.finished
	if not is_instance_valid(enemy_card):
		return
	card_manager.add_card_to_empty_slot(enemy_card, enemy_card_slot)


func resolve_attack_phase(attacker_display: Node2D, defender_display: Node2D, attacking_card: base_card, defending_card: base_card, move: base_move, _is_player_attacking: bool, on_phase_complete: Callable):
	if battle_finished:
		return
	if move == null:
		queue_battle_event("", [on_phase_complete], 0.0)
		return
	queue_battle_event("", [func(): $BattleTextDisplay.visible = true], 0.0)
	queue_battle_event(str(attacking_card.card_name) + " Used " + str(move.Name), [], 1.0)
	if check_move_for_failure(move):
		queue_battle_event("But It Missed!", [], 0.5)
		queue_battle_event("", [on_phase_complete], 0.0)
		return
	if enemydiedthisturn or playerdiedthisturn:
		queue_battle_event("But It Failed!", [], 0.5)
		queue_battle_event("", [on_phase_complete], 0.0)
		return
	if move.damaging_move:
		for i in range(move.how_many_hits):
			handle_card_animations("damage_move", defender_display)
			var damage_successful = queue_damage_event(
				defender_display,
				defending_card,
				move.damage,
				"",
				1.0
			)
			queue_battle_event("", [
				func(): defender_display.physical_card.update_card_visuals(),
				func(): defender_display.update_card_visuals(defender_display.physical_card)
			], 0.0)
			if not damage_successful:
				queue_battle_event("", [func(): halt_battle_events()], 0.0)
				return
	if move.healing_move:
		for i in range(move.how_many_hits):
			handle_card_animations("healing_move", attacker_display)
			queue_battle_event("", [
				func(): heal_card(attacking_card, move.healing)
			], 0.0)
			queue_battle_event("", [
				func(): attacker_display.physical_card.update_card_visuals(),
				func(): attacker_display.update_card_visuals(attacker_display.physical_card)
			], 0.0)
	if move.recoil_damage > 0:
		handle_card_animations("damage_move", attacker_display)
		var recoil_successful = queue_damage_event(
			attacker_display,
			attacking_card,
			move.recoil_damage,
			"recoil",
			1.0
		)
		queue_battle_event("", [
			func(): attacker_display.physical_card.update_card_visuals(),
			func(): attacker_display.update_card_visuals(attacker_display.physical_card)
		], 0.0)
		if not recoil_successful:
			queue_battle_event("", [func(): halt_battle_events()], 0.0)
			return
	if move.custom_animation:
		handle_card_animations(move.custom_animation, attacker_display)
		print("working")
	if move.does_poison_damage:
		if not status_effect_roll_failure(move.chance_to_poison):
			if defending_card.debuffs.find("poison") == -1:
				queue_battle_event(str(defending_card.card_name) + " Was poisoned!", [], 1.0)
				defending_card.add_to_list(
					debuff.new("poison", Base_Status_Time, move.poison_strength)
				)
				handle_card_animations("poisoned", defender_display)
	if attacking_card.debuffs:
		for i in attacking_card.debuffs.size():
			var poison_damage: int = int(
				attacking_card.Max_Health *
				attacking_card.debuffs[i].percent_damage
			)
			var poison_successful = queue_damage_event(
				attacker_display,
				attacking_card,
				poison_damage,
				"poison",
				1.0
			)
			queue_battle_event("", [
				func(): attacker_display.physical_card.update_card_visuals(),
				func(): attacker_display.update_card_visuals(attacker_display.physical_card),
				func(): carddisplaymanager.apply_card_particle_effects(attacker_display, "poison")
			], 0.0)
			if not poison_successful:
				queue_battle_event("", [func(): halt_battle_events()], 0.0)
				return
	queue_battle_event("", [on_phase_complete], 0.0)


func halt_battle_events():
	if battle_finished:
		return
	queue_battle_event("", [
		func(): $BattleTextDisplay.visible = false,
		func(): start_player_turn()
	], 0.0)
	process_battle_events()


func queue_battle_event(text: String, callbacks: Array, delay: float) -> void:
	battle_event_queue.append({
		"text": text,
		"callbacks": callbacks,
		"delay": maxf(delay, 0.0)
	})


func process_battle_events():
	if is_processing_events:
		return
	if battle_event_queue.is_empty():
		return
	is_processing_events = true
	while not battle_event_queue.is_empty():
		var event = battle_event_queue.pop_front()
		if not is_inside_tree():
			break
		if event.text != "":
			await show_battle_text_message(event.text, event.delay)
			if not is_inside_tree():
				break
			await get_tree().create_timer(0.8).timeout
		else:
			if event.delay > 0.0:
				await get_tree().create_timer(event.delay).timeout
		for callback in event.callbacks:
			if callback == null:
				continue
			if not callback.is_valid():
				continue
			callback.call()
	is_processing_events = false
	if not battle_event_queue.is_empty():
		process_battle_events()


func check_if_player_lost():
	if battle_finished:
		return
	if playerhand.player_hand.is_empty() and not player_card_slot.card_in_slot:
		player_lost()


func player_lost():
	if battle_finished:
		return
	if enemy.enemy_hand.is_empty() and enemy_card_slot.is_card_in_slot == false:
		player_won()
		return
	battle_finished = true
	get_tree().quit()


func player_won():
	if battle_finished:
		return
	battle_finished = true
	var money_earned: int = calculate_money_earnings()
	Globals.Player_Money += money_earned
	queue_battle_event("", [func(): $BattleTextDisplay.visible = true], 0.0)
	queue_battle_event("You won! You earned " + str(money_earned) + "$!", [], 1.5)
	queue_battle_event("", [
		func(): get_tree().change_scene_to_file("res://Scenes/card_builder_scene.tscn")
	], 0.0)
	process_battle_events()


func calculate_money_earnings() -> int:
	var total_money: int = 0
	for i in enemy.enemy_hand.size():
		total_money += enemy.enemy_hand[i].Max_Health
		for move in enemy.enemy_hand[i].combat_actions:
			total_money += move.move_cost
	return total_money


func show_battle_text_message(text: String, duration: float):
	battletextdisplay.text = text
	var text_scroll_tween = get_tree().create_tween()
	battletextdisplay.visible_ratio = 0.0
	battletextdisplay.visible = true
	text_scroll_tween.tween_property(battletextdisplay, "visible_ratio", 1.0, duration)
	await text_scroll_tween.finished


func handle_card_animations(animation_needed: String, card_display: Node2D):
	match animation_needed:
		"damage_move":
			queue_battle_event("", [
				func(): carddisplaymanager.handle_card_animation_rotation_and_movement(
					card_display,
					Damage_Move_Degrees,
					Damage_Move_Movement
				),
				func(): carddisplaymanager.apply_card_blinking(card_display, card_damage_tween_time)
			], 0.0)
		"healing_move":
			queue_battle_event("", [
				func(): carddisplaymanager.apply_card_particle_effects(card_display, "healing"),
				func(): carddisplaymanager.apply_card_blinking(card_display, card_damage_tween_time)
			], 0.0)
		"poisoned":
			queue_battle_event("", [
				func(): carddisplaymanager.apply_card_particle_effects(card_display, "poison")
			], 0.0)
		"barrage":
			queue_battle_event("", [
				func(): carddisplaymanager.apply_card_particle_effects(card_display, "barrage"),
				carddisplaymanager.handle_card_animation_rotation_and_movement(card_display,0, 1000)
			], 0.0)


func create_card_context(attacking_display, caster_display, move):
	var context = card_context.new()
	context.caster_display = caster_display
	context.attacking_display = attacking_display
	context.move = move
	return context


func check_move_for_failure(move: base_move) -> bool:
	if move == null:
		return true
	var accuracy_check: float = randf_range(0.0, 1.0)
	if accuracy_check >= move.accuracy:
		return true
	if enemydiedthisturn:
		return true
	if playerdiedthisturn:
		return true
	return false


func status_effect_roll_failure(effect_chance) -> bool:
	var chance_check: float = randf_range(0.0, 1.0)
	if chance_check > effect_chance:
		return true
	return false


func queue_damage_event(target_display: Node2D, target_card_info: base_card, damage_amount: int, damage_type: String, delay: float = 1.0) -> bool:
	if damage_amount <= 0:
		return true
	if target_card_info == null:
		return false
	if fainting_cards.has(target_card_info):
		return false
	var damage_text: String = ""
	match damage_type:
		"recoil":
			damage_text = target_display.Card_name + " took recoil damage!"
		"poison":
			damage_text = target_display.Card_name + " is hurt by poison!"
		"burn":
			damage_text = target_display.Card_name + " is scorched by flames!"
		_:
			damage_text = target_display.Card_name + " took damage!"
	var already_pending: int = pending_damage.get(target_card_info, 0)
	var predicted_health: int = (
		target_card_info.current_health -
		already_pending -
		damage_amount
	)
	pending_damage[target_card_info] = already_pending + damage_amount
	queue_battle_event(damage_text, [
		func():
			if is_instance_valid(target_card_info):
				target_card_info.current_health = maxi(
					target_card_info.current_health - damage_amount,
					0
				)
	], delay)
	if predicted_health <= 0:
		fainting_cards[target_card_info] = true
		queue_battle_event("", [
			func():
				if is_instance_valid(target_display):
					target_display.update_card_visuals(target_display.physical_card)
		], 0.0)
		handle_fainting(target_display.Card_name, target_display.physical_card)
		return false
	return true


func handle_fainting(display_name: String, physical_card: Node2D):
	queue_battle_event(display_name + " Fainted!", [], 1.5)
	deal_with_fainted_card(physical_card)


func deal_with_fainted_card(physical_card):
	if physical_card == null:
		return

	var is_friendly: bool = physical_card.in_card_slot.friendlyslot

	if is_friendly:
		playerdiedthisturn = true

		queue_battle_event("", [
			func(): player_lost()
		], 0.0)

		return

	enemydiedthisturn = true

	if enemy_hand.enemy_hand.size() > 0:
		var next_card_sent_out = enemy_hand.enemy_hand[0]

		queue_battle_event("", [
			func(): enemy_card_slot.card_in_slot = next_card_sent_out,
			func(): enemy_hand.remove_card_from_hand(next_card_sent_out),
			func(): enemy_hand.update_hand_positions(),
			func(): physical_card.remove_card(),
			func(): place_enemy_card_in_slot(next_card_sent_out)
		], 0.0)

		queue_battle_event("", [
			func(): enemydisplay.change_to_new_card(next_card_sent_out)
		], 0.0)

		queue_battle_event(
			enemy.enemy_name + " sent out " + next_card_sent_out.card_info.card_name + "!",
			[],
			1.0
		)
	else:
		player_won()


func heal_card(card_info: base_card, heal_amount: int):
	if card_info == null:
		return
	card_info.current_health = clampi(
		card_info.current_health + heal_amount,
		0,
		card_info.Max_Health
	)
