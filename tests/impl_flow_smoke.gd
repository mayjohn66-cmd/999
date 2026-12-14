extends SceneTree

## [IMPL] 실제 main.tscn(HUD·군집·디오라마)을 띄운 채 GameState로 여러 날을 진행하는 스모크 테스트.
## 연출 쪽 구독자가 모두 붙은 상태에서 30종·유일·판매 제한·마켓 퇴장·시위·세이브/로드 경로가 꼬이지 않는지 확인.
## 실행: HOME=$(mktemp -d) godot --headless --path . -s res://tests/impl_flow_smoke.gd
## 인자: -- [일수=14] [시드=777] [weak: 메타 0·강제 등장 없음 → 게임오버 경로 확인]   ·   결과: 마지막 줄 IMPL_FLOW_OK 또는 IMPL_FLOW_FAIL
## ⚠️ 출력에 SCRIPT ERROR 줄이 없는지도 함께 확인할 것 (엔진 오류는 종료 코드에 반영되지 않음)

var GS: Node
var _fails: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _check(cond: bool, label: String) -> void:
	if not cond:
		_fails += 1
		print("FAIL: ", label)

func _run() -> void:
	GS = root.get_node("GameState")
	GS.save_enabled = false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var max_days: int = int(args[0]) if args.size() > 0 else 14
	seed(int(args[1]) if args.size() > 1 else 777)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	GS.start_new_game_from_title()
	_check(GS.title_opening_sms and not GS.intro_throw_pending and GS.phase == GS.Phase.PARK_DAY, "ADR-023 새 게임 → SMS 오프닝 · 인트로 빵 없음")
	await _frames(3)   # headless 페일세이프 0s → Day 1 진입
	_check(not GS.title_active and not GS.title_transitioning, "오프닝 페일세이프 → Day 1")
	var weak: bool = args.size() > 2 and args[2] == "weak"
	GS.meta_levels = {} if weak else {"meta_rare": 5, "meta_cash": 3}
	GS._setup_fresh_run(true)
	GS.title_active = false
	GS.intro_throw_pending = false
	if not weak:
		GS.add_creature("pigeon_base", 30.0)
	await _frames(3)
	var hud: Node = main.get_node("IncHUD")
	var days: int = 0
	var guard: int = 0
	var forced_once: bool = weak
	while days < max_days and guard < max_days * 30:
		guard += 1
		match GS.phase:
			GS.Phase.PARK_DAY:
				if not forced_once:
					# 유일 6대장 + 희귀/영웅 이벤트가 HUD·군집 연출 경로를 지나가게 강제
					GS.debug_force_creatures.assign(["pigeon_emperor", "pigeon_mecha", "sparrow_owl", "seagull_squad",
						"crow_eagle", "rat_capybara", "cat_lucky", "cat_calico", "pigeon_hen", "sparrow_bushtit"])
					forced_once = true
				while GS.get_remaining_baits_count() > 0:
					var ctx: Dictionary = GS.begin_park_throw()
					if ctx.is_empty():
						break
					GS.resolve_park_throw(ctx)
					await _frames(2)
				if GS.day_finish_pending:
					GS.notify_throw_sequence_finished()
				await _frames(2)
			GS.Phase.PHONE_MARKET:
				hud.call("_refresh_market") if hud.has_method("_refresh_market") else null
				for c in IncData.CREATURES:
					if int(c["tier"]) in [1, 2, 3] and float(GS.army_counts.get(str(c["id"]), 0.0)) >= 1.0:
						GS.sell_creature_on_market(str(c["id"]), 1.0)
				_check(GS.get_market_sales_left() >= 0, "판매 횟수 음수 없음")
				for i in range(GS.market_baits.size()):
					GS.order_market_bait(i)
				GS.finish_phone_market()
				if GS.market_exit_pending:
					GS.notify_market_exit_finished()
				await _frames(2)
			GS.Phase.PROTEST:
				await _frames(2)
				GS.continue_after_protest()
				await _frames(2)
			GS.Phase.EVENT:
				GS.choose_event_option(true)
				await _frames(2)
			GS.Phase.HOME_PREP:
				GS.begin_home_entry()
				GS.set_home_input_locked(false)
				GS.unbox_all_parcels()
				while not GS.active_rat_choice.is_empty():
					GS.pick_rat_choice(0)
				while not GS.unboxed_equips.is_empty():
					GS.equip_unboxed(0, 1)
				GS.auto_fill_empty_bag_slots()
				GS.sleep_and_start_next_day()
				GS.consume_morning_report()
				days += 1
				await _frames(3)
			_:
				break
	_check(days >= mini(10, max_days) or GS.phase in [GS.Phase.GAME_OVER, GS.Phase.VICTORY], "여러 날 진행 (days=%d, phase=%d)" % [days, GS.phase])
	if not weak:
		_check(GS.get_active_unique_ids().size() >= 1, "유일 보유 상태로 진행")
	# 세이브/로드 왕복 (실제 파일)
	GS.save_enabled = true
	GS.save_game()
	var army: float = GS.get_total_army()
	_check(GS.load_game() and is_equal_approx(GS.get_total_army(), army), "세이브/로드 왕복 군단 보존")
	GS.save_enabled = false
	await _frames(5)
	print("days=%d phase=%d army=%s uniques=%s fails=%d" % [days, GS.phase, IncData.fmt_num(GS.get_total_army()), str(GS.get_active_unique_ids()), _fails])
	print("IMPL_FLOW_OK" if _fails == 0 else "IMPL_FLOW_FAIL")
	quit(0 if _fails == 0 else 1)
