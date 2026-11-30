@tool
extends EditorPlugin
## Hooks the InkCrash .aar (built from android_plugins/ink_crash) and the Firebase
## Crashlytics libraries into Android exports. Needs "Use Gradle Build".

var _export: ExportPlugin


func _enter_tree() -> void:
	_export = ExportPlugin.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class ExportPlugin extends EditorExportPlugin:
	const NAME := "InkCrash"
	# Keep in step with android_plugins/ink_crash/build.gradle. (No quotes inside
	# platform(): Godot's Gradle template reads it as written.)
	const DEPS := [
		"platform(com.google.firebase:firebase-bom:34.0.0)",
		"com.google.firebase:firebase-crashlytics",
		"com.google.firebase:firebase-crashlytics-ndk",
	]

	func _get_name() -> String:
		return NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray(["ink_crash/bin/%s-%s.aar" % [NAME, "debug" if debug else "release"]])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS)
