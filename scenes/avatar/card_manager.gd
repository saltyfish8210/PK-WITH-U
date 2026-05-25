class_name CardManager
extends Node

const CALL_TAG_MAP: Dictionary = {
	"study": "call_of_study",
	"game": "call_of_game",
	"running": "call_of_running"
}

const CARD_CONFLICTS = {
	"stay_up": {
		"statuses": ["early_sleep"],
		"abilities": ["early_bird"]
		},
	"early_sleep": {
		"statuses": ["stay_up"],
		"abilities": ["night_cat"]
		}
}

const TAG_CONFLICTS = {
	"study": ["call_of_game", "call_of_running"],
	"game":  ["call_of_study"],
	"running": ["call_of_study"]
}

@export var CARD_REGISTRY: Registry
@export var avatar: Avatar
@export var data: PlayerData
@export var status_manager: StatusManager
@export var visual_draw_pile: CardPile       
@export var visual_hand_pile: PKUCardHand       
@export var visual_discard_pile: CardPile   
@export var visual_drop_pile: CardPile   

var hand_cards: Array[Card] = []            # 当前手牌节点引用
var kept_cards: Array[Card] = []

signal hand_changed()

# ---------- 新增：选择交互相关 ----------
var _pending_effects: Array[Dictionary] = []        # 剩余待处理的效果
var _pending_effect_index: int = 0
var _pending_card_resource: PKUCardResource = null

# 信号：通知 UI 进行选择
signal hand_selection_requested(count: int)
signal player_selection_requested(card_data: PKUCardResource, effect: Dictionary, only_after: bool)
signal draw_selection_requested(count: int, card_type_filter: String)

func _ready() -> void:
	clear_all()
	hand_changed.connect(_refresh_all_hand_costs)


# ==================== 回合牌堆构建 ====================
func build_deck() -> void:
	#for card in kept_cards:
	#	if is_instance_valid(card) and card in hand_cards:
	#		card.move_to(visual_discard_pile, 0.3)
	#		hand_cards.erase(card)
	#kept_cards.clear()

	status_manager.tick_statuses()
	clear_all()

	var card_ids: Array[String] = []

	if not AbilityManager.is_ability_active(avatar, "wild_transformation"):
		if data.knowledge > 0:
			var num = int(data.knowledge / 2)
			for i in num:
				if i < 5:
					card_ids.append("knowledge")

	if data.happiness > 0:
		var num = int(data.happiness / 2)
		for i in num:
			if i < 5:
				card_ids.append("happiness")

	if not data.ability_cards.is_empty():
		for id in data.ability_cards:
			card_ids.append("%s" % id)

	card_ids.append_array(EventManager.get_event_cards_for_player(avatar))
	card_ids.append_array(FacilityManager.get_cards_for_player(avatar))
	card_ids.append_array(GameManager.get_turn_cards_for_player(avatar))
	card_ids.append_array(AbilityManager.get_turn_cards_for_player(avatar))

	await get_tree().create_timer(0.2).timeout
	card_ids.shuffle()

	card_ids = _replace_cards(card_ids)

	for id in card_ids:
		#print("%s" % id)
		var resource := (CARD_REGISTRY.load_entry(id) as PKUCardResource).duplicate()
		if not resource:
			continue
		var card := Card.new(resource)
		card.move_to(visual_draw_pile, 0)

	visual_draw_pile.shuffle()


# ==================== 抽牌 / 弃牌 / 出牌 ====================
func draw_cards(count: int) -> void:
	if not visual_draw_pile or not visual_hand_pile:
		return
	for _i in range(count):
		if visual_draw_pile.cards.is_empty():
			break
		var card := visual_draw_pile.cards[0] 
		card.move_to(visual_hand_pile, 0.3)
		if not card.is_front_face:
			card.flip()
		hand_cards.append(card)
	hand_changed.emit()

