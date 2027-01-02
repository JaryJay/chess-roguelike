class_name RewardSelectUI extends CanvasLayer

signal reward_applied(reward: Reward, outcome: int)
signal finished

const CARD_SCENE: PackedScene = preload("res://frontend/ui/rewards/reward_card.tscn")
const CARD_SPACING := 450.0
const CARDS_HEIGHT := 580.0
const MAX_CARDS_SCALE := 1.3
const RESULT_HOLD_TIME := 0.1
const NEW_RELIC_TIME := 0.7

@onready var _root: Control = $Root
@onready var _title_label: Label = %TitleLabel
@onready var _next_fight_label: Label = %NextFightLabel
@onready var _cards: Node2D = %Cards
@onready var _card_area: Control = %CardArea
@onready var _army_bar: ArmyBar = %ArmyBar
@onready var _army_area: Control = %ArmyArea
@onready var _inspect_ui: InspectUI = $InspectUI
@onready var _relic_bar: RelicBar = %RelicBar
@onready var _relic_popup: RelicPopup = $RelicPopup

var _game_setup: GameSetup
var _card_nodes: Array[RewardCard] = []
var _busy: bool = false

func _ready() -> void:
	# Remove the editor placeholders
	for child in _cards.get_children():
		child.queue_free()
	_card_area.resized.connect(_fit_cards)
	_fit_cards()
	_army_area.resized.connect(_fit_army_bar)
	_fit_army_bar()
	_army_bar.piece_pressed.connect(_on_piece_pressed)
	_relic_bar.relic_pressed.connect(_on_relic_pressed)
	# The army bar gets taps before the popup does
	_relic_popup.visibility_changed.connect(func() -> void:
		_army_bar.set_process_input(not _relic_popup.visible))

func _fit_cards() -> void:
	_cards.position = _card_area.position + _card_area.size / 2.0
	var cards_width := CARD_SPACING * maxi(_card_nodes.size(), 3)
	var fit := minf(_card_area.size.x / cards_width, _card_area.size.y / CARDS_HEIGHT)
	_cards.scale = Vector2.ONE * minf(fit, MAX_CARDS_SCALE)

func _fit_army_bar() -> void:
	_army_bar.global_position = _army_area.global_position + _army_area.size / 2.0
	_army_bar.max_width = _army_area.size.x

func open(game_setup: GameSetup, rewards: Array[Reward], next_fight: String = "") -> void:
	assert(is_node_ready(), "RewardSelectUI must be ready before opening")
	_game_setup = game_setup
	_busy = false
	for card in _card_nodes:
		card.queue_free()
	_card_nodes.clear()

	var has_relics := not rewards.is_empty() and rewards[0].get_kind() == Reward.Kind.RELIC
	_title_label.text = "Tap a relic to choose it" if has_relics else "Tap an upgrade to choose it"
	_next_fight_label.text = next_fight
	_army_bar.set_piece_types(game_setup.piece_types)
	_relic_bar.set_relics(game_setup.relics)
	show()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.3)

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
	_fit_cards()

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

## `source` is the tapped PieceIcon or PieceSprite
func _on_piece_pressed(source) -> void:
	if not _busy:
		_inspect_ui.open(source.piece_type, Team.PLAYER, true, RuleSet.new(_game_setup.relics))

func _on_relic_pressed(relic: Relic) -> void:
	if not _busy:
		_relic_popup.open(relic, false)

func _on_card_chosen(card: RewardCard) -> void:
	if _busy:
		return
	_busy = true
	Sounds.play(&"reward")
	for c in _card_nodes:
		c.set_interactive(false)

	var tw := create_tween().set_parallel()
	for c in _card_nodes:
		if c == card:
			continue
		var away := c.position + Vector2(signf(c.position.x) * 120.0, 500.0)
		tw.tween_property(c, "position", away, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tw.tween_property(c, "rotation", deg_to_rad(signf(c.position.x) * 15.0), 0.25)
		tw.tween_property(c, "modulate:a", 0.0, 0.25)
	tw.tween_property(card, "position", Vector2.ZERO, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "scale", Vector2.ONE * 1.12, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	await tw.finished

	var reward := card.reward
	_title_label.text = "Rolling..." if reward.get_outcome_count() > 1 else reward.display_name
	var outcome := reward.roll_outcome()
	# Before the roll is shown, so that it can't be undone by closing the game
	reward.apply(_game_setup, outcome)
	reward_applied.emit(reward, outcome)
	await card.play_roll(outcome)
	_title_label.text = reward.display_name
	if reward is Relic:
		_relic_bar.set_relics(_game_setup.relics)
		_relic_bar.pulse(reward.flag)
		await get_tree().create_timer(NEW_RELIC_TIME).timeout
	await _army_bar.animate_to(_game_setup.piece_types)

	await get_tree().create_timer(RESULT_HOLD_TIME).timeout
	await _close()

func _close() -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.25)
	await tw.finished
	hide()
	finished.emit()
