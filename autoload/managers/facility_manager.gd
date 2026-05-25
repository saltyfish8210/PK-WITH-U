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

func _ready() -> void:
	Bus.selection_confirmed.connect(_on_facility_selection_confirmed)

func start_selection() -> void:
	if not multiplayer.is_server():
		return
	_pending_choices.clear()
	rpc("_show_facility_ui")

func submit_choices(facility_ids: Array[String]) -> void:
	var peer_id = multiplayer.get_unique_id()
	_request_choices.rpc_id(1, peer_id, facility_ids)

func broadcast_choices() -> void:
	if not multiplayer.is_server():
		return
	rpc("_receive_all_choices", _pending_choices)

static func get_cards_for_player(avatar: Avatar) -> Array[String]:
	var ids: Array[String] = []
	if not avatar:
		return ids

	for facility_id in avatar.selected_facilities:
		print("%s 选择 %s"% [avatar.player_name, facility_id])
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

@rpc("authority", "call_remote", "reliable")
func _show_facility_ui() -> void:
	var options: Array[Dictionary] = []
	for facility_id in FACILITY_IDS:
		options.append({
			"id": facility_id,
			"title": FACILITY_NAMES.get(facility_id, facility_id)
		})
	Bus.show_selection_ui.emit("facility", "选择设施", options, MAX_FACILITY_SELECTION)

@rpc("any_peer", "call_remote", "reliable")
func _request_choices(peer_id: int, facility_ids: Array[String]) -> void:
	if not multiplayer.is_server():
		return
	_pending_choices[peer_id] = facility_ids
	var total_players = multiplayer.get_peers().size()
	if _pending_choices.size() == total_players:
		all_players_selected.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_all_choices(all_choices: Dictionary) -> void:
	if multiplayer.is_server():
		return
	var my_id = multiplayer.get_unique_id()
	if all_choices.has(my_id):
		var avatar = get_tree().get_first_node_in_group("local_avatar") as Avatar
		if avatar and avatar:
			avatar.selected_facilities = all_choices[my_id].duplicate()

func _on_facility_selection_confirmed(source: String, selected_ids: Array) -> void:
	if source != "facility":
		return
	submit_choices(selected_ids)

static func _repeat(item: String, times: int) -> Array[String]:
	var arr: Array[String] = []
	arr.resize(times)
	arr.fill(item)
	return arr
