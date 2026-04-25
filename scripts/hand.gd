class_name PKUCardHand extends CardHand

func _handle_clicked_card(card: Card) -> void:
	for c in cards:
		_set_clicked(c, false)
	_set_clicked(card, true)
	
func _set_clicked(card: Card, clicked: bool) -> void:
	if clicked:
		card.position_offset = Vector2(0, -40)
	else:
		card.position_offset = Vector2.ZERO
	arrange()
