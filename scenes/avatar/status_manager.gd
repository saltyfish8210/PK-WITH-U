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
	"spring": "春天",
	"study_alone": "已独自学习",
	"game_alone": "已独自游戏"
	# 继续添加更多状态...
}

const STATUS_DESCRIPTIONS = {
	"stay_up": "今天决定熬夜。 该回合获得午夜行动",
	"early_sleep": "今天决定早睡。 下回合所有拥挤变为通畅",
	"defending": "别打我。 避免1次知识减少",
	"immune_to_target": "别选我。 不会被选中",
	"action_roll_bonus": "唯快不破。 行动顺序+3",
	"walk": "别硬走了。 散步/硬走 失去效果",
	"chat": "别尬聊了。 闲谈/尬聊 失去效果",
	"spring": "现在应该大概是春天。 散步/硬走，闲谈/尬聊 获得额外效果",
	"study_alone": "别卷了。 自学 费用+1",
	"game_alone": "有点累。 独自游戏类卡牌费用+1"
}

const ACTION_STATUS = ["walk", "chat", "short_action_roll_bonus", "immune_to_target"]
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
