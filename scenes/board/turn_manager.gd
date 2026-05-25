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
@export var end_button: Button
@export var draw_button: Button
@export var drop_button: Button
@export var hand_pile: PKUCardHand
@export var draw_pile: CardPile
@export var drop_pile: CardPile
@export var game_container: VBoxContainer
@export var game_result_ui: GameResultUI 
@export var round_label: Label
@export var phase_texture: TextureRect
@export var phasebg_texture: TextureRect
@export var morning_texture: Texture2D
@export var afternoon_texture: Texture2D
@export var evening_texture: Texture2D
@export var midnight_texture: Texture2D
@export var morningbg_texture: Texture2D
@export var afternoonbg_texture: Texture2D
@export var eveningbg_texture: Texture2D
@export var midnightbg_texture: Texture2D

signal turn_started(round_num: int)
signal action_phase_started(action_name: String, order: Array)
signal active_player_changed(peer_id: int)
signal player_draw_phase(peer_id: int)          # CardManager 监听并给该玩家发牌
signal action_phase_ended(action_name: String)
signal turn_ended(round_num: int)

# ---------- 变量 ----------
var players: Array = []             # 玩家 peer_id 列表
var current_round: int = 1
var current_action_index: int = 0   # 0:早, 1:中, 2:晚, 3:午夜 4:无
var action_names = ["morning", "afternoon", "evening", "midnight", ""]
var action_names_ch = ["早晨", "下午", "夜晚", "午夜", ""]
var current_phase: Phase = Phase.WAITING_TO_START
var action_order: Array = []        # 本行动阶段玩家顺序
var active_player_idx: int = -1

var player_statuses: Dictionary = {}
var player_abilities: Dictionary = {}

var _temp_satisfaction_records: Dictionary = {}

# ---------- 游戏启动 ----------
func start_game(player_peer_ids: Array):
	# 仅服务器调用
	if not multiplayer.is_server():
		return
	players = player_peer_ids.duplicate()
	current_round = 1
	current_action_index = 0
	rpc("rpc_debug_msg","游戏开始")
	rpc("rpc_game_started", current_round)
	GameManager.start_selection()
	#begin_turn()

func on_all_games_selected():
	if not multiplayer.is_server():
		return
	GameManager.broadcast_choices()
	# 广播后即可开始真正的回合流程
	begin_turn()

# ---------- 回合开始 ----------
func begin_turn():
	current_phase = Phase.TURN_EVENT
	rpc("rpc_debug_msg","第%d回合开始" % current_round)
	rpc("rpc_turn_started", current_round)
	# 触发事件
	trigger_events()

# 事件接口
func trigger_events():
	# 例如：EventManager.trigger_fixed_events(current_round)
	EventManager.trigger_events(current_round)
	# 选择设施
	select_facilities()

# 设施选择接口
func select_facilities():
	current_phase = Phase.FACILITY_SELECT
	#rpc("rpc_facility_selection_started")
	FacilityManager.start_selection()
	# 测试用：选完设施
	#on_all_facilities_selected()

func on_all_facilities_selected():
	if not multiplayer.is_server():
		return
	FacilityManager.broadcast_choices()
	# 继续流程：构建牌堆并开始行动阶段
	call_deferred("_continue_to_action_phase")

func _continue_to_action_phase() -> void:
	rpc("_rpc_build_local_deck")
	process_turn_start_effects.rpc(current_round)
	start_action_phase()

