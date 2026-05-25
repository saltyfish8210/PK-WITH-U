extends Control

@export var header_label: Label
@export var button_container: Container
@export var confirm_button: Button
@export var option_checkbox: CheckBox

var _source: String
var _selected_ids: Array[String] = []
var _checkbox_map: Dictionary = {}
var _current_max: int = 1

func _ready() -> void:
	Bus.show_selection_ui.connect(_on_show_selection_ui)
	hide()

func _on_show_selection_ui(source: String, title: String, options: Array[Dictionary], max_sel: int) -> void:
	header_label.text = title
	_source = source
	_current_max = max_sel
	_selected_ids.clear()
	_checkbox_map.clear()

	for child in button_container.get_children():
		child.queue_free()

	for opt in options:
		var id: String = opt.id
		var check: CheckBox = option_checkbox.duplicate()
		check.text = opt.get("title", id.capitalize())
		check.visible = true
		check.toggled.connect(_on_check_toggled.bind(id))
		button_container.add_child(check)
		_checkbox_map[id] = check

	confirm_button.disabled = true
	Bus.update_hud_top_hint.emit("等待其他玩家选择")
	show()

func _on_check_toggled(pressed: bool, id: String) -> void:
	if pressed:
		if _selected_ids.size() >= _current_max:
			var earliest = _selected_ids[0]
			_checkbox_map[earliest].set_pressed_no_signal(false)
			_selected_ids.erase(earliest)
		if not _selected_ids.has(id):
			_selected_ids.append(id)
	else:
		_selected_ids.erase(id)
	confirm_button.disabled = _selected_ids.size() != _current_max

func _on_confirm_button_pressed() -> void:
	Bus.selection_confirmed.emit(_source, _selected_ids.duplicate())
	hide()
