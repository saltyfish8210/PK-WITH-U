extends Control

@export var draw_pile: CardPile
@export var hand_pile: PKUCardHand
@export var discard_pile: CardPile
@export var drop_pile: CardPile
@export var turn_manager: TurnManager
@export var player_avatar: Avatar
@export var others_avatar: Array[Avatar]

# ---------- UI ----------
@export var tutorial_panel: TutorialPanel
@export var game_facility_panel: Control
@export var player_info_panel: Control
@export var card_selection_ui: Control
@export var draw_selection_vbox: VBoxContainer
@export var card_confirm_button: Button
@export var player_list: Control
@export var player_vbox: VBoxContainer
@export var player_confirm_button: Button

# ---------- 选择状态 ----------
var players: Array = []
var sync_avatar: Dictionary = {}
var _selection_mode: String = ""                    # "hand"/"draw"/"player"
var _selection_count: int = 0
var _selected_cards: Array[Card] = []
var _hand_signal_connections: Array[Dictionary] = []
var _player_selected_id: int = -1        # 当前选中的目标玩家 peer_id，-1 表示未选中
var _player_buttons: Array[Button] = []  # 动态创建的按钮引用
var _draw_selected_cards: Array[Card] = []
var _draw_buttons: Array[Button] = []
var _draw_selection_count: int = 0
var _draw_selection_type: String = ""
var _ready_players: Array[int] = []
var _tab_pressed: bool = false
var _space_pressed: bool = false

func _ready() -> void:
	card_confirm_button.text = "确认"
	player_confirm_button.text = "确认"
	add_to_group("board")
	player_avatar.add_to_group("local_avatar")
	turn_manager.add_to_group("turn_manager")

	if not multiplayer.is_server():
		rpc_record_players.rpc(IdName.local_player_id, IdName.local_player_name)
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

	await get_tree().create_timer(0.2).timeout

	if card_selection_ui:
		card_selection_ui.visible = false
	if player_list:
		player_list.visible = false
	if player_info_panel:
		player_info_panel.visible = false
	if tutorial_panel:
		tutorial_panel.visible = false
	if game_facility_panel:
		game_facility_panel.visible = false

	if not multiplayer.is_server():
		for avatar in others_avatar:
			avatar.modulate.a = 0.0
		var others = []
		for pid in players:
			if pid != IdName.local_player_id:
				others.append(pid)
		for i in others.size():
			others_avatar[i].player_data.player_name = IdName.players_name[others[i]]
			others_avatar[i].player_data.player_id = others[i]
			others_avatar[i].player_hud.initialize_display()
			others_avatar[i].modulate.a = 1.0
			sync_avatar[others[i]] = others_avatar[i]

	await get_tree().create_timer(1.0).timeout

	FacilityManager.all_players_selected.connect(turn_manager.on_all_facilities_selected)
	GameManager.all_players_selected.connect(turn_manager.on_all_games_selected)
	player_avatar.initialize()

	#if multiplayer.is_server():
		#turn_manager.start_game(multiplayer.get_peers())

	if not multiplayer.is_server():
		# 客户端：显示教程，确认后通知服务器
		if tutorial_panel:
			tutorial_panel.tutorial_finished.connect(_on_tutorial_finished)
			call_deferred("_show_tutorial")
		else:
			# 如果没有教程面板，直接通知服务器就绪
			_rpc_client_ready.rpc_id(1, multiplayer.get_unique_id())
	else:
		# 服务器：初始化就绪列表
		_ready_players.clear()

func _input(event):
	if event is InputEventKey:
		if event.keycode == KEY_TAB:
			if event.pressed and not _tab_pressed:
				_tab_pressed = true
				if player_info_panel:
					var is_visible = player_info_panel.visible
					player_info_panel.visible = !is_visible
					if not is_visible:
						player_info_panel.refresh(player_avatar.player_data)
			elif not event.pressed:
				_tab_pressed = false

		elif event.keycode == KEY_SPACE:
			if event.pressed and not _space_pressed:
				_space_pressed = true
				if game_facility_panel:
					var is_visible = game_facility_panel.visible
					game_facility_panel.visible = !is_visible
					if not is_visible:
						game_facility_panel.refresh()
			elif not event.pressed:
				_space_pressed = false