func discard_all() -> void:
	for card in visual_drop_pile.cards.duplicate():
		if is_instance_valid(card):
			card.move_to(visual_discard_pile, 0.3)
			if card.get_parent() and card.get_parent() is CardContainer:
				card.position_offset = Vector2.ZERO
				(card.get_parent() as CardContainer).arrange()

	for card in hand_cards.duplicate():
		if card in kept_cards:
			continue
		if is_instance_valid(card):
			card.move_to(visual_discard_pile, 0.3)
			if card.get_parent() and card.get_parent() is CardContainer:
				card.position_offset = Vector2.ZERO
				(card.get_parent() as CardContainer).arrange()
			hand_cards.erase(card)
	hand_changed.emit()

func clear_all() -> void:
	if visual_hand_pile:
		visual_hand_pile.clear_and_free()
	if visual_discard_pile:
		visual_discard_pile.clear_and_free()
	if visual_draw_pile:
		visual_draw_pile.clear_and_free()
	if visual_drop_pile:
		visual_drop_pile.clear_and_free()
	hand_cards.clear()
	hand_changed.emit()

## 打出一张牌（进入效果链）
func play_card(card: Card) -> void:
	if card not in hand_cards:
		return
	hand_cards.erase(card)
	if card in kept_cards:
		kept_cards.erase(card)
	hand_changed.emit()
	_start_effects(card.card_data)

func can_play(card: Card, skip_cost: bool = false) -> bool:
	var res = card.card_data
	if not res is PKUCardResource:
		return false
	var pku = res as PKUCardResource

	if not skip_cost:
		var actionpoint_cost = get_actionpoint_cost(pku)
		if actionpoint_cost > data.actionpoint:
			Events.hint_show_timed.emit("你没有足够的行动点数", 2.0)
			return false
		if pku.money_cost > data.money:
			Events.hint_show_timed.emit("你没有足够的钱", 2.0)
			return false

	if not _card_id_tag_check(pku):
		return false

	for eff in pku.effects:
		var type: String = eff.get("type", "")
		match type:
			"progress_ability":
				if AbilityManager.is_ability_active(avatar, eff["ability_id"]):
					Events.hint_show_timed.emit("你已经获得了这个能力", 2.0)
					return false
			"select_cards_to_discard":
				if hand_cards.size() - 1 < eff["count"]:
					Events.hint_show_timed.emit("你没有足够的手牌", 2.0)
					return false
			"select_card_from_hand_to_draw_top":
				if hand_cards.size() - 1 <= 0:
					Events.hint_show_timed.emit("你没有足够的手牌", 2.0)
					return false
			"select_cards_to_keep":
				pass
			"select_card_from_draw_to_hand":
				pass
			"select_cards_from_draw_to_discard":
				pass
			"select_player":
				if not _can_select_player(pku):
					Events.hint_show_timed.emit("没有可供选择的目标", 2.0)
					return false
	return true

func add_card_to_hand(card_id: String) -> void:
	if not visual_hand_pile: return
	var resource := (CARD_REGISTRY.load_entry(card_id) as PKUCardResource).duplicate()
	if not resource: return
	var card := Card.new(resource)
	card.move_to(visual_hand_pile, 0.3)
	if not card.is_front_face:
		card.flip()
	hand_cards.append(card)
	hand_changed.emit()

# ==================== 效果处理链（可暂停） ====================

func _start_effects(resource: CardResource, skip_cost: bool = false) -> void:
	if not resource is PKUCardResource:
		return
	var pku_card := resource as PKUCardResource

	if pku_card.card_id == "walk" and data.statuses.get("walk", 0) > 0:
		return
	if pku_card.card_id == "chat" and data.statuses.get("chat", 0) > 0:
		return

	# 扣费
	if not skip_cost:
		var actionpoint_cost = get_actionpoint_cost(pku_card)
		data.modify_actionpoint(-actionpoint_cost)
		data.modify_money(-pku_card.money_cost)

	if pku_card.card_type_str == "ability":
		_handle_ability_play(pku_card)

	if pku_card.card_id == "study_alone" and data.statuses.get("study_alone", 0) > 0:
		_progress_ability("grind_king")
	
	if pku_card.tags.has("game_alone") and data.statuses.get("game_alone", 0) > 0:
		_progress_ability("gamer")
		
	# 初始化待处理列表
	_pending_card_resource = pku_card
	_pending_effects = pku_card.effects.duplicate()
	_pending_effect_index = 0
	_process_next_effect()


