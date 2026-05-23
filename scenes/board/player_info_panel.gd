extends Control

@export var game_list: VBoxContainer
@export var ability_list: VBoxContainer
@export var status_list: VBoxContainer

# 能力英文ID -> 中文名称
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
	# 继续添加更多能力...
}

# 状态英文ID -> 中文名称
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
	# 继续添加更多状态...
}

const ACTION_STATUS = ["walk", "chat"]
const ROUND_STATUS = ["stay_up", "study_alone", "game_alone"]

func _ready() -> void:
	hide()

func refresh(player_data: PlayerData) -> void:
	if not player_data: return
	_fill_games(player_data.played_games)
	_fill_abilities(player_data.abilities)
	_fill_statuses(player_data.statuses)

func _fill_games(played_games: Dictionary) -> void:
	_clear_container(game_list)
	for game_id in played_games:
		var label = Label.new()
		var name = GameManager.GAME_NAMES.get(game_id, game_id)
		var progress = played_games.get(game_id, 0)
		label.text = "%s (进度 %d)" % [name, progress]
		game_list.add_child(label)

func _fill_abilities(abilities: Dictionary) -> void:
	_clear_container(ability_list)
	if abilities.is_empty():
		var label = Label.new()
		label.text = "无"
		ability_list.add_child(label)
		return
	for ability_id in abilities:
		var label = Label.new()
		var name = ABILITY_NAMES.get(ability_id, ability_id)   # 使用映射
		var remaining = abilities[ability_id]
		label.text = "%s (剩余 %d)" % [name, remaining]
		ability_list.add_child(label)

func _fill_statuses(statuses: Dictionary) -> void:
	_clear_container(status_list)
	if statuses.is_empty():
		var label = Label.new()
		label.text = "无"
		status_list.add_child(label)
		return

	# 筛选出计数不为 0 的状态条目
	var active_statuses: Array[Dictionary] = []
	for status_id in statuses:
		var turns = statuses[status_id]
		if turns != 0:
			active_statuses.append({ "id": status_id, "turns": turns })

	# 如果没有活跃状态，显示“无”
	if active_statuses.is_empty():
		var label = Label.new()
		label.text = "无"
		status_list.add_child(label)
		return

	# 遍历活跃状态并生成标签
	for entry in active_statuses:
		var status_id: String = entry["id"]
		var turns: int = entry["turns"]
		var label = Label.new()
		var name = STATUS_NAMES.get(status_id, status_id)
		if status_id in ACTION_STATUS:
			label.text = "%s （该行动后结束）" % name
		elif status_id in ROUND_STATUS:
			label.text = "%s （该回合后结束）" % name
		else:
			label.text = "%s (剩余 %d 回合)" % [name, turns]
		status_list.add_child(label)

func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()
