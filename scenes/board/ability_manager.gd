extends Node

# ---------- 所有能力 ID 列表 ----------
const ALL_ABILITY_IDS: Array[String] = [
	"early_bird",
	"strong_body",
	"same_happiness",
	"guitar",
	"dragonborn",
	"ai"
]

const ABILITY_INIT_COUNT = {
	"same_happiness": 3,   
	# 其他需要累积触发的能力...
}

# 每回合提供额外卡牌的能力配置（ID -> 卡牌列表）
const ABILITY_EXTRA_CARDS = {
	"dragonborn": ["feim_zii_gron", "fus_ro_dah", "tiid_klo_ul"]
}


static func get_ability_initial_count(ability_id: String) -> int:
	return ABILITY_INIT_COUNT[ability_id] 

func changer_player_ability(ability_id: String, data: PlayerData, i: int) -> void:
	data.abilities[ability_id] = data.abilities.get(ability_id, 0) + i
	if data.abilities[ability_id] == 0:
		print("%s get %s"% [data.player_name, ability_id])
	var tm = get_tree().get_first_node_in_group("turn_manager")
	if tm:
		tm.player_abilities[IdName.local_player_id] = data.abilities.duplicate()
		tm.rpc_update_ability.rpc(data.abilities.duplicate())

# 返回本回合应加入牌库的卡牌 ID
static func get_turn_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	if not avatar or not avatar.player_data:
		return ids

	var data = avatar.player_data

	# 已获得的能力提供的额外卡牌
	for ability_id in data.abilities:
		if data.abilities[ability_id] == 0:         # 只处理已完成的能力
			if ABILITY_EXTRA_CARDS.has(ability_id):
				ids.append_array(ABILITY_EXTRA_CARDS[ability_id])

	return ids


# ---------- 回合/行动（本地玩家） ----------

static func on_turn_start(avatar: Avatar, round: int) -> void:
	if not avatar or not avatar.player_data:
		return
	var data = avatar.player_data
	for ability_id in data.abilities:
		if data.abilities[ability_id] == 0:
			_apply_turn_start_effect(ability_id, avatar, round)

static func on_turn_end(avatar: Avatar, round: int) -> void:
	if not avatar or not avatar.player_data:
		return
	var data = avatar.player_data
	for ability_id in data.abilities:
		if data.abilities[ability_id] == 0:
			_apply_turn_end_effect(ability_id, avatar, round)

static func on_action_start(avatar: Avatar, action_name: String) -> void:
	if not avatar or not avatar.player_data:
		return
	var data = avatar.player_data
	for ability_id in data.abilities:
		if data.abilities[ability_id] == 0:
			_apply_action_start_effect(ability_id, avatar, action_name)

static func on_action_end(avatar: Avatar, action_name: String) -> void:
	if not avatar or not avatar.player_data:
		return
	var data = avatar.player_data
	for ability_id in data.abilities:
		if data.abilities[ability_id] == 0:
			_apply_action_end_effect(ability_id, avatar, action_name)


# ---------- 具体效果实现 ----------

static func _apply_turn_start_effect(ability_id: String, avatar: Avatar, round: int) -> void:
	match ability_id:
		"guitar":
			if round % 2 == 0:
				avatar.player_data.modify_happiness(1)
		# 其他能力效果可继续添加

static func _apply_turn_end_effect(ability_id: String, avatar: Avatar, round: int) -> void:
	# 示例：同乐（需要跨玩家数据，暂不实现）
	pass

static func _apply_action_start_effect(ability_id: String, avatar: Avatar, action_name: String) -> void:
	match ability_id:
		"strong_body":
			avatar.player_data.modify_actionpoint(1)
		"ai":
			_apply_ai_effect(avatar)

static func _apply_action_end_effect(ability_id: String, avatar: Avatar, action_name: String) -> void:
	# 暂无
	pass

static func _apply_ai_effect(avatar: Avatar) -> void:
	var cm = avatar.card_manager
	if not cm or not cm.visual_draw_pile:
		return

	var playable_cards: Array[Card] = []
	for card in cm.visual_draw_pile.cards:
		# 忽略费用检查，但必须满足其他条件（状态、标签、交互等）
		if not cm.can_play(card, true):   # 注意：CardManager.can_play 需要支持 ignore_cost 参数
			continue

		# 排除需要手动交互的卡牌（效果类型以 "select_" 开头）
		var card_resource = card.card_data as PKUCardResource
		if card_resource:
			var has_interactive = false
			for eff in card_resource.effects:
				if eff.get("type", "").begins_with("select_"):
					has_interactive = true
					break
			if has_interactive:
				continue

		playable_cards.append(card)

	if not playable_cards.is_empty():
		var chosen = playable_cards[randi() % playable_cards.size()]
		print("ai 打出 %s" % chosen.card_data.card_name)
		cm.play_card_from_draw_free(chosen)