func _process_next_effect() -> void:
	while _pending_effect_index < _pending_effects.size():
		var eff = _pending_effects[_pending_effect_index]
		var type: String = eff.get("type", "")

		match type:
			# ---------- 立即完成的效果（原有基础上补全） ----------
			"modify_knowledge":
				data.modify_knowledge(eff["value"])
			"modify_happiness":
				data.modify_happiness(eff["value"])
			"modify_health":
				data.modify_health(eff["value"])
			"modify_money":
				data.modify_money(eff["value"])
			"modify_actionpoint":
				data.modify_actionpoint(eff["value"])
			"modify_mileage":
				data.modify_mileage(eff["value"])
			"modify_knowledge_happiness":
				var amount = eff["value"]   # 默认增减量为1
				if randi() % 2 == 0:
					data.modify_knowledge(amount)
				else:
					data.modify_happiness(amount)
			"modify_giver_knowledge":
				data.rpc_modify_knowledge.rpc_id(_pending_card_resource.card_giver, eff["value"])
			"modify_giver_happiness":
				data.rpc_modify_happiness.rpc_id(_pending_card_resource.card_giver, eff["value"])
			"modify_giver_health":
				data.rpc_modify_health.rpc_id(_pending_card_resource.card_giver, eff["value"])
			"modify_giver_money":
				data.rpc_modify_money.rpc_id(_pending_card_resource.card_giver, eff["value"])
			"modify_giver_actionpoint":
				data.rpc_modify_actionpoint.rpc_id(_pending_card_resource.card_giver, eff["value"])
			"modify_giver_mileage":
				data.rpc_modify_mileage.rpc_id(_pending_card_resource.card_giver, eff["value"])
			"progress_giver_game":
				rpc_id(_pending_card_resource.card_giver, "rpc_progress_game", eff["game_id"])
			"next_action_actionpoint_bonus":
				data.next_action_actionpoint_bonus += eff["value"]
			"next_action_draw_bonus":
				data.next_action_draw_bonus += eff["value"]
			"draw_cards":
				draw_cards_immediate(eff["count"])
			"add_card_to_self":
				add_card_to_draw_pile(eff["card_id"])
			"discard_cards_in_hand":
				discard_cards_from_hand(eff["card_ids"])
			"add_card_to_hand":
				add_card_to_hand(eff["card_id"])
			"set_status":
				var key = eff["status"]
				var val = eff["value"]
				status_manager.change_player_status(key, val)
			"consume_all_of_card_id":
				consume_all_of_card_id(eff["card_id"])
			"progress_game":
				GameManager.progress_game(eff["game_id"])
			"progress_ability":
				var ability_id: String = eff["ability_id"]
				if ability_id == "farewell_single":
					if data.statuses.get("spring", 0) > 0 and randi() % 2 == 0:
						_progress_ability(ability_id)
				elif ability_id == "bro_bro":
					if data.statuses.get("spring", 0) > 0 and randi() % 2 == 0:
						_progress_ability(ability_id)
				else:
					_progress_ability(ability_id)
			"add_random_card_from_pool":
				var pool: Array = eff.get("pool", [])
				var count = eff["count"]
				_add_random_card_from_pool(pool, count)
			"add_random_card_from_pool_to_draw":
				var pool: Array = eff.get("pool", [])
				var count = eff.get("count", 1)
				var to_top = eff.get("to_top", true)
				_add_random_card_from_pool_to_draw(pool, count, to_top)
			"discard_all_status_and_draw":
				_discard_all_status_and_draw()
			"add_card_to_all_others":
				var count = eff["count"]
				_add_card_to_all_others(eff["card_id"], count)
			"return_dropped_to_hand":
				_return_dropped_to_hand()
			"collect_all_from_draw":
				_collect_all_from_draw(eff["card_id"])
			"solo":
				_solo()
			"versus":
				_versus()
			"add_game":
				data.owned_games.append(eff["game_id"])
				data.played_games[eff["game_id"]] = GameManager.get_initial_play_count(eff["game_id"])
			# ---------- 需要交互的效果：暂停执行 ----------
			"select_cards_to_discard":
				hand_selection_requested.emit(eff["count"])
				return  
			"select_card_from_hand_to_draw_top":
				hand_selection_requested.emit(eff["count"])
				return
			"select_cards_to_keep":
				var available = hand_cards.size()   # 刚打出的牌已移除，剩余手牌数
				print("available: %d" % available)
				if available > 0:
					var actual_count = mini(eff["count"], available)
					hand_selection_requested.emit(actual_count)
					return
			"select_cards_from_draw_to_discard":
				var filter = eff.get("card_type", "")
				var available = 0
				if visual_draw_pile:
					for c in visual_draw_pile.cards:
						var cr = c.card_data as PKUCardResource
						if cr and (filter == "" or cr.card_type_str == filter):
							available += 1
				if available > 0:
					var actual_count = mini(eff["count"], available)
					draw_selection_requested.emit(actual_count, filter)
					return
			"select_card_from_draw_to_hand":
				var available = visual_draw_pile.cards.size() if visual_draw_pile else 0
				if available > 0:
					var actual_count = mini(eff["count"], available)
					draw_selection_requested.emit(actual_count, eff.get("card_type", ""))
					return
			"select_player":
				var only_after = _pending_card_resource.tags.has("together")
				player_selection_requested.emit(_pending_card_resource, eff, only_after)
				return
			_:
				push_warning("CardManager: Unknown effect type: " + type)

		_pending_effect_index += 1

	# 所有效果处理完毕
	_pending_card_resource = null
	_pending_effects.clear()
	hand_changed.emit()


