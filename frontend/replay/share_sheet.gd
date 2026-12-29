class_name ShareSheet

## The phone's own share menu, from the plugin in addons/SharePlugin.
## Talks to the plugin directly, since it only exists in Android and iOS builds.

const SINGLETON := "SharePlugin"

static func is_available() -> bool:
	return Engine.has_singleton(SINGLETON)

## Shares only the text if there is no picture
static func open(title: String, text: String, picture_path: String) -> void:
	var data := {
		"title": title,
		"subject": title,
		"content": text,
		"mime_type": "text/plain",
	}
	if not picture_path.is_empty():
		data["file_path"] = picture_path
		data["mime_type"] = "image/png"
	Engine.get_singleton(SINGLETON).share(data)
