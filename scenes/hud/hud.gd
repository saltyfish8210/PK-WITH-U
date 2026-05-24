extends Control

@export var hint_text_label: Label

var hint_timer: Timer
var _timed_text: String = ""   

func _ready() -> void:
	Events.update_hud_hint_text.connect(_on_update_text)
	Events.hint_show_timed.connect(_on_show_timed)

	hint_timer = Timer.new()
	hint_timer.one_shot = true
	hint_timer.timeout.connect(_on_hint_timer_timeout)
	add_child(hint_timer)

func _on_update_text(text: String) -> void:
	if hint_text_label:
		hint_text_label.text = text
		hint_timer.stop()

func _on_show_timed(text: String, duration: float) -> void:
	if not hint_text_label:
		return
	hint_text_label.text = text
	_timed_text = text
	hint_timer.wait_time = duration
	hint_timer.start()

func _on_hint_timer_timeout() -> void:
	if hint_text_label and hint_text_label.text == _timed_text:
		hint_text_label.text = ""
