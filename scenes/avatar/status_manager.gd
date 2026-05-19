class_name StatusManager
extends Node

@export var avatar: Avatar
@export var data: PlayerData

func change_player_status(type: String, i: int) -> void:
	data.statuses[type] = data.statuses.get(type, 0) + i
	print("%s in %s: %d"% [data.player_name, type, data.statuses[type]])
	var tm = get_tree().get_first_node_in_group("turn_manager")
	if tm:
		tm.player_statuses[IdName.local_player_id] = data.statuses.duplicate()
		tm.rpc_update_status.rpc(data.statuses.duplicate())

func tick_statuses() -> void:
	for key in data.statuses.keys():
		var value = data.statuses[key]
		if value > 0:
			change_player_status(key, -1)
