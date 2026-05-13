extends Node
static func get_turn_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	# 遍历玩家拥有的游戏 ID（例如存储在 avatar.player_data.owned_games）
	for game_id in avatar.player_data.owned_games:
		# 每个游戏每回合添加 1 张“游戏的呼唤”和 1 张“玩游戏”
		ids.append(game_id + "_call")      # 例 "lol_call"
		ids.append(game_id + "_play")      # 例 "lol_play"
	return ids
