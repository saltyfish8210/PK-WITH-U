extends Node
class_name PlayerData

@export var avatar: Avatar
@export var player_hud: PlayerHUD
@export var card_manager: CardManager
@export var status_manager: StatusManager

@export var max_knowledge: int = 8
@export var max_happiness: int = 8
@export var initial_knowledge: int = 2
@export var initial_happiness: int = 2
@export var initial_health: int = 5
@export var initial_money: int = 2000
@export var knowledge_decay: int = 2
@export var happiness_decay: int = 2
@export var max_actionpoint: int = 3

var player_id: int = -1
var player_name: String = ""
var knowledge: int = 0
var happiness: int = 0
var health: int = 0
var money: int = 0
var satisfaction: int = 0
var actionpoint: int = 0
var mileage: int = -1
var _propagating: bool = false

var next_action_actionpoint_bonus: int
var next_action_draw_bonus: int

var selected_facilities: Array[String] = []
var owned_games: Array = []
var played_games: Dictionary = {}
var ability_cards: Array[String] = []
var abilities: Dictionary = {}
var statuses: Dictionary = {}

signal knowledge_changed(new_value: int)
signal happiness_changed(new_value: int)
signal health_changed(new_value: int)
signal money_changed(new_value: int)
signal actionpoint_changed(new_value: int)
signal satisfaction_changed(new_value: int)
signal mileage_changed(new_value: int)

func _ready() -> void:
	pass

func initialize() -> void:
	if multiplayer.is_server():
		return
	if player_id == -1:
		player_id = IdName.local_player_id
	if player_name == "":
		player_name = IdName.local_player_name
	modify_knowledge(initial_knowledge - knowledge)
	modify_happiness(initial_happiness - happiness)
	modify_money(initial_money - money)
	modify_actionpoint(max_actionpoint - actionpoint)
	health = initial_health
	satisfaction = 0
	next_action_actionpoint_bonus = 0
	next_action_draw_bonus = 0
	mileage = -1
	player_hud.initialize_display()

func modify_knowledge(delta: int) -> void:
	if multiplayer.is_server():
		return
	if delta < 0 and statuses.get("defending", 0) > 0:
		return
	var old = knowledge
	knowledge = clampi(knowledge + delta, 0, max_knowledge)
	var actual_delta = knowledge - old
	knowledge_changed.emit(knowledge)
	if actual_delta != 0:
		_portal_propagate("knowledge", actual_delta)
	if player_id == IdName.local_player_id:
		_sync_knowledge.rpc(delta)
		if actual_delta > 0:
			Events.floating_icons_requested.emit("knowledge", actual_delta)

func modify_happiness(delta: int) -> void:
	if multiplayer.is_server():
		return
	var old = happiness
	happiness = clampi(happiness + delta, 0, max_happiness)
	var actual_delta = happiness - old
	happiness_changed.emit(happiness)
	if actual_delta != 0:
		_portal_propagate("happiness", actual_delta)
	if player_id == IdName.local_player_id:
		_sync_happiness.rpc(delta)
		if actual_delta > 0:
			Events.floating_icons_requested.emit("happiness", actual_delta)


func modify_health(delta: int) -> void:
	if multiplayer.is_server():
		return
	health = maxi(health + delta, 0)
	health_changed.emit(health)
	#_sync_health.rpc(health)

func modify_money(delta: int) -> void:
	if multiplayer.is_server():
		return
	money = maxi(money + delta, 0)
	money_changed.emit(money)
	if player_id == IdName.local_player_id:
		_sync_money.rpc(delta)

func modify_actionpoint(delta: int) -> void:
	if multiplayer.is_server():
		return
	actionpoint = maxi(actionpoint + delta, 0)
	actionpoint_changed.emit(actionpoint)
	if player_id == IdName.local_player_id:
		_sync_actionpoint.rpc(delta)

func modify_satisfaction(delta: int) -> void:
	if multiplayer.is_server():
		return
	satisfaction = maxi(satisfaction + delta, 0)
	satisfaction_changed.emit(satisfaction)
	#_sync_satisfaction.rpc(satisfaction)

