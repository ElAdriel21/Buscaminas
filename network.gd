extends Node

signal connection_changed(message: String, connected: bool)
signal lobby_changed(state: int, open_rooms: int, message: String)
signal board_changed(state: Dictionary)

const Game = preload("res://game.gd")
const PORT := 8910
const LOCAL_URL := "ws://127.0.0.1:8910"
enum Lobby { HOME, WAITING }

var _waiting: Array[int] = []
var _games := {}
var _next_revision := 0


func _ready() -> void:
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_disconnected.bind("No se pudo conectar al servidor."))
	multiplayer.server_disconnected.connect(_disconnected.bind("Se perdió la conexión."))
	multiplayer.peer_connected.connect(_peer_joined)
	multiplayer.peer_disconnected.connect(_peer_left)
	if "--server" in OS.get_cmdline_user_args():
		multiplayer.server_relay = false
		var peer := WebSocketMultiplayerPeer.new()
		var error := peer.create_server(PORT, "127.0.0.1")
		if error != OK:
			push_error("No se pudo abrir el puerto TCP %d: %s" % [PORT, error_string(error)])
			get_tree().quit(1)
			return
		multiplayer.multiplayer_peer = peer
		print("Buscaminas 1v1 — servidor WebSocket en %s" % LOCAL_URL)


func connect_to_server(address: String) -> void:
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_client(address)
	if error != OK:
		_disconnected("No se pudo iniciar la conexión.")
		return
	multiplayer.multiplayer_peer = peer


func _connected() -> void:
	connection_changed.emit("Conectado", true)


func _disconnected(message: String) -> void:
	multiplayer.multiplayer_peer = null
	connection_changed.emit(message, false)


func _peer_joined(player: int) -> void:
	if multiplayer.is_server():
		_send_lobby(player)


func _peer_left(player: int) -> void:
	if not multiplayer.is_server():
		return
	_broadcast_lobby(_leave(player))


func _leave(player: int) -> int:
	_waiting.erase(player)
	if not _games.has(player):
		return 0
	var game: Game = _games[player]
	var other := game.opponent(player)
	_games.erase(player)
	_games.erase(other)
	var message := "Tu rival salió de la partida."
	if game.result.is_empty():
		message = "Tu rival abandonó. Ganaste por abandono."
	_send_lobby(other, message)
	return other


func _send_lobby(player: int, message := "") -> void:
	if not multiplayer.get_peers().has(player):
		return
	var peer := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	var socket := peer.get_peer(player)
	if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var state := Lobby.WAITING if _waiting.has(player) else Lobby.HOME
	_receive_lobby.rpc_id(player, state, _waiting.size(), message)


func _broadcast_lobby(skip := 0) -> void:
	for player in multiplayer.get_peers():
		if player != skip and not _games.has(player):
			_send_lobby(player)


func _send_board(game: Game) -> void:
	var state := game.snapshot()
	for player in game.players:
		_receive_board.rpc_id(player, state)


@rpc("any_peer", "call_remote", "reliable")
func request_room(create: bool) -> void:
	if not multiplayer.is_server():
		return
	var player := multiplayer.get_remote_sender_id()
	if _games.has(player) or _waiting.has(player):
		return
	if create:
		_waiting.append(player)
	elif _waiting.is_empty():
		_send_lobby(player, "No hay partidas abiertas. Creá una para empezar.")
		return
	else:
		var host: int = _waiting.pop_front()
		var game := Game.new()
		game.players.append(host)
		_next_revision += 1
		game.start(player, _next_revision)
		_games[host] = game
		_games[player] = game
		_send_board(game)
	_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func request_leave() -> void:
	if not multiplayer.is_server():
		return
	_broadcast_lobby(_leave(multiplayer.get_remote_sender_id()))


@rpc("any_peer", "call_remote", "reliable")
func request_move(revision: int, cell: int, flag: bool) -> void:
	if not multiplayer.is_server():
		return
	var player := multiplayer.get_remote_sender_id()
	if not _games.has(player):
		return
	var game: Game = _games[player]
	if game.move(player, revision, cell, flag):
		if not flag:
			_next_revision += 1
			game.revision = _next_revision
		_send_board(game)


@rpc("authority", "call_remote", "reliable")
func _receive_lobby(state: int, open_rooms: int, message: String) -> void:
	lobby_changed.emit(state, open_rooms, message)


@rpc("authority", "call_remote", "reliable")
func _receive_board(state: Dictionary) -> void:
	board_changed.emit(state)



