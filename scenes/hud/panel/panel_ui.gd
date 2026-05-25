extends Control

@export var tutorial_content: ScrollContainer
@export var tutorial_label: RichTextLabel
@export var player_info_content: ScrollContainer
@export var game_list: VBoxContainer
@export var ability_list: VBoxContainer
@export var status_list: VBoxContainer
@export var event_list: VBoxContainer
@export var draw_pile_list: VBoxContainer
@export var confirm_button: Button

const ABILITY_NAMES = {
	"early_bird": "早鸟", "night_cat": "夜猫", "guitar": "吉他", "dragonborn": "龙裔",
	"ai": "人工智能", "portal": "传送门", "healthy_body": "健康身体", "untouchable": "触不可及",
	"aftersun": "晒后假日", "moon_box": "月光宝盒", "crime": "罪与罚", "solitude": "百年孤独",
	"run_talk": "当我谈跑步时我谈些什么", "grind_king": "卷王", "gamer": "玩家", "master": "大师",
	"divine_berry": "神莓术", "wild_transformation": "野性变形：熊", "bear_wisdom": "熊的智慧",
	"conqueror": "征服者", "truth": "世界的真相", "farewell_single": "告别单身", "bro_bro": "兄弟，兄弟..."
}

const STATUS_NAMES = {
	"stay_up": "熬夜", "early_sleep": "早睡", "defending": "防御", "immune_to_target": "免疫目标",
	"action_roll_bonus": "行动顺序加成", "short_action_roll_bonus": "行动顺序加成",
	"walk": "硬走", "chat": "尬聊", "straight": "异性恋", "gay": "同性恋",
	"study_alone": "已独自学习", "game_alone": "已独自游戏"
}

const ACTION_STATUS = ["walk", "chat", "short_action_roll_bonus"]
const ROUND_STATUS = ["stay_up", "study_alone", "game_alone"]

const ABILITY_DESCRIPTIONS = {
	"early_bird": "健康生活。 早晨行动顺序+3，宿舍中熬夜变为早睡",
	"night_cat": "我见不到明天的太阳。 午夜行动点数+1，宿舍中早睡变为熬夜",
	"guitar": "不是说吉他热吗？ 每偶数回合开始时，快乐+1",
	"dragonborn": "都瓦克因。 每回合开始时，向抽牌堆加入3张龙吼",
	"ai": "能帮我全打了吗？ 每次行动，随机抽从抽牌堆打出1张牌",
	"portal": "全都通向我这里。 每回合开始向所有其他玩家塞2张传送门",
	"healthy_body": "你一个人跑了85km？ 每次行动，行动点数+1，抽牌+1",
	"untouchable": "紧密相连。 给其他玩家的接受类牌额外具有呼唤效果",
	"aftersun": "日日如此。 每回合开始时，向抽牌堆中加入1张快乐，1张苦痛",
	"moon_box": "波若波罗密。 每回合开始获得1张月光宝盒",
	"crime": "心中煎熬。 快乐<=1时,每次行动,行动点数+1",
	"solitude": "不可避免。 允许选择自己为目标",
	"run_talk": "但是跑步的时候别谈。 跑步相关牌费用-1",
	"grind_king": "你卷吧。 自学的费用不再因‘已独自学习’增加",
	"gamer": "别逗你玩哥笑了。 独自游戏类卡牌的费用不再因‘已独自游戏’增加",
	"master": "Fighting Master! 街霸6胜率从50%提升至75%",
	"divine_berry": "Fructus salutares, mihi succurrite. 每回合开始时，向抽牌堆加入1张神莓",
	"wild_transformation": "Roar! 无法获得知识牌，快乐变为狂野，每次行动，抽牌+1，快乐上限+2",
	"bear_wisdom": "大德鲁伊。 快乐上限+5，期末考试用快乐代替知识",
	"conqueror": "帝王之征。 文明6单位牌费用-1",
	"truth": "太阳照常升起。 免疫满足度乘算效果",
	"farewell_single": "背叛者。 异性恋状态下50%概率推进进度",
	"bro_bro": "别回头。 同性恋状态下50%概率推进进度"
}

const STATUS_DESCRIPTIONS = {
	"stay_up": "今天决定熬夜。 该回合获得午夜行动",
	"early_sleep": "今天决定早睡。 下回合所有拥挤变为通畅",
	"defending": "别打我。 避免1次知识减少",
	"immune_to_target": "别选我。 不会被选中",
	"action_roll_bonus": "唯快不破。 行动顺序+3",
	"walk": "别硬走了。 散步/硬走 失去效果",
	"chat": "别尬聊了。 闲谈/尬聊 失去效果",
	"straight": "当然。 闲谈/尬聊 有概率 推进 兄弟，兄弟",
	"gay": "果然。 散步/硬走 有概率 推进 告别单身",
	"study_alone": "别卷了。 自学 费用+1",
	"game_alone": "有点累。 独自游戏类卡牌费用+1"
}

