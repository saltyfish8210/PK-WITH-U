extends Node

enum UIState { ENTRANCE, LOBBY, BOARD, BACKEND }

@export var entrance: Control
@export var lobby: Control
@export var loading: ColorRect

var enet = ENetMultiplayerPeer.new()
var my_id: int = 0
var game_board: Control
var state: UIState

func _ready() -> void:
	_apply_window_scaling()
	if loading:
		loading.hide()
	if OS.has_feature("dedicated_server"):
		_on_entrance_create_server()
	else:
		entrance.update_status_label("")
		state = UIState.ENTRANCE

func _apply_window_scaling() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(1280, 720)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

func _on_entrance_cancel_join() -> void:
	if state != UIState.ENTRANCE:
		return
	print("Cancelling joining")
	enet.close()
	_mtp_client_disconnect_signals()
	entrance.update_status_label("")
	entrance.enable_join_button()
	entrance.cancel_button.hide()

func _on_entrance_join_server() -> void:
	if state != UIState.ENTRANCE:
		return
	print("Creating client")
	var err = enet.create_client(Global.SERVER_ADDRESS, Global.PORT)
	if err != OK:
		print("Failed to create client")
		entrance.update_status_label("Connection failed")
		return
	entrance.update_status_label("Connecting...")
	_mtp_client_connect_signals()
	multiplayer.multiplayer_peer = enet
	my_id = enet.get_unique_id()

func _on_entrance_create_server() -> void:
	if state != UIState.ENTRANCE:
		return
	print("Creating server")
	var err = enet.create_server(Global.PORT, 4)
	if err != OK:
		print("Failed to create server")
		return
	_mtp_server_connect_signals()
	multiplayer.multiplayer_peer = enet
	my_id = enet.get_unique_id()
	entrance.hide()
	lobby.setup(my_id)
	state = UIState.LOBBY

func _on_lobby_start_game() -> void:
	if state != UIState.LOBBY:
		return
	create_game_world.rpc()

func _on_lobby_leave_lobby() -> void:
	if state != UIState.LOBBY:
		return
	enet.close()
	if multiplayer.is_server():
		_mtp_server_disconnect_signals()
	else:
		_mtp_client_disconnect_signals()
	entrance.update_status_label("")
	entrance.enable_join_button()
	entrance.cancel_button.hide()
	lobby.hide()
	entrance.show()
	state = UIState.ENTRANCE

# TODO
# func _on_world_game_over() -> void:
	# if multiplayer.is_server():
		# for peer in multiplayer.get_peers():
			# enet.disconnect_peer(peer)
	# else:
		# entrance.update_status_label("")
		# entrance.enable_join_button()
		# entrance.cancel_button.hide()
	# world.queue_free()
	# entrance.show()
	# state = UIState.ENTRANCE

@rpc("any_peer", "call_remote", "reliable")
func send_display_name(display_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id = multiplayer.get_remote_sender_id()
	lobby.add_player(id, display_name)

@rpc("authority", "call_local", "reliable")
func create_game_world() -> void:
	_apply_window_scaling()
	entrance.hide()
	lobby.hide()
	if multiplayer.is_server() and OS.has_feature("dedicated_server"):
		loading.show()
		var board_scene = load("res://scenes/board/board.tscn")
		game_board = board_scene.instantiate()
		add_child(game_board)
		game_board.hide()
		
		# TODO
		# switch to backend
		# create turn manager (child of world)
		# create card functionality manager (child of world)
		state = UIState.BACKEND
		
	else:
		loading.show()
		var board_scene = load("res://scenes/board/board.tscn")
		game_board = board_scene.instantiate()
		# game_world.player_a/b/c/d_id = ...3
		# game_world.player_role = enum {PLAYER.A/B/C/D}
		add_child(game_board)
		state = UIState.BOARD
		await get_tree().create_timer(1.2).timeout
		if not multiplayer.is_server():
			loading.hide()

#region Multiplayer Signals
func _mtp_server_connect_signals() -> void:
	_mtp_server_disconnect_signals() # clear cache
	multiplayer.peer_connected.connect(_on_server_peer_connected)
	multiplayer.peer_disconnected.connect(_on_server_peer_disconnected)
	
func _mtp_server_disconnect_signals() -> void:
	if multiplayer.peer_connected.is_connected(_on_server_peer_connected):
		multiplayer.peer_connected.disconnect(_on_server_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_server_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_server_peer_disconnected)

func _mtp_client_connect_signals() -> void:
	_mtp_client_disconnect_signals() # clear cache
	multiplayer.connected_to_server.connect(_on_client_self_connected)
	multiplayer.connection_failed.connect(_on_client_self_connection_failed)
	multiplayer.server_disconnected.connect(_on_client_self_disconnected)
	multiplayer.peer_connected.connect(_on_client_peer_connected)
	multiplayer.peer_disconnected.connect(_on_client_peer_disconnected)
	
func _mtp_client_disconnect_signals() -> void:
	if multiplayer.connected_to_server.is_connected(_on_client_self_connected):
		multiplayer.connected_to_server.disconnect(_on_client_self_connected)
	if multiplayer.connection_failed.is_connected(_on_client_self_connection_failed):
		multiplayer.connection_failed.disconnect(_on_client_self_connection_failed)
	if multiplayer.server_disconnected.is_connected(_on_client_self_disconnected):
		multiplayer.server_disconnected.disconnect(_on_client_self_disconnected)
	if multiplayer.peer_connected.is_connected(_on_client_peer_connected):
		multiplayer.peer_connected.disconnect(_on_client_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_client_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_client_peer_disconnected)

func _on_server_peer_connected(id: int) -> void:
	print("[Server] Client connected: %d" % id)

func _on_server_peer_disconnected(id: int) -> void:
	print("[Server] Client disconnected: %d" % id)
	lobby.remove_player(id)

func _on_client_self_connected() -> void:
	_apply_window_scaling()
	print("[%s] Connected to server" % my_id)
	entrance.update_status_label("Connected to server. Waiting for other player...")
	send_display_name.rpc(entrance.name_input.text)
	entrance.hide()
	lobby.setup(my_id)
	state = UIState.LOBBY

func _on_client_self_connection_failed() -> void:
	print("[%s] Connection failed" % my_id)
	entrance.update_status_label("Failed to connect to server.")
	entrance.enable_join_button()
	entrance.cancel_button.hide()

func _on_client_self_disconnected() -> void:
	print("[%s] Disconnected from server" % my_id)
	entrance.update_status_label("")
	entrance.enable_join_button()
	entrance.cancel_button.hide()
	_on_entrance_cancel_join()
	lobby.hide()
	entrance.show()
	state = UIState.ENTRANCE

func _on_client_peer_connected(id: int) -> void:
	print("[%s] Another client joined: %d" % [my_id, id])

func _on_client_peer_disconnected(id: int) -> void:
	print("[%s] Another client left: %d" % [my_id, id])
#endregion
