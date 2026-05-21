extends Control

@export var button_container: Container         # VBoxContainer
@export var facility_button_scene: PackedScene  # 上一步制作的 GameButton.tscn
@export var confirm_button: Button              # 确定按钮

var _selected_ids: Array[String] = []

func _ready() -> void:
	hide()
	GameManager.show_ui_request.connect(_on_show_ui)
	confirm_button.text = "Confirm"
	confirm_button.pressed.connect(_on_confirm)

func _on_show_ui() -> void:
	_selected_ids.clear()
	for child in button_container.get_children():
		child.queue_free()

	for game_id in GameManager.GAME_IDS:
		var btn: Button = facility_button_scene.instantiate()
		btn.text = game_id.capitalize()
		btn.toggle_mode = true
		btn.button_pressed = false
		_setup_option_button(btn)
		btn.toggled.connect(_on_game_toggled.bind(game_id))
		button_container.add_child(btn)

	show()

func _setup_option_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _on_game_toggled(pressed: bool, game_id: String) -> void:
	if pressed:
		if not _selected_ids.has(game_id):
			_selected_ids.append(game_id)
	else:
		_selected_ids.erase(game_id)

func _on_confirm() -> void:
	hide()
	GameManager.submit_choices(_selected_ids)
