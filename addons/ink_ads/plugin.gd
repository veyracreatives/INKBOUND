@tool
extends EditorPlugin
## Hooks the InkAds .aar (built from android_plugins/ink_ads) and Google AdMob
## library into Android exports. Needs "Use Gradle Build" in the Android preset.

var _export: ExportPlugin


func _enter_tree() -> void:
	_export = ExportPlugin.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class ExportPlugin extends EditorExportPlugin:
	const NAME := "InkAds"
	# Keep in step with android_plugins/ink_ads/build.gradle.
	const DEPS := ["com.google.android.gms:play-services-ads:24.4.0", "com.google.android.play:review:2.0.2",
		"com.google.firebase:firebase-analytics:22.1.2"]

	func _get_name() -> String:
		return NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray(["ink_ads/bin/%s-%s.aar" % [NAME, "debug" if debug else "release"]])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS)
