extends Control

@export var test_card_deck_manager: CardDeckManager
@export var draw_pile: CardPile
@export var hand_pile: PKUCardHand
@export var discard_pile: CardPile
@export var drop_pile: CardPile
@export var turn_manager: TurnManager
@export var player_avatar: Avatar

func _ready() -> void:
	#test_card_deck_manager.setup()
	player_avatar.add_to_group("local_avatar")
	FacilityManager.all_players_selected.connect(turn_manager.on_all_facilities_selected)
	player_avatar.initialize()
	if multiplayer.is_server():
		turn_manager.start_game(multiplayer.get_peers())
	if not multiplayer.is_server():
		var cm := player_avatar.card_manager as CardManager
		if cm:
			cm.visual_draw_pile = draw_pile
			cm.visual_hand_pile = hand_pile
			cm.visual_discard_pile = discard_pile
			cm.visual_drop_pile = drop_pile

#func _on_draw_button_pressed() -> void:
#	await draw_pile.deal_to(hand_pile, 5, 0.3, 0.1)
#	for card in hand_pile.cards:
#		if !card.is_front_face:
#			card.flip()

func _on_endtrun_button_pressed() -> void:
	turn_manager.player_end_action.rpc_id(1)

func _on_drop_button_pressed() -> void:
	var card = hand_pile.selected
	if card != null:
		card.position_offset = Vector2.ZERO
		card.move_to(drop_pile)
		for i in drop_pile.cards.size():
			drop_pile.cards[i].z_index = i
