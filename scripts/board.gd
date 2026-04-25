extends Control

@export var test_card_deck_manager: CardDeckManager
@export var draw_pile: CardPile
@export var hand_pile: CardHand
@export var drop_pile: CardPile

func _ready() -> void:
	test_card_deck_manager.setup()

func _on_draw_button_pressed() -> void:
	await draw_pile.deal_to(hand_pile, 5, 0.3, 0.1)
	for card in hand_pile.cards:
		if !card.is_front_face:
			card.flip()
