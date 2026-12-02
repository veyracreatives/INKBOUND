extends SceneTree
## Checks the translations load and the format strings survive every language.

func _initialize() -> void:
	var fails := 0
	var kit: GDScript = load("res://ui/ui_kit.gd")
	var keys := ["PLAY", "LEVEL %d", "%d / %d XP to level %d", "Press back again to exit", "Daily reminder"]
	for loc in ["es", "pt", "fr", "de", "id", "hi"]:
		TranslationServer.set_locale(loc)
		for k in keys:
			var v: String = kit.t(k)
			if v == k and k != "LEVEL %d":
				print("FAIL [%s] untranslated: %s" % [loc, k]); fails += 1
			if k.count("%d") != v.count("%d"):
				print("FAIL [%s] placeholders: %s -> %s" % [loc, k, v]); fails += 1
		var s: String = kit.t("%d / %d XP to level %d") % [10, 50, 3]
		print(loc, ": ", kit.t("PLAY"), " | ", s, " | ", kit.plural("%d day", "%d days", "Next change in %d day(s)", 2))
	TranslationServer.set_locale("en")
	var en: String = kit.plural("Next change in %d day", "Next change in %d days", "Next change in %d day(s)", 1)
	if en != "Next change in 1 day":
		print("FAIL english plural: ", en); fails += 1
	print("LANG TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
