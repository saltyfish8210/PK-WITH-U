# card_manager.gd
class_name CardManager
extends Node

@export var CARD_REGISTRY: Registry

# ---------- 编辑器绑定 ----------
@export var avatar: Avatar
@export var visual_draw_pile: CardPile       
@export var visual_hand_pile: PKUCardHand       
@export var visual_discard_pile: CardPile   
@export var visual_drop_pile: CardPile   

var hand_cards: Array[Card] = []            # 当前手牌节点引用

signal hand_changed()

# ---------- 新增：选择交互相关 ----------
var _pending_effects: Array[Dictionary] = []        # 剩余待处理的效果
var _pending_effect_index: int = 0
var _pending_card_resource: PKUCardResource = null

# 信号：通知 UI 进行选择
signal hand_selection_requested(count: int, for_discard: bool)
signal player_selection_requested(card_data: PKUCardResource, effect: Dictionary)
signal draw_selection_requested(count: int, card_type_filter: String)

func _ready() -> void:
	clear_all()


# ==================== 回合牌堆构建 ====================
func build_deck() -> void:
	clear_all()

	var card_ids: Array[String] = []
	if avatar.player_data.knowledge > 0:
		for i in avatar.player_data.knowledge:
			card_ids.append("knowledge")
	if avatar.player_data.happiness > 0:
		for i in avatar.player_data.happiness:
			card_ids.append("happiness")
	if not avatar.player_data.ability_cards.is_empty():
		for id in avatar.player_data.ability_cards.keys():
			card_ids.append("id")
	card_ids.append_array(EventManager.get_event_cards_for_player(avatar))
	card_ids.append_array(FacilityManager.get_cards_for_player(avatar))
	card_ids.append_array(GameManager.get_turn_cards_for_player(avatar))
	card_ids.append_array(AbilityManager.get_turn_cards_for_player(avatar))

	for id in card_ids:
		var resource := CARD_REGISTRY.load_entry(id) as PKUCardResource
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
	if hand_cards.is_empty():
		return
	for card in hand_cards:
		if is_instance_valid(card):
			card.move_to(visual_discard_pile, 0.3)
	hand_cards.clear()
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

## 打出一张牌（进入效果链）
func play_card(card: Card) -> void:
	if card not in hand_cards:
		return
	hand_cards.erase(card)
	hand_changed.emit()
	_start_effects(card.card_data)


# ==================== 新的效果处理链（可暂停） ====================

func _start_effects(resource: CardResource) -> void:
	if not resource is PKUCardResource:
		return
	var pku_card := resource as PKUCardResource
	var pdata := avatar.player_data

	# 扣费
	pdata.modify_actionpoint(-pku_card.card_cost)

	if pku_card.card_type == PKUCardResource.CardType.ABILITY_TYPE:
		_handle_ability_play(pku_card)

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
				avatar.player_data.modify_knowledge(eff["value"])
			"modify_happiness":
				avatar.player_data.modify_happiness(eff["value"])
			"modify_health":
				avatar.player_data.modify_health(eff["value"])
			"modify_money":
				avatar.player_data.modify_money(eff["value"])
			"modify_actionpoint":
				avatar.player_data.modify_actionpoint(eff["value"])
			"modify_giver_knowledge":
				rpc_id(_pending_card_resource.card_giver, "rpc_modify_knowledge", eff["value"])
			"modify_giver_happiness":
				rpc_id(_pending_card_resource.card_giver, "rpc_modify_happiness", eff["value"])
			"modify_giver_health":
				rpc_id(_pending_card_resource.card_giver, "rpc_modify_health", eff["value"])
			"modify_giver_money":
				rpc_id(_pending_card_resource.card_giver, "rpc_modify_money", eff["value"])
			"modify_giver_actionpoint":
				rpc_id(_pending_card_resource.card_giver, "rpc_modify_actionpoint", eff["value"])
			"next_turn_actionpoint_bonus":
				avatar.player_data.next_turn_actionpoint_bonus += eff["value"]
			"next_turn_draw_bonus":
				avatar.player_data.next_turn_draw_bonus += eff["value"]
			"draw_cards":
				draw_cards_immediate(eff["count"])
			"add_card_to_self":
				add_card_to_draw_pile(eff["card_id"])
			"add_card_to_random_player":
				_add_card_to_random_player(eff["card_id"])
			"discard_cards_in_hand":
				discard_cards_from_hand(eff["card_ids"])

			# ---------- 需要交互的效果：暂停执行 ----------
			"select_cards_to_discard":
				hand_selection_requested.emit(eff["count"], true)
				return   # 暂停，等待回调
			"select_player":
				player_selection_requested.emit(_pending_card_resource, eff)
				return
			"select_cards_from_draw":
				draw_selection_requested.emit(eff["count"], eff.get("card_type", ""))
				return

			_:
				push_warning("CardManager: Unknown effect type: " + type)

		_pending_effect_index += 1

	# 所有效果处理完毕
	_pending_card_resource = null
	_pending_effects.clear()


