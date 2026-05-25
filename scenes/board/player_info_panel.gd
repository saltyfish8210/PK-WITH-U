extends Control

# 导出容器
@export var game_list: VBoxContainer
@export var ability_list: VBoxContainer
@export var status_list: VBoxContainer
@export var event_list: VBoxContainer
@export var draw_pile_list: VBoxContainer
@export var other_stats_list: VBoxContainer   # 新增：其他属性（里程、满足度）

# 预加载字体资源
var _font: Font = load("res://assets/fonts/LxgwWenkai/LXGWWenKai-Light.ttf")

func _ready() -> void:
	hide()

# 外部调用刷新数据
func refresh(player_data: PlayerData) -> void:
	if not player_data: return
	_fill_other_stats(player_data)           # 新增，放在最上面
	_fill_games(player_data.played_games)
	_fill_abilities(player_data.abilities)
	_fill_statuses(player_data.statuses)
	_fill_events()
	_fill_draw_pile(player_data.card_manager)

# ---------- 工具方法：创建带字体的 Label ----------
func _create_label(text: String = "") -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	# 防止文字过长超出容器，统一设置自动换行
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

# ---------- 其他属性（里程、满足度） ----------
func _fill_other_stats(player_data: PlayerData) -> void:
	_clear_container(other_stats_list)
	var label = _create_label()
	label.text = "里程：%d　　满足度：%d" % [player_data.mileage, player_data.satisfaction]
	other_stats_list.add_child(label)

# ---------- 游戏 ----------
func _fill_games(played_games: Dictionary) -> void:
	_clear_container(game_list)
	if played_games.is_empty():
		_add_no_label(game_list)
		return
	for game_id in played_games:
		var label = _create_label()
		var name = GameManager.GAME_NAMES.get(game_id, game_id)
		var progress = played_games[game_id]
		label.text = "%s (距离通关： %d)" % [name, progress]
		game_list.add_child(label)

# ---------- 能力 ----------
func _fill_abilities(abilities: Dictionary) -> void:
	_clear_container(ability_list)
	if abilities.is_empty():
		_add_no_label(ability_list)
		return

	for ability_id in abilities:
		var remaining = abilities[ability_id]
		var label = _create_label()
		var name = AbilityManager.ABILITY_NAMES.get(ability_id, ability_id)
		var desc = ""

		if remaining == 0:
			desc = AbilityManager.ABILITY_POST_DESCRIPTIONS.get(ability_id, "")
			if desc.is_empty():
				label.text = "%s (已获得)" % name
			else:
				label.text = "%s (已获得)： %s" % [name, desc]
		else:
			desc = AbilityManager.ABILITY_PRE_DESCRIPTIONS.get(ability_id, "")
			if desc.is_empty():
				label.text = "%s (距离获得能力： %d)" % [name, remaining]
			else:
				label.text = "%s (距离获得能力： %d)： %s" % [name, remaining, desc]

		ability_list.add_child(label)

# ---------- 状态 ----------
func _fill_statuses(statuses: Dictionary) -> void:
	_clear_container(status_list)

	var active = []
	for status_id in statuses:
		var turns = statuses[status_id]
		if turns != 0:
			active.append({ "id": status_id, "turns": turns })

	if active.is_empty():
		_add_no_label(status_list)
		return

	for entry in active:
		var sid: String = entry["id"]
		var turns: int = entry["turns"]
		var label = _create_label()
		var name = StatusManager.STATUS_NAMES.get(sid, sid)
		var desc = StatusManager.STATUS_DESCRIPTIONS.get(sid, "")

		var base = ""
		if sid in StatusManager.ACTION_STATUS:
			base = "%s （该行动后结束）" % name
		elif sid in StatusManager.ROUND_STATUS:
			base = "%s （该回合后结束）" % name
		else:
			base = "%s (剩余 %d 回合)" % [name, turns]

		label.text = base if desc.is_empty() else base + "： " + desc
		status_list.add_child(label)

# ---------- 事件 ----------
func _fill_events() -> void:
	_clear_container(event_list)
	var events = EventManager.active_duration_events
	if events.is_empty():
		_add_no_label(event_list)
		return

	for act in events:
		var evt: Dictionary = act["event"]
		var remaining = act["remaining_turns"]
		var name = evt.get("name", evt.get("id", "未知事件"))
		var desc = evt.get("description", "")
		var label = _create_label()
		if desc.is_empty():
			label.text = "%s (剩余 %d 回合)" % [name, remaining]
		else:
			label.text = "%s (剩余 %d 回合)： %s" % [name, remaining, desc]
		event_list.add_child(label)

# ---------- 抽牌堆（修改为一行显示，卡牌名用空格分隔） ----------
func _fill_draw_pile(card_manager: CardManager) -> void:
	_clear_container(draw_pile_list)
	if not card_manager or not card_manager.visual_draw_pile or card_manager.visual_draw_pile.cards.is_empty():
		_add_no_label(draw_pile_list)
		return

	# 收集所有卡牌名称
	var names: Array[String] = []
	for card in card_manager.visual_draw_pile.cards:
		var res = card.card_data as PKUCardResource
		if res:
			names.append(res.card_name)
		else:
			names.append("未知卡牌")
	# 用空格连接，只用一个 Label 显示
	var label = _create_label(" ".join(names))
	draw_pile_list.add_child(label)

# ---------- 工具 ----------
func _add_no_label(container: VBoxContainer) -> void:
	var label = _create_label("无")
	container.add_child(label)

func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()
