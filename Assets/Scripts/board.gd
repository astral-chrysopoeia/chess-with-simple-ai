extends Node2D
class_name Board

@export var pieces = []
@export var piece_scene = preload("res://Assets/Scenes/piece.tscn")

@export var white_king_pos: Vector2
@export var black_king_pos: Vector2

# scores for heuristic
var white_score
var black_score
const PAWN_VALUE = 10
const ROOK_VALUE = 50
const BISHOP_VALUE = 30
const KNIGHT_VALUE = 30
const QUEEN_VALUE = 90
const KING_VALUE = 900

const CELL_SIZE = 64

func _ready():
	draw_board()
	init_pieces()

func draw_board():
	for x in range(8):
		for y in range(8):
			draw_cell(x,y)

func draw_cell(x, y):
	var rect = ColorRect.new()
	rect.color = Color("bf9863") if (x + y) % 2 == 0 else Color("55342a")
	rect.size = Vector2(CELL_SIZE, CELL_SIZE)
	rect.position = Vector2(
		x * CELL_SIZE,
		y * CELL_SIZE
	)
	rect.z_index = -100
	add_child(rect)

func init_pieces():
	for piece_tuple in Globals.INITIAL_PIECE_SET_SINGLE:
		var piece_type = piece_tuple[0]
		var black_piece_pos = Vector2(piece_tuple[1], piece_tuple[2])
		var white_piece_pos = Vector2(piece_tuple[1], 7 - piece_tuple[2])
		
		#Create black piece
		var black_piece = piece_scene.instantiate()
		add_child(black_piece)
		black_piece.init_piece(
			piece_type,
			Globals.COLORS.BLACK,
			black_piece_pos,
			self
		)
		pieces.append(black_piece)
		
		#Create white piece
		var white_piece = piece_scene.instantiate()
		add_child(white_piece)
		white_piece.init_piece(
			piece_type,
			Globals.COLORS.WHITE,
			white_piece_pos,
			self
		)
		pieces.append(white_piece)
		
		if piece_type == Globals.PIECE_TYPES.KING:
			register_king(white_piece_pos, Globals.COLORS.WHITE)
			register_king(black_piece_pos, Globals.COLORS.BLACK)
	white_score = 1260
	black_score = 1260

func register_king(pos, col):
	match col:
		Globals.COLORS.WHITE:
			white_king_pos = pos
		Globals.COLORS.BLACK:
			black_king_pos = pos

func get_piece(pos: Vector2):
	for piece in pieces:
		if piece.board_position == pos:
			return piece

func delete_piece(piece):
	for i in range(len(pieces)):
		if pieces[i] == piece:
			var popped = pieces.pop_at(i)
			update_scores()
			return popped

func replace_piece(piece):
	pieces.append(piece)
	update_scores()

func beam_search_threat(
	own_color,
	cur_x, cur_y,
	inc_x, inc_y
):
	# Moves a pointer in a line in given inc_x/y direction
	# to find the threatened pieces
	var threat_pos = []
	
	cur_x += inc_x
	cur_y += inc_y
	
	# Keep moving in increment direction to find either a blocked piece
	# or out of board
	while cur_x >= 0 and cur_x < 8 and cur_y >= 0 and cur_y < 8:
		var cur_pos = Vector2(cur_x, cur_y)
		var cur_piece = get_piece(cur_pos)
		if cur_piece != null:
			if cur_piece.color != own_color:
				threat_pos.append(cur_pos)
			break
		threat_pos.append(cur_pos)
		cur_x += inc_x
		cur_y += inc_y
	
	return threat_pos

func spot_search_threat(
	own_color,
	cur_x, cur_y,
	inc_x, inc_y,
	threat_only = false, free_only = false
):
	# Do a single move and check if move is valid or threatens a piece
	cur_x += inc_x
	cur_y += inc_y
	if cur_x >= 8 or cur_x < 0 or cur_y >= 8 or cur_y < 0:
		return
	
	var cur_pos = Vector2(cur_x, cur_y)
	var cur_piece = get_piece(cur_pos)
	
	if cur_piece != null:
		if free_only:
			return
		return cur_pos if cur_piece.color != own_color else null
	return cur_pos if not threat_only else null

func clone():
	var board = self.duplicate()
	for i in range(len(pieces)):
		var piece = pieces[i].clone(board)
		board.pieces[i] = piece
	return board

func update_scores():
	white_score = 0
	black_score = 0
	var score
	for piece in pieces:
		match piece.piece_type:
			Globals.PIECE_TYPES.PAWN: score = PAWN_VALUE
			Globals.PIECE_TYPES.ROOK: score = ROOK_VALUE
			Globals.PIECE_TYPES.BISHOP: score = BISHOP_VALUE
			Globals.PIECE_TYPES.KNIGHT: score = KNIGHT_VALUE
			Globals.PIECE_TYPES.QUEEN: score = QUEEN_VALUE
			Globals.PIECE_TYPES.KING: score = KING_VALUE
			_: score = 0
		if piece.color == Globals.COLORS.WHITE:
			white_score += score
		elif piece.color == Globals.COLORS.BLACK:
			black_score += score

func do_move(move):
	var current_piece = move[0]
	var target = move[1]
	var target_piece = get_piece(target)
	var captured = null
	if target_piece != null:
		captured = delete_piece(target_piece)
	current_piece.move_position(target)
	return captured

func undo_move(move, replaced, back_pos):
	var current_piece = move[0]
	current_piece.move_position(back_pos)
	if replaced != null:
		replace_piece(replaced)