func _set_card_selection_panel(title: String, hint: String, show_list: bool) -> void:
	var header := card_selection_ui.get_node_or_null("CenterContainer/PanelContainer/VBoxContainer/Header") as Label
	var hint_label := card_selection_ui.get_node_or_null("CenterContainer/PanelContainer/VBoxContainer/Hint") as Label
	var scroll := card_selection_ui.get_node_or_null("CenterContainer/PanelContainer/VBoxContainer/ScrollContainer") as ScrollContainer
	if header:
		header.text = title
	if hint_label:
		hint_label.text = hint
	if scroll:
		scroll.visible = show_list

func _setup_choice_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

# ---------- 打牌按钮 ----------
func _on_drop_button_pressed() -> void:
	if _selection_mode != "":
		return          # 选择模式中不允许普通出牌
	var card = hand_pile.selected
	if card != null:
		if not player_avatar.card_manager.can_play(card):
			#Events.hint_show_timed.emit("你不能打这张牌", 2.0)
			return

		card.position_offset = Vector2.ZERO
		player_avatar.card_manager.play_card(card)
		card.move_to(drop_pile)
		for i in drop_pile.cards.size():
			drop_pile.cards[i].z_index = i

# ==================== 选择交互 ====================

func _on_hand_selection_requested(count: int) -> void:
	_selection_mode = "hand"
	_selection_count = count
	_selected_cards.clear()
	hand_pile.disable_selection()
	_connect_hand_card_signals()
	turn_manager.end_button.disabled = true
	if card_selection_ui:
		_set_card_selection_panel("Select cards", "Choose cards from your hand, then confirm.", false)
		card_selection_ui.visible = true
		card_confirm_button.disabled = true

func _on_draw_selection_requested(count: int, card_type_filter: String) -> void:
	_selection_mode = "draw"
	_draw_selection_count = count
	_draw_selection_type = card_type_filter
	_draw_selected_cards.clear()
	turn_manager.end_button.disabled = true
	_show_draw_buttons()
	if card_selection_ui:
		_set_card_selection_panel("Select from deck", "Choose cards from the list, then confirm.", true)
		card_selection_ui.visible = true

func _on_player_selection_requested(card_data: PKUCardResource, effect: Dictionary, only_after: bool) -> void:
	_selection_mode = "player"
	_player_selected_id = -1
	turn_manager.end_button.disabled = true
	_show_player_buttons(only_after)

# ======================== 选择玩家 ========================

func _show_player_buttons(only_after: bool = false) -> void:
	if not player_vbox or not player_list:
		return

	for btn in _player_buttons:
		btn.queue_free()
	_player_buttons.clear()

	var my_id = multiplayer.get_unique_id()
	var others: Array[int] = []
	for pid in players:
		var st = turn_manager.player_statuses.get(pid, {})
		if pid != my_id and st.get("immune_to_target", 0) == 0:
			others.append(pid)

	# 百年孤独能力：允许选择自己
	if AbilityManager.is_ability_active(player_avatar, "solitude"):
		if not others.has(my_id):
			others.append(my_id)

	var my_idx = turn_manager.action_order.find(my_id) if turn_manager else -1

	for pid in others:
		# 如果 only_after 为真，则仅显示行动顺序晚于自己的玩家
		if only_after:
			if my_idx != -1 and pid != my_id:
				var pid_idx = turn_manager.action_order.find(pid)
				if pid_idx <= my_idx:
					continue

		var btn = Button.new()
		if pid == my_id:
			btn.text = "you"
		else:
			btn.text = IdName.players_name[pid]
		btn.toggle_mode = true
		_setup_choice_button(btn)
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
	turn_manager.end_button.disabled = false



func _on_confirm_selection() -> void:
	match _selection_mode:
		"hand":
			player_avatar.card_manager.on_hand_selected(_selected_cards)
			_cleanup_hand_selection()
		"draw":
			player_avatar.card_manager.on_draw_selected(_draw_selected_cards)
			_cleanup_draw_selection()

# ======================== 选择手牌 ========================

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
	if _selection_mode == "hand":
		_selection_mode = ""
		_selection_count = 0
		turn_manager.end_button.disabled = false
		if card_selection_ui:
			card_selection_ui.visible = false

# ======================== 选择抽牌堆 ========================

