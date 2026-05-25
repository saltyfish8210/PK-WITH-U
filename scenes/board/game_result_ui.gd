class_name GameResultUI
extends Control

@export var rank_container: VBoxContainer
@export var graph_area: Control

var _rank_data: Array = []           # [{peer, score, name}]
var _records: Dictionary = {}        # {peer_id: Array[float]}
var _peer_colors: Dictionary = {}

# 字体（与其他 UI 保持一致）
var _font: Font = load("res://assets/fonts/LxgwWenkai/LXGWWenKai-Light.ttf")

func _ready() -> void:
	visible = false
	if graph_area:
		graph_area.draw.connect(_on_graph_area_draw)

func show_results(ranks: Array, records: Dictionary):
	_rank_data = ranks
	_records = records
	_assign_colors()
	_display_ranks()
	_draw_graph()
	visible = true

func _assign_colors():
	var colors = [Color.RED, Color.BLUE, Color.GREEN, Color.YELLOW, Color.ORANGE, Color.PURPLE]
	for i in _rank_data.size():
		_peer_colors[_rank_data[i]["peer"]] = colors[i % colors.size()]

func _display_ranks():
	for child in rank_container.get_children():
		child.queue_free()

	# 添加标题行
	var title = Label.new()
	title.text = "排行："
	title.add_theme_color_override("font_color", Color.BLACK)
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 25)
	rank_container.add_child(title)

	var rank_num = 1
	for item in _rank_data:
		var label = Label.new()
		label.text = "%d. %s 满足度: %d" % [rank_num, item["name"], item["score"]]
		label.add_theme_color_override("font_color", _peer_colors[item["peer"]])
		label.add_theme_font_override("font", _font)
		rank_container.add_child(label)
		rank_num += 1

func _draw_graph():
	if graph_area:
		graph_area.queue_redraw()

func _on_graph_area_draw():
	if _records.is_empty(): return
	var rect = graph_area.get_rect()
	var margin = 50                     # 留出更多空间给标签
	var w = rect.size.x - margin * 2
	var h = rect.size.y - margin * 2
	var font_size = 20

	# ---- 计算数据范围 ----
	var max_round = 0
	var max_val = 0.0
	for pid in _records:
		var arr: Array = _records[pid]
		if arr.size() > max_round: max_round = arr.size()
		for v in arr:
			if v > max_val: max_val = v
	if max_round == 0: max_round = 1
	if max_val == 0.0: max_val = 1.0

	# ---- 绘制坐标轴（黑色加粗） ----
	var axis_color = Color.BLACK
	var axis_width = 2.0
	var x_start = Vector2(margin, rect.size.y - margin)
	var x_end   = Vector2(rect.size.x - margin, rect.size.y - margin)
	var y_start = Vector2(margin, rect.size.y - margin)
	var y_end   = Vector2(margin, margin)
	graph_area.draw_line(x_start, x_end, axis_color, axis_width)
	graph_area.draw_line(y_start, y_end, axis_color, axis_width)

	# ---- Y 轴刻度与网格 ----
	var y_ticks = 5
	for i in range(y_ticks + 1):
		var val = max_val * i / y_ticks
		var y = rect.size.y - margin - (val * h / max_val)
		# 网格线（浅灰虚线）
		if i > 0:
			graph_area.draw_line(Vector2(margin, y), Vector2(rect.size.x - margin, y), Color(0.7, 0.7, 0.7, 0.5), 1.0, true)
		# 刻度短线和数值
		graph_area.draw_line(Vector2(margin - 5, y), Vector2(margin, y), axis_color, 1.5)
		var label = str(int(val))
		var label_size = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		graph_area.draw_string(_font, Vector2(margin - 10 - label_size.x, y + label_size.y * 0.3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, axis_color)

	# ---- X 轴刻度（回合数） ----
	var x_ticks = max_round
	for i in range(x_ticks):
		var x = margin + i * w / (max_round - 1) if max_round > 1 else rect.size.x / 2
		graph_area.draw_line(Vector2(x, rect.size.y - margin), Vector2(x, rect.size.y - margin + 5), axis_color, 1.5)
		if (i % max(1, int(x_ticks / 5)) == 0) or i == x_ticks - 1:   # 每大约5个刻度显示一个数字，并显示最后一个
			var label = str(i + 1)
			var label_size = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			graph_area.draw_string(_font, Vector2(x - label_size.x / 2, rect.size.y - margin + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, axis_color)

	# ---- 轴标题 ----
	var y_title = "满足度"
	var x_title = "回合"
	graph_area.draw_string(_font, Vector2(margin - 10, margin - 30), y_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, axis_color)
	graph_area.draw_string(_font, Vector2(rect.size.x - margin - 30, rect.size.y - margin + 30), x_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, axis_color)

	# ---- 绘制各玩家数据折线 ----
	for pid in _records:
		var arr: Array = _records[pid]
		var points: Array[Vector2] = []
		for i in arr.size():
			var x = margin + i * w / (max_round - 1) if max_round > 1 else rect.size.x / 2
			var y = rect.size.y - margin - (arr[i] * h / max_val)
			points.append(Vector2(x, y))
		var color = _peer_colors.get(pid, Color.WHITE)
		if points.size() > 1:
			for j in range(points.size() - 1):
				graph_area.draw_line(points[j], points[j + 1], color, 2)
		for pt in points:
			graph_area.draw_circle(pt, 3, color)
