extends Node
class_name Avatar

@export var player_data: PlayerData
@export var player_hud: PlayerHUD
@export var card_manager: CardManager

func initialize() -> void:
	set_multiplayer_authority(IdName.local_player_id)
	player_data.initialize()

func apply_turn_effects(current_round: int) -> void:
	player_data.apply_turn_effects(current_round)

func apply_action_effects() -> void:
	player_data.apply_action_effects()
