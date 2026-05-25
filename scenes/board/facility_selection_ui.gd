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
	FacilityManager.show_ui_request.connect(_on_show_ui)
	confirm_button.text = "Confirm"
	confirm_button.pressed.connect(_on_confirm)

func _on_show_ui() -> void:
	_selected_ids.clear()
	_max_selection = FacilityManager.MAX_FACILITY_SELECTION   # 读取上限

	for child in button_container.get_children():
		child.queue_free()

	for fac_id in FacilityManager.FACILITY_IDS:
		var btn: Button = facility_button_scene.instantiate()
		btn.text = FacilityManager.FACILITY_NAMES.get(fac_id, fac_id.capitalize())
		btn.toggle_mode = true
		btn.set_meta("facility_id", fac_id)          # ★ 存储原始ID，用于精确匹配
		_setup_option_button(btn)
		btn.toggled.connect(_on_facility_toggled.bind(fac_id))
		button_container.add_child(btn)

	confirm_button.disabled = true   # 初始无选择，禁用确认
	show()

func _setup_option_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 设置字体
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 16)   # 可调整字号

func _on_facility_toggled(button_pressed: bool, facility_id: String) -> void:
	if button_pressed:
		# 已达上限，不允许再选，强制取消该按钮的按下状态
		if _selected_ids.size() >= _max_selection:
			# ★ 使用metadata精确查找触发信号的按钮，不再依赖文本
			for child in button_container.get_children():
				if child is Button and child.button_pressed and child.get_meta("facility_id") == facility_id:
					child.set_pressed_no_signal(false)
					break
			return
		if not _selected_ids.has(facility_id):
			_selected_ids.append(facility_id)
	else:
		_selected_ids.erase(facility_id)

	# 更新确认按钮状态
	confirm_button.disabled = (_selected_ids.size() != _max_selection)

func _on_confirm() -> void:
	hide()
	Events.update_hud_hint_text.emit("等待其他玩家选择设施")
	FacilityManager.submit_choices(_selected_ids)
