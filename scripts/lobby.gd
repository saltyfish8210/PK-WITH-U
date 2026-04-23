extends Control

signal start_game(player1_id: int, player2_id: int)
signal leave_lobby

@onready var player_slots = %PlayerSlotsContainer.get_children()
@onready var prepare_button = %PrepareButton
@onready var leave_button = %LeaveButton
@onready var timer = $Timer
@onready var log_rtl: RichTextLabel = %LogRichTextLabel

var my_id: int
var player_names: Dictionary = {} ## Dictionary<peer_id:int, name:String>
var player_ready: Dictionary = {} ## Dictionary<peer_id:int, ready:bool>
var player_order: Array = [] ## Array<peer_id:int>
var is_ready: bool = false

var countdown_seconds_left: int = 0
var countdown_active: bool = false

func _ready() -> void:
	prepare_button.pressed.connect(_on_prepare_button_pressed)
	leave_button.pressed.connect(_on_leave_button_pressed)
	timer.timeout.connect(_on_timer_timeout)
	hide()
	
func setup(peer_id: int) -> void:
	my_id = peer_id
	player_names.clear()
	player_ready.clear()
	player_order.clear()
	is_ready = false
	prepare_button.text = "PREPARE"
	log_rtl.clear()
	_update_slots()
	show()
	
func add_player(peer_id: int, pname: String) -> void:
	if not multiplayer.is_server() or peer_id == 1:
		return
	player_names[peer_id] = pname
	player_ready[peer_id] = false
	player_order.append(peer_id)
	player_joined.rpc(peer_id, pname)
	# sync players info to new player
	for pid in player_names:
		if pid != peer_id:
			player_joined.rpc_id(peer_id, pid, player_names[pid])
			if player_ready.get(pid, false):
				player_ready_changed.rpc_id(peer_id, pid, true)

func remove_player(peer_id: int):
	if not multiplayer.is_server():
		return
	player_names.erase(peer_id)
	player_ready.erase(peer_id)
	player_order.erase(peer_id)
	player_left.rpc(peer_id)
	_check_all_ready()

@rpc("call_local")
func player_joined(peer_id: int, pname: String) -> void:
	if not player_names.has(peer_id):
		player_names[peer_id] = pname
		player_ready[peer_id] = false
		player_order.append(peer_id)
	_update_slots()
	_add_log("%s 加入了游戏" % pname, Color.BLACK)

@rpc("call_local")
func player_left(peer_id: int) -> void:
	var pname = player_names.get(peer_id, "玩家 %d" % peer_id)
	player_names.erase(peer_id)
	player_ready.erase(peer_id)
	player_order.erase(peer_id)
	_update_slots()
	_add_log("%s 离开了游戏" % pname, Color.BLACK)

@rpc("any_peer")
func request_toggle_ready(ready_state: bool) -> void:
	var id = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server():
		return
	if not player_names.has(id):
		return
	player_ready[id] = ready_state
	player_ready_changed.rpc(id, ready_state)
	_check_all_ready()

@rpc("call_local")
func player_ready_changed(peer_id: int, ready_state: bool):
	if player_names.has(peer_id):
		player_ready[peer_id] = ready_state
	var pname = player_names[peer_id]
	if ready_state:
		_add_log("%s 准备" % pname, Color.BLACK)
	else:
		_add_log("%s 取消准备" % pname, Color.BLACK)
	_update_slots()
	
@rpc("call_local")
func start_countdown(seconds: int):
	timer.start(seconds)
	countdown_active = true
	countdown_seconds_left = seconds
	_add_log("游戏准备就绪（%d秒）" % seconds, Color.DARK_BLUE)
	if multiplayer.is_server():
		_start_countdown_loop.rpc(seconds)

@rpc("call_local")
func cancel_countdown():
	timer.stop()
	if	countdown_active:
		countdown_active = false
		_add_log("游戏准备取消", Color.RED)
	
@rpc("call_local", "reliable")
func _start_countdown_loop(initial_seconds: int) -> void:
	var remaining = initial_seconds
	while countdown_active and remaining > 0:
		await get_tree().create_timer(1.0).timeout
		if not countdown_active:
			break
		remaining -= 1
		if remaining > 0:
			_add_log("游戏准备就绪（%d秒）" % remaining, Color.DARK_BLUE)

func _update_slots() -> void:
	for i in range(4):
		var slot = player_slots[i]
		var name_label = slot.get_node("PlayerName")
		var status_icon = slot.get_node("StatusBox").get_node("StatusIcon")
		if i < player_order.size():
			var pid = player_order[i]
			name_label.text = player_names.get(pid, "")
			if player_ready.get(pid, false):
				status_icon.visible = true
			else:
				status_icon.visible = false
		else:
			name_label.text = "等待玩家"
			status_icon.visible = false

func _add_log(text: String, color: Color = Color.WHITE) -> void:
	var bbcode = "[color=#%s]%s[/color]" % [color.to_html(false), text]
	log_rtl.append_text(bbcode + "\n")
	log_rtl.scroll_to_line(log_rtl.get_line_count() - 1)
	
func _check_all_ready() -> void:
	if player_names.size() < 2:
		cancel_countdown.rpc()
		return
	for pid in player_names:
		if not player_ready.get(pid, false):
			cancel_countdown.rpc()
			return
	start_countdown.rpc(10)

func _on_prepare_button_pressed() -> void:
	if my_id == 1:
		return
	is_ready = not is_ready
	if is_ready:
		prepare_button.text = "CANCEL"
	else:
		prepare_button.text = "PREPARE"
	request_toggle_ready.rpc_id(1, is_ready)

func _on_leave_button_pressed() -> void:
	leave_lobby.emit()

func _on_timer_timeout() -> void:
	if not multiplayer.is_server():
		return
	var ready_ids = []
	for pid in player_order:
		if player_ready.get(pid, false):
			ready_ids.append(pid)
	if ready_ids.size() >= 2:
		start_game.emit(ready_ids[0], ready_ids[1])
	else:
		cancel_countdown.rpc()
