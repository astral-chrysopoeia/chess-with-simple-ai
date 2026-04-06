extends Node2D

# Game States
var game_over
var player_color
var status #who is playing
var player2_type # where AI or human is playing

# to drag pieces
var is_dragging: bool
var selected_piece = null
var previous_position = null



@onready var board = $Board
@onready var ui_control = $Control
@onready var win_label = $"Control/Win Label"

func _ready():
	randomize()
	init_game()
	ui_control.hide()

func _input(event: InputEvent) -> void:
	if game_over:
		return
	# Mouse left clicks/drags
	if Input.is_action_just_pressed("left_click"):
		var pos = get_pos_under_mouse()
		selected_piece = board.get_piece(pos)
		#conditions for dragging a piece
		if selected_piece == null or selected_piece.color != status:
			return
		is_dragging = true
		previous_position = selected_piece.position
		selected_piece.z_index = 100
	elif event is InputEventMouseMotion and is_dragging:
		selected_piece.position = get_global_mouse_position()
	elif Input.is_action_just_released("left_click") and is_dragging:
		var is_valid_move = drop_piece()
		if !is_valid_move:
			selected_piece.position = previous_position
		selected_piece.z_index = 1
		selected_piece = null
		is_dragging = false
		
		# Check whether game is over after user's move
		if evaluate_end_game():
			return
		
		# If playerA has made valid move, then switch to other player's move
		if is_valid_move:
			player2_move()

func init_game():
	game_over = false
	is_dragging = false
	player_color = Globals.COLORS.WHITE
	status = Globals.COLORS.WHITE
	player2_type = Globals.PLAYER_2_TYPE.AI

func get_pos_under_mouse():
	var pos = get_global_mouse_position()
	pos.x = int(pos.x / 64)
	pos.y = int(pos.y / 64)
	return pos

func drop_piece():
	var to_move = get_pos_under_mouse()
	if valid_move(selected_piece.board_position, to_move):
		# for valid move:
		# - if target has piece, then replace it
		var dest_piece = board.get_piece(to_move)
		if dest_piece != null and dest_piece.color != selected_piece.color:
			var captured = board.delete_piece(dest_piece)
			captured.queue_free()
		selected_piece.move_position(to_move)
		# - change current status of active color
		status = Globals.COLORS.BLACK if status == Globals.COLORS.WHITE else Globals.COLORS.WHITE
		return true
	return false

# check if a move is valid
func valid_move(from_pos, to_pos):
	var board_copy = board.clone()
	var src_piece = board_copy.get_piece(from_pos)
	
	# If we cannot move to threatened or moveable position
	if(
		to_pos not in src_piece.get_moveable_positions() and 
		to_pos not in src_piece.get_threatened_positions()
	):
		return false
	
	var dst_piece = board_copy.get_piece(to_pos)
	if dst_piece != null:
		var captured = board_copy.delete_piece(dst_piece)
		captured.queue_free()
	src_piece.move_position(to_pos)
	
	# Check whether there is no check threaten the color
	for piece in board_copy.pieces:
		if status == Globals.COLORS.BLACK and board_copy.black_king_pos in piece.get_threatened_positions():
			return false
		if status == Globals.COLORS.WHITE and board_copy.white_king_pos in piece.get_threatened_positions():
			return false
	
	return true

func get_valid_moves(color: Globals.COLORS):
	# Get possible moves for current player
	var valid_moves = []
	for piece in board.pieces:
		if piece.color == color:
			var candi_pos = piece.get_moveable_positions()
			if piece.piece_type == Globals.PIECE_TYPES.PAWN:
				candi_pos += piece.get_threatened_positions()
			candi_pos = unique(candi_pos)
			for pos in candi_pos:
				if valid_move(piece.board_position, pos):
					valid_moves.append([piece, pos])
	return valid_moves

# trims down an array, removing any duplicates
func unique(arr: Array) -> Array:
	var dict = {}
	for a in arr:
		dict[a] = 1
	return dict.keys()

