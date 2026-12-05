extends Control

const Game = preload("res://game.gd")
const INK := Color("#e8f2f8")
const MUTED := Color("#9db4c5")
const MINT := Color("#74eed0")
const NUMBERS := ["#9dcaff", "#7ce4bd", "#ffa58b", "#d1b6ff", "#ffd181", "#72dedf", "#e8f2f8", "#ff9ed3"]

var _stack: VBoxContainer
var _address: LineEdit
var _status: Label
var _detail: Label
var _connect_panel: VBoxContainer
var _connect_button: Button
var _lobby_panel: VBoxContainer
var _waiting_panel: VBoxContainer
var _game_panel: VBoxContainer
var _flag_button: Button
var _cells: Array[Button] = []
var _state := {}
var _my_turn := false


func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args():
		return
	_build()
	Network.connection_changed.connect(_connection_changed)
	Network.lobby_changed.connect(_show_lobby)
	Network.board_changed.connect(_show_board)
	_connection_changed("Conectate al servidor", false)


func _build() -> void:
	var background := ColorRect.new()
	background.color = Color("#101924")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style("#172636", 24, 20))
	center.add_child(panel)
	_stack = _column(panel, 12)
	_stack.custom_minimum_size.x = 470
	_label(_stack, "BUSCAMINAS  /  1V1", 15, MINT)
	_status = _label(_stack, "", 34)
	_detail = _label(_stack, "", 15, MUTED)
	_detail.custom_minimum_size.x = 440
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_connect_panel = _column(_stack)
	_label(_connect_panel, "Dirección del servidor", 14, MUTED)
	_address = LineEdit.new()
	_address.text = ProjectSettings.get_setting("buscaminas/connection/server_url", Network.LOCAL_URL)
	_address.placeholder_text = "wss://juego.tudominio.com"
	_address.custom_minimum_size.y = 42
	_address.text_submitted.connect(func(_value: String) -> void: _connect())
	_connect_panel.add_child(_address)
	_connect_button = _button(_connect_panel, "Conectar", _connect, true)

	_lobby_panel = _column(_stack)
	_button(_lobby_panel, "Crear partida", func() -> void: Network.request_room.rpc_id(1, true), true)
	_button(_lobby_panel, "Unirse a una partida", func() -> void: Network.request_room.rpc_id(1, false))

	_waiting_panel = _column(_stack)
	_button(_waiting_panel, "Cancelar espera", _leave)

	_game_panel = _column(_stack)
	var grid := GridContainer.new()
	grid.columns = Game.SIZE
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_game_panel.add_child(grid)
	for cell in range(Game.CELLS):
		var button := _button(grid, "", _cell_clicked.bind(cell))
		button.custom_minimum_size = Vector2(47, 43)
		button.gui_input.connect(_cell_input.bind(cell))
		_cells.append(button)
	_flag_button = _button(_game_panel, "Modo bandera", _toggle_flag_mode)
	_flag_button.toggle_mode = true
	_button(_game_panel, "Volver al lobby", _leave)


func _connection_changed(message: String, connected: bool) -> void:
	if connected:
		# The server's lobby snapshot can arrive just before this signal.
		return
	_status.text = message
	_detail.text = "Dos jugadores comparten el tablero y se alternan para revelar casillas."
	_connect_button.disabled = false
	_show_panel(_connect_panel)


func _connect() -> void:
	var address := _address.text.strip_edges()
	if _connect_button.disabled:
		return
	if not address.begins_with("ws://") and not address.begins_with("wss://"):
		_status.text = "Revisá la dirección"
		_detail.text = "Ingresá una dirección que empiece con ws:// o wss://."
		return
	_connect_button.disabled = true
	_status.text = "Conectando…"
	Network.connect_to_server(address)


