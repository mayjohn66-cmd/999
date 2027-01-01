extends RefCounted
## 창 모드와 전체 화면 (기기 설정. 게임 저장과는 따로 둔다). 창은 마지막으로 끌어 놓은 크기로 다시 열린다.

static func apply() -> void:
	if DisplayServer.get_name()=="headless" or OS.has_feature("editor_hint"):
		return
	if int(GameState.get_setting("window_mode",0))==1:
		if DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# 화면보다 큰 창은 작업 영역 안으로 줄이고, 화면 가운데에 놓는다.
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var size := (GameState.get_setting("window_size") as Vector2i).min(area.size)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(area.position+(area.size-size)/2)

## 사람이 끌어서 바꾼 창 크기를 기억한다. 전체 화면이나 최대화한 크기는 기억하지 않는다.
static func remember() -> void:
	if DisplayServer.get_name()!="headless" and DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED:
		GameState.set_setting("window_size",DisplayServer.window_get_size())
