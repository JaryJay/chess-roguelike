class_name RewardCard extends Node2D

signal chosen(card: RewardCard)
signal piece_pressed(icon: PieceIcon)

const ICON_SIZE := Vector2(48, 62)
const FACE_SIZE := Vector2(380, 500)
const PRESSED_SCALE := 0.96
const FLOAT_HEIGHT := 10.0
const FLOAT_TIME := 1.1
const ROW_COLOR := Color(0, 0, 0, 0.25)
const ROW_HIGHLIGHT_COLOR := Color(1.0, 0.8, 0.3, 0.55)

@onready var _face: Control = $Face
@onready var _kind_label: Label = %KindLabel
@onready var _name_label: Label = %NameLabel
@onready var _outcomes: VBoxContainer = %Outcomes
@onready var _description_label: Label = %DescriptionLabel

var reward: Reward
var interactive: bool = true
var _pressed: bool = false
var _press_tween: Tween
var _float_tween: Tween
var _rows: Array[PanelContainer] = []
var _row_styles: Array[StyleBoxFlat] = []

func init(_reward: Reward) -> void:
	assert(is_node_ready(), "RewardCard must be ready before initializing")
	reward = _reward
	# Remove the editor placeholder
	for child in _outcomes.get_children():
		child.free()
	_name_label.text = reward.display_name
	_description_label.text = reward.description
	match reward.get_kind():
		Reward.Kind.ARMY:
			_kind_label.text = "GAMBLE" if reward.get_outcome_count() > 1 else "ARMY"
			_build_army_outcomes(reward as ArmyReward)
		Reward.Kind.RELIC:
			_kind_label.text = "RELIC"
	_fit_face.call_deferred()

func _fit_face() -> void:
	_face.reset_size()
	_face.size = _face.size.max(FACE_SIZE)
	_face.position = -_face.size / 2.0

func set_interactive(value: bool) -> void:
	interactive = value
	if not value:
		_set_pressed(false)
	_set_floating(value)

# The rows stop taps, so that just missing a piece doesn't choose the card
func _on_face_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_set_pressed(interactive)
	elif _pressed:
		_set_pressed(false)
		# Sliding off the card before letting go cancels the tap
		if Rect2(Vector2.ZERO, _face.size).has_point(event.position):
			chosen.emit(self)

# The cards are dealt one after another, so they float out of step
func _set_floating(value: bool) -> void:
	if _float_tween:
		_float_tween.kill()
	elif not value:
		return
	var rest_y := -_face.size.y / 2.0
	_float_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if value:
		_float_tween.set_loops()
		_float_tween.tween_property(_face, "position:y", rest_y - FLOAT_HEIGHT, FLOAT_TIME)
		_float_tween.tween_property(_face, "position:y", rest_y, FLOAT_TIME)
	else:
		_float_tween.tween_property(_face, "position:y", rest_y, 0.15)

func _set_pressed(value: bool) -> void:
	if _pressed == value:
		return
	_pressed = value
	_face.theme_type_variation = &"CardPanelPressed" if value else &"CardPanel"
	if _press_tween:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_property(_face, "scale", Vector2.ONE * (PRESSED_SCALE if value else 1.0), 0.1)

func play_roll(outcome: int) -> void:
	if _rows.is_empty():
		return
	if _rows.size() == 1:
		await _flash_row(0)
		return

	var steps := _rows.size() * 3 + outcome
	var delay := 0.04
	for step in steps + 1:
		_highlight_row(step % _rows.size())
		await get_tree().create_timer(delay).timeout
		delay *= 1.12
	await _flash_row(outcome)
	for i in _rows.size():
		if i != outcome:
			create_tween().tween_property(_rows[i], "modulate:a", 0.35, 0.3)

func _flash_row(index: int) -> void:
	_highlight_row(index)
	var row := _rows[index]
	row.pivot_offset = row.size / 2.0
	var tw := create_tween()
	tw.tween_property(row, "scale", Vector2.ONE * 1.08, 0.12).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(row, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished

func _highlight_row(index: int) -> void:
	for i in _row_styles.size():
		_row_styles[i].bg_color = ROW_HIGHLIGHT_COLOR if i == index else ROW_COLOR

func _build_army_outcomes(army_reward: ArmyReward) -> void:
	var is_gamble := army_reward.get_outcome_count() > 1
	for i in army_reward.get_outcome_count():
		var outcome := army_reward.outcomes[i]
		var row := _make_row()
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 4)
		row.add_child(h)

		if is_gamble:
			var chance := _make_small_label("%d%%" % roundi(army_reward.get_outcome_chance(i) * 100))
			chance.custom_minimum_size.x = 56
			h.add_child(chance)
		for piece_type in outcome.remove_types:
			var icon := _add_icon(h, piece_type)
			icon.self_modulate = Color(1, 0.55, 0.55)
		if not outcome.remove_types.is_empty():
			h.add_child(_make_small_label("→"))
		for piece_type in outcome.add_types:
			_add_icon(h, piece_type)
		if outcome.remove_types.is_empty() and outcome.add_types.is_empty():
			h.add_child(_make_small_label("Nothing"))

func _make_row() -> PanelContainer:
	var row := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = ROW_COLOR
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	row.add_theme_stylebox_override("panel", style)
	row.custom_minimum_size.y = ICON_SIZE.y + 8
	_outcomes.add_child(row)
	_rows.append(row)
	_row_styles.append(style)
	return row

func _add_icon(parent: Control, piece_type: Piece.Type) -> PieceIcon:
	var icon := PieceIcon.create(piece_type, ICON_SIZE)
	icon.pressed.connect(piece_pressed.emit)
	parent.add_child(icon)
	return icon

func _make_small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
