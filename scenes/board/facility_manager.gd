extends Node

const MAX_FACILITY_SELECTION: int = 3

const FACILITY_IDS: Array[String] = ["library", "teaching_building", "canteen", "dormitory", "playground", "baijiang", "weiming"]

const FOUR_FACILITY_IDS: Array[String] = ["canteen", "baijiang", "dormitory", "weiming"]

const SIX_FACILITY_IDS: Array[String] = ["teaching_building", "playground", "library"]

const FACILITY_NAMES = {
	"library": "图书馆",
	"canteen": "食堂",
	"dormitory": "宿舍",
	"teaching_building": "教学楼",
	"playground": "五四",
	"baijiang": "百讲",
	"weiming": "未名湖"
}

var _pending_choices: Dictionary = {}

signal all_players_selected()
signal show_ui_request()


# ---------- 公开方法 ----------

## 服务器调用，开始下回合选择
func start_selection() -> void:
	if not multiplayer.is_server():
		return
	_pending_choices.clear()
	rpc("_show_facility_ui")


## 客户端提交选择
func submit_choices(facility_ids: Array[String]) -> void:
	var peer_id = multiplayer.get_unique_id()
	_request_choices.rpc_id(1, peer_id, facility_ids)


## 广播选择结果（由 TurnManager 调用）
func broadcast_choices() -> void:
	if not multiplayer.is_server():
		return
	rpc("_receive_all_choices", _pending_choices)


## 根据 avatar 获得卡牌（静态工具，不变）
static func get_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	if not avatar or not avatar.player_data:
		return ids

	for facility_id in avatar.player_data.selected_facilities:
		print("%s 选择 %s"% [avatar.player_data.player_name, facility_id])
		var pool: Array[String] = []
		match facility_id:
			"library":
				pool.append_array(_repeat("study_alone", 4))
				pool.append_array(_repeat("study_together", 8))
				pool.append_array(_repeat("crowding", 8))
				pool.append_array(_repeat("meditation", 2))
			"teaching_building":
				pool.append_array(_repeat("study_alone", 12))
				pool.append_array(_repeat("study_together", 4))
				pool.append_array(_repeat("crowding", 4))
				pool.append_array(_repeat("meditation", 2))
			"canteen":
				pool.append_array(_repeat("simple_meal", 6))
				pool.append_array(_repeat("good_meal", 2))
				pool.append_array(_repeat("crowding", 12))
			"dormitory":
				pool.append_array(_repeat("stay_up", 1))
				pool.append_array(_repeat("early_sleep", 1))
				pool.append_array(_repeat("order_takeout", 2))
				pool.append_array(_repeat("study_alone", 1))
				pool.append_array(_repeat("meditation", 1))
				pool.append_array(_repeat("chat", 4))
			"playground":
				pool.append_array(_repeat("running", 2))
				pool.append_array(_repeat("running_together", 4))
				pool.append_array(_repeat("walk", 4))
			"baijiang":
				pool.append_array(_repeat("lecture", 1))
				pool.append_array(_repeat("movie", 1))
				pool.append_array(_repeat("crowding", 18))
			"weiming":
				pool.append_array(_repeat("dive", 2))
				pool.append_array(_repeat("walk", 8))
				pool.append_array(_repeat("meditation", 2))
			# 其他设施...
			_:
				continue
		if facility_id in SIX_FACILITY_IDS: 
			if pool.size() > 6:
				pool.shuffle()
				pool = pool.slice(0, 6)
		elif facility_id in FOUR_FACILITY_IDS:
			if pool.size() > 4:
				pool.shuffle()
				pool = pool.slice(0, 4)
		ids.append_array(pool)
		pool.clear()

	ids.shuffle()
	return ids


# ---------- RPC ----------

@rpc("authority", "call_remote", "reliable")
func _show_facility_ui() -> void:
	show_ui_request.emit()


@rpc("any_peer", "call_remote", "reliable")
func _request_choices(peer_id: int, facility_ids: Array[String]) -> void:
	if not multiplayer.is_server():
		return
	_pending_choices[peer_id] = facility_ids
	var total_players = multiplayer.get_peers().size()
	if _pending_choices.size() == total_players:
		all_players_selected.emit()


## 客户端接收全量选择，更新自己的 PlayerData
@rpc("authority", "call_remote", "reliable")
func _receive_all_choices(all_choices: Dictionary) -> void:
	if multiplayer.is_server():
		return
	Events.update_hud_hint_text.emit("")
	var my_id = multiplayer.get_unique_id()
	if all_choices.has(my_id):
		# 更新 PlayerData
		var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
		if avatar and avatar.player_data:
			avatar.player_data.selected_facilities = all_choices[my_id].duplicate()
			# 可选：发出信号以确保 CardManager 后续读取最新值


# ---------- 内部工具 ----------

static func _repeat(item: String, times: int) -> Array[String]:
	var arr: Array[String] = []
	arr.resize(times)
	arr.fill(item)
	return arr
