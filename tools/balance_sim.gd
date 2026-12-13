extends SceneTree

## ============================================================================
## 📊 [IMPL] 헤드리스 밸런스 시뮬레이션 — 실제 GameState 규칙 그대로 자동 플레이
## 실행: HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd -- [runs] [seed] [nosell]
## 출력: 메타 프리셋별 1~8차 시위 도달률 / 1차 시도 돌파율 / 시위 시점 군단 중앙값 등
##
## 봇 정책 ("평균적인 플레이어" 가정 · 의도적으로 단순하게):
##  - 공원: 가방 먹이를 순서대로 전부 투척
##  - 마켓: 변종·희귀(1·2티어) 개체는 전부 판매(머릿수 영향 미미),
##          돈이 ₩6,000 미만이고 군단이 이번 목표의 1.5배를 넘으면 기본종도 일부 판매.
##          먹이는 큰 것부터 살 수 있는 만큼 구매, 장비는 우선순위표로 빈 슬롯/상위 교체만 구매,
##          ₩15,000 이상이면 새로고침 1회 후 다시 구매
##  - 집: 택배 전부 언박싱 → 쥐 2택1은 큰 먹이 → 장비 정책대로 장착/버리기 → 자동 채우기 → 잠들기
##  - 이벤트: A 선택(돈이 모자라면 B)
## ============================================================================

const EQUIP_PRIORITY: Array[String] = [
	"hat_catband", "acc_bell", "top_tank", "hat_baker", "top_apron", "bag_backpack",
	"acc_clip", "bag_lunch", "bag_plastic", "acc_cheese", "acc_phone", "hat_chick",
	"top_padding", "hat_captain", "top_vest", "bag_carrot", "hat_shades", "top_hoodie",
	"acc_coin", "bag_costco",
]
const MAX_DAYS: int = 80

var GS: Node
var sell_rares: bool = true   # 3번째 인자 "nosell" → 변종·희귀 개체를 팔지 않는 정책

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	GS = root.get_node("GameState")
	GS.save_enabled = false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 200
	var base_seed: int = int(args[1]) if args.size() > 1 else 20261213
	sell_rares = not (args.size() > 2 and args[2] == "nosell")
	print("봇 정책: 변종·희귀 개체 %s" % ("전부 판매" if sell_rares else "판매 안 함"))

	var presets: Array[Dictionary] = [
		{"name": "메타 Lv.0 (첫 판)", "meta": {}},
		{"name": "메타 중반 (가방2·시드3·희귀3·시세3·단골3·순경1)",
			"meta": {"meta_bag": 2, "meta_cash": 3, "meta_rare": 3, "meta_gold": 3, "meta_start_army": 3, "meta_police": 1}},
		{"name": "메타 만렙", "meta": {"meta_bag": 3, "meta_cash": 5, "meta_rare": 5, "meta_gold": 5, "meta_start_army": 5, "meta_police": 2}},
	]
	for preset in presets:
		_simulate_preset(preset, runs, base_seed)
	quit(0)