# ---------- 选择完成后的回调 ----------

## 手牌选择完成
func on_hand_selected(selected_cards: Array[Card]) -> void:
	var eff = _pending_effects[_pending_effect_index]
	match eff["type"]:
		"select_cards_to_discard":
			for card in selected_cards:
				if card in hand_cards:
					card.move_to(visual_discard_pile, 0.3)
					hand_cards.erase(card)
		"select_card_from_hand_to_draw_top":
			for card in selected_cards:
				if card in hand_cards:
					card.move_to(visual_draw_pile, 0, 0)  # index=0 插入顶部
					hand_cards.erase(card)
		"select_cards_to_keep":
			for card in selected_cards:
				if card not in kept_cards:
					kept_cards.append(card)
	hand_changed.emit()
	_pending_effect_index += 1
	_process_next_effect()

## 玩家选择完成
func on_player_selected(target_peer_id: int) -> void:
	var eff = _pending_effects[_pending_effect_index]
	var peers = multiplayer.get_peers()
	peers.append(IdName.local_player_id)
	if target_peer_id != 1 and not peers.has(target_peer_id):
		push_warning("CardManager: target player not found")
		_pending_effect_index += 1
		_process_next_effect()
		return
	var sub_effects: Array = eff.get("effects", [])
	for sub in sub_effects:
		_apply_effect_on_target(sub, target_peer_id)
	_pending_effect_index += 1
	_process_next_effect()

