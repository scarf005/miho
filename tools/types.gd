extends SceneTree
## Compiles every script under src/ again with the unsafe_property_access and
## unsafe_method_access warnings raised to errors. Prints each member that a project class
## (a `class_name`) or Node does not have, as `path:line: message`, and exits 1 if there is
## one. Godot reports such a member, a misspelling or a missed rename, only by a warning
## that is off by default. Members used on Variant and on other engine classes pass.
## godot --headless --path . -s tools/types.gd

const ROOT := "res://src"
const WARNINGS: Array[String] = ["unsafe_property_access", "unsafe_method_access"]

var _missing := RegEx.create_from_string(
	'Parse Error: The (?:property|method) "[^"]+" is not present on the inferred type "([^"]+)"'
)


## Collects the errors reported while it is installed.
class Errors:
	extends Logger
	var lines: Array[String] = []

	func _log_error(
		_function: String,
		file: String,
		line: int,
		code: String,
		_rationale: String,
		_editor_notify: bool,
		_error_type: int,
		_script_backtrace: Array[ScriptBacktrace]
	) -> void:
		lines.append("%s:%d: %s" % [file.trim_prefix("res://"), line, code])


func _init() -> void:
	var paths := _scripts(ROOT)
	# Load each script once with the project's warnings first. Without this, a script that
	# uses a class fails on that class's own warnings.
	for path in paths:
		load(path)
	for warning in WARNINGS:
		ProjectSettings.set_setting("debug/gdscript/warnings/" + warning, 2)
	# Emit this signal to make the parser read the levels again. set_setting does not emit it
	# before the scripts below compile.
	ProjectSettings.settings_changed.emit()
	var classes := {&"Node": true}
	for row in ProjectSettings.get_global_class_list():
		classes[row.class] = true
	var errors := Errors.new()
	OS.add_logger(errors)
	for path in paths:
		var script := GDScript.new()
		script.source_code = FileAccess.get_file_as_string(path)
		script.take_over_path(path)
		script.reload()
	OS.remove_logger(errors)
	var found := 0
	for line in errors.lines:
		var hit := _missing.search(line)
		if hit != null and classes.has(StringName(hit.get_string(1))):
			print(line)
			found += 1
	quit(1 if found > 0 else 0)


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	return out
