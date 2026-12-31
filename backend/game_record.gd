class_name GameRecord

## A fight that can be replayed: the starting position, every move, and the setup it was played with.
## It never holds anything about who played it or when, since players share it as text.

const CODE_PREFIX := "CR1-"
# Bump whenever old codes can no longer be read
const VERSION := 1
## Only used for fights with relics, so that older versions can still read the rest
const VERSION_WITH_RELICS := 2
const CHECKSUM_SIZE := 4
## Codes come from strangers, so these limit how much work a bad one can cause
const MAX_CODE_LENGTH := 20_000
const MAX_MOVES := 4000

# Codes store the index into these, so only ever add to the end
const PIECE_TYPES: Array[Piece.Type] = [
	Piece.Type.KING,
	Piece.Type.QUEEN,
	Piece.Type.ROOK,
	Piece.Type.BISHOP,
	Piece.Type.KNIGHT,
	Piece.Type.PAWN,
	Piece.Type.BEROLINA,
	Piece.Type.BERSERKER,
	Piece.Type.JESTER,
]
const RESULTS: Array[Match.Result] = [
	Match.Result.IN_PROGRESS,
	Match.Result.WIN,
	Match.Result.LOSE,
	Match.Result.DRAW_STALEMATE,
	Match.Result.DRAW_INSUFFICIENT_MATERIAL,
	Match.Result.DRAW_THREEFOLD_REPETITION,
]

const FLAG_PLAYER_IS_WHITE := 1
const FLAG_PLAYER_MOVES_FIRST := 2
const FLAG_CLASSIC := 4
const FLAG_CONCEDED := 8

# The low bits of a piece's byte hold its type
const PIECE_IS_PLAYERS := 64
const PIECE_HAS_MOVED := 128

var start: Board
var moves: Array[Move] = []
var result := Match.Result.IN_PROGRESS
## Conceding counts as a loss, although the final position isn't one
var conceded := false
var player_is_white := true
var classic_mode := false
var faction_name := ""
var difficulty_name := ""
var fight_number := 1
## -1 unless it was a boss fight
var boss_index := -1

static func create(setup: GameSetup, _fight_number: int, board: Board) -> GameRecord:
	var record := GameRecord.new()
	record.start = board
	record.player_is_white = Team.player_is_white
	record.classic_mode = setup.classic_mode
	record.faction_name = setup.faction.name if setup.faction else ""
	record.difficulty_name = setup.difficulty.name
	record.fight_number = _fight_number
	record.boss_index = setup.boss_index if setup.is_boss_fight else -1
	return record

## Every position from the start to the end, one per move plus the first.
## Empty if a move isn't legal, either because the code is bad or because the rules have changed.
func replay() -> Array[Board]:
	var boards: Array[Board] = [_with_fresh_history(start)]
	for move in moves:
		var board := boards[-1]
		var legal := _find_legal_move(board, move)
		if legal == null:
			return []
		boards.append(board.perform_move(legal))
	if not conceded and boards[-1].get_match_result() != result:
		return []
	# Every board links to the ones before it, and freeing thousands of them in a chain can
	# overflow the stack
	for board in boards:
		board.previous_boards.clear()
	return boards

## Takes back the last moves. Returns the position before them, or null if there is none.
func rewind(count: int) -> Board:
	if count > moves.size():
		return null
	var board := _with_fresh_history(start)
	for i in moves.size() - count:
		var legal := _find_legal_move(board, moves[i])
		if legal == null:
			return null
		board = board.perform_move(legal)
	moves.resize(moves.size() - count)
	return board

# Keeps the fight itself from being affected by the clean up in replay()
static func _with_fresh_history(board: Board) -> Board:
	var copy := board.duplicate()
	copy.previous_boards = []
	copy.position_counts = {}
	copy._match_result = Match.Result.UNCOMPUTED
	return copy

static func _find_legal_move(board: Board, move: Move) -> Move:
	if not board.piece_map.has_piece(move.from):
		return null
	var is_puppet := board.piece_map.get_piece(move.from).team != board.team_to_move
	var moves := board.get_available_moves() if is_puppet else board.get_available_moves_from(move.from)
	for legal in moves:
		if legal.from == move.from and legal.to == move.to and legal.promo_info == move.promo_info:
			return legal
	return null

#region descriptions

func player_move_count() -> int:
	var player_first: bool = start.team_to_move == Team.PLAYER
	return (moves.size() + 1) / 2 if player_first else moves.size() / 2

