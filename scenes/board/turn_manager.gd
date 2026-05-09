extends Node
class_name TurnManager

# ---------- 枚举与信号 ----------
enum Phase {
	WAITING_TO_START,
	TURN_EVENT,
	FACILITY_SELECT,
	ACTION_SETUP,
	PLAYER_ACTION,
	ACTION_CLEANUP,
	TURN_END
}

@export var player_avatar: Avatar

signal turn_started(round_num: int)
signal action_phase_started(action_name: String, order: Array)
signal active_player_changed(peer_id: int)
signal player_draw_phase(peer_id: int)          # CardManager 监听并给该玩家发牌
signal action_phase_ended(action_name: String)
signal turn_ended(round_num: int)

# ---------- 变量 ----------
var players: Array = []             # 玩家 peer_id 列表
var current_round: int = 1
var current_action_index: int = 0   # 0:早, 1:中, 2:晚
var action_names = ["morning", "afternoon", "evening"]
var current_phase: Phase = Phase.WAITING_TO_START
var action_order: Array = []        # 本行动阶段玩家顺序
var active_player_idx: int = -1

# ---------- 游戏启动 ----------
func start_game(player_peer_ids: Array):
	# 仅服务器调用
	if not multiplayer.is_server():
		return
	players = player_peer_ids.duplicate()
	current_round = 1
	current_action_index = 0
	rpc_id(1, "rpc_debug_msg","游戏开始")
	rpc("rpc_game_started", current_round)
	begin_turn()

# ---------- 回合开始 ----------
func begin_turn():
	current_phase = Phase.TURN_EVENT
	rpc_id(1, "rpc_debug_msg","回合开始")
	rpc("rpc_turn_started", current_round)
	# 触发事件
	trigger_events()

# 事件接口
func trigger_events():
	# 例如：EventManager.trigger_fixed_events(current_round)
	rpc_id(1, "rpc_debug_msg","触发事件")
	# 选择设施
	select_facilities()

# 设施选择接口
func select_facilities():
	current_phase = Phase.FACILITY_SELECT
	rpc_id(1, "rpc_debug_msg","选择设施")
	rpc("rpc_facility_selection_started")
	# 测试用：开始行动
	start_action_phase()
	# 示例：FacilityManager 在所有人选完后调用 turn_manager.on_all_facilities_selected()

func on_all_facilities_selected():
	# 由设施选择模块调用
	start_action_phase()

# ---------- 行动阶段流程 ----------
func start_action_phase():
	if current_action_index >= 3:
		end_turn()
		return

	current_phase = Phase.ACTION_SETUP
	var action_name = action_names[current_action_index]

	# ---------- 随机逻辑：1d8 骰子，大者优先，骰值相同内部完全随机 ----------
	# 1. 为每个玩家掷 1d8（1~8 整数）
	var player_rolls = []
	for p in players:
		player_rolls.append({
			"peer": p,
			"roll": randi_range(1, 8)
		})

	# 2. 按骰值降序排序
	player_rolls.sort_custom(func(a, b): return a["roll"] > b["roll"])

	# 3. 将骰值相同的连续玩家分成一组，组内做随机乱序
	action_order = []
	var i = 0
	while i < player_rolls.size():
		var start = i
		var current_roll = player_rolls[i]["roll"]
		while i < player_rolls.size() and player_rolls[i]["roll"] == current_roll:
			i += 1
		var group = player_rolls.slice(start, i)   # 取出骰值相同的一段
		group.shuffle()                             # 组内完全随机
		for item in group:
			action_order.append(item["peer"])
	# ----------------------------------------------------------

	active_player_idx = 0

	rpc("rpc_action_phase_started", action_name, action_order)
	action_phase_started.emit(action_name, action_order)

	start_current_player_action()

# 让当前玩家行动
func start_current_player_action():
	if active_player_idx >= action_order.size():
		clean_up_action()
		return

	current_phase = Phase.PLAYER_ACTION
	var current_player = action_order[active_player_idx]
	rpc_id(1, "rpc_debug_msg", "玩家 %d 行动" % current_player)
	rpc("rpc_active_player_changed", current_player)

	# 通知发牌系统给当前玩家发牌
	player_draw_phase.emit(current_player)