## 抽牌堆选择完成（弃掉选中的牌）
func on_draw_selected(selected_cards: Array[Card]) -> void:
	var eff = _pending_effects[_pending_effect_index]
	match eff["type"]:
		"select_cards_from_draw_to_discard":
			for card in selected_cards:
				if is_instance_valid(card) and card.get_parent() == visual_draw_pile:
					card.move_to(visual_discard_pile, 0.3)
		"select_card_from_draw_to_hand":
			for card in selected_cards:
				if is_instance_valid(card) and card.get_parent() == visual_draw_pile:
					card.move_to(visual_hand_pile, 0.3)
					if not card.is_front_face:
						card.flip()
					hand_cards.append(card)
			hand_changed.emit()
	_pending_effect_index += 1
	_process_next_effect()


# ---------- 辅助方法 ----------

func _apply_effect_on_target(sub_eff: Dictionary, target_peer_id: int) -> void:
	match sub_eff["type"]:
		"progress_ability":
			rpc_progress_ability.rpc_id(target_peer_id, sub_eff["ability_id"])
		"add_card_to_target":
			rpc_id(target_peer_id, "rpc_add_card_to_draw_pile", sub_eff["card_id"], IdName.local_player_id, sub_eff.get("to_top", true))
		"modify_knowledge":
			data.rpc_modify_knowledge.rpc_id(target_peer_id, sub_eff["value"])
		"modify_happiness":
			data.rpc_modify_happiness.rpc_id(target_peer_id, sub_eff["value"])
		"modify_health":
			data.rpc_modify_health.rpc_id(target_peer_id, sub_eff["value"])
		"modify_money":
			data.rpc_modify_money.rpc_id(target_peer_id, sub_eff["value"])
		"next_action_actionpoint_bonus":
			rpc_id(target_peer_id, "rpc_next_action_actionpoint_bonus", sub_eff["value"])

func _progress_ability(ability_id: String) -> void:
	# 若 abilities 中无此能力，则赋予初始次数（从配置获取）
	if not data.abilities.has(ability_id):
		var initial = AbilityManager.get_ability_initial_count(ability_id)
		if initial <= 0:
			return
		AbilityManager.changer_player_ability(ability_id, data, initial)

	var current = data.abilities[ability_id]
	if current > 0:
		if current == 1:
			data.ability_cards.erase(_pending_card_resource.card_id)
		AbilityManager.changer_player_ability(ability_id, data, -1)

func play_card_from_draw_free(card: Card) -> void:
	if not card or card.get_parent() != visual_draw_pile:
		return
	card.move_to(visual_drop_pile, 0.3)
	_start_effects(card.card_data, true)

func add_card_to_draw_pile(card_id: String, to_top: bool = true) -> void:
	if not visual_draw_pile: return
	var resource := (CARD_REGISTRY.load_entry(card_id) as PKUCardResource).duplicate()
	if not resource: return
	resource.card_giver = IdName.card_giver_id
	var tm = get_tree().get_first_node_in_group("turn_manager")
	if tm.player_abilities.has(resource.card_giver) and tm.player_abilities[resource.card_giver].get("untouchable", -1) == 0 and resource.tags.has("accept"):
		for base_tag in CALL_TAG_MAP:
			if resource.tags.has(base_tag) and not resource.tags.has(CALL_TAG_MAP[base_tag]):
				resource.tags.append(CALL_TAG_MAP[base_tag])
	var card := Card.new(resource)
	if card.card_data.card_id == "city":
		kept_cards.append(card)

	if to_top:
		card.move_to(visual_draw_pile, 0, 0)      # 索引 0 为顶部
	else:
		# 随机插入位置：0 到 cards.size() 之间（含两端）
		var random_index = randi() % (visual_draw_pile.cards.size() + 1)
		card.move_to(visual_draw_pile, 0, random_index)

func discard_cards_from_hand(card_ids: Array[String]) -> void:
	var to_remove: Array[Card] = []
	for card in hand_cards:
		if card.card_data and card.card_data.card_id in card_ids:
			to_remove.append(card)
	for card in to_remove:
		if is_instance_valid(card):
			card.move_to(visual_discard_pile, 0.3)
			hand_cards.erase(card)
	if not to_remove.is_empty():
		hand_changed.emit()