func _show_lobby(state: int, open_rooms: int, message: String) -> void:
	_state = {}
	_my_turn = false
	if state == Network.Lobby.WAITING:
		_status.text = "Esperando rival…"
		_detail.text = "Tu partida está abierta. Se sorteará el primer turno cuando alguien se una."
		_show_panel(_waiting_panel)
		return
	_status.text = "Lobby"
	var availability := "Partidas abiertas: %d" % open_rooms
	_detail.text = availability if message.is_empty() else message + "\n" + availability
	_show_panel(_lobby_panel)


func _show_board(state: Dictionary) -> void:
	if _state.get("revision") != state.revision or state.flag_used:
		_flag_button.set_pressed_no_signal(false)
	_state = state
	var me := multiplayer.get_unique_id()
	_my_turn = state.turn == me
	match state.result:
		"mine", "cleared":
			_status.text = "Ganaste" if state.winner == me else "Ganó tu rival"
			var actor := "Revelaste" if (state.winner == me) == (state.result == "cleared") else "Tu rival reveló"
			var ending := " una mina." if state.result == "mine" else " la última casilla segura."
			_detail.text = actor + ending
		_:
			_status.text = "Tu turno" if _my_turn else "Turno de tu rival"
			_detail.text = "Banderas: %d/%d  ·  Clic derecho para marcar" % [state.flags, Game.MINES]

	_flag_button.disabled = not _my_turn or state.flag_used
	_toggle_flag_mode()
	for cell in range(_cells.size()):
		var value: int = state.board[cell]
		var button := _cells[cell]
		button.disabled = not _my_turn or value >= -1
		var tile_color := "#2b4053"
		var text_color := INK
		var caption := ""
		match value:
			-3:
				button.tooltip_text = "Casilla oculta"
			-2:
				caption = "⚑"
				text_color = Color("#ffd181")
				tile_color = "#443a31"
				button.tooltip_text = "Casilla marcada"
			-1:
				caption = "✹"
				text_color = Color("#ffa58b")
				tile_color = "#53353c"
				button.tooltip_text = "Mina"
			_:
				tile_color = "#1e3041"
				button.tooltip_text = "%d minas vecinas" % value
				if value > 0:
					caption = str(value)
					text_color = Color(NUMBERS[value - 1])
		button.text = caption
		_skin(button, tile_color, text_color, 0)
	_show_panel(_game_panel)


func _show_panel(active: Control) -> void:
	for panel in [_connect_panel, _lobby_panel, _waiting_panel, _game_panel]:
		panel.visible = panel == active


func _toggle_flag_mode() -> void:
	if _state.get("flag_used", false):
		_flag_button.text = "Bandera usada en este turno"
	elif _flag_button.button_pressed:
		_flag_button.text = "Modo bandera activo"
	else:
		_flag_button.text = "Modo bandera"


func _cell_clicked(cell: int) -> void:
	_send_move(cell, _flag_button.button_pressed)


func _cell_input(event: InputEvent, cell: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_send_move(cell, true)


func _send_move(cell: int, flag: bool) -> void:
	if not _my_turn or (flag and _state.flag_used):
		return
	Network.request_move.rpc_id(1, _state.revision, cell, flag)


func _leave() -> void:
	Network.request_leave.rpc_id(1)


func _column(parent: Node, spacing := 8) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", spacing)
	parent.add_child(column)
	return column


func _label(parent: Node, caption: String, size: int, color := INK) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, caption: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	_skin(button, "#74eed0" if primary else "#2b4053", Color("#102522") if primary else INK, 12)
	parent.add_child(button)
	return button


func _skin(button: Button, fill: String, color: Color, padding: int) -> void:
	button.add_theme_stylebox_override("normal", _style(fill, padding, 8))
	button.add_theme_stylebox_override("disabled", _style(fill, padding, 8))
	button.add_theme_stylebox_override("hover", _style(Color(fill).lightened(0.15).to_html(), padding, 8))
	button.add_theme_stylebox_override("pressed", _style(Color(fill).lightened(0.24).to_html(), padding, 8))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		button.add_theme_color_override(state, color)


func _style(fill: String, padding: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(fill)
	box.set_corner_radius_all(radius)
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	box.content_margin_left = padding
	box.content_margin_right = padding
	return box

