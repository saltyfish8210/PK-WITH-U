extends Control

@export var button_container: Container
@export var facility_button_scene: PackedScene
@export var confirm_button: Button

var _selected_ids: Array[String] = []

func _ready() -> void:
	hide()
	FacilityManager.show_ui_request.connect(_on_show_ui)
	confirm_button.text = "Confirm"
	confirm_button.pressed.connect(_on_confirm)

func _on_show_ui() -> void:
	_selected_ids.clear()
	for child in button_container.get_children():
		child.queue_free()

	for fac_id in FacilityManager.FACILITY_IDS:
		var btn: Button = facility_button_scene.instantiate()
		btn.text = fac_id.capitalize()
		btn.toggle_mode = true
		_setup_option_button(btn)
		btn.toggled.connect(_on_facility_toggled.bind(fac_id))
		button_container.add_child(btn)

	show()

func _setup_option_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _on_facility_toggled(button_pressed: bool, facility_id: String) -> void:
	if button_pressed:
		if not _selected_ids.has(facility_id):
			_selected_ids.append(facility_id)
	else:
		_selected_ids.erase(facility_id)

func _on_confirm() -> void:
	hide()
	FacilityManager.submit_choices(_selected_ids)
