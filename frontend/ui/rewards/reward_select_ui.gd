class_name RewardSelectUI extends CanvasLayer

## The screen between matches. Deals out reward cards, shows how pieces move in
## the side panel, and once a card is picked plays the roll, applies it and
## animates the army before emitting `finished`.

signal finished

const CARD_SCENE: PackedScene = preload("res://frontend/ui/rewards/reward_card.tscn")
const CARD_SPACING := 450.0
## Size the cards need at scale 1 (three cards side by side)
const CARDS_SIZE := Vector2(1350, 680)
## Largest scale the cards are drawn at on big windows
const MAX_CARDS_SCALE := 1.3
## How long the result stays on screen before moving on
const RESULT_HOLD_TIME := 1.2

@onready var _root: Control = $Root
@onready var _title_label: Label = %TitleLabel
@onready var _cards: Node2D = %Cards
@onready var _card_area: Control = %CardArea
@onready var _army_bar: ArmyBar = %ArmyBar
@onready var _army_area: Control = %ArmyArea
@onready var _info_panel: PieceInfoPanel = %PieceInfoPanel

var _game_setup: GameSetup
var _card_nodes: Array[RewardCard] = []
var _busy: bool = false

func _ready() -> void:
	# The scene has placeholder cards so it looks right in the editor
	for child in _cards.get_children():
		child.queue_free()
	_card_area.resized.connect(_fit_cards)
	_fit_cards()
	_army_area.resized.connect(_fit_army_bar)
	_fit_army_bar()
	_army_bar.piece_pressed.connect(_on_piece_pressed)

## The cards live under a Node2D, which anchors can't place, so keep it
## centred in CardArea and scaled to fit
func _fit_cards() -> void:
	_cards.position = _card_area.position + _card_area.size / 2.0
	var fit := minf(_card_area.size.x / CARDS_SIZE.x, _card_area.size.y / CARDS_SIZE.y)
	_cards.scale = Vector2.ONE * minf(fit, MAX_CARDS_SCALE)

## The army bar is a Node2D too: centre it in ArmyArea and let it use its width
func _fit_army_bar() -> void:
	_army_bar.global_position = _army_area.global_position + _army_area.size / 2.0
	_army_bar.max_width = _army_area.size.x

## Fills the screen with up to `count` rewards for the game setup and shows it
func open(game_setup: GameSetup, count: int = 3) -> void:
	assert(is_node_ready(), "RewardSelectUI must be ready before opening")
	_game_setup = game_setup
	_busy = false
	for card in _card_nodes:
		card.queue_free()
	_card_nodes.clear()

	_title_label.text = "Choose an upgrade"
	_army_bar.set_piece_types(game_setup.piece_types)
	_info_panel.clear()
	show()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.3)

	var rewards := Rewards.pick(game_setup, count)
	if rewards.is_empty():
		_title_label.text = "No upgrades available"
		_busy = true
		await get_tree().create_timer(RESULT_HOLD_TIME).timeout
		await _close()
		return

	for i in rewards.size():
		var card: RewardCard = CARD_SCENE.instantiate()
		_cards.add_child(card)
		card.init(rewards[i])
		card.chosen.connect(_on_card_chosen)
		card.piece_pressed.connect(_on_piece_pressed)
		_card_nodes.append(card)
		_deal_in(card, i, rewards.size())

	# Start with something in the info panel
	var first_types := rewards[0].get_piece_types()
	if not first_types.is_empty():
		_on_piece_pressed(first_types.back())

func _deal_in(card: RewardCard, index: int, total: int) -> void:
	var target := Vector2((index - (total - 1) / 2.0) * CARD_SPACING, 0)
	card.position = target + Vector2(0, 600)
	card.rotation = deg_to_rad(randf_range(-8.0, 8.0))
	card.modulate.a = 0.0
	card.set_interactive(false)
	var tw := create_tween().set_parallel()
	var delay := 0.15 + index * 0.1
	tw.tween_property(card, "position", target, 0.5).set_delay(delay) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(card, "rotation", 0.0, 0.5).set_delay(delay).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(delay)
	tw.chain().tween_callback(func() -> void:
		if not _busy:
			card.set_interactive(true))

func _on_piece_pressed(piece_type: Piece.Type) -> void:
	_info_panel.show_piece(piece_type)
	# Underline every copy of the piece, on the cards and in the army
	for piece in _army_bar.get_pieces():
		piece.selected = piece.piece_type == piece_type
	var stack: Array[Node] = [_cards]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is PieceIcon:
			node.selected = node.piece_type == piece_type
		stack.append_array(node.get_children())

func _on_card_chosen(card: RewardCard) -> void:
	if _busy:
		return
	_busy = true
	for c in _card_nodes:
		c.set_interactive(false)

	# Clear the other cards away and bring the chosen one to the middle
	var tw := create_tween().set_parallel()
	for c in _card_nodes:
		if c == card:
			continue
		var away := c.position + Vector2(signf(c.position.x) * 120.0, 500.0)
		tw.tween_property(c, "position", away, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tw.tween_property(c, "rotation", deg_to_rad(signf(c.position.x) * 15.0), 0.45)
		tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_property(card, "position", Vector2.ZERO, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "scale", Vector2.ONE * 1.12, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	await tw.finished

	# Decide and show the outcome, then apply it and show the army change
	var reward := card.reward
	_title_label.text = "Rolling..." if reward.get_outcome_count() > 1 else reward.display_name
	var outcome := reward.roll_outcome()
	await card.play_roll(outcome)
	_title_label.text = reward.display_name
	reward.apply(_game_setup, outcome)
	await _army_bar.animate_to(_game_setup.piece_types)

	await get_tree().create_timer(RESULT_HOLD_TIME).timeout
	await _close()

func _close() -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	await tw.finished
	hide()
	finished.emit()