func _simulate_preset(preset: Dictionary, runs: int, base_seed: int) -> void:
	var n_dl: int = IncData.DEADLINES.size()
	var reached: Array[int] = []
	var cleared: Array[int] = []
	var first_try_clear: Array[int] = []
	var army_at_first_try: Array = []
	for _i in range(n_dl):
		reached.append(0)
		cleared.append(0)
		first_try_clear.append(0)
		army_at_first_try.append([])
	var victories: int = 0
	var victory_days: Array[int] = []
	var end_deadline: Array[int] = []
	var emergency_days: int = 0
	var total_days: int = 0
	var bag_fill_sum: float = 0.0

	for r in range(runs):
		seed(base_seed + r * 7919)
		GS.meta_levels = (preset["meta"] as Dictionary).duplicate()
		GS._setup_fresh_run(true)
		GS.title_active = false
		GS.intro_throw_pending = false
		var attempts: Dictionary = {}
		var day_guard: int = 0
		while day_guard < MAX_DAYS * 4:
			day_guard += 1
			match GS.phase:
				GS.Phase.PARK_DAY:
					bag_fill_sum += float(GS.get_bag_used_slots()) / float(GS.get_bag_capacity())
					total_days += 1
					_play_park()
				GS.Phase.PHONE_MARKET:
					_play_market()
					if GS.phase == GS.Phase.PROTEST:
						var di: int = GS.deadline_idx
						var a: int = int(attempts.get(di, 0)) + 1
						attempts[di] = a
						var ok: bool = bool(GS.last_protest_result.get("success", false))
						if a == 1:
							reached[di] += 1
							(army_at_first_try[di] as Array).append(float(GS.last_protest_result.get("army", 0.0)))
							if ok:
								first_try_clear[di] += 1
						if ok:
							cleared[di] += 1
				GS.Phase.PROTEST:
					GS.continue_after_protest()
				GS.Phase.EVENT:
					var opt_a: bool = true
					if str(GS.current_event.get("id", "")) == "rider_bag" and GS.money < 2500:
						opt_a = false
					GS.choose_event_option(opt_a)
				GS.Phase.HOME_PREP:
					if _play_home():
						emergency_days += 1
				GS.Phase.VICTORY:
					victories += 1
					victory_days.append(GS.total_day)
					break
				GS.Phase.GAME_OVER:
					break
			if GS.total_day > MAX_DAYS:
				break
		end_deadline.append(GS.deadline_idx)

	print("")
	print("==== %s · %d판 ====" % [str(preset["name"]), runs])
	print("엔딩(1억) 달성: %d/%d (%.1f%%)%s" % [victories, runs, 100.0 * victories / runs,
		("  · 평균 %.1f일" % _mean_i(victory_days)) if not victory_days.is_empty() else ""])
	print("비상 식빵을 받은 밤: %.1f%% · 평균 가방 채움률: %.0f%%" % [100.0 * emergency_days / maxf(1.0, total_days), 100.0 * bag_fill_sum / maxf(1.0, total_days)])
	print("| 차수 | 목표 | 도달률 | 1차 시도 돌파율 | 누적 돌파 | 1차 시도 군단 중앙값 | 목표 대비 |")
	print("| :-: | --: | --: | --: | --: | --: | --: |")
	for i in range(n_dl):
		var tgt: float = float(IncData.DEADLINES[i]["target"])
		var arr: Array = army_at_first_try[i]
		var med: float = _median(arr)
		var ft: String = ("%.0f%%" % (100.0 * first_try_clear[i] / reached[i])) if reached[i] > 0 else "-"
		var ratio: String = ("×%.2f" % (med / tgt)) if not arr.is_empty() else "-"
		print("| %d차 | %s | %.0f%% | %s | %.0f%% | %s | %s |" % [i + 1, IncData.fmt_num(tgt),
			100.0 * reached[i] / runs, ft, 100.0 * cleared[i] / runs,
			IncData.fmt_num(med) if not arr.is_empty() else "-", ratio])

func _play_park() -> void:
	var guard: int = 0
	while GS.get_remaining_baits_count() > 0 and guard < 40:
		guard += 1
		var ctx: Dictionary = GS.begin_park_throw()
		if ctx.is_empty():
			break
		GS.resolve_park_throw(ctx)
	if GS.phase == GS.Phase.PARK_DAY:
		if GS.day_finish_pending:
			GS.notify_throw_sequence_finished()
		else:
			GS.check_auto_finish_day()

func _play_market() -> void:
	var target: float = float(GS.get_deadline_def()["target"])
	# 1) 변종·희귀 개체 판매 (머릿수 1~2마리라 군단 영향 미미, 단가는 높음)
	for c in IncData.CREATURES:
		if sell_rares and int(c["tier"]) >= 1:
			var cid: String = str(c["id"])
			var n: float = float(GS.army_counts.get(cid, 0.0))
			if n >= 1.0:
				GS.sell_creature_on_market(cid, n)
	# 2) 돈이 부족하고 군단 여유가 있으면 기본종 일부 판매 (시위 당일은 판매 안 함)
	if GS.day_in_cycle < 3 and GS.money < 6000 and GS.get_total_army() > target * 1.5:
		var spare: float = GS.get_total_army() - target * 1.5
		for base_id in ["cat_base", "crow_base", "rat_base", "seagull_base", "sparrow_base", "pigeon_base"]:
			if GS.money >= 6000 or spare < 1.0:
				break
			var have: float = float(GS.army_counts.get(base_id, 0.0))
			var unit: int = GS.get_creature_sell_unit_price(base_id)
			var need_n: float = ceil(float(6000 - GS.money) / float(maxi(1, unit)))
			var sell_n: float = minf(minf(have, spare), need_n)
			if sell_n >= 1.0 and GS.sell_creature_on_market(base_id, sell_n):
				spare -= sell_n
	_buy_market_items()
	if GS.money >= 15000 and GS.reroll_market():
		_buy_market_items()
	GS.finish_phone_market()

