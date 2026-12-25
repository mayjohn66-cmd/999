extends Node
## 게임 메뉴 [타이틀 화면으로] · [게임 종료]: 실제 씬 전환과 저장 파일로 확인한다. (임시 HOME에서만 실행)
## HOME=$(mktemp -d) godot --headless --fixed-fps 60 --quit-after 900 tests/juice_leave.tscn

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _save_text() -> String:
	return FileAccess.get_file_as_string(GameState.SAVE_PATH)

func _ready() -> void:
	if FileAccess.file_exists(GameState.SAVE_PATH):
		push_error("Refusing to touch an existing save. Run with a temporary HOME.")
		get_tree().quit(1)
		return
	Sfx.muted = true
	await get_tree().process_frame
	get_tree().current_scene = null     # 씬이 바뀌어도 이 테스트 노드는 남는다
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await _frames(6)
	var main = get_tree().current_scene
	assert(GameState.title_active)
	# 타이틀에서 연 메뉴에는 [타이틀 화면으로]가 없다
	main._hud.toggle_settings()
	assert(main._hud._settings_panel.visible and not main._hud._settings_panel.title_button.visible)
	assert(main._hud._settings_panel.quit_button.visible)
	main._hud.toggle_settings()
	GameState.save_before_leaving()
	assert(not FileAccess.file_exists(GameState.SAVE_PATH), "nothing to save on the title")
	# 진행 중인 게임 → 302호 → 메뉴 → 타이틀
	GameState.restart_full_run()
	GameState.total_day = 9
	GameState.money = 4321
	GameState.pantry_baits.assign(["bread_salt"])
	GameState._enter_home_prep()
	await _frames(10)
	main._hud.toggle_settings()
	assert(main._hud._settings_panel.title_button.visible)
	main._hud._settings_panel.title_button.pressed.emit()
	await _frames(8)
	var again = get_tree().current_scene
	assert(again != main and not is_instance_valid(main), "the scene is opened again")
	assert(GameState.title_active and again._hud._title_layer.visible and GameState.has_saved_run)
	var saved := _save_text()
	assert(saved.contains("4321"))
	# 타이틀에서 종료해도 저장은 그대로
	GameState.save_before_leaving()
	assert(_save_text() == saved, "quitting on the title keeps the run")
	GameState.continue_game_from_title()
	await _frames(4)
	assert(GameState.total_day == 9 and GameState.money == 4321 and GameState.pantry_baits == ["bread_salt"])
	assert(GameState.phase == GameState.Phase.HOME_PREP)
	print("JUICE_LEAVE_OK")
	get_tree().quit()