# ---------- 行动阶段流程 ----------
func start_action_phase():
	if current_action_index >= 4:
		end_turn()
		return

	current_phase = Phase.ACTION_SETUP
	var action_name = action_names[current_action_index]
	var active_players = players.duplicate()

	if current_action_index == 3:   # midnight
		active_players.clear()
		for p in players:
			var statuses = player_statuses.get(p, {})
			if statuses.get("stay_up", 0) > 0:
				active_players.append(p)
		if active_players.is_empty():
			clean_up_action()
			return

	# ---------- 随机逻辑：1d8 骰子，大者优先，骰值相同内部完全随机 ----------
	# 1. 为每个玩家掷 1d8（1~8 整数）
	var player_rolls = []
	for p in active_players:
		var bonus = _get_roll_bonus(p)
		
		print("%d bonus: %d"% [p, bonus])
		player_rolls.append({
			"peer": p,
			"roll": randi_range(1, 8) + bonus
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
	rpc("rpc_debug_msg","第%d回合： %s行动" % [current_round, IdName.players_name[current_player]])
	rpc("rpc_active_player_changed", current_player)
	process_action_start_effects.rpc_id(current_player, action_names[current_action_index])
	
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

	rpc("rpc_player_finished_action", sender_id)

	# 移动到下一个玩家
	active_player_idx += 1
	start_current_player_action()

# 行动阶段清理
func clean_up_action():
	current_phase = Phase.ACTION_CLEANUP
	rpc("rpc_debug_msg","%s行动结束" % action_names_ch[current_action_index])
	rpc("rpc_action_phase_cleaned_up")
	action_phase_ended.emit(action_names[current_action_index])
	current_action_index += 1
	# 短暂延迟，确保客户端接收到清理消息
	await get_tree().create_timer(1.0).timeout
	process_action_end_effects.rpc(action_names[current_action_index])
	start_action_phase()

# ---------- 回合结束 ----------
func end_turn():
	current_phase = Phase.TURN_END
	rpc("rpc_debug_msg","第%d回合结束" % current_round)
	#rpc("rpc_turn_ended", current_round)
	rpc("_rpc_clear_selected_facilities")
	turn_ended.emit(current_round)

	# 接口：处理回合结束效果（增减属性等）
	process_turn_end_effects.rpc(current_round)

	if current_round >= 16:
		end_game()
	else:
		current_round += 1
		current_action_index = 0
		await get_tree().create_timer(1.0).timeout
		begin_turn()

func end_game():
	current_phase = Phase.TURN_END
	rpc("rpc_debug_msg", "游戏结束")
	rpc("rpc_game_ended")
	if multiplayer.is_server():
		await get_tree().create_timer(1.0).timeout
		_temp_satisfaction_records.clear()
		rpc("_rpc_request_satisfaction_records")

# ---------- RPC 方法 ----------
@rpc("any_peer", "call_remote", "reliable")
func rpc_game_started(round_num: int):
	current_round = round_num
	Events.update_hud_hint_text.emit("")

@rpc("any_peer", "call_remote", "reliable")
func rpc_turn_started(round_num: int):
	current_round = round_num
	turn_started.emit(round_num)
	if round_label:
		round_label.text = "第 %d 回合" % round_num

@rpc("authority", "call_remote", "reliable")
func process_turn_start_effects(round: int):
	AbilityManager.on_turn_start(player_avatar, round)

@rpc("authority", "call_remote", "reliable")
func process_turn_end_effects(round: int):
	player_avatar.apply_turn_effects(current_round)
	EventManager.end_of_turn()
	AbilityManager.on_turn_end(player_avatar, round)
	turn_ended.emit(round)

@rpc("authority", "call_remote", "reliable")
func process_action_start_effects(action_name: String):
	AbilityManager.on_action_start(player_avatar, action_name)

@rpc("authority", "call_remote", "reliable")
func process_action_end_effects(action_name: String):
	player_avatar.apply_action_effects()
	AbilityManager.on_action_end(player_avatar, action_name)

#@rpc("any_peer", "call_remote", "reliable")
#func rpc_facility_selection_started():
#	# 通知 UI 显示设施选择面板
#	pass

@rpc("any_peer", "call_remote", "reliable")
func rpc_action_phase_started(action_name: String, order: Array):
	action_order = order
	active_player_idx = 0
	current_phase = Phase.PLAYER_ACTION
	action_phase_started.emit(action_name, order)
	_update_ui_for_new_phase()
	
	if phase_texture:
		match action_name:
			"morning":
				phase_texture.texture = morning_texture
			"afternoon":
				phase_texture.texture = afternoon_texture
			"evening":
				phase_texture.texture = evening_texture
			"midnight":
				phase_texture.texture = midnight_texture

	if phasebg_texture:
		match action_name:
			"morning":
				phasebg_texture.texture = morningbg_texture
			"afternoon":
				phasebg_texture.texture = afternoonbg_texture
			"evening":
				phasebg_texture.texture = eveningbg_texture
			"midnight":
				phasebg_texture.texture = midnightbg_texture

@rpc("any_peer", "call_remote", "reliable")
func rpc_active_player_changed(peer_id: int):
	active_player_changed.emit(peer_id)
	# 控制 UI：如果是自己，启用操作；否则禁用并显示等待
	var my_id = multiplayer.get_unique_id()
	enable_action_ui(my_id == peer_id)

@rpc("any_peer", "call_remote", "reliable")
func rpc_player_finished_action(peer_id: int):
	if peer_id == multiplayer.get_unique_id():
		if player_avatar and player_avatar.card_manager:
			player_avatar.card_manager.discard_all()

@rpc("any_peer", "call_remote", "reliable")
func rpc_action_phase_cleaned_up():
	# 清空所有手牌显示等
	enable_action_ui(false)

#@rpc("any_peer", "call_remote", "reliable")
#func rpc_turn_ended(round_num: int):
#	EventManager.end_of_turn()
#	turn_ended.emit(round_num)

@rpc("any_peer", "call_remote", "reliable")
func rpc_game_ended():
	phasebg_texture.hide()
	game_container.hide()
	# 显示结束界面
	pass

@rpc("authority", "call_remote", "reliable")
func _rpc_build_local_deck() -> void:
	# 调用本地玩家的 CardManager 构建牌堆
	if player_avatar and player_avatar.card_manager:
		player_avatar.card_manager.build_deck()

@rpc("authority", "call_remote", "reliable")
func _rpc_clear_selected_facilities() -> void:
	if player_avatar and player_avatar.player_data:
		player_avatar.player_data.selected_facilities.clear()

@rpc("any_peer", "call_local", "reliable")
func rpc_debug_msg(msg: String):
	Events.update_hud_hint_text.emit(msg)

@rpc("any_peer", "call_remote", "reliable")
func rpc_update_status(statuses: Dictionary) -> void:
	var sender_id = multiplayer.get_remote_sender_id()
	player_statuses[sender_id] = statuses

@rpc("any_peer", "call_remote", "reliable")
func rpc_update_ability(abiities: Dictionary) -> void:
	var sender_id = multiplayer.get_remote_sender_id()
	player_abilities[sender_id] = abiities

@rpc("authority", "call_remote", "reliable")
func _rpc_request_satisfaction_records() -> void:
	# 客户端收到后上报自己的记录数组
	if player_avatar and player_avatar.player_data:
		# 将 IdName 中的记录（Array）发送给服务器
		_rpc_send_satisfaction_record.rpc_id(1, multiplayer.get_unique_id(), IdName.satisfaction_record)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_send_satisfaction_record(peer_id: int, record: Array) -> void:
	if not multiplayer.is_server(): return
	_temp_satisfaction_records[peer_id] = record
	if _temp_satisfaction_records.size() == players.size():
		rpc("_rpc_display_game_results", _temp_satisfaction_records)

@rpc("authority", "call_remote", "reliable")
func _rpc_display_game_results(all_records: Dictionary) -> void:
	# all_records: { peer_id: [round1_score, round2_score, ...], ... }
	if not game_result_ui: return

	# 计算最终得分（最后一回合）
	var final_scores: Array = []
	for pid in all_records:
		var record: Array = all_records[pid]
		var final = 0
		if record.size() > 0:
			final = record[-1]   # 最后一个元素
		final_scores.append({
			"peer": pid,
			"score": final,
			"name": IdName.players_name[pid]
		})
	final_scores.sort_custom(func(a, b): return a["score"] > b["score"])
	game_container.hide()
	game_result_ui.show_results(final_scores, all_records)

# ---------- 辅助函数 ----------
func enable_action_ui(enabled: bool) -> void:
	if not end_button:
		return
	if enabled:
		#Events.hint_show_timed.emit("轮到你行动", 3.0)
		if draw_button:
			draw_button.disabled = false
			if not draw_button.pressed.is_connected(_on_draw_button_pressed):
				draw_button.pressed.connect(_on_draw_button_pressed)
		end_button.disabled = true
		drop_button.disabled = true
		await get_tree().create_timer(0.2).timeout
		_on_draw_button_pressed()
	else:
		#Events.hint_show_timed.emit("轮到%s行动" % IdName.players_name[action_order[active_player_idx]], 3.0)
		if draw_button:
			draw_button.disabled = true
			if draw_button.pressed.is_connected(_on_draw_button_pressed):
				draw_button.pressed.disconnect(_on_draw_button_pressed)
		end_button.disabled = true
		drop_button.disabled = true

func _on_endtrun_button_pressed() -> void:
	player_end_action.rpc_id(1)

func _on_draw_button_pressed() -> void:
	# 本地抽牌
	if player_avatar and player_avatar.card_manager:
		var draw_bonus = player_avatar.player_data.next_action_draw_bonus
		if player_avatar.player_data.abilities.get("healthy_body", -1) == 0:
			draw_bonus += 1
		if player_avatar.player_data.abilities.get("wild_transformation", -1) == 0:
			draw_bonus += 1
		player_avatar.card_manager.draw_cards(5 + draw_bonus)
		player_avatar.player_data.next_action_draw_bonus = 0
	# 抽牌按钮完成任务，禁用并断开信号
	if draw_button:
		draw_button.disabled = true
		if draw_button.pressed.is_connected(_on_draw_button_pressed):
			draw_button.pressed.disconnect(_on_draw_button_pressed)
	if end_button:
		end_button.disabled = false
	if drop_button:
		drop_button.disabled = false

func _get_roll_bonus(p: int) -> int:
	var bonus = 0
	var st = player_statuses.get(p, {})
	var ab = player_abilities.get(p, {})
	if st.get("action_roll_bonus", 0) > 0 and st.get("short_action_roll_bonus", 0) > 0:
		bonus += 3
	if ab.get("early_bird", -1) == 0 and action_names[current_action_index] == "morning":
		bonus += 3
	return bonus

func _update_ui_for_new_phase():
	# 重置 UI 状态
	pass
