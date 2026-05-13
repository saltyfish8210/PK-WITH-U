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
		hand_cards.append(card)
	hand_changed.emit()

func discard_all() -> void:
	if hand_cards.is_empty():
		return
	print("discard")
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
	if is_instance_valid(card) and visual_discard_pile:
		card.move_to(visual_discard_pile, 0)
	hand_changed.emit()
	#_apply_effects(card.card_resource)


# ==================== 内部辅助 ====================
func _apply_effects(resource: CardResource) -> void:
	if not resource is PKUCardResource:
		return
	var pku_card := resource as PKUCardResource
	var pdata := avatar.player_data
	for effect in pku_card.effects:
		match effect["type"]:
			"modify_knowledge":
				pdata.modify_knowledge(effect["value"])
			"modify_happiness":
				pdata.modify_happiness(effect["value"])
			"modify_health":
				pdata.modify_health(effect["value"])
			"modify_money":
				pdata.modify_money(effect["value"])
