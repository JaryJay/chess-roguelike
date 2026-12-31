extends Node

## Starts one move away from beating the Warden, to try relics without playing five fights.
## Move the lower rook to the top row to win. It leaves the player's own run alone.
##
## User args (after --):
##   --relics=pocket_watch,crozier  start an ordinary sixth fight with these relics instead

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	RelicLibrary.load_relics()
	Bosses.load_bosses()
	RunSave.path = "user://preview_relics.save"

	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.difficulty = Config.difficulties[0]
	save.game_setup.faction = Config.factions[0]
	save.game_setup.piece_types = [Piece.Type.QUEEN, Piece.Type.ROOK, Piece.Type.ROOK, Piece.Type.BISHOP,
		Piece.Type.BISHOP, Piece.Type.BERSERKER, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.BEROLINA]
	save.game_setup.enemy_credits = 1200
	save.stats = RunStats.new()
	save.player_is_white = true
	save.fight_number = Game.BOSS_INTERVAL

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--relics="):
			for id in arg.trim_prefix("--relics=").split(","):
				save.game_setup.relics |= RuleSet.Relics[id.to_upper()]
	if save.game_setup.relics:
		save.fight_number += 1
	else:
		var helper := TestAI.new()
		save.board = helper.create_board_from_grid("""
....k...
R.......
.R......
........
........
........
...PP...
....K...""")
		helper.free()
	var game: Game = load("res://frontend/game.tscn").instantiate()
	add_child(game)
	game.init_with_save(save)
