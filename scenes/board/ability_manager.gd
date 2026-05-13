extends Node
static func get_turn_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	# 已获得的能力每回合开始时加入牌库
	for ability_id in avatar.player_data.abilities:
		ids.append(ability_id)
	return ids
