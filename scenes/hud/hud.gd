extends Control

@export var top_hint_text: Label
@export var bottom_hint_text: Label
@export var top_timer: Timer
@export var bottom_timer: Timer

var _top_text: String
var _bottom_text: String

func _ready() -> void:
	Bus.update_hud_top_hint.connect(_update_top_hint_text)
	Bus.update_hud_bottom_hint.connect(_update_bottom_hint_text)
	top_hint_text.text = ""
	bottom_hint_text.text = ""

func _update_top_hint_text(text: String, duration: float = 0.0) -> void:
	if top_hint_text == null:
		return
	if top_hint_text.text != text:
		_top_text = top_hint_text.text
	top_hint_text.text = text
	if duration > 0.0:
		top_timer.start(duration)
	else:
		top_timer.stop()

func _update_bottom_hint_text(text: String, duration: float = 0.0) -> void:
	if bottom_hint_text == null:
		return
	if bottom_hint_text.text != text:
		_bottom_text = bottom_hint_text.text
	bottom_hint_text.text = text
	if duration > 0.0:
		bottom_timer.start(duration)
	else:
		bottom_timer.stop()

func _on_top_timer_timeout() -> void:
	if _top_text != top_hint_text.text:
		top_hint_text.text = _top_text
	else:
		top_hint_text.text = ""

func _on_bottom_timer_timeout() -> void:
	if _bottom_text != bottom_hint_text.text:
		bottom_hint_text.text = _bottom_text
	else:
		bottom_hint_text.text = ""
