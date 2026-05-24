extends Node

const GAME_DATA: Dictionary = {
	"tes5": 10,
	"portal2": 6,
	"portal2_together": 6,
	"sf6": 8,
	"bd3": 12,
	"cv6": 6
}

const GAME_NAMES = {
	"tes5": "上古卷轴5",
	"portal2": "传送门2",
	"portal2_together": "传送门2联机",
	"sf6": "街霸6",
	"bd3": "博德之门3",
	"cv6": "文明6"
}

const MAX_GAME_SELECTION: int = 1 

static  var Single_GAME_IDS = ["tes5", "bd3", "cv6"]
static var Multi_GAME_IDS = ["portal2", "sf6"]
var GAME_IDS = ["tes5", "portal2", "sf6", "bd3", "cv6"]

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

func progress_game(game_id: String) -> void:
	var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
	var data = avatar.player_data

	if not data.played_games.has(game_id):
		var initial_count = GAME_DATA.get(game_id, 0)
		data.played_games[game_id] = initial_count

	if data.played_games[game_id] <= 0:
		return

	if data.played_games[game_id] > 0:
		data.played_games[game_id] -= 1

	if game_id == "bd3":
		if data.played_games[game_id] == 8:
			AbilityManager.changer_player_ability("divine_berry", data, 0)
		if data.played_games[game_id] == 4:
			AbilityManager.changer_player_ability("wild_transformation", data, 0)

	if data.played_games[game_id] == 0:
		print("%s 通关" % game_id)
		var initial_count = GAME_DATA.get(game_id, 0)
		data.modify_satisfaction(10 * initial_count)
		match game_id:
			"tes5":
				AbilityManager.changer_player_ability("dragonborn", data, 0)
			"portal2":
				AbilityManager.changer_player_ability("ai", data, 0)
			"portal2_together":
				AbilityManager.changer_player_ability("portal", data, 0)
			"sf6":
				AbilityManager.changer_player_ability("master", data, 0)
			"bd3":
				AbilityManager.changer_player_ability("bear_wisdom", data, 0)
				data.max_happiness = 15
			"cv6":
				AbilityManager.changer_player_ability("conqueror", data, 0)


## 根据 avatar 获得卡牌（静态工具，原 get_turn_cards_for_player 保持不变）
static func get_turn_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	if not avatar or not avatar.player_data:
		return ids

	for game_id in avatar.player_data.owned_games:
		# 每个游戏每回合添加 1 张“游戏的呼唤”和 2 张“玩游戏”
		if game_id in Single_GAME_IDS:
			if avatar.player_data.played_games[game_id] >= 0:
				ids.append("call_of_" + game_id)
			ids.append("play_" + game_id)
			ids.append("play_" + game_id)
		if game_id in Multi_GAME_IDS:
			if avatar.player_data.played_games[game_id] >= 0:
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


## 客户端接收全量选择，更新自己的 PlayerData.played_games
@rpc("authority", "call_remote", "reliable")
func _receive_all_choices(all_choices: Dictionary) -> void:
	if multiplayer.is_server():
		return
	Events.update_hud_hint_text.emit("")
	var my_id = multiplayer.get_unique_id()
	if all_choices.has(my_id):
		var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
		if avatar and avatar.player_data:
			var dict: Dictionary = {}
			for game_id in all_choices[my_id]:
				avatar.player_data.owned_games.append(game_id)
				dict[game_id] = GAME_DATA[game_id]   # 赋予初始通关次数
				if game_id in Multi_GAME_IDS:
					if game_id != "sf6":
						dict[game_id + "_together"] = GAME_DATA[game_id + "_together"]
			avatar.player_data.played_games = dict
