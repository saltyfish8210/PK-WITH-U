extends Control

signal start_game()
signal leave_lobby()

@export var player_slots: Array[Control] = []
@export var prepare_button: Button
@export var leave_button: Button
@export var countdown_timer: Timer
@export var log_text: RichTextLabel

var my_id: int
var player_names: Dictionary = {}
var player_ready: Dictionary = {}
var player_order: Array = []
var is_ready: bool = false
var countdown_seconds_left: int = 0
var countdown_active: bool = false

func _ready() -> void:
	hide()

func _on_prepare_button_pressed() -> void:
	is_ready = not is_ready
	prepare_button.text = "CANCEL" if is_ready else "PREPARE"
	request_toggle_ready.rpc_id(1, is_ready)

func _on_leave_button_pressed() -> void:
	leave_lobby.emit()

func _on_countdown_timer_timeout() -> void:
	if not multiplayer.is_server():
		return
	var ready_ids: Array[int] = []
	for peer_id in player_order:
		if player_ready.get(peer_id, false):
			ready_ids.append(peer_id)
	if ready_ids.size() >= 2:
		start_game.emit()
	else:
		cancel_countdown.rpc()

func setup(peer_id: int) -> void:
	my_id = peer_id
	player_names.clear()
	player_ready.clear()
	player_order.clear()
	is_ready = false
	prepare_button.disabled = (my_id == 1)
	prepare_button.text = "PREPARE"
	log_text.clear()
	_update_slots()
	show()

func add_player(peer_id: int, player_name: String) -> void:
	if multiplayer.is_server() and peer_id != 1:
		# sync existed players at first
		for pid in player_order:
			player_joined.rpc_id(peer_id, pid, player_names[pid])
			if player_ready.get(pid, false):
				player_ready_changed.rpc_id(peer_id, pid, true)
		player_joined.rpc(peer_id, player_name)

func remove_player(peer_id: int) -> void:
	if multiplayer.is_server():
		player_names.erase(peer_id)
		player_ready.erase(peer_id)
		player_order.erase(peer_id)
		player_left.rpc(peer_id)
		_check_all_ready()

@rpc("authority", "call_local", "reliable")
func player_joined(peer_id: int, player_name: String) -> void:
	if not player_names.has(peer_id):
		player_names[peer_id] = player_name
		player_ready[peer_id] = false
		player_order.append(peer_id)
		_update_slots()
		_add_log("%s 加入了游戏" % player_name, Color.BLACK)

@rpc("authority", "call_local", "reliable")
func player_left(peer_id: int) -> void:
	var player_name = player_names.get(peer_id, "玩家 %d" % peer_id)
	player_names.erase(peer_id)
	player_ready.erase(peer_id)
	player_order.erase(peer_id)
	_update_slots()
	_add_log("%s 离开了游戏" % player_name, Color.BLACK)

@rpc("any_peer", "call_remote", "reliable")
func request_toggle_ready(ready_state: bool) -> void:
	var peer_id = multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and player_ready.has(peer_id):
		player_ready[peer_id] = ready_state
		player_ready_changed.rpc(peer_id, ready_state)
		_check_all_ready()

@rpc("authority", "call_local", "reliable")
func player_ready_changed(peer_id: int, ready_state: bool) -> void:
	if player_ready.has(peer_id):
		player_ready[peer_id] = ready_state
	var player_name = player_names.get(peer_id, "玩家 %d" % peer_id)
	_add_log("%s %s" % [player_name, "准备" if ready_state else "取消准备"], Color.BLACK)
	_update_slots()

@rpc("authority", "call_local", "reliable")
func start_countdown(seconds: int) -> void:
	countdown_timer.start(seconds)
	countdown_active = true
	countdown_seconds_left = seconds
	_add_log("游戏准备就绪（%d秒）" % seconds, Color.DARK_BLUE)
	if multiplayer.is_server():
		_start_countdown_loop.rpc(seconds)

@rpc("authority", "call_local", "reliable")
func cancel_countdown() -> void:
	countdown_timer.stop()
	if countdown_active:
		countdown_active = false
		_add_log("游戏准备取消", Color.RED)

@rpc("authority", "call_local", "reliable")
func _start_countdown_loop(initial_seconds: int) -> void:
	var remaining = initial_seconds
	while countdown_active and remaining > 0:
		await get_tree().create_timer(1.0).timeout
		if not countdown_active:
			break
		remaining -= 1
		if remaining > 0:
			_add_log("游戏准备就绪（%d秒）" % remaining, Color.DARK_BLUE)

func _add_log(text: String, color: Color = Color.BLACK) -> void:
	log_text.append_text("[color=#%s]%s[/color]\n" % [color.to_html(false), text])
	log_text.scroll_to_line(log_text.get_line_count() - 1)

func _check_all_ready() -> void:
	if player_names.size() < 2:
		cancel_countdown.rpc()
		return
	for peer_id in player_names:
		if not player_ready.get(peer_id, false):
			cancel_countdown.rpc()
			return
	start_countdown.rpc(10)

func _update_slots() -> void:
	for i in range(4):
		var slot = player_slots[i]
		var name_label = slot.get_node("PlayerName")
		var status_icon = slot.get_node("StatusBox/StatusIcon")
		if i < player_order.size():
			var peer_id = player_order[i]
			name_label.text = player_names.get(peer_id, "")
			status_icon.visible = player_ready.get(peer_id, false)
		else:
			name_label.text = "等待玩家"
			status_icon.visible = false
