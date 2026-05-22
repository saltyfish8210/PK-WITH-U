class_name GameResultUI
extends Control

@export var rank_container: VBoxContainer
@export var graph_area: Control

var _rank_data: Array = []           # [{peer, score, name}]
var _records: Dictionary = {}        # {peer_id: Array[float]}
var _peer_colors: Dictionary = {}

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
	var rank_num = 1
	for item in _rank_data:
		var label = Label.new()
		label.text = "%d. %s : %d 分" % [rank_num, item["name"], item["score"]]
		label.add_theme_color_override("font_color", _peer_colors[item["peer"]])
		rank_container.add_child(label)
		rank_num += 1

func _draw_graph():
	if graph_area:
		graph_area.queue_redraw()

func _on_graph_area_draw():
	if _records.is_empty(): return
	var rect = graph_area.get_rect()
	var margin = 40
	var w = rect.size.x - margin * 2
	var h = rect.size.y - margin * 2

	# 找出最大回合数和最大分数
	var max_round = 0
	var max_val = 0.0
	for pid in _records:
		var arr: Array = _records[pid]
		if arr.size() > max_round: max_round = arr.size()
		for v in arr:
			if v > max_val: max_val = v
	if max_round == 0: max_round = 1
	if max_val == 0.0: max_val = 1.0

	# 绘制坐标轴
	graph_area.draw_line(Vector2(margin, rect.size.y - margin), Vector2(rect.size.x - margin, rect.size.y - margin), Color.WHITE, 1)
	graph_area.draw_line(Vector2(margin, rect.size.y - margin), Vector2(margin, margin), Color.WHITE, 1)

	# 为每个玩家绘制折线
	for pid in _records:
		var arr: Array = _records[pid]
		var points: Array[Vector2] = []
		for i in arr.size():
			var x = margin + i * w / (max_round - 1) if max_round > 1 else rect.size.x/2
			var y = rect.size.y - margin - (arr[i] * h / max_val)
			points.append(Vector2(x, y))
		var color = _peer_colors.get(pid, Color.WHITE)
		if points.size() > 1:
			for j in range(points.size() - 1):
				graph_area.draw_line(points[j], points[j + 1], color, 2)
		for pt in points:
			graph_area.draw_circle(pt, 3, color)
