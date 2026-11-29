@tool
extends EditorPlugin
## Hooks the InkBilling .aar (built from android_plugins/ink_billing) and Google's billing
## library into Android exports. Needs "Use Gradle Build" in the Android preset.

var _export: ExportPlugin


func _enter_tree() -> void:
	_export = ExportPlugin.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class ExportPlugin extends EditorExportPlugin:
	const NAME := "InkBilling"
	# Keep in step with android_plugins/ink_billing/build.gradle.
	const DEPS := ["com.android.billingclient:billing:8.0.0"]

	func _get_name() -> String:
		return NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray(["ink_billing/bin/%s-%s.aar" % [NAME, "debug" if debug else "release"]])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS)
