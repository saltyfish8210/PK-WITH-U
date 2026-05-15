extends Node

# ---------- 事件定义 ----------
var fixed_events: Array[Dictionary] = [
	{
		"id": "midterm_exam",
		"name": "期中考试",
		"type": "fixed",
		"trigger_round": 7,
		"effects": [
			{ "type": "modify_satisfaction_expr", "expression": "knowledge / 8" },
			{ "type": "modify_max_knowledge", "value": 5 }
		],
		"duration": 2
	},
	{
		"id": "final_exam",
		"name": "期末考试",
		"type": "fixed",
		"trigger_round": 15,
		"effects": [
			{ "type": "modify_satisfaction_expr", "expression": "knowledge / 10" },
			{ "type": "modify_max_knowledge", "value": 10 }
		],
		"duration": 2
	}
]

var random_event_pool: Array[Dictionary] = [
	{
		"id": "inspiration",
		"name": "吉他热？",
		"type": "random",
		"probability": 0.0,
		"effects": [
			{ "type": "draw_from_pool", "pool": "slay_the_spire2", "count": 3 }
		],
		"duration": 2
	}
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

	# 随机事件
	random_event_pool.shuffle()
	for event in random_event_pool:
		if randf() < event.get("probability", 0.0):
			triggered.append(event)
			break

	if triggered.is_empty():
		print("无事件触发")
		return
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


# ---------- 客户端 RPC ----------

@rpc("authority", "call_remote", "reliable")
func _client_apply_events(events: Array[Dictionary]) -> void:
	var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
	if not avatar:
		return

	for event in events:
		# 立刻执行非抽牌的效果（属性修改等）
		_apply_non_draw_effects(avatar, event["effects"])

		# 若事件是持续性的，加入本地列表
		if event.get("duration", 0) > 0:
			active_duration_events.append({
				"event": event,
				"remaining_turns": event["duration"]
			})

		event_triggered.emit(event)


# ---------- 供 CardManager 调用的静态方法（仿 FacilityManager） ----------

## 返回本回合事件应添加的卡牌 ID 列表
static func get_event_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []

	for active in EventManager.active_duration_events:
		var event: Dictionary = active["event"]
		for eff in event.get("effects", []):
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

## 仅执行属性修改类效果，跳过 draw_from_pool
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
			"modify_max_knowledge":
				pdata.modify_max_knowledge(eff["value"])
			"modify_satisfaction_expr":
				var expr: String = eff["expression"]
				if expr.begins_with("knowledge /"):
					var denom = float(expr.trim_prefix("knowledge /").strip_edges())
					if denom > 0:
						var bonus = int(pdata.knowledge / denom)
						pdata.modify_satisfaction(bonus)

## 根据池子名称返回卡牌 ID 列表（按需扩展）
static func _get_pool_card_ids(pool_name: String) -> Array[String]:
	match pool_name:
		"slay_the_spire2":
			return []
		# 添加更多池子...
	return []
