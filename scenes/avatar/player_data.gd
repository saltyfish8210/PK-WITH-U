extends Node
class_name PlayerData

@export var player_hud: PlayerHUD

@export var max_knowledge: int = 5
@export var max_happiness: int = 5
@export var initial_knowledge: int = 2
@export var initial_happiness: int = 2
@export var initial_health: int = 5
@export var initial_money: int = 2000
@export var knowledge_decay: int = 2
@export var happiness_decay: int = 1

var player_id: int
var player_name: String
var knowledge: int
var happiness: int
var health: int
var money: int
var satisfaction: int = 0

var owned_games: Array[String] = []
var abilities: Array[String] = []
var statuses: Array[String] = []

signal knowledge_changed(new_value: int)
signal happiness_changed(new_value: int)
signal health_changed(new_value: int)
signal money_changed(new_value: int)
signal satisfaction_changed(new_value: int)

func _ready() -> void:
	pass

func initialize() -> void:
	if multiplayer.is_server():
		return
	player_id = IdName.local_player_id
	player_name = IdName.local_player_name
	knowledge = initial_knowledge
	happiness = initial_happiness
	health = initial_health
	money = initial_money
	satisfaction = 0
	player_hud.initialize_display()

func modify_knowledge(delta: int) -> void:
	if multiplayer.is_server():
		return
	knowledge = clampi(knowledge + delta, 0, max_knowledge)
	knowledge_changed.emit(knowledge)
	#_sync_knowledge.rpc(knowledge)

func modify_happiness(delta: int) -> void:
	if multiplayer.is_server():
		return
	happiness = clampi(happiness + delta, 0, max_happiness)
	happiness_changed.emit(happiness)
	#_sync_happiness.rpc(happiness)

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
	#_sync_money.rpc(money)

func modify_satisfaction(delta: int) -> void:
	if multiplayer.is_server():
		return
	satisfaction = maxi(satisfaction + delta, 0)
	satisfaction_changed.emit(satisfaction)
	# _sync_satisfaction.rpc(satisfaction)

func apply_turn_decay() -> void:
	if multiplayer.is_server():
		return
	modify_knowledge(-knowledge_decay)
	modify_happiness(-happiness_decay)

# ---------- RPC 方法 ----------
@rpc("authority", "call_remote", "reliable")
func sync_all(server_knowledge: int, server_happiness: int, server_health: int, server_money: int, server_satisfaction: int) -> void:
	if multiplayer.is_server():
		return
	knowledge = server_knowledge
	happiness = server_happiness
	health = server_health
	money = server_money
	satisfaction = server_satisfaction
	knowledge_changed.emit(knowledge)
	happiness_changed.emit(happiness)
	health_changed.emit(health)
	money_changed.emit(money)
	satisfaction_changed.emit(satisfaction)

## 以下是单项同步
@rpc("authority", "call_remote", "reliable")
func _sync_knowledge(value: int) -> void:
	if multiplayer.is_server():
		return
	knowledge = value
	knowledge_changed.emit(knowledge)

@rpc("authority", "call_remote", "reliable")
func _sync_happiness(value: int) -> void:
	if multiplayer.is_server():
		return
	happiness = value
	happiness_changed.emit(happiness)

@rpc("authority", "call_remote", "reliable")
func _sync_health(value: int) -> void:
	if multiplayer.is_server():
		return
	health = value
	health_changed.emit(health)

@rpc("authority", "call_remote", "reliable")
func _sync_money(value: int) -> void:
	if multiplayer.is_server():
		return
	money = value
	money_changed.emit(money)
