extends RefCounted
## ADR-035 설정 v3: 화면 모드 · 해상도 적용 (기기 설정, 런 세이브와 별개)
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

static func apply() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("editor_hint"):
		return
	var full := int(GameState.get_setting("window_mode", 0)) == 1
	var res: Vector2i = RESOLUTIONS[clampi(int(GameState.get_setting("resolution", 0)), 0, RESOLUTIONS.size() - 1)]
	if full:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# 화면보다 큰 해상도는 작업 영역 안으로 줄이고, 창을 화면 가운데에 놓는다.
	var screen := DisplayServer.window_get_current_screen()
	var area := DisplayServer.screen_get_usable_rect(screen)
	var size := Vector2i(mini(res.x, area.size.x), mini(res.y, area.size.y))
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(area.position + (area.size - size) / 2)
