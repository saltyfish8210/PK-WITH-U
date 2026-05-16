extends Control

@export var draw_pile: CardPile
@export var hand_pile: PKUCardHand
@export var discard_pile: CardPile
@export var drop_pile: CardPile
@export var turn_manager: TurnManager
@export var player_avatar: Avatar

# ---------- 新增 UI ----------
@export var card_selection_ui: Control
@export var card_confirm_button: Button
@export var player_list: Control
@export var player_vbox: VBoxContainer
@export var player_confirm_button: Button

# ---------- 选择状态 ----------
var players: Array = []
var _selection_mode: String = ""                    # "hand"/"player"/"draw"
var _selection_count: int = 0
var _selected_cards: Array[Card] = []
var _hand_signal_connections: Array[Dictionary] = []
var _player_selected_id: int = -1        # 当前选中的目标玩家 peer_id，-1 表示未选中
var _player_buttons: Array[Button] = []  # 动态创建的按钮引用


func _ready() -> void:
	player_avatar.add_to_group("local_avatar")
	FacilityManager.all_players_selected.connect(turn_manager.on_all_facilities_selected)
	player_avatar.initialize()

	if multiplayer.is_server():
		turn_manager.start_game(multiplayer.get_peers())

	if not multiplayer.is_server():
		rpc_record_players.rpc(IdName.local_player_id)
		var cm := player_avatar.card_manager as CardManager
		if cm:
			cm.visual_draw_pile = draw_pile
			cm.visual_hand_pile = hand_pile
			cm.visual_discard_pile = discard_pile
			cm.visual_drop_pile = drop_pile

			# 连接选择信号
			cm.hand_selection_requested.connect(_on_hand_selection_requested)
			cm.player_selection_requested.connect(_on_player_selection_requested)
			cm.draw_selection_requested.connect(_on_draw_selection_requested)

	if card_selection_ui:
		card_selection_ui.visible = false
	if player_list:
		player_list.visible = false


# ---------- 结束回合 ----------
#func _on_endtrun_button_pressed() -> void:
#	turn_manager.player_end_action.rpc_id(1)


# ---------- 打牌按钮 ----------
func _on_drop_button_pressed() -> void:
	if _selection_mode != "":
		return          # 选择模式中不允许普通出牌
	var card = hand_pile.selected
	if card != null:
		card.position_offset = Vector2.ZERO
		player_avatar.card_manager.play_card(card)
		card.move_to(drop_pile)
		for i in drop_pile.cards.size():
			drop_pile.cards[i].z_index = i

# ==================== 选择交互 ====================

func _on_hand_selection_requested(count: int, for_discard: bool) -> void:
	_selection_mode = "hand"
	_selection_count = count
	_selected_cards.clear()
	hand_pile.disable_selection()
	_connect_hand_card_signals()
	if card_selection_ui:
		card_selection_ui.visible = true
		card_confirm_button.disabled = true


func _on_player_selection_requested(card_data: PKUCardResource, effect: Dictionary) -> void:
	_selection_mode = "player"
	_player_selected_id = -1
	_show_player_buttons()

func _show_player_buttons() -> void:
	if not player_vbox or not player_list:
		return

	for btn in _player_buttons:
		btn.queue_free()
	_player_buttons.clear()
	var others: Array[int] = []
	for pid in players:
		if pid != player_avatar.get_multiplayer_authority():
			others.append(pid)

	for pid in others:
		var btn = Button.new()
		var player_name = "Player " + str(pid)
		btn.text = player_name
		btn.toggle_mode = true
		btn.pressed.connect(_on_player_button_pressed.bind(btn, pid))
		player_vbox.add_child(btn)
		_player_buttons.append(btn)

	player_list.visible = true
	player_confirm_button.disabled = true

func _on_player_button_pressed(btn: Button, peer_id: int) -> void:
	for b in _player_buttons:
		if b != btn and b.button_pressed:
			b.button_pressed = false
	if btn.button_pressed:
		_player_selected_id = peer_id
		player_confirm_button.disabled = false
	else:
		_player_selected_id = -1
		player_confirm_button.disabled = true

func _on_player_confirm() -> void:
	if _player_selected_id == -1:
		return
	player_avatar.card_manager.on_player_selected(_player_selected_id)
	_cleanup_player_selection()

func _cleanup_player_selection() -> void:
	for btn in _player_buttons:
		btn.queue_free()
	_player_buttons.clear()
	player_list.visible = false
	_selection_mode = ""
	_player_selected_id = -1

func _on_draw_selection_requested(count: int, card_type_filter: String) -> void:
	# 留空，后续实现
	print("Draw selection not implemented yet")


func _on_confirm_selection() -> void:
	match _selection_mode:
		"hand":
			player_avatar.card_manager.on_hand_selected(_selected_cards)
			_cleanup_hand_selection()
		"draw":
			# 未实现
			pass
	if card_selection_ui:
		card_selection_ui.visible = false


## 卡牌被点击（多选）
func _on_hand_card_clicked(card: Card) -> void:
	if _selection_mode != "hand":
		return
	if card in _selected_cards:
		_selected_cards.erase(card)
		_set_card_selected(card, false)
		card_confirm_button.disabled = true
	else:
		if _selected_cards.size() < _selection_count:
			_selected_cards.append(card)
			_set_card_selected(card, true)
			if _selected_cards.size() == _selection_count:
				card_confirm_button.disabled = false


## 选中/取消选中：向上偏移 20 像素
func _set_card_selected(card: Card, selected: bool) -> void:
	if selected:
		card.position_offset = Vector2(0, -20)
	else:
		card.position_offset = Vector2.ZERO
	if card.get_parent() and card.get_parent() is CardContainer:
		(card.get_parent() as CardContainer).arrange()


## 连接手牌中每张卡的 card_clicked 信号
func _connect_hand_card_signals() -> void:
	_disconnect_hand_card_signals()
	for child in hand_pile.get_children():
		if child is Card:
			child.card_clicked.connect(_on_hand_card_clicked)
			_hand_signal_connections.append({"card": child, "signal": "card_clicked"})


func _disconnect_hand_card_signals() -> void:
	for info in _hand_signal_connections:
		var card = info["card"]
		if is_instance_valid(card) and card.card_clicked.is_connected(_on_hand_card_clicked):
			card.card_clicked.disconnect(_on_hand_card_clicked)
	_hand_signal_connections.clear()


func _cleanup_hand_selection() -> void:
	for card in _selected_cards:
		if is_instance_valid(card):
			_set_card_selected(card, false)       # 重置偏移
	_selected_cards.clear()
	_disconnect_hand_card_signals()
	hand_pile.enable_selection()
	_selection_mode = ""
	_selection_count = 0

@rpc("any_peer", "call_local", "reliable")
func rpc_record_players(pid: int):
	players.append(pid)
