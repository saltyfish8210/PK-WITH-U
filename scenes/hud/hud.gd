extends Control

@export var hint_text_label: Label

func _ready() -> void:
	Events.update_hud_hint_text.connect(_update_hint_text_label)

func _update_hint_text_label(text: String) -> void:
	if hint_text_label != null:
		hint_text_label.text = text