func _handle_ability_play(ability: PKUCardResource) -> void:
	var id = ability.card_id
	# 能力牌首次打出时记录到数组，供后续回合加入牌库
	if id not in data.ability_cards:
		data.ability_cards.append(id)

func draw_cards_immediate(count: int) -> void:
	draw_cards(count)

func consume_all_of_card_id(target_id: String) -> void:
	var to_move: Array[Card] = []
	# 收集抽牌堆中的
	if visual_draw_pile:
		for card in visual_draw_pile.cards:
			if card.card_data and card.card_data.card_id == target_id:
				to_move.append(card)
	# 收集手牌中的
	for card in hand_cards:
		if card.card_data and card.card_data.card_id == target_id:
			to_move.append(card)
	# 移动到弃牌堆
	for card in to_move:
		if is_instance_valid(card):
			card.move_to(visual_discard_pile, 0.3)
			# move_to 会自动从原 CardPile 移除，但手牌逻辑数组需要手动移除
			if card in hand_cards:
				hand_cards.erase(card)

	if not to_move.is_empty():
		hand_changed.emit()

func _discard_all_status_and_draw() -> void:
	var discarded = 0
	var to_discard: Array[Card] = []
	for card in hand_cards:
		if card.card_data is PKUCardResource and (card.card_data as PKUCardResource).card_type_str == "status":
			to_discard.append(card)
	for card in to_discard:
		card.move_to(visual_discard_pile, 0.3)
		hand_cards.erase(card)
		discarded += 1
	if discarded > 0:
		hand_changed.emit()
		draw_cards(discarded)

func _add_random_card_from_pool(pool: Array, count: int) -> void:
	if pool.is_empty(): return
	var working_pool = pool.duplicate()
	for _i in range(count):
		if working_pool.is_empty():
			break
		var idx = randi() % working_pool.size()
		var chosen = working_pool[idx]
		add_card_to_hand(chosen)
		working_pool.remove_at(idx)

func _add_random_card_from_pool_to_draw(pool: Array, count: int, to_top: bool = true) -> void:
	if pool.is_empty(): return
	var working_pool = pool.duplicate()
	for _i in range(count):
		if working_pool.is_empty():
			break
		var idx = randi() % working_pool.size()
		var chosen = working_pool[idx]
		add_card_to_draw_pile(chosen, to_top)   # 放入抽牌堆
		working_pool.remove_at(idx)

func _can_select_player(card: PKUCardResource = null) -> bool:
	# 百年孤独能力允许总是可选
	if AbilityManager.is_ability_active(avatar, "solitude"):
		return true

	var peers = multiplayer.get_peers()
	var my_id = multiplayer.get_unique_id()
	var has_other = false
	if my_id == 1:
		has_other = peers.size() > 0
	else:
		has_other = peers.size() > 1 or (peers.size() == 1 and not peers.has(1))
	if not has_other:
		return false

	# 如果没有卡牌信息，或者卡牌没有 together 标签，则不限制行动顺序
	if not card or not card.tags.has("together"):
		return true

	# together 标签需要目标行动顺序晚于自己
	var tm = get_tree().get_first_node_in_group("turn_manager") as TurnManager	
	if not tm or tm.action_order.is_empty():
		return false

	var my_idx = tm.action_order.find(my_id)
	if my_idx == -1:
		return false

	for i in range(my_idx + 1, tm.action_order.size()):
		var target_id = tm.action_order[i]
		var st = tm.player_statuses.get(target_id, {})
		if st.get("immune_to_target", 0) == 0:
			return true

	return false

func _add_card_to_all_others(card_id: String, count: int = 1) -> void:
	var peers = multiplayer.get_peers()
	var my_id = IdName.local_player_id
	for pid in peers:
		if pid != my_id and pid != 1:
			for i in range(count):
				rpc_id(pid, "rpc_add_card_to_draw_pile", card_id, my_id, false)

