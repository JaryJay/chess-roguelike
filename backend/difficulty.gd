class_name Difficulty

var name: String
var display_name: String
var description: String
var eval_randomness: float
## How many board states the AI searches per move
var max_states: int
## How many moves ahead the AI looks at most, counting both sides' moves
var max_depth: int
## How often the AI plays a move without checking how the player could reply
var careless_chance: float
## Whether the AI knows that stalemates and repetitions are draws
var sees_draws: bool
var enemy_credits: int
var enemy_credit_increment: int
## Whether each normal fight has a 50% chance of putting the player on the black side
var random_side: bool

func _init(
	_name: String,
	_display_name: String,
	_description: String,
	_eval_randomness: float,
	_max_states: int,
	_max_depth: int,
	_careless_chance: float,
	_sees_draws: bool,
	_enemy_credits: int,
	_enemy_credit_increment: int,
	_random_side: bool
) -> void:
	name = _name
	display_name = _display_name
	description = _description
	eval_randomness = _eval_randomness
	max_states = _max_states
	max_depth = _max_depth
	careless_chance = _careless_chance
	sees_draws = _sees_draws
	enemy_credits = _enemy_credits
	enemy_credit_increment = _enemy_credit_increment
	random_side = _random_side

func _to_string() -> String:
	return "Difficulty(%s, %s, %s, %f, %d)" % [name, display_name, description, eval_randomness, max_states]


