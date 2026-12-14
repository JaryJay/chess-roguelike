class_name ArmyBar extends Node2D

## The player's army as a centred row of piece sprites. animate_to() fades out
## pieces that were lost, slides the rest together and pops in pieces that were
## gained, so any kind of reward that changes the army gets the same animation.
##
## It's a Node2D rather than a Control so pieces can be moved freely. The owner
## positions it at the middle of the space it should fill and sets max_width.

signal piece_pressed(piece_type: Piece.Type)

## Same scale for every piece, so a queen is taller than a pawn like on the board
const PIECE_SCALE := 0.7
## Room for the tallest piece (the queen's sprite is 137px)
const ROW_HEIGHT := 137.0 * PIECE_SCALE
## Distance between piece centres when there's room
const SPACING := 72.0

## Widest the row may get; pieces squeeze closer together past this
var max_width: float = 1000.0:
	set(value):
		max_width = value
		_snap_to_layout()

## Pieces that are still part of the army (not fading out), in display order
var _pieces: Array[PieceSprite] = []

func _ready() -> void:
	# The scene has placeholder sprites so it looks right in the editor
	for child in get_children():
		child.queue_free()

func set_piece_types(piece_types: Array[Piece.Type]) -> void:
	for piece in _pieces:
		piece.queue_free()
	_pieces.clear()
	var sorted_types := piece_types.duplicate()
	sorted_types.sort()
	for piece_type: Piece.Type in sorted_types:
		_insert_piece(piece_type)
	_snap_to_layout()

func get_pieces() -> Array[PieceSprite]:
	return _pieces

## Animates from the current army to the given one. Await it to wait until the
## animation is done.
func animate_to(piece_types: Array[Piece.Type]) -> void:
	var remaining := piece_types.duplicate()
	var removed: Array[PieceSprite] = []
	for piece in _pieces:
		if remaining.has(piece.piece_type):
			remaining.erase(piece.piece_type)
		else:
			removed.append(piece)
	var added: Array = remaining

	# Lost pieces shrink away in red
	if not removed.is_empty():
		var tw := create_tween().set_parallel()
		for i in removed.size():
			var piece := removed[i]
			_pieces.erase(piece)
			var delay := i * 0.12
			tw.tween_property(piece, "modulate", Color(1, 0.3, 0.3, 0), 0.4).set_delay(delay)
			tw.tween_property(piece, "scale", Vector2.ZERO, 0.4).set_delay(delay) \
				.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		await tw.finished
		for piece in removed:
			piece.queue_free()

	# The rest slide into their new places while gained pieces pop in
	var new_pieces: Array[PieceSprite] = []
	for piece_type in added:
		var piece := _insert_piece(piece_type)
		piece.scale = Vector2.ZERO
		piece.modulate = Color(0.6, 1.0, 0.6)
		new_pieces.append(piece)
	# A tween with nothing to animate never emits `finished`, so don't wait on
	# one when the army ended up empty. Otherwise every piece gets a tweener below.
	if _pieces.is_empty():
		return
	var targets := _layout_positions()
	var tw := create_tween().set_parallel()
	for i in _pieces.size():
		var piece := _pieces[i]
		if piece in new_pieces:
			piece.position = targets[i]
		else:
			tw.tween_property(piece, "position", targets[i], 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for i in new_pieces.size():
		var piece := new_pieces[i]
		var delay := 0.15 + i * 0.12
		tw.tween_property(piece, "scale", Vector2.ONE, 0.45).set_delay(delay) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(piece, "modulate", Color.WHITE, 0.8).set_delay(delay + 0.2)
	await tw.finished

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	# Pieces overlap a little, so check the top-most (last drawn) first
	for i in range(_pieces.size() - 1, -1, -1):
		var piece := _pieces[i]
		if piece.hit_test(event.position):
			piece.play_tap()
			piece_pressed.emit(piece.piece_type)
			get_viewport().set_input_as_handled()
			return

## Adds a piece, keeping the row sorted by piece type
func _insert_piece(piece_type: Piece.Type) -> PieceSprite:
	var piece := PieceSprite.create(piece_type, PIECE_SCALE, ROW_HEIGHT)
	var index := 0
	while index < _pieces.size() and _pieces[index].piece_type <= piece_type:
		index += 1
	add_child(piece)
	# Draw order follows row order, so overlapping pieces stack left to right
	if index < _pieces.size():
		move_child(piece, _pieces[index].get_index())
	_pieces.insert(index, piece)
	return piece

func _layout_positions() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var count := _pieces.size()
	if count == 0:
		return positions
	var spacing := SPACING
	if count > 1:
		spacing = minf(SPACING, (max_width - SPACING) / (count - 1))
	var start_x := -spacing * (count - 1) / 2.0
	for i in count:
		positions.append(Vector2(start_x + i * spacing, 0))
	return positions

func _snap_to_layout() -> void:
	var targets := _layout_positions()
	for i in _pieces.size():
		_pieces[i].position = targets[i]