func _ready() -> void:
	Bus.hud_show_tutorial.connect(show_tutorial)
	Bus.hud_toggle_player_info.connect(_on_toggle_player_info)
	hide()

func show_tutorial() -> void:
	tutorial_content.visible = true
	player_info_content.visible = false
	show()

func show_player_info(avatar: Avatar) -> void:
	if not avatar: return
	_fill_games(avatar.played_games)
	_fill_abilities(avatar.abilities)
	_fill_statuses(avatar.statuses)
	_fill_events()
	_fill_draw_pile(avatar.card_manager)
	tutorial_content.visible = false
	player_info_content.visible = true
	show()

func _fill_games(played_games: Dictionary) -> void:
	_clear_container(game_list)
	if played_games.is_empty():
		_add_no_label(game_list)
		return
	for game_id in played_games:
		var label = Label.new()
		var game_name = GameManager.GAME_NAMES.get(game_id, game_id)
		var progress = played_games[game_id]
		label.text = "%s (距离通关 %d)" % [game_name, progress]
		game_list.add_child(label)

func _fill_abilities(abilities: Dictionary) -> void:
	_clear_container(ability_list)
	if abilities.is_empty():
		_add_no_label(ability_list)
		return

	for ability_id in abilities:
		var remaining = abilities[ability_id]
		var label = Label.new()
		var ability_name = AbilityManager.ABILITY_NAMES.get(ability_id, ability_id)
		var desc = ""

		if remaining == 0:
			# 能力已激活
			desc = AbilityManager.ABILITY_POST_DESCRIPTIONS.get(ability_id, "")
			if desc.is_empty():
				label.text = "%s (已获得)" % ability_name
			else:
				label.text = "%s (已获得)： %s" % [ability_name, desc]
		else:
			# 能力未激活
			desc = AbilityManager.ABILITY_PRE_DESCRIPTIONS.get(ability_id, "")
			if desc.is_empty():
				label.text = "%s (距离获得能力： %d)" % [ability_name, remaining]
			else:
				label.text = "%s (距离获得能力： %d)： %s" % [ability_name, remaining, desc]
		ability_list.add_child(label)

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
		var label = Label.new()
		var status_name = STATUS_NAMES.get(sid, sid)
		var desc = STATUS_DESCRIPTIONS.get(sid, "")
		var base = ""
		if sid in ACTION_STATUS:
			base = "%s （该行动后结束）" % status_name
		elif sid in ROUND_STATUS:
			base = "%s （该回合后结束）" % status_name
		else:
			base = "%s (剩余 %d 回合)" % [status_name, turns]
		label.text = base if desc.is_empty() else base + "： " + desc
		status_list.add_child(label)

func _fill_events() -> void:
	_clear_container(event_list)
	var events = EventManager.active_duration_events
	if events.is_empty():
		_add_no_label(event_list)
		return
	for act in events:
		var evt: Dictionary = act["event"]
		var remaining = act["remaining_turns"]
		var event_name = evt.get("name", evt.get("id", "未知事件"))
		var desc = evt.get("description", "")
		var label = Label.new()
		label.text = "%s (剩余 %d 回合)" % [event_name, remaining]\
			if desc.is_empty()\
			else "%s (剩余 %d 回合)： %s" % [name, remaining, desc]
		event_list.add_child(label)

func _fill_draw_pile(card_manager: CardManager) -> void:
	_clear_container(draw_pile_list)
	if not card_manager or not card_manager.visual_draw_pile or card_manager.visual_draw_pile.cards.is_empty():
		_add_no_label(draw_pile_list)
		return
	for card in card_manager.visual_draw_pile.cards:
		var label = Label.new()
		var res = card.card_data as PKUCardResource
		label.text = res.card_name if res else "未知卡牌"
		draw_pile_list.add_child(label)

func _add_no_label(container: VBoxContainer) -> void:
	var label = Label.new()
	label.text = "无"
	container.add_child(label)

func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()

func _on_toggle_player_info(avatar: Avatar) -> void:
	if visible and player_info_content.visible:
		hide()
	else:
		show_player_info(avatar)

func _on_confirm_button_pressed() -> void:
	var was_tutorial = tutorial_content.visible
	hide()
	if was_tutorial:
		Bus.tutorial_finished.emit()
	Bus.info_panel_closed.emit()
