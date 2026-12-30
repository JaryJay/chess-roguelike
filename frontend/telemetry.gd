extends Node

## Sends anonymous gameplay data to server/, only if the player agreed to share it.
## Events wait on disk, so playing offline doesn't lose them. That's also where they stay until the
## player has been asked, which happens after their first fight.

## Nothing is collected, and players aren't asked, while this is empty
const URL := "https://checkrift-telemetry.jaryjay.workers.dev/events"
const MAX_QUEUED := 200
## The server rejects bigger requests
const BATCH_SIZE := 50
const TIMEOUT := 15.0

var url := URL
var queue_path := "user://telemetry.json"
var _queue: Array = []
var _sending := 0
var _http := HTTPRequest.new()

func _ready() -> void:
	_http.timeout = TIMEOUT
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--telemetry-url="):
			url = arg.trim_prefix("--telemetry-url=")
	if FileAccess.file_exists(queue_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(queue_path))
		if saved is Array:
			_queue = saved

func is_available() -> bool:
	return not url.is_empty()

func set_sharing(enabled: bool) -> void:
	Settings.save_share_data(enabled)
	if enabled:
		flush()
	else:
		_http.cancel_request()
		_sending = 0
		_queue.clear()
		_save_queue()

func track(event_name: String, stats: RunStats, data: Dictionary) -> void:
	var seq := stats.next_event_seq()
	if not is_available() or (Settings.asked_to_share_data and not Settings.share_data):
		return
	_queue.append({
		"run_id": stats.run_id,
		"seq": seq,
		"name": event_name,
		"version": ProjectSettings.get_setting("application/config/version"),
		"platform": OS.get_name(),
		"debug": OS.is_debug_build(),
		"data": data,
	})
	# The first ones may be on their way already
	while _queue.size() > MAX_QUEUED:
		_queue.remove_at(_sending)
	_save_queue()
	flush()

func flush() -> void:
	if not is_available() or not Settings.share_data or _sending > 0 or _queue.is_empty():
		return
	var batch := _queue.slice(0, BATCH_SIZE)
	var error := _http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST,
		JSON.stringify({"events": batch}))
	if error == OK:
		_sending = batch.size()

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var sent := _sending
	_sending = 0
	# Events the server refuses would be refused again, but anything else is worth another try later
	var delivered := result == HTTPRequest.RESULT_SUCCESS and code in [200, 204, 400, 413]
	if not delivered:
		return
	_queue = _queue.slice(sent)
	_save_queue()
	flush()

func _save_queue() -> void:
	if _queue.is_empty():
		if FileAccess.file_exists(queue_path):
			DirAccess.remove_absolute(queue_path)
		return
	var file := FileAccess.open(queue_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_queue))
