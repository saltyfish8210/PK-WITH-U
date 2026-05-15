extends Control
class_name PlayerHUD

@export var player_data: PlayerData
@export var name_label: Label
@export var knowledge_label: Label
@export var happiness_label: Label
@export var health_label: Label
@export var actionpoint_label: Label

func _ready() -> void:
	pass

func initialize_display() -> void:
	if not player_data:
		return
	name_label.text = str(player_data.player_name)
	knowledge_label.text = str(player_data.knowledge)
	happiness_label.text = str(player_data.happiness)
	health_label.text = str(player_data.health)

func _on_player_data_knowledge_changed(new_value: int) -> void:
	knowledge_label.text = str(new_value)

func _on_player_data_happiness_changed(new_value: int) -> void:
	happiness_label.text = str(new_value)

func _on_player_data_health_changed(new_value: int) -> void:
	knowledge_label.text = str(new_value)

func _on_player_data_actionpoint_changed(new_value: int) -> void:
	actionpoint_label.text = str(new_value)
