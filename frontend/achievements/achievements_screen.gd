class_name AchievementsScreen extends CanvasLayer

const ROW_SCENE := preload("res://frontend/achievements/achievement_row.tscn")

@onready var _notice: Label = %Notice
@onready var _rows: GridContainer = %Rows
@onready var _store_button: Button = %StoreButton

func _ready() -> void:
	for achievement in AchievementLibrary.achievements:
		_rows.add_child(ROW_SCENE.instantiate())
	_refresh()
	Achievements.changed.connect(_refresh)
	var store := Achievements.store
	# Still takes up space without a store, which keeps the title centred
	_store_button.modulate.a = 1.0 if store else 0.0
	_store_button.disabled = store == null
	if store:
		_store_button.text = store.display_name
		_store_button.pressed.connect(store.open)
		store.open_failed.connect(func(message: String): _notice.text = message)

func _refresh() -> void:
	var unlocked := AchievementLibrary.achievements.filter(Achievements.is_unlocked).size()
	_notice.text = "%d of %d unlocked" % [unlocked, AchievementLibrary.achievements.size()]
	for i in _rows.get_child_count():
		_rows.get_child(i).show_achievement(AchievementLibrary.achievements[i])

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		_on_back_button_pressed()

func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