func headline() -> String:
	var count := player_move_count()
	var in_moves := "%d move%s" % [count, "" if count == 1 else "s"]
	if conceded:
		return "Conceded after %s" % in_moves
	match result:
		Match.Result.WIN:
			return "Won in %s" % in_moves
		Match.Result.LOSE:
			return "Lost in %s" % in_moves
		Match.Result.DRAW_STALEMATE:
			return "Draw by stalemate"
		Match.Result.DRAW_INSUFFICIENT_MATERIAL:
			return "Draw by insufficient material"
		Match.Result.DRAW_THREEFOLD_REPETITION:
			return "Draw by repetition"
	return "Unfinished"

func details() -> String:
	var parts: PackedStringArray = []
	if classic_mode:
		parts.append("Classic")
	var faction := Config.factions.find_custom(func(f: Faction): return f.name == faction_name)
	if faction != -1:
		parts.append(Config.factions[faction].display_name)
	var difficulty := Config.difficulties.find_custom(func(d: Difficulty): return d.name == difficulty_name)
	if difficulty != -1 and not classic_mode:
		parts.append(Config.difficulties[difficulty].display_name)
	parts.append("Fight %s" % (str(fight_number) if classic_mode else GameSetup.fight_name(fight_number)))
	if boss_index >= 0 and boss_index < Bosses.count():
		parts.append(Bosses.get_boss(boss_index).name)
	for relic in RelicLibrary.from_flags(start.rules.relics):
		parts.append(relic.display_name)
	return " · ".join(parts)

func share_text() -> String:
	return "Checkrift replay: %s (%s)\nTo watch it: copy this whole message, open Replays in the Checkrift app, and tap Paste.\n\n%s" \
		% [headline(), details(), to_code()]

#endregion

#region codes

## Text that holds the whole game, so sharing it needs no server.
## A typical game takes a few hundred characters, well within the 2000 that Discord allows.
func to_code() -> String:
	var bytes := _to_bytes()
	bytes.append_array(_checksum(bytes))
	return CODE_PREFIX + Marshalls.raw_to_base64(bytes).trim_suffix("=").trim_suffix("=")

## Finds a code anywhere in the text, such as a whole chat message. Null if there is no valid one.
static func from_code(text: String) -> GameRecord:
	var regex := RegEx.create_from_string(CODE_PREFIX + "([A-Za-z0-9+/]+)")
	for found in regex.search_all(text):
		var code := found.get_string(1)
		if code.length() > MAX_CODE_LENGTH or code.length() % 4 == 1:
			continue
		var bytes := Marshalls.base64_to_raw(code + "=".repeat((4 - code.length() % 4) % 4))
		var content := bytes.slice(0, -CHECKSUM_SIZE)
		if bytes.size() <= CHECKSUM_SIZE or bytes.slice(-CHECKSUM_SIZE) != _checksum(content):
			continue
		var record := _from_bytes(content)
		if record:
			return record
	return null

