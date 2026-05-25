# ability_manager.gd
extends Node

# ---------- 所有能力 ID 列表 ----------
const ALL_ABILITY_IDS: Array[String] = [
	"early_bird", "night_cat", "guitar", "dragonborn", "ai", "portal",
	"healthy_body", "untouchable", "aftersun", "moon_box", "crime",
	"solitude", "run_talk", "grind_king", "gamer", "master", "divine_berry",
	"wild_transformation", "bear_wisdom", "conqueror", "truth",
	"farewell_single", "bro_bro"
]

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
	"gamer": "玩家",
	"master": "大师",
	"divine_berry": "神莓术",
	"wild_transformation": "野性变形：熊",
	"bear_wisdom": "熊的智慧",
	"conqueror": "征服者",
	"truth": "世界的真相",
	"farewell_single": "告别单身",
	"bro_bro": "兄弟，兄弟..."
}

const ABILITY_POST_DESCRIPTIONS = {
	"early_bird": "健康生活。 早晨行动顺序+3，宿舍中熬夜变为早睡",
	"night_cat": "我见不到明天的太阳。 午夜行动点数+1，宿舍中早睡变为熬夜",
	"guitar": "不是说吉他热吗？ 每偶数回合开始时，快乐+1",
	"dragonborn": "都瓦克因。 每回合开始时，向随机抽牌堆加入2张龙吼",
	"ai": "能帮我全打了吗？ 每次行动，随机抽从抽牌堆打出1张牌",
	"portal": "全都通向我这里。 每回合开始向所有其他玩家塞2张传送门",
	"healthy_body": "你一个人跑了85km？ 每次行动，行动点数+1，抽牌+1",
	"untouchable": "紧密相连。 给其他玩家的接受类牌额外具有呼唤效果",
	"aftersun": "日日如此。 每回合开始时，向抽牌堆中加入1张快乐，1张苦痛",
	"moon_box": "波若波罗密。 每回合开始获得1张月光宝盒",
	"crime": "心中煎熬。 快乐<=3时,每次行动,行动点数+1",
	"solitude": "不可避免。 允许选择自己为目标",
	"run_talk": "但是跑步的时候别谈。 跑步相关牌费用-1",
	"grind_king": "你卷吧。 自学的费用不再因‘已独自学习’增加",
	"gamer": "别逗你玩哥笑了。 独自游戏类卡牌的费用不再因‘已独自游戏’增加",
	"master": "Fighting Master! 街霸6胜率从50%提升至75%",
	"divine_berry": "Fructus salutares, mihi succurrite. 每回合开始时，向抽牌堆加入1张神莓",
	"wild_transformation": "Roar! 无法获得知识牌，快乐变为狂野，每次行动，抽牌+1，快乐上限变为10",
	"bear_wisdom": "大德鲁伊。 快乐上限变为15，期末考试用快乐代替知识",
	"conqueror": "帝王之征。 文明6单位牌费用-1",
	"truth": "太阳照常升起。 免疫满足度乘算效果，每快乐增长为+8满足度",
	"farewell_single": "你不是我兄弟。 每个回合，快乐+1，获得该能力时 满足度*1.1",
	"bro_bro": "我不是你兄弟。 每个回合开始时，添加2张 别回头 到你的抽牌堆"
}

const ABILITY_PRE_DESCRIPTIONS = {
	"early_bird": "迈向健康生活。 早晨行动顺序+3，宿舍中熬夜变为早睡",
	"night_cat": "凌晨3点的北大。 午夜行动点数+1，宿舍中早睡变为熬夜",
	"guitar": "不是说吉他热吗？ 每偶数回合开始时，快乐+1",
	"healthy_body": "你一个人跑？ 每次行动，行动点数+1，抽牌+1",
	"untouchable": "紧密相连。 给其他玩家的接受类牌额外具有呼唤效果",
	"aftersun": "日日如此。 每回合开始时，向抽牌堆中加入1张快乐，1张苦痛",
	"moon_box": "波若波罗密。 每回合开始获得1张月光宝盒",
	"crime": "心中煎熬。 快乐<=1时,每次行动,行动点数+1",
	"solitude": "不可避免。 允许选择自己为目标",
	"run_talk": "但是跑步的时候别谈。 跑步相关牌费用-1",
	"grind_king": "要卷吗？ 自学的费用不再因‘已独自学习’增加",
	"gamer": "累吗？ 独自游戏类卡牌的费用不再因‘已独自游戏’增加",
	"truth": "沉在底部的，不是松软的泥土，而是一张张记录着你过往人生的卡牌......什么？ 满足度不再受85km/期中考/期末考影响，每快乐+8满足度",
	"farewell_single": "当然。 每个回合，快乐+1，获得该能力时 满足度*1.1",
	"bro_bro": "果然。 每个回合开始时，添加2张 别回头 到你的抽牌堆"
}

