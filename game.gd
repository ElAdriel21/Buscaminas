extends RefCounted

const SIZE := 9
const CELLS := SIZE * SIZE
const MINES := 10

var players: Array[int] = []
var turn := 0
var revision := 0
var flag_used := false
var winner := 0
var result := ""
var mines := {}
var revealed := {}
var flags := {}


func start(challenger: int, first_revision: int) -> void:
	players.append(challenger)
	turn = players.pick_random()
	revision = first_revision


func move(player: int, expected_revision: int, cell: int, flag: bool) -> bool:
	if player != turn or expected_revision != revision or result != "":
		return false
	if cell < 0 or cell >= CELLS or revealed.has(cell):
		return false
	if flag:
		if flag_used:
			return false
		if flags.has(cell):
			flags.erase(cell)
		else:
			if flags.size() >= MINES:
				return false
			flags[cell] = true
		flag_used = true
		return true
	if flags.has(cell):
		return false
	if mines.is_empty():
		_place_mines(cell)
	if mines.has(cell):
		winner = opponent(player)
		result = "mine"
		revealed[cell] = -1
	else:
		_reveal(cell)
		if revealed.size() == CELLS - MINES:
			winner = player
			result = "cleared"
	flag_used = false
	turn = opponent(player) if result.is_empty() else 0
	return true


func opponent(player: int) -> int:
	return players[1] if players[0] == player else players[0]


func snapshot() -> Dictionary:
	var board: Array[int] = []
	for cell in range(CELLS):
		if revealed.has(cell):
			board.append(revealed[cell])
		elif result != "" and mines.has(cell):
			board.append(-1)
		elif flags.has(cell):
			board.append(-2)
		else:
			board.append(-3)
	return {
		"board": board, "turn": turn, "revision": revision, "flag_used": flag_used,
		"winner": winner, "result": result, "flags": flags.size(),
	}


func _place_mines(first_cell: int) -> void:
	var safe := _neighbors(first_cell)
	safe.append(first_cell)
	var candidates: Array[int] = []
	for cell in range(CELLS):
		if not safe.has(cell):
			candidates.append(cell)
	candidates.shuffle()
	for index in range(MINES):
		mines[candidates[index]] = true


func _neighbors(cell: int) -> Array[int]:
	var column := cell % SIZE
	@warning_ignore("integer_division")
	var row := cell / SIZE
	var cells: Array[int] = []
	for y in range(maxi(0, row - 1), mini(SIZE - 1, row + 1) + 1):
		for x in range(maxi(0, column - 1), mini(SIZE - 1, column + 1) + 1):
			if x != column or y != row:
				cells.append(y * SIZE + x)
	return cells


func _reveal(first_cell: int) -> void:
	var pending: Array[int] = [first_cell]
	while not pending.is_empty():
		var cell: int = pending.pop_back()
		if revealed.has(cell) or flags.has(cell):
			continue
		var nearby := _neighbors(cell)
		var count := 0
		for next_cell in nearby:
			if mines.has(next_cell):
				count += 1
		revealed[cell] = count
		if count == 0:
			pending.append_array(nearby)