func multiply_satisfaction(factor: float) -> void:
	if multiplayer.is_server():
		return
	satisfaction = maxi(int(floor(satisfaction * factor)), 0)
	print("satisfaction: %d" % satisfaction)
	satisfaction_changed.emit(satisfaction)

func modify_mileage(delta: int) -> void:
	if multiplayer.is_server():
		return
	if mileage < 0:
		return
	mileage = maxi(mileage + delta, 0)   # 里程不低于0
	print("mile: %d" % mileage)
	mileage_changed.emit(mileage)

func apply_turn_effects(current_round: int) -> void:
	if multiplayer.is_server():
		return
	var count = 5
	if AbilityManager.is_ability_active(avatar, "truth"):
		count = 8
	modify_satisfaction(happiness * count)
	modify_knowledge(-knowledge_decay)
	modify_happiness(-happiness_decay)
	IdName.satisfaction_record.append(satisfaction)
	print("round satisfaction: %d" % satisfaction)
	if current_round % 4 == 0:
		modify_money(2000)

func apply_action_effects() -> void:
	modify_actionpoint(max_actionpoint - actionpoint + next_action_actionpoint_bonus)
	next_action_actionpoint_bonus = 0
	for c in card_manager.hand_cards:
		if c.card_data.card_id == "city":
			modify_knowledge(-1)
			rpc_modify_knowledge.rpc_id(c.card_data.card_giver, 2)

	for id in status_manager.ACTION_STATUS:
		status_manager.change_player_status(id, -100)

# ---------- RPC 方法 ----------
@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_knowledge(value: int) -> void:
	modify_knowledge(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_happiness(value: int) -> void:
	modify_happiness(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_health(value: int) -> void:
	modify_health(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_money(value: int) -> void:
	modify_money(value)

@rpc("any_peer", "call_remote", "reliable")
func rpc_modify_mileage(value: int) -> void:
	modify_mileage(value)

@rpc("any_peer", "call_remote", "reliable")
func _sync_knowledge(value: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var bd = get_tree().get_first_node_in_group("board")
	var data = bd.sync_avatar[sender_id].player_data as PlayerData
	data.modify_knowledge(value)
	data.knowledge_changed.emit(data.knowledge)

@rpc("any_peer", "call_remote", "reliable")
func _sync_happiness(value: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var bd = get_tree().get_first_node_in_group("board")
	var data = bd.sync_avatar[sender_id].player_data as PlayerData
	data.modify_happiness(value)
	data.happiness_changed.emit(data.happiness)

@rpc("any_peer", "call_remote", "reliable")
func _sync_health(value: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id != player_id:
		return
	health = value
	health_changed.emit(health)

@rpc("any_peer", "call_remote", "reliable")
func _sync_money(value: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var bd = get_tree().get_first_node_in_group("board")
	var data = bd.sync_avatar[sender_id].player_data as PlayerData
	data.modify_money(value)
	data.money_changed.emit(data.money)

@rpc("any_peer", "call_remote", "reliable")
func _sync_actionpoint(value: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var bd = get_tree().get_first_node_in_group("board")
	var data = bd.sync_avatar[sender_id].player_data as PlayerData
	data.modify_actionpoint(value)
	data.actionpoint_changed.emit(data.actionpoint)

func _portal_propagate(type: String, delta: int) -> void:
	if _propagating: return
	if not card_manager: return
	var gived = []
	var my_id = IdName.local_player_id
	for card in card_manager.hand_cards:
		if card.card_data and (card.card_data as PKUCardResource).card_id == "portal":
			var giver = (card.card_data as PKUCardResource).card_giver
			if giver != -1 and giver != my_id and not giver in gived:
				_propagating = true
				gived.append(giver)
				if type == "knowledge":
					rpc_id(giver, "rpc_modify_knowledge", delta)
				elif type == "happiness":
					rpc_id(giver, "rpc_modify_happiness", delta)
				_propagating = false
