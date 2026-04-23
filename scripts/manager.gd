extends Node

@onready var entrance = $Entrance
@onready var lobby = $Lobby

var enet = ENetMultiplayerPeer.new()
var peer_name_map: Dictionary = {} ## Dictionary<peer_id:int, name:String>
var my_id: int = 0
var world: Node3D

func _ready() -> void:
	if OS.has_feature("dedicated_server"):
		on_create_server_pressed()
	else:
		entrance.join_server_pressed.connect(on_join_server_pressed)
		entrance.create_server_pressed.connect(on_create_server_pressed)
		entrance.cancel_join_pressed.connect(on_cancel_join_pressed)
		entrance.update_status_label("")
		lobby.start_game.connect(on_lobby_start_game)
		lobby.leave_lobby.connect(on_lobby_leave)

func on_cancel_join_pressed() -> void:
	enet.close()
	entrance.update_status_label("")
	entrance.enable_join_btn()
	entrance.cancel_btn.hide()
	multiplayer.connected_to_server.disconnect(on_connected_to_server)
	multiplayer.connection_failed.disconnect(on_connection_failed)
	multiplayer.server_disconnected.disconnect(on_server_disconnected)
	multiplayer.peer_connected.disconnect(on_peer_connected)
	multiplayer.peer_disconnected.disconnect(on_peer_disconnected)

func on_join_server_pressed() -> void:
	print("Creating client")
	var err = enet.create_client(Global.SERVER_ADDRESS, Global.PORT)
	if err != OK:
		print("Failed to create client")
		entrance.update_status_label("Connection failed")
		return
	entrance.update_status_label("Connecting...")
	
	if not multiplayer.connected_to_server.is_connected(on_connected_to_server):
		multiplayer.connected_to_server.connect(on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(on_connection_failed):
		multiplayer.connection_failed.connect(on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(on_server_disconnected):
		multiplayer.server_disconnected.connect(on_server_disconnected)
	if not multiplayer.peer_connected.is_connected(on_peer_connected):
		multiplayer.peer_connected.connect(on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(on_peer_disconnected):
		multiplayer.peer_disconnected.connect(on_peer_disconnected)
	multiplayer.multiplayer_peer = enet
	my_id = enet.get_unique_id()

func on_create_server_pressed() -> void:
	print("Creating server")
	var err = enet.create_server(Global.PORT, 4)
	if err:
		print("Failed to create server")
		return

	multiplayer.peer_connected.connect(on_peer_connected_to_server)
	multiplayer.peer_disconnected.connect(on_peer_disconnected_to_server)
	multiplayer.multiplayer_peer = enet
	my_id = enet.get_unique_id()
	
	# enter lobby
	entrance.hide()
	lobby.setup(my_id)
	lobby.show()
	
func on_lobby_start_game(player1_id:int, player2_id:int) -> void:
	lobby.hide()
	
func on_lobby_leave() -> void:
	if multiplayer.is_server():
		enet.close()
		entrance.show()
		lobby.hide()
	else:
		enet.close()
		entrance.update_status_label("")
		entrance.enable_join_btn()
		entrance.cancel_btn.hide()
		entrance.show()
		lobby.hide()

@rpc("call_local")
func sync_peer_name_map(map: Dictionary) -> void:
	world.synced_peer_name_map = map

@rpc("any_peer")
func send_display_name(display_name: String) -> void:
	if not multiplayer.is_server():
		return
	
	var id = multiplayer.get_remote_sender_id()
	peer_name_map[id] = display_name
	
	# add player to lobby
	lobby.add_player(id, display_name)

@rpc("call_local")
func create_world(player1: int, player2: int) -> void:
	print("[%s] Create world called" % multiplayer.get_unique_id())
	entrance.hide()
	lobby.hide()
	var world_scene = load("res://Scenes/World/World.tscn")
	world = world_scene.instantiate()
	world.player_1_id = player1
	world.player_2_id = player2
	world.game_over.connect(on_game_over)
	if my_id == player1:
		world.player = world.PLAYER.ONE
	elif my_id == player2:
		world.player = world.PLAYER.TWO
	else:
		world.player = world.PLAYER.SERVER
	add_child(world)

func on_game_over() -> void:
	if multiplayer.is_server():
		for peer in multiplayer.get_peers():
			print("[1] Disconnecting peer %d" % peer)
			enet.disconnect_peer(peer)
	else:
		entrance.update_status_label("")
		entrance.enable_join_btn()
		entrance.cancel_btn.hide()
		entrance.show()
	world.queue_free()

func on_peer_connected_to_server(id: int) -> void:
	print("[1] peer '%s' connected" % id)

func on_peer_disconnected_to_server(id: int) -> void:
	print("[1] peer '%s' disconnected" % id)
	var peers = multiplayer.get_peers()
	peer_name_map.erase(id)
	lobby.remove_player(id)

func on_peer_connected(id: int) -> void:
	print("[%s] peer '%s' connected" % [my_id , id])

func on_peer_disconnected(id: int) -> void:
	print("[%s] peer '%s' disconnected" % [my_id, id])
	
func on_connected_to_server() -> void:
	print("[%s] on_connected_to_server called" % my_id)
	entrance.update_status_label("Connected to server. Waiting for other player...")
	send_display_name.rpc(entrance.name_input.text)
	entrance.hide()
	lobby.setup(my_id)
	lobby.show()
	
func on_connection_failed() -> void:
	print("[%s] on_connection_failed called" % my_id)
	entrance.enable_join_btn()
	entrance.cancel_btn.hide()
	entrance.update_status_label("Failed to connect to server.")
	
func on_server_disconnected() -> void:
	print("[%s] on_server_disconnected called" % my_id)
	entrance.update_status_label("")
	entrance.enable_join_btn()
	entrance.cancel_btn.hide()
	entrance.show()
	lobby.hide()
	on_cancel_join_pressed()