func _show_draw_buttons() -> void:
	if not draw_selection_vbox:
		return
	for btn in _draw_buttons:
		btn.queue_free()
	_draw_buttons.clear()

	if not draw_pile or draw_pile.cards.is_empty():
		return

	for card in draw_pile.cards:
		if not card or not card.card_data:
			continue
		if _draw_selection_type != "":
			if not card.card_data.card_type_str == _draw_selection_type:
				continue
		var btn = Button.new()
		btn.text = card.card_data.card_name if card.card_data.card_name else "Unknown"
		btn.toggle_mode = true
		_setup_choice_button(btn)
		btn.pressed.connect(_on_draw_button_toggled.bind(btn, card))
		draw_selection_vbox.add_child(btn)
		_draw_buttons.append(btn)

	card_confirm_button.disabled = true

func _on_draw_button_toggled(btn: Button, card: Card) -> void:
	if btn.button_pressed:
		if _draw_selected_cards.size() >= _draw_selection_count:
			btn.set_pressed_no_signal(false)
			return
		if not _draw_selected_cards.has(card):
			_draw_selected_cards.append(card)
	else:
		_draw_selected_cards.erase(card)

	card_confirm_button.disabled = (_draw_selected_cards.size() != _draw_selection_count)

func _cleanup_draw_selection() -> void:
	for btn in _draw_buttons:
		btn.queue_free()
	_draw_buttons.clear()
	_draw_selected_cards.clear()
	if _selection_mode == "draw":
		_selection_mode = ""
		_draw_selection_count = 0
		turn_manager.end_button.disabled = false
		if card_selection_ui:
			card_selection_ui.visible = false

func _show_tutorial() -> void:
	if tutorial_panel:
		var text = "
[center][font_size=24]新手教程[/font_size][/center]

[font_size=18]1. 游戏流程：[/font_size]
游戏共 16 个回合，每个回合分为 早、中、晚 3 个行动阶段。
在游戏开始时，你需要选择你的 初始游戏（限选1个），
在回合开始时，你需要选择你本回合的设施（限选3个），设施会决定你本回合的牌组
每个行动阶段，玩家根据随机数决定行动顺序，依序抽牌、打牌。
点击卡牌即可选取，再点击 未名湖 即可打出。
按下 Tab 键可查看 玩家信息（游戏进度，能力进度，所处状态，所处事件，抽牌堆卡牌）。
按下 Space 键可查看 通用信息（游戏与设施介绍）。

[font_size=18]2. 各项属性：[/font_size]
知识 & 快乐：基础属性。回合开始时，为你提供 数值÷2 的知识/快乐牌。
行动点数：基础资源，大多数卡牌打出时需要消耗。
金钱：特殊资源，部分卡牌打出时需要消耗。
回合结束时： 知识、快乐 -2
金钱每 4 回合 +2000。
以上属性显示在玩家面板上，自上而下依次为：快乐 → 知识 → 行动点数 → 金钱。

[font_size=18]3. 满足度：[/font_size]
满足度是游戏的 结算评分，受多种因素影响：
主要来自 通关游戏 和每回合结束时的 快乐值。
计算公式：
  • 通关游戏：+10 × 该游戏通关所需次数
  • 回合结束：+5 × 当前快乐值
某些事件或卡牌也会影响满足度。

[font_size=18]4. 特殊设定：[/font_size]
独自类牌（跑步除外）在打出会会增加它在本回合内所需的费用；
共同类牌只能选择行动顺序晚于你的玩家，没有目标时将无法打出；
呼唤类牌会限制手牌中某些牌的打出；
"
		tutorial_panel.show_tutorial(text)

func _on_tutorial_finished() -> void:
	_rpc_client_ready.rpc_id(1, multiplayer.get_unique_id())
	Events.update_hud_hint_text.emit("等待其他玩家阅读新手教程")

@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_ready(peer_id: int) -> void:
	if not multiplayer.is_server(): return
	if peer_id not in _ready_players:
		_ready_players.append(peer_id)
	# 所有客户端都已就绪
	if _ready_players.size() == multiplayer.get_peers().size():
		turn_manager.start_game(multiplayer.get_peers())

@rpc("any_peer", "call_local", "reliable")
func rpc_record_players(pid: int, pname: String):
	players.append(pid)
	IdName.players_name[pid] = pname
