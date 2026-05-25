extends Control

@export var top_hint_text: Label
@export var bottom_hint_text: Label

func _ready() -> void:
	Bus.update_hud_top_hint.connect(_update_top_hint_text)
	Bus.update_hud_bottom_hint.connect(_update_bottom_hint_text)
	top_hint_text.text = ""
	bottom_hint_text.text = ""

func _update_top_hint_text(text: String, duration: float = 0.0) -> void:
	if top_hint_text == null:
		return
	top_hint_text.text = text
	var _text: String = top_hint_text.text
	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
		top_hint_text.text = _text

func _update_bottom_hint_text(text: String, duration: float = 0.0) -> void:
	if bottom_hint_text == null:
		return
	var _text: String = bottom_hint_text.text
	bottom_hint_text.text = text
	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
		bottom_hint_text.text = _text