# take the computer turn
func player2_move():
	# Make a move when player2 is AI, else default controller is with user itself
	if player2_type == Globals.PLAYER_2_TYPE.AI:
		var valid_moves = get_valid_moves(Globals.COLORS.BLACK)
		if len(valid_moves) == 0:
			set_win(Globals.PLAYER.ONE)
			return
		var move = pick_best_move()
		var piece = move[0]
		var pos = move[1]
		var dest_piece = board.get_piece(pos)
		if dest_piece != null:
			var captured = board.delete_piece(dest_piece)
			captured.queue_free()
		piece.move_position(pos)
		status = Globals.COLORS.BLACK if status == Globals.COLORS.WHITE else Globals.COLORS.WHITE
		evaluate_end_game()

#get the best possible move using the minimax algorithm
func pick_best_move():
	board.pieces.shuffle() # Randomizes the move pool so the ai doesn't always pick the same piece to move
	# Depth of three allows the AI to analyze the player's next potential moves
	var move = alpha_beta_max(-INF, INF, 3)[1]
	return move

func evaluate_scores(max_color):
	if max_color == Globals.COLORS.WHITE:
		return board.white_score - board.black_score
	else:
		return board.black_score - board.white_score

# max half of the minimax algorithm
func alpha_beta_max(alpha, beta, depth_left):
	# if we're at the bottom of the tree, gets the current score
	if depth_left == 0: return [evaluate_scores(Globals.COLORS.BLACK), null]
	var best_value = -INF
	var best_move = null #here to let the ai pick the best available move once the minimax is done
	var moves = get_valid_moves(Globals.COLORS.BLACK)
	# loop through all possible moves for the current gamestate
	for move in moves:
		var current_pos = move[0].board_position
		var piece = board.do_move(move)
		# get the score of the current move by running the min algorithm
		# at a depth 1 lower then passed in, analyzing the opponent's possible moves
		var score = alpha_beta_min(alpha, beta, depth_left - 1)
		board.undo_move(move, piece, current_pos)
		# after getting the score of a move, update the best value
		# and alplha value if necessary
		if score > best_value:
			best_value = score
			best_move = move
			if score > alpha:
				alpha = score;
		# alpha-beta pruning: if the ai finds a score higher than the
		# beta score, trim the entire branch
		if score >= beta:
			return [score, best_move]
	# the algorithm only uses the best_value score here,
	# but the ai needs to know what move it was that had the best value.
	return [best_value, best_move]

# min half of the minimax algorithm
func alpha_beta_min(alpha, beta, depth_left):
	if depth_left == 0: return evaluate_scores(Globals.COLORS.WHITE)
	var best_value = INF
	var moves = get_valid_moves(Globals.COLORS.WHITE)
	# loop through all possible moves in the current gamestate
	for move in moves:
		var current_pos = move[0].board_position
		var piece = board.do_move(move)
		# get the score of the current move by running the max algorithm
		# at a depth 1 lower then passed in, analyzing the opponent's possible moves
		var score = alpha_beta_max(alpha, beta, depth_left - 1)[0]
		board.undo_move(move, piece, current_pos)
		# after getting the score of a move, update the best value
		# and beta value if necessary
		if score < best_value:
			best_value = score;
			if score < beta:
				beta = score
		# alpha-beta pruning: if the ai finds a score lower than the
		# alpha score, trim the entire branch
		if score <= alpha:
			return score
	return best_value

func evaluate_end_game():
	# Check whether the current user can make any legal move
	var moves = get_valid_moves(status)
	if len(moves) == 0:
		game_over = true
		set_win(Globals.PLAYER.TWO if status == player_color else Globals.PLAYER.ONE)
		return true
	return false

func set_win(who: Globals.PLAYER):
	game_over = true
	if who == Globals.PLAYER.ONE:
		win_label.text = "Player 1 wins!"
	else:
		win_label.text = "Computer wins!"
	ui_control.show()

func _on_button_pressed() -> void:
	get_tree().reload_current_scene()
