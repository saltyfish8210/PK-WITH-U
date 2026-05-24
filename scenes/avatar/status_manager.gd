class_name StatusManager
extends Node

const STATUS_NAMES = {
	"stay_up": "熬夜",
	"early_sleep": "早睡",
	"defending": "防御",
	"immune_to_target": "免疫目标",
	"action_roll_bonus": "行动顺序加成",
	"short_action_roll_bonus": "行动顺序加成",
	"walk": "硬走",
	"chat": "尬聊",
	"straight": "异性恋",
	"gay": "同性恋",
	"study_alone": "已独自学习",
	"game_alone": "已独自游戏"
	# 继续添加更多状态...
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

const ACTION_STATUS = ["walk", "chat", "short_action_roll_bonus"]
const ROUND_STATUS = ["stay_up", "study_alone", "game_alone"]

@export var avatar: Avatar
@export var data: PlayerData

func change_player_status(type: String, i: int) -> void:
	data.statuses[type] = data.statuses.get(type, 0) + i
	if data.statuses[type] < 0:
		data.statuses[type] = 0
	print("%s in %s: %d"% [data.player_name, type, data.statuses[type]])
	var tm = get_tree().get_first_node_in_group("turn_manager")
	if tm:
		tm.player_statuses[IdName.local_player_id] = data.statuses.duplicate()
		tm.rpc_update_status.rpc(data.statuses.duplicate())

func tick_statuses() -> void:
	for key in data.statuses.keys():
		if key in ROUND_STATUS:
			change_player_status(key, -100)
		var value = data.statuses[key]
		if value > 0:
			change_player_status(key, -1)
