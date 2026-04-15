extends Control

@onready var deck_manager: CardDeckManager = $CardDeckManager
@onready var draw_pile: CardPile = %DrawPile
@onready var hand_pile: CardHand = %HandPile
@onready var discard_pile: CardPile = %DiscardPile

func _ready() -> void:
	deck_manager.setup()
	await draw_pile.deal_to(hand_pile, 5, 0.3, 0.1)
	for card in hand_pile.cards:
		if !card.is_front_face:
			card.flip()

func _process(delta: float) -> void:
	pass
