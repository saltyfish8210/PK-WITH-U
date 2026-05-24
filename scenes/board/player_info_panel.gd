extends Control

# 导出容器
@export var game_list: VBoxContainer
@export var ability_list: VBoxContainer
@export var status_list: VBoxContainer
@export var event_list: VBoxContainer
@export var draw_pile_list: VBoxContainer  

# ---------- 名称映射（保持不变） ----------
const ABILITY_NAMES = {
	"early_bird": "早鸟",
	"night_cat": "夜猫",
	"guitar": "吉他",
	"dragonborn": "龙裔",
	"ai": "人工智能",
	"portal": "传送门",
	"healthy_body": "健康身体",
	"untouchable": "触不可及",
	"aftersun": "晒后假日",
	"moon_box": "月光宝盒",
	"crime": "罪与罚",
	"solitude": "百年孤独",
	"run_talk": "当我谈跑步时我谈些什么",
	"grind_king": "卷王",
	"master": "大师",
	"divine_berry": "神莓术",
	"wild_transformation": "野性变形：熊",
	"bear_wisdom": "熊的智慧",
	"conqueror": "征服者",
	"truth": "世界的真相",
	"farewell_single": "告别单身",
	"bro_bro": "兄弟，兄弟..."
}

const STATUS_NAMES = {
	"stay_up": "熬夜",
	"early_sleep": "早睡",
	"defending": "防御",
	"immune_to_target": "免疫目标",
	"action_roll_bonus": "行动顺序加成",
	"walk": "硬走",
	"chat": "尬聊",
	"straight": "异性恋",
	"gay": "同性恋",
	"study_alone": "已独自学习",
	"game_alone": "已独自游戏"
}

const ACTION_STATUS = ["walk", "chat"]
const ROUND_STATUS = ["stay_up", "study_alone", "game_alone"]

const ABILITY_DESCRIPTIONS = {
	"early_bird": "早晨行动顺序+3，宿舍中熬夜变为早睡",
	"night_cat": "午夜行动+1费，宿舍中早睡变为熬夜",
	"guitar": "每偶数回合快乐+1",
	"dragonborn": "每回合开始抽牌堆加入3张龙吼",
	"ai": "每次行动开始随机免费打出一张牌",
	"portal": "每回合开始向所有其他玩家塞3张传送门",
	"healthy_body": "每个行动+1费，多抽1张牌",
	"untouchable": "打出 together 牌时额外塞给目标一张该牌的复制",
	"aftersun": "每回合开始获得快乐+1和苦痛+1",
	"moon_box": "每回合开始获得1张月光宝盒",
	"crime": "快乐为0时每次行动+1费",
	"solitude": "允许选择自己为目标",
	"run_talk": "跑步相关牌费用-1",
	"grind_king": "打出独自学习时推进该能力进度",
	"master": "街霸6胜率从50%提升至75%",
	"divine_berry": "每回合开始将1张神莓加入抽牌堆",
	"wild_transformation": "无法获得知识牌，快乐变为狂野，每行动多抽1张，快乐上限+2",
	"bear_wisdom": "快乐上限+5，期末考试用快乐代替知识",
	"conqueror": "打出 unit 标签牌费用-1",
	"truth": "免疫满足度乘算效果",
	"farewell_single": "异性恋状态下50%概率推进进度",
	"bro_bro": "同性恋状态下50%概率推进进度"
}

const STATUS_DESCRIPTIONS = {
	"stay_up": "可以在午夜行动",
	"early_sleep": "拥挤变为通畅",
	"defending": "阻止一次知识降低",
	"immune_to_target": "不能被其他玩家选中",
	"action_roll_bonus": "行动掷骰结果+3",
	"walk": "本行动无法打出 walk 牌",
	"chat": "本行动无法打出 chat 牌",
	"straight": "异性恋状态",
	"gay": "同性恋状态",
	"study_alone": "学习费用+1",
	"game_alone": "游戏费用+1"
}

func _ready() -> void:
	hide()

# 外部调用刷新数据
func refresh(player_data: PlayerData) -> void:
	if not player_data: return
	_fill_games(player_data.played_games)
	_fill_abilities(player_data.abilities)
	_fill_statuses(player_data.statuses)
	_fill_events()
	_fill_draw_pile(player_data.card_manager)   # 新增

# ---------- 游戏 ----------
func _fill_games(played_games: Dictionary) -> void:
	_clear_container(game_list)
	if played_games.is_empty():
		_add_no_label(game_list)
		return
	for game_id in played_games:
		var label = Label.new()
		var name = GameManager.GAME_NAMES.get(game_id, game_id)
		var progress = played_games[game_id]
		label.text = "%s (进度 %d)" % [name, progress]
		game_list.add_child(label)

# ---------- 能力 ----------
func _fill_abilities(abilities: Dictionary) -> void:
	_clear_container(ability_list)
	if abilities.is_empty():
		_add_no_label(ability_list)
		return
	for ability_id in abilities:
		var label = Label.new()
		var name = ABILITY_NAMES.get(ability_id, ability_id)
		var remaining = abilities[ability_id]
		var desc = ABILITY_DESCRIPTIONS.get(ability_id, "")
		if desc.is_empty():
			label.text = "%s (剩余 %d)" % [name, remaining]
		else:
			label.text = "%s (剩余 %d)： %s" % [name, remaining, desc]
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
		var label = Label.new()
		var name = STATUS_NAMES.get(sid, sid)
		var desc = STATUS_DESCRIPTIONS.get(sid, "")

		var base = ""
		if sid in ACTION_STATUS:
			base = "%s （该行动后结束）" % name
		elif sid in ROUND_STATUS:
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
		var label = Label.new()
		if desc.is_empty():
			label.text = "%s (剩余 %d 回合)" % [name, remaining]
		else:
			label.text = "%s (剩余 %d 回合)： %s" % [name, remaining, desc]
		event_list.add_child(label)

# ---------- 抽牌堆（新增） ----------
func _fill_draw_pile(card_manager: CardManager) -> void:
	_clear_container(draw_pile_list)
	if not card_manager or not card_manager.visual_draw_pile or card_manager.visual_draw_pile.cards.is_empty():
		_add_no_label(draw_pile_list)
		return

	for card in card_manager.visual_draw_pile.cards:
		var label = Label.new()
		var res = card.card_data as PKUCardResource
		if res:
			label.text = res.card_name
		else:
			label.text = "未知卡牌"
		draw_pile_list.add_child(label)

# ---------- 工具 ----------
func _add_no_label(container: VBoxContainer) -> void:
	var label = Label.new()
	label.text = "无"
	container.add_child(label)

func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()
