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

func _ready() -> void:
	clear_all()


# ==================== 回合牌堆构建 ====================
func build_deck() -> void:
	# 清空所有视觉牌堆及逻辑手牌
	clear_all()

	# 1. 收集本回合所有卡牌 ID（根据玩家设施、游戏、能力）
	var card_ids: Array[String] = []
	if avatar.player_data.knowledge > 0:
		for i in avatar.player_data.knowledge:
			card_ids.append("knowledge")
	if avatar.player_data.happiness > 0:
		for i in avatar.player_data.happiness:
			card_ids.append("happiness")
	card_ids.append_array(EventManager.get_event_cards_for_player(avatar))
	card_ids.append_array(FacilityManager.get_cards_for_player(avatar))
	card_ids.append_array(GameManager.get_turn_cards_for_player(avatar))
	card_ids.append_array(AbilityManager.get_turn_cards_for_player(avatar))

	# 2. 为每个 ID 创建 Card 节点并放入视觉抽牌堆
	for id in card_ids:
		var resource := CARD_REGISTRY.load_entry(id) as PKUCardResource
		if not resource:
			continue
		var card := Card.new(resource)   # 使用 SimpleCards 的 Card 类
		card.move_to(visual_draw_pile, 0)

	# 3. 打乱抽牌堆
	visual_draw_pile.shuffle()


# ==================== 抽牌 / 弃牌 / 出牌 ====================
func draw_cards(count: int) -> void:
	if not visual_draw_pile or not visual_hand_pile:
		return
	for _i in range(count):
		if visual_draw_pile.get_child_count() == 0:
			break
		var card := visual_draw_pile.get_child(0)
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

## 打出一张牌
func play_card(card: Card) -> void:
	if card not in hand_cards:
		return
	hand_cards.erase(card)
	# 移动到弃牌堆
	#if is_instance_valid(card) and visual_discard_pile:
	#	card.move_to(visual_discard_pile, 0)
	hand_changed.emit()
	_apply_effects(card.card_data)


# ==================== 执行卡牌效果 ====================
func _apply_effects(resource: CardResource) -> void:
	if not resource is PKUCardResource:
		return
	var pku_card := resource as PKUCardResource
	var pdata := avatar.player_data

	# 1. 先扣除卡牌费用（行动点）
	pdata.modify_actionpoint(-pku_card.card_cost)

	# 2. 处理每个效果
	for effect in pku_card.effects:
		var type: String = effect.get("type", "")
		match type:
			# ----- 属性修改 -----
			"modify_knowledge":
				pdata.modify_knowledge(effect["value"])
			"modify_happiness":
				pdata.modify_happiness(effect["value"])
			"modify_health":
				pdata.modify_health(effect["value"])
			"modify_money":
				pdata.modify_money(effect["value"])
			"modify_actionpoint":
				pdata.modify_actionpoint(effect["value"])

			# ----- 下回合额外加成（存入 player_data） -----
			"next_turn_energy_bonus":
				pdata.next_turn_energy_bonus += effect["value"]
			"next_turn_draw_bonus":
				pdata.next_turn_draw_bonus += effect["value"]

			# ----- 抽牌 / 弃牌 -----
			"draw_cards":
				draw_cards_immediate(effect["count"])

			# ----- 向自身牌堆放牌 -----
			"add_card_to_self":
				add_card_to_draw_pile(effect["card_id"])

			# ----- 消耗手牌中的指定牌 -----
			"discard_cards_in_hand":
				discard_cards_from_hand(effect["card_ids"])

			# ----- 预留：需要 UI 的选择玩家 -----
			"choose_player":
				# 将卡牌暂存，等待玩家选择目标后再执行后续效果
				#_pending_choose_effect = effect
				#_pending_card = pku_card
				# 发射信号让 UI 弹出选择界面
				#choose_player_requested.emit(pku_card, effect)
				# 注意：此时卡牌效果并未完全执行完毕，等玩家选择后继续
				return  # 中断后续效果，等待 UI 回调

			# ----- 复杂效果：攀比、早睡熬夜等可后续添加专用函数 -----
			_:
				push_warning("CardManager: Unknown effect type: " + type)

func add_card_to_draw_pile(card_id: String) -> void:
	if not visual_draw_pile: return
	var resource := CARD_REGISTRY.load_entry(card_id) as PKUCardResource
	if not resource: return
	var card := Card.new(resource)
	# 插入到顶部：索引 0
	card.move_to(visual_draw_pile, 0, 0)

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

func draw_cards_immediate(count: int) -> void:
	draw_cards(count)