func _return_dropped_to_hand() -> void:
	if not visual_drop_pile or not visual_hand_pile:
		return
	for card in visual_drop_pile.cards.duplicate():
		if is_instance_valid(card):
			card.move_to(visual_hand_pile, 0.3)
			hand_cards.append(card)
	hand_changed.emit()

func _replace_cards(card_ids: Array[String]) -> Array[String]:
	var night_cat_active = AbilityManager.is_ability_active(avatar, "night_cat")
	var early_bird_active = AbilityManager.is_ability_active(avatar, "early_bird")
	var wild_transformation_active = AbilityManager.is_ability_active(avatar, "wild_transformation")
	var early_sleep_status = data.statuses.get("early_sleep", 0)

	for i in range(card_ids.size()):
		var id = card_ids[i]
		
		# 拥挤 -> 通畅（早睡状态）
		if id == "crowding" and early_sleep_status > 0:
			card_ids[i] = "smooth"
		# 早睡 -> 熬夜（夜猫能力）
		elif id == "early_sleep" and night_cat_active:
			card_ids[i] = "stay_up"
		# 熬夜 -> 早睡（早鸟能力）
		elif id == "stay_up" and early_bird_active:
			card_ids[i] = "early_sleep"
		elif id == "happiness" and wild_transformation_active:
			card_ids[i] = "wildness"
	
	return card_ids

func _collect_all_from_draw(card_id: String) -> void:
	var my_id = multiplayer.get_unique_id()
	var peers = multiplayer.get_peers()
	
	# 先处理自己
	if visual_draw_pile:
		var to_move: Array[Card] = []
		for card in visual_draw_pile.cards:
			var res = card.card_data as PKUCardResource
			if res and res.card_id == card_id:
				to_move.append(card)
		for card in to_move:
			card.move_to(visual_hand_pile, 0.3)
			if not card.is_front_face:
				card.flip()
			hand_cards.append(card)
		if not to_move.is_empty():
			hand_changed.emit()
	
	# 通知其他玩家将他们抽牌堆中的该牌发给自己
	for pid in peers:
		if pid != my_id and pid != 1:   # 排除自己和服务器的中继ID
			rpc_id(pid, "rpc_send_cards_from_draw", card_id, my_id)

func get_actionpoint_cost(card: PKUCardResource) -> int:
	var cost = card.card_cost
	if card.card_id == "study_alone" and data.statuses.get("study_alone", 0) > 0:
		if not AbilityManager.is_ability_active(avatar, "grind_king"):
			cost += 1
	if card.tags.has("game_alone") and data.statuses.get("game_alone", 0) > 0:
		if not AbilityManager.is_ability_active(avatar, "gamer"):
			cost += 1
	if card.tags.has("running") and AbilityManager.is_ability_active(avatar, "run_talk"):
		cost -= 1
	if card.tags.has("unit") and AbilityManager.is_ability_active(avatar, "conqueror"):
		cost -= 1
	for c in hand_cards:
		if c.card_data.tags.has("add_cost"):
			cost += 1
		if c.card_data.tags.has("reduce_cost"):
			cost -= 1
		if card.card_cost == 0 and c.card_data.card_id == "disrupt":
			cost += 1
	if cost < 0:
		cost = 0
	return cost

func _refresh_all_hand_costs() -> void:
	for card in hand_cards:
		var res = card.card_data as PKUCardResource
		if not res: continue
		var actual_cost = get_actionpoint_cost(res)
		# 通过 Card 获取其内部的 CardLayout，调用更新方法
		var layout = card.get_layout()
		if layout and layout.has_method("set_actual_cost"):
			layout.set_actual_cost(actual_cost)

