extends "res://tests/test_case.gd"
## Scans the source files for the code rules a check can enforce. It builds no islands, so
## `-- test_conventions` runs in about a second.

const TESTS_DIR: String = "res://tests"
const TEST_HELPERS: PackedStringArray = ["run.gd", "test_case.gd"]
const COLOR_FILES: PackedStringArray = ["res://world/ramps.gd", "res://world/glow.gd"]

## A call to the engine's global random functions. `rng.randi()` has a receiver and passes.
static var _global_random: RegEx = RegEx.create_from_string(
		"(?<![\\w.])(randi|randf|randi_range|randf_range|randfn|randomize|rand_from_seed|seed)\\s*\\(")

## A color written as a value instead of taken from a ramp. `Color(ramp_color, alpha)` passes
## because its first argument is a name, not a number or a string. So does `Color8(ramp, ...)`,
## which packs a ramp index into a pixel for a shader to read back.
static var _literal_color: RegEx = RegEx.create_from_string(
		"\\bColor8?\\(\\s*[\\d.\"'\\-)]|\\bColor\\.(html|hex|hex64|from_hsv|from_ok_hsl|from_rgbe9995|from_string)\\(|\\bColor\\.[A-Z][A-Z_]+\\b")

## UI text set to a literal. A translation key in capitals passes, because Godot translates a
## control's text when it matches a key.
static var _literal_text: RegEx = RegEx.create_from_string(
		"\\b(text|tooltip_text|placeholder_text|title)\\s*=\\s*\"(?![A-Z0-9_]*\")\\p{L}")


func test_every_script_loads() -> void:
	for path: String in _files("res://", [".gd"]):
		var script: GDScript = load(path)
		expect(script != null and script.can_instantiate(), "%s does not load. Fix the parse error or the warning that project.godot sets to error." % path)


func test_the_generator_has_no_global_random_and_no_nodes() -> void:
	for path: String in _files("res://generator", [".gd"]):
		_expect_no_match(path, _global_random, "the global random functions break the same-seed-same-island rule. Pass a seeded RandomNumberGenerator or a seed value instead")
		var base: StringName = (load(path) as GDScript).get_instance_base_type()
		expect(not ClassDB.is_parent_class(base, "Node"), "%s extends %s. Keep nodes out of generator/, so it runs in tests and on a background thread." % [path, base])


func test_colors_come_from_the_ramps() -> void:
	for path: String in _files("res://", [".gd"]):
		if path not in COLOR_FILES:
			_expect_no_match(path, _literal_color, "write colors only in world/ramps.gd, or derive them from a ramp color")


func test_ui_text_goes_through_tr() -> void:
	for path: String in _files("res://", [".gd", ".tscn"]):
		if not path.begins_with("res://debug/"):
			_expect_no_match(path, _literal_text, "put UI text in locale/strings.csv and show it with tr() and its key")


func test_every_script_has_its_uid() -> void:
	for path: String in _files("res://", [".gd", ".gdshader"]):
		expect(FileAccess.file_exists(path + ".uid"), "%s has no .uid file. Run godot --headless --import and commit the .uid with the script." % path)
	for path: String in _files("res://", [".uid"]):
		expect(FileAccess.file_exists(path.trim_suffix(".uid")), "%s has no script. Delete it with its script." % path)


func test_tests_holds_only_tests() -> void:
	for file: String in DirAccess.get_files_at(TESTS_DIR):
		var source: String = file.trim_suffix(".uid")
		var allowed: bool = (source.begins_with("test_") and source.ends_with(".gd")) or source in TEST_HELPERS
		expect(allowed, "tests/%s is not a test. Delete a throwaway probe and its .uid once you are done with it." % file)
	for dir: String in DirAccess.get_directories_at(TESTS_DIR):
		expect(false, "tests/%s/ is not a test. Delete throwaway probes once you are done with them." % dir)


func _expect_no_match(path: String, pattern: RegEx, rule: String) -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	for i: int in lines.size():
		if pattern.search(lines[i].get_slice("#", 0)) != null:
			expect(false, "%s:%d: %s." % [path, i + 1, rule])


## Every file under a folder with one of the extensions. Skips hidden folders such as .godot/ and
## folders Godot ignores, such as site/.
static func _files(dir: String, extensions: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		for extension: String in extensions:
			if file.ends_with(extension):
				found.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		var path: String = dir.path_join(sub)
		if not sub.begins_with(".") and not FileAccess.file_exists(path.path_join(".gdignore")):
			found.append_array(_files(path, extensions))
	return found