func _buy_market_items() -> void:
	# 먹이: 큰 것부터, 내일 가방(+창고)을 채울 만큼만
	var want_slots: int = GS.get_bag_capacity() * 2
	var have_slots: int = 0
	for b in GS.pantry_baits:
		have_slots += int(IncData.get_bait(b)["size"])
	for p in GS.pending_parcels:
		if str(p.get("kind", "")) == "bait":
			have_slots += int(IncData.get_bait(str(p["id"]))["size"])
	var order: Array = []
	for i in range(GS.market_baits.size()):
		if str(GS.market_baits[i]) != "":
			order.append(i)
	order.sort_custom(func(a, b): return int(IncData.get_bait(GS.market_baits[a])["size"]) > int(IncData.get_bait(GS.market_baits[b])["size"]))
	for i in order:
		if have_slots >= want_slots:
			break
		var bid: String = GS.market_baits[i]
		if GS.order_market_bait(i):
			have_slots += int(IncData.get_bait(bid)["size"])
	# 장비: 우선순위표 기준 업그레이드만
	for i in range(GS.market_equips.size()):
		var eid: String = str(GS.market_equips[i])
		if eid != "" and _equip_is_upgrade(eid) and GS.money >= int(IncData.get_equip(eid)["price"]) + 1500:
			GS.order_market_equip(i)

func _equip_rank(eid: String) -> int:
	var r: int = EQUIP_PRIORITY.find(eid)
	return r if r >= 0 else 999

func _equip_is_upgrade(eid: String) -> bool:
	var slot: String = str(IncData.get_equip(eid)["slot"])
	if slot == "acc":
		var a1: String = str(GS.equipped.get("acc1", ""))
		var a2: String = str(GS.equipped.get("acc2", ""))
		if a1 == "" or a2 == "":
			return true
		return _equip_rank(eid) < maxi(_equip_rank(a1), _equip_rank(a2))
	var cur: String = str(GS.equipped.get(slot, ""))
	return cur == "" or _equip_rank(eid) < _equip_rank(cur)

## 반환: 그날 밤 비상 식빵을 받았는지
func _play_home() -> bool:
	var guard: int = 0
	while GS.get_home_parcel_count() > 0 and guard < 60:
		guard += 1
		if not GS.active_rat_choice.is_empty():
			var best: int = 0
			for j in range(GS.active_rat_choice.size()):
				if int(IncData.get_bait(GS.active_rat_choice[j])["size"]) > int(IncData.get_bait(GS.active_rat_choice[best])["size"]):
					best = j
			GS.pick_rat_choice(best)
		elif not GS.unboxed_equips.is_empty():
			var eid: String = GS.unboxed_equips[0]
			if _equip_is_upgrade(eid):
				var acc_num: int = 1
				if str(IncData.get_equip(eid)["slot"]) == "acc":
					acc_num = 1 if _equip_rank(str(GS.equipped.get("acc1", ""))) >= _equip_rank(str(GS.equipped.get("acc2", ""))) else 2
					# 빈 슬롯이 없으면 더 낮은 순위 소지품을 교체
					if str(GS.equipped.get("acc1", "")) != "" and str(GS.equipped.get("acc2", "")) != "":
						GS.equipped["acc%d" % acc_num] = ""
				GS.equip_unboxed(0, acc_num)
			else:
				GS.discard_unboxed(0)
		elif not GS.pending_parcels.is_empty():
			GS.unbox_parcel(0)
	var emergency: bool = GS.can_claim_emergency_rations()
	GS.auto_fill_empty_bag_slots()
	GS.sleep_and_start_next_day()
	return emergency

func _median(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var a: Array = arr.duplicate()
	a.sort()
	var m: int = a.size() / 2
	return float(a[m]) if a.size() % 2 == 1 else (float(a[m - 1]) + float(a[m])) * 0.5

func _mean_i(arr: Array[int]) -> float:
	var s: float = 0.0
	for v in arr:
		s += float(v)
	return s / maxf(1.0, float(arr.size()))
