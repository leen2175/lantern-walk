extends SceneTree
## Run: godot --headless --path . --script res://tests/web_template_classes.gd
## The slim Web template leaves out most engine classes. The editor still has them all, so
## a scene that uses a left-out class works everywhere except in the Web build. Catch it here.

const PROFILE := "res://web/template/slim.gdbuild"
const SOURCE_DIRS: Array[String] = ["res://scenes", "res://scripts"]
## Class trees removed by disabled_build_options rather than by disabled_classes.
const OPTION_CLASSES: Array[String] = [
	"Node3D", "NavigationAgent2D", "NavigationLink2D", "NavigationObstacle2D",
	"NavigationRegion2D", "NavigationPolygon",
]


func _initialize() -> void:
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	var missing := {}
	for entry in profile["disabled_classes"] + OPTION_CLASSES:
		missing[StringName(entry)] = true
	var words := RegEx.create_from_string("\\b[A-Z]\\w+\\b")
	var checked := {}
	var failures := 0
	for dir in SOURCE_DIRS:
		for file in DirAccess.get_files_at(dir):
			if not (file.ends_with(".tscn") or file.ends_with(".gd")):
				continue
			for found in words.search_all(_code_only(dir.path_join(file))):
				var used := StringName(found.get_string())
				if not ClassDB.class_exists(used):
					continue
				checked[used] = true
				if _is_missing(used, missing):
					failures += 1
					push_error("%s uses %s, which the slim Web template leaves out. See docs/web-template.md." % [file, used])
	if checked.size() < 10:
		failures += 1
		push_error("Found only %d engine classes; the scan is broken." % checked.size())
	print("web_template_classes: %d engine classes checked, %d failures" % [checked.size(), failures])
	quit(1 if failures > 0 else 0)


func _is_missing(used: StringName, missing: Dictionary) -> bool:
	while used != &"":
		if missing.has(used):
			return true
		used = ClassDB.get_parent_class(used)
	return false


## Scenes name classes in type="..." only, and scripts outside of strings and comments.
## Node names such as "Tree" are also class names, so they must not count.
func _code_only(path: String) -> String:
	var kept := PackedStringArray()
	var type_attr := RegEx.create_from_string("\\btype=\"(\\w+)\"")
	var string_literal := RegEx.create_from_string("\"[^\"]*\"")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if path.ends_with(".tscn"):
			for found in type_attr.search_all(line):
				kept.append(found.get_string(1))
		else:
			kept.append(string_literal.sub(line, "", true).get_slice("#", 0))
	return "\n".join(kept)
