extends Control

# 图标图片资源
@export var knowledge_texture: Texture2D
@export var happiness_texture: Texture2D

# 图标大小（可调整）
@export var icon_size: Vector2 = Vector2(32, 32)

# 动画参数（可调整）
@export var fall_duration_min: float = 1.5
@export var fall_duration_max: float = 2.0
@export var delay_max: float = 0.6

var screen_width: float

func _ready() -> void:
	screen_width = get_viewport_rect().size.x
	Events.floating_icons_requested.connect(_on_icons_requested)

func _on_icons_requested(icon_type: String, count: int) -> void:
	for i in range(count):
		_spawn_icon(icon_type)

func _spawn_icon(icon_type: String) -> void:
	# 根据类型选择贴图
	var tex: Texture2D
	if icon_type == "knowledge":
		tex = knowledge_texture
	else:  # happiness
		tex = happiness_texture

	if not tex:
		return

	# 创建 TextureRect 作为图标
	var rect = TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.custom_minimum_size = icon_size
	rect.size = icon_size

	# 随机起始 X 位置（避开边缘）
	var start_x = randi() % int(screen_width - icon_size.x - 20) + 10
	rect.position = Vector2(start_x, -icon_size.y)
	add_child(rect)

	# 动画
	var tween = create_tween()
	var target_y = get_viewport_rect().size.y + icon_size.y
	var duration = randf_range(fall_duration_min, fall_duration_max)
	var delay = randf() * delay_max

	tween.tween_property(rect, "position:y", target_y, duration) \
		.set_delay(delay) \
		.set_ease(Tween.EASE_IN) \
		.set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(rect.queue_free)
