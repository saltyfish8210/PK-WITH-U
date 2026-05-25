class_name Avatar extends Control

@export var background_light: Panel
@export var card_manager: CardManager
@export var status_manager: StatusManager

@export var max_knowledge: int = 8
@export var max_happiness: int = 8
@export var initial_knowledge: int = 2
@export var initial_happiness: int = 2
@export var initial_health: int = 5
@export var initial_money: int = 2000
@export var knowledge_decay: int = 1
@export var happiness_decay: int = 1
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

var next_action_actionpoint_bonus: int = 0
var next_action_draw_bonus: int = 0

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

@onready var name_label: Label = $AvatarName/Name
@onready var knowledge_label: Label = $Attributes/Knowledge/Num
@onready var happiness_label: Label = $Attributes/Happiness/Num
@onready var money_label: Label = $Attributes/Money/Num
@onready var actionpoint_label: Label = $Attributes/ActionPoint/Num

func _ready() -> void:
	Bus.player_selection_started.connect(func(_a): background_light.show())
	Bus.player_selection_cancelled.connect(func(): background_light.hide())
	knowledge_changed.connect(_update_knowledge_ui)
	happiness_changed.connect(_update_happiness_ui)
	money_changed.connect(_update_money_ui)
	actionpoint_changed.connect(_update_actionpoint_ui)
	background_light.hide()

func initialize() -> void:
	set_multiplayer_authority(NameId.local_player_id)
	if player_id == -1:
		player_id = NameId.local_player_id
	if player_name == "":
		player_name = NameId.local_player_name
	modify_knowledge(initial_knowledge - knowledge)
	modify_happiness(initial_happiness - happiness)
	modify_money(initial_money - money)
	modify_actionpoint(max_actionpoint - actionpoint)
	health = initial_health
	satisfaction = 0
	next_action_actionpoint_bonus = 0
	next_action_draw_bonus = 0
	mileage = -1
	name_label.text = player_name

func modify_knowledge(delta: int) -> void:
	if multiplayer.is_server():
		return
	if delta < 0 and statuses.get("defending", 0) > 0:
		return
	var old = knowledge
	knowledge = clampi(knowledge + delta, 0, max_knowledge)
	if knowledge != old:
		knowledge_changed.emit(knowledge)
		_portal_propagate("knowledge", delta)
		if player_id == NameId.local_player_id:
			_sync_knowledge.rpc(delta)

func modify_happiness(delta: int) -> void:
	if multiplayer.is_server():
		return
	var old = happiness
	happiness = clampi(happiness + delta, 0, max_happiness)
	if happiness != old:
		happiness_changed.emit(happiness)
		_portal_propagate("happiness", delta)
		if player_id == NameId.local_player_id:
			_sync_happiness.rpc(delta)

func modify_health(delta: int) -> void:
	if multiplayer.is_server():
		return
	health = maxi(health + delta, 0)
	health_changed.emit(health)

func modify_money(delta: int) -> void:
	if multiplayer.is_server():
		return
	money = maxi(money + delta, 0)
	money_changed.emit(money)
	if player_id == NameId.local_player_id:
		_sync_money.rpc(delta)

func modify_actionpoint(delta: int) -> void:
	if multiplayer.is_server():
		return
	actionpoint = maxi(actionpoint + delta, 0)
	actionpoint_changed.emit(actionpoint)
	if player_id == NameId.local_player_id:
		_sync_actionpoint.rpc(delta)

func modify_satisfaction(delta: int) -> void:
	if multiplayer.is_server():
		return
	satisfaction = maxi(satisfaction + delta, 0)
	satisfaction_changed.emit(satisfaction)

func multiply_satisfaction(factor: float) -> void:
	if multiplayer.is_server():
		return
	satisfaction = maxi(int(floor(satisfaction * factor)), 0)
	satisfaction_changed.emit(satisfaction)

func modify_mileage(delta: int) -> void:
	if multiplayer.is_server():
		return
	if mileage < 0:
		return
	mileage = maxi(mileage + delta, 0)
	mileage_changed.emit(mileage)

func apply_turn_effects(current_round: int) -> void:
	if multiplayer.is_server():
		return
	var count = 8 if AbilityManager.is_ability_active(self, "truth") else 5
	modify_satisfaction(happiness * count)
	modify_knowledge(-knowledge_decay)
	modify_happiness(-happiness_decay)
	if current_round % 2 == 0:
		modify_knowledge(-knowledge_decay)
		modify_happiness(-happiness_decay)
	NameId.satisfaction_record.append(satisfaction)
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

func _update_knowledge_ui(val: int) -> void:
	knowledge_label.text = "%d / %d" % [val, max_knowledge]

func _update_happiness_ui(val: int) -> void:
	happiness_label.text = "%d / %d" % [val, max_happiness]

func _update_money_ui(val: int) -> void:
	money_label.text = str(val)

func _update_actionpoint_ui(val: int) -> void:
	actionpoint_label.text = "%d / %d" % [val, max_actionpoint]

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
func _sync_knowledge(delta: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var avatar = get_tree().get_first_node_in_group("board").sync_avatar[sender_id]
	avatar.modify_knowledge(delta)
	avatar.knowledge_changed.emit(avatar.knowledge)

@rpc("any_peer", "call_remote", "reliable")
func _sync_happiness(delta: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var avatar = get_tree().get_first_node_in_group("board").sync_avatar[sender_id]
	avatar.modify_happiness(delta)
	avatar.happiness_changed.emit(avatar.happiness)

@rpc("any_peer", "call_remote", "reliable")
func _sync_money(delta: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var avatar = get_tree().get_first_node_in_group("board").sync_avatar[sender_id]
	avatar.modify_money(delta)
	avatar.money_changed.emit(avatar.money)

@rpc("any_peer", "call_remote", "reliable")
func _sync_actionpoint(delta: int) -> void:
	if multiplayer.is_server():
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var avatar = get_tree().get_first_node_in_group("board").sync_avatar[sender_id]
	avatar.modify_actionpoint(delta)
	avatar.actionpoint_changed.emit(avatar.actionpoint)

func _portal_propagate(type: String, delta: int) -> void:
	if _propagating or not card_manager:
		return
	var gived = []
	var my_id = NameId.local_player_id
	for card in card_manager.hand_cards:
		if card.card_data and card.card_data.card_id == "portal":
			var giver = card.card_data.card_giver
			if giver != -1 and giver != my_id and not giver in gived:
				_propagating = true
				gived.append(giver)
				if type == "knowledge":
					card_manager.rpc_id(giver, "rpc_modify_knowledge", delta)
				elif type == "happiness":
					card_manager.rpc_id(giver, "rpc_modify_happiness", delta)
				_propagating = false

func _on_avatar_button_pressed() -> void:
	Bus.avatar_button_pressed.emit(self)

func _on_avatar_button_mouse_entered() -> void:
	print("entered")
	background_light.modulate.a = 1.0

func _on_avatar_button_mouse_exited() -> void:
	background_light.modulate.a = 0.0
