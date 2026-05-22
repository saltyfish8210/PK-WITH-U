class_name PKUCardHand extends CardHand

var selected: Card
var _selection_disabled: bool = false

func disable_selection() -> void:
	_selection_disabled = true
	# 立即取消当前选中状态（如果有）
	if selected:
		_set_clicked(selected, false)
		selected = null
		arrange()

func enable_selection() -> void:
	_selection_disabled = false

func _handle_clicked_card(card: Card) -> void:
	if _selection_disabled:
		return  
	for c in cards:
		_set_clicked(c, false)
	_set_clicked(card, true)
	arrange()
	
func _set_clicked(card: Card, clicked: bool) -> void:
	if clicked:
		selected = card
		card.position_offset.y = -40
	else:
		selected = null
		card.position_offset.y = 0

func _on_card_focused(card: Card) -> void:
	if _dragged_card != null:
		return
	card.z_index = 999
	var ofs = -110
	for c in cards:
		if c != card:
			c.position_offset.x = ofs
		else:
			ofs = -ofs
	arrange()

func _on_card_unfocused(card: Card) -> void:
	if _dragged_card != null:
		return
	_update_z_indices()
	for c in cards:
		if c != card:
			c.position_offset.x = 0
	arrange()
