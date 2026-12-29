class_name TestTelemetry extends Node

## When run with the user arg --quit-after-tests the scene quits afterwards

const PORT := 18787

var _passed := 0
var _failed := 0
var _server := TCPServer.new()
var _status := 204
var _received: Array = []
var _connections: Array[StreamPeerTCP] = []
var _telemetry: Node

func _ready() -> void:
	var saved := FileAccess.get_file_as_bytes(Settings.SETTINGS_PATH)
	var had_settings := FileAccess.file_exists(Settings.SETTINGS_PATH)
	_server.listen(PORT, "127.0.0.1")

	await test_not_asked()
	await test_not_sharing()
	await test_sharing()
	await test_offline()
	await test_refused()
	await test_stop_sharing()
	test_resumed_run()
	_telemetry.set_sharing(false)
	DirAccess.remove_absolute(Settings.SETTINGS_PATH)
	if had_settings:
		FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE).store_buffer(saved)

	print("TestTelemetry: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _process(_delta: float) -> void:
	if _server.is_connection_available():
		_connections.append(_server.take_connection())
	for connection: StreamPeerTCP in _connections.duplicate():
		connection.poll()
		var available := connection.get_available_bytes()
		if available == 0:
			continue
		var request := connection.get_utf8_string(available)
		_received.append_array(JSON.parse_string(request.get_slice("\r\n\r\n", 1))["events"])
		connection.put_data(("HTTP/1.1 %d X\r\nContent-Length: 0\r\nConnection: close\r\n\r\n" % _status).to_utf8_buffer())
		_connections.erase(connection)

## Like restarting the game, which keeps the settings and unsent events
func _restart(port: int = PORT) -> void:
	if _telemetry:
		_telemetry.free()
	_received.clear()
	Settings.load_user_settings()
	_telemetry = load("res://frontend/telemetry.gd").new()
	_telemetry.queue_path = "user://test_telemetry.json"
	add_child(_telemetry)
	_telemetry.url = "http://127.0.0.1:%d/events" % port

func _wait() -> void:
	await get_tree().create_timer(0.5).timeout

func test_not_asked() -> void:
	for share: bool in [true, false]:
		DirAccess.remove_absolute(Settings.SETTINGS_PATH)
		_restart()
		_check(not Settings.share_data and not Settings.asked_to_share_data, "not asked: the default")
		_telemetry.track("run_started", RunStats.new(), {})
		_restart()
		_telemetry.flush()
		await _wait()
		_check(_received.is_empty(), "not asked: nothing sent")
		_check(FileAccess.file_exists(_telemetry.queue_path), "not asked: kept on the device")
		_telemetry.set_sharing(share)
		await _wait()
		_check(_received.size() == (1 if share else 0), "not asked: %s" % ("sent after agreeing" if share else "not sent after declining"))
		_check(not FileAccess.file_exists(_telemetry.queue_path), "not asked: nothing left on the device")

func test_not_sharing() -> void:
	_restart()
	_telemetry.track("run_started", RunStats.new(), {})
	await _wait()
	_check(_received.is_empty(), "not sharing: nothing sent")
	_check(not FileAccess.file_exists(_telemetry.queue_path), "not sharing: nothing stored")

func test_sharing() -> void:
	_telemetry.set_sharing(true)
	var stats := RunStats.new()
	for i in 60:
		_telemetry.track("fight_ended", stats, {"fight": i})
	await _wait()
	_check(_received.map(func(e): return int(e["seq"])) == range(60), "sharing: all sent once, in order")
	_check(_received.all(func(e): return e["run_id"] == stats.run_id), "sharing: same run")
	_check(not FileAccess.file_exists(_telemetry.queue_path), "sharing: nothing left to send")

func test_offline() -> void:
	_restart(PORT + 1)
	_check(Settings.share_data and Settings.asked_to_share_data, "offline: choice remembered")
	_telemetry.track("run_started", RunStats.new(), {})
	await _wait()
	_restart()
	_telemetry.flush()
	await _wait()
	_check(_received.size() == 1, "offline: sent after a restart")

func test_refused() -> void:
	for status: int in [500, 400]:
		_status = status
		_telemetry.track("run_started", RunStats.new(), {})
		await _wait()
		var kept := FileAccess.file_exists(_telemetry.queue_path)
		_check(kept == (status == 500), "refused: %s after a %d" % ["kept" if status == 500 else "dropped", status])
	_status = 204

func test_stop_sharing() -> void:
	_restart(PORT + 1)
	_telemetry.track("run_started", RunStats.new(), {})
	_telemetry.set_sharing(false)
	_check(not FileAccess.file_exists(_telemetry.queue_path), "stop sharing: unsent data deleted")
	_restart()
	_telemetry.flush()
	await _wait()
	_check(_received.is_empty() and Settings.asked_to_share_data, "stop sharing: remembered")

func test_resumed_run() -> void:
	var stats := RunStats.new()
	stats.next_event_seq()
	stats.moves = 5
	stats.start_fight()
	stats.moves = 9
	var data := stats.to_dict()
	var loaded := RunStats.from_dict(data)
	_check(loaded.run_id == stats.run_id and loaded.next_event_seq() == 1, "resumed run: numbering goes on")
	_check(loaded.fight_moves() == 4, "resumed run: fight goes on")
	for key: String in ["run_id", "event_count", "fight_start_moves", "fight_start_seconds"]:
		data.erase(key)
	_check(RunStats.from_dict(data).run_id.length() == 32, "resumed run: older saves still load")