func _card_id_tag_check(pku: PKUCardResource) -> bool:
	for c in hand_cards:
		if c.card_data.card_id == "look_back" and pku.card_id != "look_back":
			Events.hint_show_timed.emit("你真得回头", 2.0)
			return false

	if pku.tags.has("buy_game"):
		if data.owned_games.size() >= 2:
			Events.hint_show_timed.emit("你只能买1份游戏", 2.0)
			return false

	if pku.card_id in CARD_CONFLICTS:
		var conf = CARD_CONFLICTS[pku.card_id]
		# 任意一个状态 > 0 即禁止打出
		if conf.has("statuses"):
			for st in conf["statuses"]:
				if data.statuses.get(st, 0) > 0:
					Events.hint_show_timed.emit("看看你的状态", 2.0)
					return false
		# 任意一个能力激活即禁止打出
		if conf.has("abilities"):
			for ab in conf["abilities"]:
				if AbilityManager.is_ability_active(avatar, ab):
					Events.hint_show_timed.emit("你选的能力", 2.0)
					return false

	for base_tag in TAG_CONFLICTS:
		if pku.tags.has(base_tag):
			var forbidden_tags: Array = TAG_CONFLICTS[base_tag]
			for hc in hand_cards:
				for fb_tag in forbidden_tags:
					if hc.card_data.tags.has(fb_tag):
						Events.hint_show_timed.emit("某处在呼唤...", 2.0)
						return false

	return true

func _solo() -> void:
	var threshold = 10
	if AbilityManager.is_ability_active(avatar, "master"):
		threshold += 5

	var roll = randi_range(1, 20)
	if roll > threshold:
		add_card_to_hand("refreshed")
		data.modify_happiness(1)
	else:
		add_card_to_hand("flushed")

func _versus() -> void:
	var giver_id = _pending_card_resource.card_giver
	if giver_id == -1:
		return

	# 自己的掷骰
	var my_roll = randi_range(1, 20)
	if AbilityManager.is_ability_active(avatar, "master"):
		my_roll += 5

	# 对手的掷骰（从 TurnManager 读取对手能力）
	var opp_roll = randi_range(1, 20)
	var tm = get_tree().get_first_node_in_group("turn_manager") as TurnManager
	if tm and tm.player_abilities.has(giver_id):
		if tm.player_abilities[giver_id].get("master", -1) == 0:
			opp_roll += 5

	# 比较大小，相同则随机
	var i_win: bool
	if my_roll > opp_roll:
		i_win = true
	elif my_roll < opp_roll:
		i_win = false
	else:
		i_win = (randi() % 2 == 0)

	# 发牌
	add_card_to_hand("refreshed" if i_win else "flushed")
	rpc_id(giver_id, "rpc_add_card_to_draw_pile", "refreshed" if not i_win else "flushed", giver_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_add_card_to_draw_pile(card_id: String, card_giver: int, to_top: bool = true) -> void:
	IdName.card_giver_id = card_giver
	add_card_to_draw_pile(card_id, to_top)

@rpc("any_peer", "call_remote", "reliable")
func rpc_progress_game(game_id: String) -> void:
	GameManager.progress_game(game_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_add_card_to_hand(card_id: String) -> void:
	add_card_to_hand(card_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_send_cards_from_draw(card_id: String, requester_peer_id: int) -> void:
	if not visual_draw_pile:
		return
	var to_move: Array[Card] = []
	for card in visual_draw_pile.cards:
		var res = card.card_data as PKUCardResource
		if res and res.card_id == card_id:
			to_move.append(card)
	for card in to_move:
		# 从本地抽牌堆移除，然后通过RPC添加到请求者手牌
		card.move_to(visual_discard_pile, 0)
		card.get_parent().remove_child(card)
		card.queue_free()
		# 请求对方添加一张同样的牌到手牌
		rpc_id(requester_peer_id, "rpc_add_card_to_hand", card_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_next_action_actionpoint_bonus(value: int) -> void:
	data.next_action_actionpoint_bonus += value

@rpc("any_peer", "call_remote", "reliable")
func rpc_progress_ability(ability_id: String) -> void:
	_progress_ability(ability_id)
