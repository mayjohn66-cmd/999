extends Node3D
## [JUICE] No orphaned UI nodes after refreshes, and the Korean fonts keep their symbol fallback.
const UISkin = preload("res://scripts/ui_skin.gd")

func _ready() -> void:
	var ok := true
	Sfx.muted = true
	GameState.save_enabled = false
	GameState.settings_save_enabled = false
	GameState._setup_fresh_run(true)
	var main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.title_active = false
	for f: Font in [UISkin.BODY, UISkin.TITLE, FontScope.LAPTOP_REGULAR, FontScope.LAPTOP_BOLD]:
		for ch in "₩·●○↻→":
			if not f.has_char(ch.unicode_at(0)) and not f.fallbacks.any(func(x): return x.has_char(ch.unicode_at(0))):
				ok = false
				print("missing symbol ", ch, " in ", f.resource_path)
	if not str(ProjectSettings.get_setting("gui/theme/custom_font")).ends_with("Jua-Regular.ttf"):
		ok = false
		print("project font is not Korean")
	GameState._enter_phone_market()
	for i in 3:
		await get_tree().process_frame
	GameState._enter_home_prep("")
	var before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in 5:
		for t in ["bag", "wiki", "minwon"]:
			main._hud.laptop_os().tab = t
			main._hud.laptop_os().refresh()
	for i in 5:
		await get_tree().process_frame
	var leaked := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - before
	if leaked > 0:
		ok = false
		print("orphan nodes ", leaked)
	print("JUICE PERF ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
