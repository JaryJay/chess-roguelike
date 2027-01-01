class_name RunStats

var fights_won := 0
var bosses_defeated := 0
var moves := 0
var captured := 0
var lost := 0
var promotions := 0
## Random and different for every run, so it says nothing about the player
var run_id := Crypto.new().generate_random_bytes(16).hex_encode()
var _event_count := 0
var _fight_start_moves := 0
var _fight_start_seconds := 0
var _fight_start_captured := 0
var _fight_start_lost := 0
var _fight_start_promotions := 0
var _started_at := Time.get_ticks_msec()

func record_move(mover: Team, move: Move) -> void:
	var by_player: bool = mover == Team.PLAYER
	if by_player:
		moves += 1
		if move.is_promotion():
			promotions += 1
	if move.is_capture():
		if by_player:
			captured += 1
		else:
			lost += 1

## Takes the moves between two positions out of the totals again
func undo_moves(before: Board, after: Board, undone: Array[Move]) -> void:
	captured -= before.piece_map.get_team_pieces(Team.ENEMY_AI).size() - after.piece_map.get_team_pieces(Team.ENEMY_AI).size()
	lost -= before.piece_map.get_team_pieces(Team.PLAYER).size() - after.piece_map.get_team_pieces(Team.PLAYER).size()
	for i in undone.size():
		if (before.team_to_move == Team.PLAYER) == (i % 2 == 0):
			moves -= 1
			if undone[i].is_promotion():
				promotions -= 1

func start_fight() -> void:
	_fight_start_moves = moves
	_fight_start_seconds = seconds()
	_fight_start_captured = captured
	_fight_start_lost = lost
	_fight_start_promotions = promotions

func fight_moves() -> int:
	return moves - _fight_start_moves

func fight_seconds() -> int:
	return seconds() - _fight_start_seconds

func fight_captured() -> int:
	return captured - _fight_start_captured

func fight_lost() -> int:
	return lost - _fight_start_lost

func fight_promotions() -> int:
	return promotions - _fight_start_promotions

func next_event_seq() -> int:
	_event_count += 1
	return _event_count - 1

func seconds() -> int:
	return int((Time.get_ticks_msec() - _started_at) / 1000.0)

func to_dict() -> Dictionary:
	return {
		"fights_won": fights_won,
		"bosses_defeated": bosses_defeated,
		"moves": moves,
		"captured": captured,
		"lost": lost,
		"promotions": promotions,
		"seconds": seconds(),
		"run_id": run_id,
		"event_count": _event_count,
		"fight_start_moves": _fight_start_moves,
		"fight_start_seconds": _fight_start_seconds,
		"fight_start_captured": _fight_start_captured,
		"fight_start_lost": _fight_start_lost,
		"fight_start_promotions": _fight_start_promotions,
	}

static func from_dict(data: Dictionary) -> RunStats:
	var stats := RunStats.new()
	stats.fights_won = data["fights_won"]
	stats.bosses_defeated = data["bosses_defeated"]
	stats.moves = data["moves"]
	stats.captured = data["captured"]
	stats.lost = data["lost"]
	stats.promotions = data["promotions"]
	stats._started_at -= data["seconds"] * 1000
	# Missing from older saves
	stats.run_id = data.get("run_id", stats.run_id)
	stats._event_count = data.get("event_count", 0)
	stats._fight_start_moves = data.get("fight_start_moves", 0)
	stats._fight_start_seconds = data.get("fight_start_seconds", 0)
	stats._fight_start_captured = data.get("fight_start_captured", stats.captured)
	# Might be from an earlier fight, so don't claim that nothing was lost in this one
	stats._fight_start_lost = data.get("fight_start_lost", 0)
	stats._fight_start_promotions = data.get("fight_start_promotions", stats.promotions)
	return stats
