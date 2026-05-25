extends Control

signal join_server()
signal create_server()
signal cancel_join()

@export var name_input: LineEdit
@export var join_button: Button
@export var cancel_button: Button
@export var status_label: Label

func _ready() -> void:
	_on_name_input_text_changed(name_input.text)
	cancel_button.hide()

func _on_name_input_text_changed(new_text: String) -> void:
	if new_text.length() > 2:
		enable_join_button()
	else:
		disable_join_button()

func _on_join_server_button_pressed() -> void:
	join_server.emit()
	NameId.local_player_id = multiplayer.get_unique_id()
	NameId.local_player_name = name_input.text
	disable_join_button()
	cancel_button.show()

func _on_create_server_button_pressed() -> void:
	create_server.emit()

func _on_cancel_join_button_pressed() -> void:
	cancel_join.emit()

func update_status_label(text: String) -> void:
	status_label.text = text

func enable_join_button() -> void:
	join_button.disabled = false

func disable_join_button() -> void:
	join_button.disabled = true
