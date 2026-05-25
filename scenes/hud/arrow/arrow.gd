extends Control

@export var line: Line2D

var start_point: Vector2
var end_point: Vector2
var path_points: Array[Vector2]

var is_selecting: bool = false
var valid_targets: Array[int] = []

func _ready() -> void:
	Bus.avatar_button_pressed.connect(_avatar_pressed)
	Bus.player_selection_started.connect(_on_selection_started)
	start_point = Vector2.ZERO
	end_point = Vector2.ZERO
	hide()

func _process(_delta: float) -> void:
	end_point = get_local_mouse_position()
	path_points.clear()
	path_points = _calc_path_points()
	line.points = PackedVector2Array(path_points)

func _calc_path_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	var p0: Vector2 = start_point
	var p1: Vector2 = (start_point + end_point) * 0.5 + Vector2.UP * 150.0
	var p2: Vector2 = end_point
	var steps: int = 100
	for i in range(steps + 1):
		var t: float = float(i) / steps
		var inv: float = 1.0 - t
		var pos := inv * inv * p0 + 2.0 * inv * t * p1 + t * t * p2
		points.append(pos)
	var tangent: Vector2 = (p2 - p1).normalized()
	if tangent == Vector2.ZERO:
		tangent = (p2 - p0).normalized()
	var p3: Vector2 = p2 - tangent.rotated(deg_to_rad(30.0)) * 20.0
	var p4: Vector2 = p2 - tangent.rotated(deg_to_rad(-30.0)) * 20.0
	points.append_array([p3, p4, p2])
	return points

func _avatar_pressed(avatar: Avatar) -> void:
	if not is_selecting:
		return
	if avatar.player_id in valid_targets:
		Bus.player_selection_confirmed.emit(avatar.player_id)
		_on_selection_cancelled()
	else:
		Bus.update_hud_top_hint.emit("你不能选择这名玩家")

func _on_selection_started(targets: Array[int]) -> void:
	is_selecting = true
	valid_targets = targets
	show()

func _on_selection_cancelled() -> void:
	is_selecting = false
	valid_targets.clear()
	Bus.player_selection_cancelled.emit()
	hide()

func _input(event: InputEvent) -> void:
	if not is_selecting:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.is_pressed():
		_on_selection_cancelled()
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.is_pressed():
		_on_selection_cancelled()
