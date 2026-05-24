extends Control
class_name PlayerHUD

@export var player_data: PlayerData
@export var name_label: Label
@export var knowledge_label: Label
@export var happiness_label: Label
@export var money_label: Label
@export var actionpoint_label: Label

func _ready() -> void:
	pass

func initialize_display() -> void:
	if not player_data:
		return
	name_label.text = str(player_data.player_name)

func _on_player_data_knowledge_changed(new_value: int) -> void:
	knowledge_label.text = "%d / %d" % [new_value, player_data.max_knowledge]

func _on_player_data_happiness_changed(new_value: int) -> void:
	happiness_label.text = "%d / %d" % [new_value, player_data.max_happiness]

func _on_player_data_money_changed(new_value: int) -> void:
	money_label.text = str(new_value)

func _on_player_data_actionpoint_changed(new_value: int) -> void:
	actionpoint_label.text = "%d / %d" % [new_value, player_data.max_actionpoint]
