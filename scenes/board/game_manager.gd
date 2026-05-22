extends Node

const GAME_DATA: Dictionary = {
	"tes5": 9,
	"portal2": 6,
	"portal2_together": 6,
	"sf6": 8
}
static  var Single_GAME_IDS = ["tes5"]
static var Multi_GAME_IDS = ["portal2", "sf6"]
var GAME_IDS = ["tes5", "portal2", "sf6"]

var _pending_choices: Dictionary = {}

signal all_players_selected()
signal show_ui_request()


# ---------- 公开方法 ----------

## 服务器调用，游戏开始时启动选择（只会调用一次）
func start_selection() -> void:
	if not multiplayer.is_server():
		return
	_pending_choices.clear()
	rpc("_show_game_ui")

## 客户端提交选择
func submit_choices(game_ids: Array[String]) -> void:
	var peer_id = multiplayer.get_unique_id()
	_request_choices.rpc_id(1, peer_id, game_ids)

## 广播选择结果（由 TurnManager 在所有人选完后调用）
func broadcast_choices() -> void:
	if not multiplayer.is_server():
		return
	rpc("_receive_all_choices", _pending_choices)

static func get_initial_play_count(game_id: String) -> int:
	return GAME_DATA.get(game_id, 0)

## 根据 avatar 获得卡牌（静态工具，原 get_turn_cards_for_player 保持不变）
static func get_turn_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	if not avatar or not avatar.player_data:
		return ids

	for game_id in avatar.player_data.owned_games:
		# 每个游戏每回合添加 1 张“游戏的呼唤”和 2 张“玩游戏”
		if game_id in Single_GAME_IDS:
			if avatar.player_data.owned_games[game_id] >= 0:
				ids.append("call_of_" + game_id)
			ids.append("play_" + game_id)
			ids.append("play_" + game_id)
		if game_id in Multi_GAME_IDS:
			if avatar.player_data.owned_games[game_id] >= 0:
				ids.append("call_of_" + game_id)
			ids.append("play_" + game_id + "_together")
			ids.append("play_" + game_id)
		
	return ids

# ---------- RPC ----------

@rpc("authority", "call_remote", "reliable") 
func _show_game_ui() -> void:
	show_ui_request.emit()


@rpc("any_peer", "call_remote", "reliable")
func _request_choices(peer_id: int, game_ids: Array[String]) -> void:
	if not multiplayer.is_server():
		return
	_pending_choices[peer_id] = game_ids
	var total_players = multiplayer.get_peers().size()
	if _pending_choices.size() == total_players:
		all_players_selected.emit()


## 客户端接收全量选择，更新自己的 PlayerData.owned_games
@rpc("authority", "call_remote", "reliable")
func _receive_all_choices(all_choices: Dictionary) -> void:
	if multiplayer.is_server():
		return
	var my_id = multiplayer.get_unique_id()
	if all_choices.has(my_id):
		var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
		if avatar and avatar.player_data:
			var dict: Dictionary = {}
			for game_id in all_choices[my_id]:
				dict[game_id] = GAME_DATA[game_id]   # 赋予初始通关次数
				if game_id in Multi_GAME_IDS:
					if game_id != "sf6":
						dict[game_id + "_together"] = GAME_DATA[game_id + "_together"]
			avatar.player_data.owned_games = dict
