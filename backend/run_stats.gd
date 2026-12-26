class_name RunStats

var fights_won := 0
var bosses_defeated := 0
var moves := 0
var captured := 0
var lost := 0
var promotions := 0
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

func seconds() -> int:
	return int((Time.get_ticks_msec() - _started_at) / 1000.0)
