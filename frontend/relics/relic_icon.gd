class_name RelicIcon extends TextureRect

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_relic(relic: Relic) -> void:
	texture = texture_for(relic)

static func texture_for(relic: Relic) -> Texture2D:
	return load("res://frontend/relics/textures/%s.tres" % relic.id)
