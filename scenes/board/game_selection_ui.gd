extends Control

@export var button_container: Container
@export var facility_button_scene: PackedScene
@export var confirm_button: Button

var _selected_ids: Array[String] = []
var _max_selection: int = 1

# 预加载字体
var _font: Font = load("res://assets/fonts/LxgwWenkai/LXGWWenKai-Light.ttf")

func _ready() -> void:
	hide()
	GameManager.show_ui_request.connect(_on_show_ui)
	confirm_button.text = "确认"
	confirm_button.pressed.connect(_on_confirm)

func _on_show_ui() -> void:
	_selected_ids.clear()
	_max_selection = GameManager.MAX_GAME_SELECTION

	for child in button_container.get_children():
		child.queue_free()

	for game_id in GameManager.GAME_IDS:
		var btn: Button = facility_button_scene.instantiate()
		btn.text = GameManager.GAME_NAMES.get(game_id, game_id.capitalize())
		btn.toggle_mode = true
		btn.button_pressed = false
		btn.set_meta("game_id", game_id)
		_setup_option_button(btn)
		btn.toggled.connect(_on_game_toggled.bind(game_id))
		button_container.add_child(btn)

	confirm_button.disabled = true
	show()

func _setup_option_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 设置字体
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 16)   # 可调整字号

func _on_game_toggled(pressed: bool, game_id: String) -> void:
	if pressed:
		if _selected_ids.size() >= _max_selection:
			for child in button_container.get_children():
				if child is Button and child.button_pressed and child.get_meta("game_id") == game_id:
					child.set_pressed_no_signal(false)
					break
			return
		if not _selected_ids.has(game_id):
			_selected_ids.append(game_id)
	else:
		_selected_ids.erase(game_id)

	confirm_button.disabled = (_selected_ids.size() != _max_selection)

func _on_confirm() -> void:
	hide()
	Events.update_hud_hint_text.emit("等待其他玩家选择游戏")
	GameManager.submit_choices(_selected_ids)
