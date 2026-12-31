class_name SharePicture extends SubViewport

## Draws the end of a game with a caption, to send along with its code

const PATH := "user://shared_game.png"
const TILE_SIZE := 16.0
## Where the tiles go. Tall pieces stick out above it.
const BOARD_AREA := Rect2(70, 100, 940, 740)

@onready var _board: Node2D = %Board
@onready var _tiles: Node2D = %Tiles
@onready var _pieces: Node2D = %Pieces

## Returns the absolute path of the picture, or an empty string if it couldn't be saved
static func create(parent: Node, record: GameRecord, last_board: Board) -> String:
	var picture: SharePicture = load("res://frontend/replay/share_picture.tscn").instantiate()
	parent.add_child(picture)
	picture._show(record, last_board)
	await RenderingServer.frame_post_draw
	var error := picture.get_texture().get_image().save_png(PATH)
	picture.queue_free()
	if error != OK:
		push_error("Failed to save the picture: %s" % error_string(error))
		return ""
	return ProjectSettings.globalize_path(PATH)

func _show(record: GameRecord, board: Board) -> void:
	%Headline.text = record.headline()
	%Details.text = record.details()
	var bounds := Rect2()
	for pos in board.tile_map.get_all_tiles():
		var tile: TileNode = TileNodes.tile_node_scene.instantiate()
		_tiles.add_child(tile)
		# BoardNode looks its own nodes up by group
		tile.remove_from_group("tile_nodes")
		tile.init(pos)
		if not board.tile_map.has_tile(pos + Vector2i.DOWN):
			tile.show_ledge()
		if board.tile_map.is_promotion_tile(pos, Team.PLAYER) or board.tile_map.is_promotion_tile(pos, Team.ENEMY_AI):
			tile.show_as_promotion_tile()
		if not record.moves.is_empty() and pos in [record.moves[-1].from, record.moves[-1].to]:
			tile.set_show_last_move(true)
		var square := Rect2(tile.position - Vector2.ONE * TILE_SIZE / 2.0, Vector2.ONE * TILE_SIZE)
		bounds = bounds.merge(square) if bounds.has_area() else square
	for piece in board.piece_map.get_all_pieces():
		var node := PieceNodes.create_piece_node(piece)
		node.gen_id()
		_pieces.add_child(node)
		node.remove_from_group("piece_nodes")
		node.position = node.calculate_target_position()
	var zoom := minf(BOARD_AREA.size.x / bounds.size.x, BOARD_AREA.size.y / bounds.size.y)
	_board.scale = Vector2.ONE * zoom
	_board.position = BOARD_AREA.get_center() - bounds.get_center() * zoom