const ABILITY_INIT_COUNT = {
	"healthy_body": 6,   
	"guitar": 1,
	"untouchable": 3,
	"aftersun": 2,
	"moon_box": 2,
	"crime": 2,
	"solitude": 3,
	"run_talk": 2,
	"night_cat": 6,
	"early_bird": 6,
	"grind_king": 6,
	"gamer": 6,
	"truth": 7,
	"farewell_single": 4,
	"bro_bro": 4
}

# 每回合提供额外卡牌的能力配置（ID -> 卡牌列表）
const ABILITY_EXTRA_CARDS = {
	"dragonborn": {"cards": ["feim_zii_gron", "fus_ro_dah", "tiid_klo_ul", "joor_zah_frul"], "count": 2},
	"aftersun": {"cards": ["happiness", "pain"], "count": 2},
	"moon_box": {"cards": ["moonlight_box"], "count": 1},
	"divine_berry": {"cards": ["berry"], "count": 1},
	"wild_transformation": {"cards": ["bear_claw"], "count": 1},
	"truth": {"cards": ["tell_turth"], "count": 1},
	"bro_bro": {"cards": ["dont_look_back"], "count": 2}
}


static func get_ability_initial_count(ability_id: String) -> int:
	return ABILITY_INIT_COUNT.get(ability_id, 1)


func changer_player_ability(ability_id: String, data: PlayerData, i: int) -> void:
	data.abilities[ability_id] = data.abilities.get(ability_id, 0) + i
	if data.abilities[ability_id] == 0:
		print("%s get %s" % [data.player_name, ability_id])
		# 新增：能力激活时的瞬时效果
		match ability_id:
			"farewell_single":
				data.multiply_satisfaction(1.2)
			"wild_transformation":
				data.max_happiness = 10
			"bear_wisdom":
				data.max_happiness = 15
	else:
		print("%s progress %s %d" % [data.player_name, ability_id, data.abilities[ability_id]])
	# 同步逻辑保持不变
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
	for ability_id in data.abilities:
		if data.abilities[ability_id] == 0:
			if ABILITY_EXTRA_CARDS.has(ability_id):
				var config = ABILITY_EXTRA_CARDS[ability_id]
				if config is Array:
					# 旧格式：直接全部加入
					ids.append_array(config)
				elif config is Dictionary:
					var pool: Array = config.get("cards", [])
					var count: int = config.get("count", pool.size())
					if not pool.is_empty():
						var working_pool = pool.duplicate()
						for _i in range(count):
							if working_pool.is_empty():
								break
							var idx = randi() % working_pool.size()
							ids.append(working_pool[idx])
							working_pool.remove_at(idx)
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
			avatar.player_data.modify_happiness(1)
		"farewell_single":
			avatar.player_data.modify_happiness(1)
		"portal":
			var cm = avatar.card_manager
			if cm:
				var my_id = avatar.get_multiplayer_authority()
				var peers = cm.multiplayer.get_peers()
				for pid in peers:
					if pid != my_id and pid != 1:
						for i in range(2):
							cm.rpc_id(pid, "rpc_add_card_to_draw_pile", "portal", false)
		# aftersun 和 moon_box 已通过 ABILITY_EXTRA_CARDS 自动添加，无需单独处理

static func _apply_turn_end_effect(ability_id: String, avatar: Avatar, round: int) -> void:
	# 暂无
	pass

static func _apply_action_start_effect(ability_id: String, avatar: Avatar, action_name: String) -> void:
	match ability_id:
		"healthy_body":
			avatar.player_data.modify_actionpoint(1)
		"ai":
			_apply_ai_effect(avatar)
		"crime":
			if avatar.player_data.happiness <= 3:
				avatar.player_data.modify_actionpoint(1)
		"night_cat":
			if action_name == "midnight":
				avatar.player_data.modify_actionpoint(1)

static func _apply_action_end_effect(ability_id: String, avatar: Avatar, action_name: String) -> void:
	# 暂无
	pass

static func _apply_ai_effect(avatar: Avatar) -> void:
	var cm = avatar.card_manager
	if not cm or not cm.visual_draw_pile:
		return

	var playable_cards: Array[Card] = []
	for card in cm.visual_draw_pile.cards:
		if not cm.can_play(card, true):
			continue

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
		cm.play_card_from_draw_free(chosen)


# ---------- 工具方法 ----------

# 检查某能力是否激活
static func is_ability_active(avatar: Avatar, ability_id: String) -> bool:
	return avatar.player_data.abilities.get(ability_id, -1) == 0
