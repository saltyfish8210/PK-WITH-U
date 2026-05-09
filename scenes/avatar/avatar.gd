extends Node
class_name Avatar

@export var player_data: PlayerData

func initialize() -> void:
	set_multiplayer_authority(IdName.local_player_id)
	player_data.initialize()

func apply_turn_decay() -> void:
	player_data.apply_turn_decay()
