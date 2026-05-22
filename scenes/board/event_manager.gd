extends Node

# ---------- 事件定义 ----------
var fixed_events: Array[Dictionary] = [
	{
		"id": "midterm_exam",
		"name": "期中考试",
		"type": "fixed",
		"trigger_round": 7,
		"effects": [
			{ "type": "set_max_knowledge", "value": 10 }
		],
		"end_effects": [
			{ "type": "modify_satisfaction_expr", "expression": "knowledge / 8" },
		],
		"duration": 2
	},
	{
		"id": "final_exam",
		"name": "期末考试",
		"type": "fixed",
		"trigger_round": 15,
		"effects": [
			{ "type": "set_max_knowledge", "value": 15 }
		],
		"end_effects": [
			{ "type": "modify_satisfaction_expr", "expression": "knowledge / 10" },
		],
		"duration": 2
	},
	{
		"id": "km85",
		"name": "85km",
		"type": "fixed",
		"trigger_round": 3,
		"effects": [
			{ "type": "init_mileage" }
		],
		"end_effects": [
			{ "type": "modify_satisfaction_expr", "expression": "mileage / 85" }
		],
		"duration": 12,   # 持续到第15回合结束
		"per_turn_effects": [
			{ "type": "draw_from_pool", "pool": "running", "count": 1 }
		]
	},
	{
		"id": "guitar_fever",
		"name": "吉他热？",
		"type": "fixed",
		"trigger_round": 5,
		"duration": 4,
		"per_turn_effects": [
			{ "type": "draw_from_pool", "pool": "guitar_fever", "count": 2 }
		]
	}
]

var random_event_pool: Array[Dictionary] = [
	# 暂时为空
]

# 当前生效的持续事件（客户端本地）
var active_duration_events: Array[Dictionary] = []

signal event_triggered(event_data: Dictionary)


# ---------- 服务器方法 ----------

## 由 TurnManager 每回合开始时调用（仅服务器）
func trigger_events(round_number: int) -> void:
	if not multiplayer.is_server():
		return

	var triggered: Array[Dictionary] = []

	# 固定事件
	for event in fixed_events:
		if event["trigger_round"] == round_number:
			triggered.append(event)

	# 随机事件（当前为空，可添加）
	random_event_pool.shuffle()
	for event in random_event_pool:
		if randf() < event.get("probability", 0.0):
			triggered.append(event)
			break

	if triggered.is_empty():
		print("无事件触发")
		return
	else:
		for event in triggered:
			print("%s 触发" % event["name"])
	# 广播给所有客户端
	rpc("_client_apply_events", triggered)


## 回合结束时递减持续事件（服务器 + 客户端都调用）
func end_of_turn() -> void:
	var expired: Array[Dictionary] = []
	for act in active_duration_events:
		act["remaining_turns"] -= 1
		if act["remaining_turns"] <= 0:
			expired.append(act)
	for e in expired:
		active_duration_events.erase(e)
		# 执行事件的结束效果
		_apply_end_effects(e["event"])


# ---------- 客户端 RPC ----------

@rpc("authority", "call_remote", "reliable")
func _client_apply_events(events: Array[Dictionary]) -> void:
	var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
	if not avatar:
		return

	for event in events:
		# 执行立即效果（属性修改等）
		_apply_non_draw_effects(avatar, event.get("effects", []))

		# 若事件有持续时间，加入本地活跃列表
		if event.get("duration", 0) > 0:
			active_duration_events.append({
				"event": event,
				"remaining_turns": event["duration"]
			})

		event_triggered.emit(event)


# ---------- 供 CardManager 调用的静态方法 ----------

## 返回本回合事件应添加的卡牌 ID 列表
static func get_event_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []

	for active in EventManager.active_duration_events:
		var event: Dictionary = active["event"]
		# 处理每回合重复效果（如 draw_from_pool）
		for eff in event.get("per_turn_effects", []):
			if eff["type"] == "draw_from_pool":
				var pool_name: String = eff["pool"]
				var count: int = eff["count"]
				var pool_ids := _get_pool_card_ids(pool_name)
				if not pool_ids.is_empty():
					pool_ids.shuffle()
					var drawn = pool_ids.slice(0, min(count, pool_ids.size()))
					ids.append_array(drawn)

	ids.shuffle()
	return ids


# ---------- 内部工具 ----------

## 执行效果列表（属性修改、特殊效果）
func _apply_non_draw_effects(avatar: Avatar, effects: Array) -> void:
	var pdata = avatar.player_data
	if not pdata:
		return

	for eff in effects:
		match eff["type"]:
			"modify_knowledge":
				pdata.modify_knowledge(eff["value"])
			"modify_happiness":
				pdata.modify_happiness(eff["value"])
			"modify_health":
				pdata.modify_health(eff["value"])
			"modify_money":
				pdata.modify_money(eff["value"])
			"modify_satisfaction":
				pdata.modify_satisfaction(eff["value"])
			"set_max_knowledge":
				pdata.max_knowledge = eff["value"]
				print("max_knowledge: %d" % pdata.max_knowledge)
				# 如果当前知识超过新上限，裁剪
				if pdata.knowledge > pdata.max_knowledge:
					pdata.knowledge = pdata.max_knowledge
					pdata.knowledge_changed.emit(pdata.knowledge)
			"modify_satisfaction_expr":
				var expr: String = eff["expression"]
				if expr.begins_with("knowledge /"):
					var denom = float(expr.trim_prefix("knowledge /").strip_edges())
					if denom > 0:
						var base = pdata.knowledge
						if AbilityManager.is_ability_active(avatar, "bear_wisdom"):
							base = pdata.happiness
						var bonus = int(base / denom)
						pdata.multiply_satisfaction(bonus)
				elif expr.begins_with("mileage /"):
					var denom = float(expr.trim_prefix("mileage /").strip_edges())
					if denom > 0:
						var bonus = int(pdata.mileage / denom)
						pdata.multiply_satisfaction(bonus)
			"init_mileage":
				pdata.mileage = 0   # 初始化里程
			# 其他类型...

## 执行事件的结束效果（由 end_of_turn 调用）
func _apply_end_effects(event: Dictionary) -> void:
	var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
	if not avatar:
		return
	_apply_non_draw_effects(avatar, event.get("end_effects", []))


## 根据池子名称返回卡牌 ID 列表
static func _get_pool_card_ids(pool_name: String) -> Array[String]:
	match pool_name:
		"running":
			return ["running"]     # 假设有一张“跑步”牌
		"guitar_fever":
			var cards: Array[String] = []
			for i in range(19):
				cards.append("play_sts2_together")
			cards.append("practice_guitar")
			return cards
	return []
