class_name Config

const PATH_TO_CONFIG: String = "res://config.json"

class AIConfig:
	var max_moves_to_consider: int
	var max_think_seconds: float

static var max_board_size: int
## Share of squares left empty once both armies are placed
static var min_empty_squares: float
static var max_empty_squares: float
static var boss_empty_squares: float
static var min_tiles: int
static var boss_min_tiles: int
static var ai: AIConfig = AIConfig.new()
static var factions: Array[Faction] = []
static var difficulties: Array[Difficulty] = []

static var loaded: bool = false

static func load_config() -> void:
	assert(!loaded, "Config already loaded!")
	
	var file := FileAccess.open(PATH_TO_CONFIG, FileAccess.READ)
	if file == null:
		push_error("Failed to open config.json")
		return
	
	var json_text := file.get_as_text()
	file.close()
	
	var json := JSON.new()
	json.parse(json_text)

	var config := json.data as Dictionary
	
	max_board_size = config["max_board_size"]
	assert(max_board_size >= 8 and max_board_size <= 16, "Max board size must fit a classic board, and Board.hash() supports up to 16")
	min_empty_squares = config["min_empty_squares"]
	max_empty_squares = config["max_empty_squares"]
	boss_empty_squares = config["boss_empty_squares"]
	min_tiles = config["min_tiles"]
	boss_min_tiles = config["boss_min_tiles"]
	ai.max_moves_to_consider = config["ai"]["max_moves_to_consider"]
	ai.max_think_seconds = config["ai"]["max_think_seconds"]

	for faction: Dictionary in config["factions"]:
		var piece_types: Array[Piece.Type] = []
		for piece_type: String in faction["piece_types"]:
			piece_types.append(Piece.STRING_TO_TYPE[piece_type])
		factions.append(Faction.new(faction["name"], faction["display_name"], faction["description"], piece_types))

	for difficulty: Dictionary in config["difficulties"]:
		difficulties.append(Difficulty.new(
			difficulty["name"],
			difficulty["display_name"],
			difficulty["description"],
			difficulty["eval_randomness"],
			difficulty["max_states"],
			difficulty["enemy_credits"],
			difficulty["enemy_credit_increment"],
			difficulty["random_side"],
		))

	loaded = true
	print("Config loaded")