## Catches codes that were cut off or changed by a chat app
static func _checksum(bytes: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	return hashing.finish().slice(0, CHECKSUM_SIZE)

func _to_bytes() -> PackedByteArray:
	var size := Config.max_board_size
	var flags := 0
	if player_is_white: flags |= FLAG_PLAYER_IS_WHITE
	if start.team_to_move == Team.PLAYER: flags |= FLAG_PLAYER_MOVES_FIRST
	if classic_mode: flags |= FLAG_CLASSIC
	if conceded: flags |= FLAG_CONCEDED

	var stream := StreamPeerBuffer.new()
	var relics := start.rules.relics
	stream.put_u8(VERSION_WITH_RELICS if relics else VERSION)
	if relics:
		stream.put_u32(relics)
	stream.put_u8(flags)
	stream.put_u8(RESULTS.find(result))
	stream.put_u16(fight_number)
	stream.put_u8(boss_index + 1)
	for text: String in [faction_name, difficulty_name]:
		var utf8 := text.to_utf8_buffer().slice(0, 255)
		stream.put_u8(utf8.size())
		stream.put_data(utf8)

	stream.put_u8(size)
	var tile_bits := PackedByteArray()
	tile_bits.resize(ceili(size * size / 8.0))
	for tile in start.tile_map.get_all_tiles():
		var i := tile.y * size + tile.x
		tile_bits[i / 8] |= 1 << (i % 8)
	stream.put_data(tile_bits)

	var pieces := start.piece_map.get_all_pieces()
	stream.put_u8(pieces.size())
	for piece in pieces:
		var kind := PIECE_TYPES.find(piece.type)
		assert(kind != -1, "Add the new piece to PIECE_TYPES")
		if piece.team == Team.PLAYER: kind |= PIECE_IS_PLAYERS
		if piece.info & Piece.MOVED: kind |= PIECE_HAS_MOVED
		stream.put_u8(piece.pos.y * size + piece.pos.x)
		stream.put_u8(kind)

	stream.put_u16(moves.size())
	var promotions: Array[int] = []
	for i in moves.size():
		var move := moves[i]
		stream.put_u8(move.from.y * size + move.from.x)
		stream.put_u8(move.to.y * size + move.to.x)
		if move.is_promotion():
			promotions.append(i)
	stream.put_u16(promotions.size())
	for i in promotions:
		stream.put_u16(i)
		stream.put_u8(PIECE_TYPES.find(moves[i].promo_info))
	return stream.data_array

## Returns null instead of trusting anything that would break the game
static func _from_bytes(bytes: PackedByteArray) -> GameRecord:
	var reader := Reader.new(bytes)
	var version := reader.u8()
	if version != VERSION and version != VERSION_WITH_RELICS:
		return null
	var relics := reader.u32() if version == VERSION_WITH_RELICS else 0
	if relics & ~RuleSet.ALL_RELICS:
		return null
	var record := GameRecord.new()
	var flags := reader.u8()
	record.player_is_white = flags & FLAG_PLAYER_IS_WHITE != 0
	record.classic_mode = flags & FLAG_CLASSIC != 0
	record.conceded = flags & FLAG_CONCEDED != 0
	var result_index := reader.u8()
	if result_index >= RESULTS.size():
		return null
	record.result = RESULTS[result_index]
	record.fight_number = reader.u16()
	record.boss_index = reader.u8() - 1
	record.faction_name = reader.take(reader.u8()).get_string_from_utf8()
	record.difficulty_name = reader.take(reader.u8()).get_string_from_utf8()

	var size := reader.u8()
	if size < 1 or size > Config.max_board_size:
		return null
	var tile_bits := reader.take(ceili(size * size / 8.0))
	if reader.failed:
		return null
	var tiles: Array[Vector2i] = []
	for i in size * size:
		if tile_bits[i / 8] & (1 << (i % 8)):
			tiles.append(Vector2i(i % size, i / size))
	var tile_map := BoardTileMap.new()
	tile_map.set_tiles(tiles)

	var board := Board.new(tile_map, null, RuleSet.new(relics))
	board.team_to_move = Team.PLAYER if flags & FLAG_PLAYER_MOVES_FIRST else Team.ENEMY_AI
	var kings := {Team.PLAYER: 0, Team.ENEMY_AI: 0}
	for i in reader.u8():
		var pos_index := reader.u8()
		var kind := reader.u8()
		var pos := Vector2i(pos_index % size, pos_index / size)
		var type_index := kind & (PIECE_IS_PLAYERS - 1)
		if reader.failed or type_index >= PIECE_TYPES.size() or not tile_map.has_tile(pos) or board.piece_map.has_piece(pos):
			return null
		var team: Team = Team.PLAYER if kind & PIECE_IS_PLAYERS else Team.ENEMY_AI
		var type := PIECE_TYPES[type_index]
		if type == Piece.Type.KING:
			kings[team] += 1
		board.piece_map.put_piece(pos, Piece.new(type, team, pos, Piece.MOVED if kind & PIECE_HAS_MOVED else 0))
	if kings[Team.PLAYER] != 1 or kings[Team.ENEMY_AI] != 1:
		return null
	# Otherwise the first move could capture a king
	if board.is_team_in_check(board.team_to_move.opponent()):
		return null
	record.start = board

	var move_count := reader.u16()
	if move_count > MAX_MOVES:
		return null
	for i in move_count:
		var from := reader.u8()
		var to := reader.u8()
		record.moves.append(Move.new(Vector2i(from % size, from / size), Vector2i(to % size, to / size)))
	for i in reader.u16():
		var move_index := reader.u16()
		var type_index := reader.u8()
		if reader.failed or move_index >= move_count or type_index >= PIECE_TYPES.size():
			return null
		record.moves[move_index].promo_info = PIECE_TYPES[type_index]
	return null if reader.failed else record

## Reading past the end gives zeros and sets `failed`
class Reader:
	var failed := false
	var _bytes: PackedByteArray
	var _pos := 0

	func _init(bytes: PackedByteArray) -> void:
		_bytes = bytes

	func take(count: int) -> PackedByteArray:
		if _pos + count > _bytes.size():
			failed = true
			return PackedByteArray()
		_pos += count
		return _bytes.slice(_pos - count, _pos)

	func u8() -> int:
		var taken := take(1)
		return 0 if failed else taken[0]

	func u16() -> int:
		var taken := take(2)
		return 0 if failed else taken.decode_u16(0)

	func u32() -> int:
		var taken := take(4)
		return 0 if failed else taken.decode_u32(0)

#endregion
