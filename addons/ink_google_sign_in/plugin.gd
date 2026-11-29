@tool
extends EditorPlugin
## Hooks the InkGoogleSignIn .aar (built from android_plugins/ink_google_sign_in) and its
## Google libraries into Android exports. Needs "Use Gradle Build" in the Android preset.

var _export: ExportPlugin


func _enter_tree() -> void:
	_export = ExportPlugin.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class ExportPlugin extends EditorExportPlugin:
	const NAME := "InkGoogleSignIn"
	# Keep in step with android_plugins/ink_google_sign_in/build.gradle.
	const DEPS := [
		"androidx.credentials:credentials:1.5.0",
		"androidx.credentials:credentials-play-services-auth:1.5.0",
		"com.google.android.libraries.identity.googleid:googleid:1.1.1",
	]

	func _get_name() -> String:
		return NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray(["ink_google_sign_in/bin/%s-%s.aar" % [NAME, "debug" if debug else "release"]])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS)