# ---------- 选择完成后的回调 ----------

## 手牌选择完成（discard 模式）
func on_hand_selected(selected_cards: Array[Card]) -> void:
	#var eff = _pending_effects[_pending_effect_index]
	#var count: int = eff["count"]
	# 弃掉选中的牌
	for card in selected_cards:
		if card in hand_cards:
			card.move_to(visual_discard_pile, 0.3)
			hand_cards.erase(card)
	hand_changed.emit()
	_pending_effect_index += 1
	_process_next_effect()

## 玩家选择完成
func on_player_selected(target_peer_id: int) -> void:
	var eff = _pending_effects[_pending_effect_index]
	var peers = multiplayer.get_peers()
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
	for card in selected_cards:
		if is_instance_valid(card) and card.get_parent() == visual_draw_pile:
			card.move_to(visual_discard_pile, 0.3)
	_pending_effect_index += 1
	_process_next_effect()


# ---------- 新增辅助方法 ----------

func _add_card_to_random_player(card_id: String) -> void:
	var avatars = get_tree().get_nodes_in_group("avatars")
	var others: Array[Avatar] = []
	for a in avatars:
		if a != avatar:
			others.append(a)
	if others.is_empty(): return
	var target: Avatar = others[randi() % others.size()]
	target.card_manager.add_card_to_draw_pile(card_id)

func _apply_effect_on_target(sub_eff: Dictionary, target_peer_id: int) -> void:
	match sub_eff["type"]:
		"add_card_to_target":
			rpc_id(target_peer_id, "rpc_add_card_to_draw_pile", sub_eff["card_id"], IdName.local_player_id)
		"modify_knowledge":
			rpc_id(target_peer_id, "rpc_modify_knowledge", sub_eff["value"])
		"modify_happiness":
			rpc_id(target_peer_id, "rpc_modify_happiness", sub_eff["value"])
		"modify_health":
			rpc_id(target_peer_id, "rpc_modify_health", sub_eff["value"])
		"modify_money":
			rpc_id(target_peer_id, "rpc_modify_money", sub_eff["value"])

func add_card_to_draw_pile(card_id: String) -> void:
	if not visual_draw_pile: return
	var resource := CARD_REGISTRY.load_entry(card_id) as PKUCardResource
	if not resource: return
	resource.card_giver = IdName.card_givar_id
	var card := Card.new(resource)
	card.move_to(visual_draw_pile, 0, 0)   # 索引0为顶部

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
	var pdata = avatar.player_data
	var id = ability.card_id
	var need = ability.required_count

	# 递增已打出次数
	var current = pdata.ability_cards.get(id, 0) + 1
	pdata.ability_cards[id] = current

	if current >= need:
		# 达到次数要求，获得能力
		if not pdata.abilities.has(id):
			pdata.abilities.append(id)
		pdata.ability_cards.erase(id)

func draw_cards_immediate(count: int) -> void:
	draw_cards(count)

@rpc("any_peer", "call_remote", "reliable")
func rpc_add_card_to_draw_pile(card_id: String, card_giver: int) -> void:
	add_card_to_draw_pile(card_id)
	IdName.card_givar_id = card_giver

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_knowledge(value: int) -> void:
	avatar.player_data.modify_knowledge(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_happiness(value: int) -> void:
	avatar.player_data.modify_happiness(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_health(value: int) -> void:
	avatar.player_data.modify_health(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_money(value: int) -> void:
	avatar.player_data.modify_money(value)
