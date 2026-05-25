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

static var Single_GAME_IDS = ["tes5", "bd3", "cv6"]
static var Multi_GAME_IDS = ["portal2", "sf6"]
var GAME_IDS = ["tes5", "portal2", "sf6", "bd3", "cv6"]

var _pending_choices: Dictionary = {}

signal all_players_selected()

func _ready() -> void:
	Bus.selection_confirmed.connect(_on_game_selection_confirmed)

func start_selection() -> void:
	if not multiplayer.is_server():
		return
	_pending_choices.clear()
	rpc("_show_game_ui")

func submit_choices(game_ids: Array[String]) -> void:
	var peer_id = multiplayer.get_unique_id()
	_request_choices.rpc_id(1, peer_id, game_ids)

func broadcast_choices() -> void:
	if not multiplayer.is_server():
		return
	rpc("_receive_all_choices", _pending_choices)

static func get_initial_play_count(game_id: String) -> int:
	return GAME_DATA.get(game_id, 0)

func progress_game(game_id: String) -> void:
	var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar

	if not avatar.played_games.has(game_id):
		var initial_count = GAME_DATA.get(game_id, 0)
		avatar.played_games[game_id] = initial_count

	if avatar.played_games[game_id] <= 0:
		return

	if avatar.played_games[game_id] > 0:
		avatar.played_games[game_id] -= 1

	if game_id == "bd3":
		if avatar.played_games[game_id] == 8:
			AbilityManager.changer_player_ability("divine_berry", avatar, 0)
		if avatar.played_games[game_id] == 4:
			AbilityManager.changer_player_ability("wild_transformation", avatar, 0)

	if avatar.played_games[game_id] == 0:
		print("%s 通关" % game_id)
		var initial_count = GAME_DATA.get(game_id, 0)
		avatar.modify_satisfaction(10 * initial_count)
		match game_id:
			"tes5":
				AbilityManager.changer_player_ability("dragonborn", avatar, 0)
			"portal2":
				AbilityManager.changer_player_ability("ai", avatar, 0)
			"portal2_together":
				AbilityManager.changer_player_ability("portal", avatar, 0)
			"sf6":
				AbilityManager.changer_player_ability("master", avatar, 0)
			"bd3":
				AbilityManager.changer_player_ability("bear_wisdom", avatar, 0)
				avatar.max_happiness = 15
			"cv6":
				AbilityManager.changer_player_ability("conqueror", avatar, 0)

static func get_turn_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	if not avatar:
		return ids

	for game_id in avatar.owned_games:
		if game_id in Single_GAME_IDS:
			if avatar.played_games[game_id] >= 0:
				ids.append("call_of_" + game_id)
			ids.append("play_" + game_id)
			ids.append("play_" + game_id)
		if game_id in Multi_GAME_IDS:
			if avatar.played_games[game_id] >= 0:
				ids.append("call_of_" + game_id)
			ids.append("play_" + game_id + "_together")
			ids.append("play_" + game_id)

	return ids

@rpc("authority", "call_remote", "reliable")
func _show_game_ui() -> void:
	var options: Array[Dictionary] = []
	for game_id in GAME_IDS:
		options.append({
			"id": game_id,
			"title": GAME_NAMES.get(game_id, game_id)
		})
	Bus.show_selection_ui.emit("game", "选择游戏", options, MAX_GAME_SELECTION)

@rpc("any_peer", "call_remote", "reliable")
func _request_choices(peer_id: int, game_ids: Array[String]) -> void:
	if not multiplayer.is_server():
		return
	_pending_choices[peer_id] = game_ids
	var total_players = multiplayer.get_peers().size()
	if _pending_choices.size() == total_players:
		all_players_selected.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_all_choices(all_choices: Dictionary) -> void:
	if multiplayer.is_server():
		return
	var my_id = multiplayer.get_unique_id()
	if all_choices.has(my_id):
		var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
		if avatar and avatar:
			var dict: Dictionary = {}
			for game_id in all_choices[my_id]:
				avatar.owned_games.append(game_id)
				dict[game_id] = GAME_DATA[game_id]
				if game_id in Multi_GAME_IDS:
					if game_id != "sf6":
						dict[game_id + "_together"] = GAME_DATA[game_id + "_together"]
			avatar.played_games = dict

func _on_game_selection_confirmed(source: String, selected_ids: Array) -> void:
	if source != "game":
		return
	submit_choices(selected_ids)
