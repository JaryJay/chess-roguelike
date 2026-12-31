class_name ErrorCounter extends Logger

## Collects errors while added with OS.add_logger(). A script error or failed
## assert only aborts the function it happens in, so without this the remaining
## checks would be skipped silently.

var errors: Array[String] = []
var _mutex := Mutex.new()

func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_mutex.lock()
	errors.append("%s:%d %s" % [file, line, rationale if rationale else code])
	_mutex.unlock()