# ---------- 玩家结束自己的行动 ----------
@rpc("any_peer")
func player_end_action():
	if not multiplayer.is_server():
		return

	var sender_id = multiplayer.get_remote_sender_id()
	if current_phase != Phase.PLAYER_ACTION:
		return
	if action_order[active_player_idx] != sender_id:
		print("非当前行动玩家，忽略")
		return

	# 当前玩家行动结束，广播该玩家状态
	rpc_id(1, "rpc_debug_msg","玩家 %d 结束行动" % sender_id)
	rpc("rpc_player_finished_action", sender_id)

	# 移动到下一个玩家
	active_player_idx += 1
	start_current_player_action()

# 行动阶段清理
func clean_up_action():
	current_phase = Phase.ACTION_CLEANUP
	rpc_id(1, "rpc_debug_msg","行动结束")
	rpc("rpc_action_phase_cleaned_up")
	action_phase_ended.emit(action_names[current_action_index])
	current_action_index += 1
	# 短暂延迟，确保客户端接收到清理消息
	await get_tree().create_timer(0.5).timeout
	start_action_phase()

# ---------- 回合结束 ----------
func end_turn():
	current_phase = Phase.TURN_END
	rpc_id(1, "rpc_debug_msg","回合结束")
	rpc("rpc_turn_ended", current_round)
	turn_ended.emit(current_round)

	# 接口：处理回合结束效果（增减属性等）
	process_turn_end_effects.rpc()

	if current_round >= 16:
		end_game()
	else:
		current_round += 1
		current_action_index = 0
		await get_tree().create_timer(1.0).timeout
		begin_turn()

func end_game():
	rpc_id(1, "rpc_debug_msg","游戏结束")
	rpc("rpc_game_ended")
	# 比满足度等
	pass

# ---------- RPC 方法 ----------
@rpc("any_peer", "call_remote", "reliable")
func rpc_game_started(round_num: int):
	current_round = round_num

@rpc("any_peer", "call_remote", "reliable")
func rpc_turn_started(round_num: int):
	current_round = round_num
	turn_started.emit(round_num)

@rpc("authority", "call_remote", "reliable")
func process_turn_end_effects():
	player_avatar.apply_turn_decay()

@rpc("any_peer", "call_remote", "reliable")
func rpc_facility_selection_started():
	# 通知 UI 显示设施选择面板
	pass

@rpc("any_peer", "call_remote", "reliable")
func rpc_action_phase_started(action_name: String, order: Array):
	action_order = order
	active_player_idx = 0
	current_phase = Phase.PLAYER_ACTION
	action_phase_started.emit(action_name, order)
	_update_ui_for_new_phase()

@rpc("any_peer", "call_remote", "reliable")
func rpc_active_player_changed(peer_id: int):
	active_player_changed.emit(peer_id)
	# 控制 UI：如果是自己，启用操作；否则禁用并显示等待
	var my_id = multiplayer.get_unique_id()
	enable_action_ui(my_id == peer_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_player_finished_action(peer_id: int):
	# 可选：在 UI 上标记该玩家已完成本行动阶段
	pass

@rpc("any_peer", "call_remote", "reliable")
func rpc_action_phase_cleaned_up():
	# 清空所有手牌显示等
	enable_action_ui(false)

@rpc("any_peer", "call_remote", "reliable")
func rpc_turn_ended(round_num: int):
	turn_ended.emit(round_num)

@rpc("any_peer", "call_remote", "reliable")
func rpc_game_ended():
	# 显示结束界面
	pass

@rpc("any_peer", "call_local", "reliable")
func rpc_debug_msg(msg: String):
	print("[server] ", msg)

# ---------- 辅助函数 ----------
func enable_action_ui(enabled: bool):
	var button = get_node_or_null("../EndTurnButton")
	if button:
		button.disabled = not enabled

func _update_ui_for_new_phase():
	# 重置 UI 状态
	pass
