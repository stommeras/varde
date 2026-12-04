extends SceneTree
## Runs the test_*.gd files in tests/. Usage: godot --headless -s tests/run.gd [-- filter...]
## With filters, runs only the tests whose "file::method" contains one of them, for example
## "test_peaks" for one file or "::test_prominence" for one test. Set VARDE_TEST_SEEDS to check
## fewer islands (see test_case.gd). Exits with code 1 if any test fails.

const TestCase := preload("res://tests/test_case.gd")


func _init() -> void:
	var filters: PackedStringArray = OS.get_cmdline_user_args()
	var started: int = Time.get_ticks_msec()
	var failed: int = 0
	var passed: int = 0
	for file: String in DirAccess.get_files_at("res://tests"):
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failed += 1
			printerr("FAIL %s: does not load" % file)
			continue
		var file_started: int = Time.get_ticks_msec()
		var ran: bool = false
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_") or not _matches(filters, "%s::%s" % [file, name]):
				continue
			ran = true
			var case: TestCase = script.new()
			case.call(name)
			if case.failures.is_empty():
				passed += 1
			else:
				failed += 1
				for message: String in case.failures:
					printerr("FAIL %s::%s: %s" % [file, name, message])
		if ran:
			print("%s: %.1f s" % [file, (Time.get_ticks_msec() - file_started) / 1000.0])
	print("%d passed, %d failed on %d seeds in %.1f s" % [passed, failed, TestCase.SEEDS, (Time.get_ticks_msec() - started) / 1000.0])
	quit(1 if failed > 0 else 0)


static func _matches(filters: PackedStringArray, test: String) -> bool:
	if filters.is_empty():
		return true
	for filter: String in filters:
		if test.contains(filter):
			return true
	return false
