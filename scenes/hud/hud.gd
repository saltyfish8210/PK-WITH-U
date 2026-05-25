extends Control

@export var top_hint_text: Label
@export var bottom_hint_text: Label

func _ready() -> void:
	Bus.update_hud_top_hint.connect(_update_top_hint_text)
	Bus.update_hud_bottom_hint.connect(_update_bottom_hint_text)
	top_hint_text.text = ""
	bottom_hint_text.text = ""

func _update_top_hint_text(text: String) -> void:
	if top_hint_text != null:
		top_hint_text.text = text

func _update_bottom_hint_text(text: String) -> void:
	if bottom_hint_text != null:
		bottom_hint_text.text = text
