class_name DistractedMarker extends Node2D

const LOOP_TIME := 1.1
## The part of the loop a ball spends in the air. It's passed back underneath for the rest.
const AIR_PORTION := 0.7
const HALF_WIDTH := 80.0
const THROW_HEIGHT := 125.0
const PASS_DEPTH := 18.0

var _time := 0.0

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for i in get_child_count():
		var ball: Node2D = get_child(i)
		ball.position = _ball_position(fmod(_time / LOOP_TIME + float(i) / get_child_count(), 1.0))

func _ball_position(phase: float) -> Vector2:
	if phase < AIR_PORTION:
		var t := phase / AIR_PORTION
		return Vector2(lerpf(-HALF_WIDTH, HALF_WIDTH, t), -THROW_HEIGHT * 4.0 * t * (1.0 - t))
	var t := (phase - AIR_PORTION) / (1.0 - AIR_PORTION)
	return Vector2(lerpf(HALF_WIDTH, -HALF_WIDTH, t), PASS_DEPTH * 4.0 * t * (1.0 - t))
