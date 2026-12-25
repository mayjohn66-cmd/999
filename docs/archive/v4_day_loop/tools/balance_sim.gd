extends SceneTree

## ============================================================================
## [IMPL] 헤드리스 밸런스 시뮬레이션 — 실제 GameState 규칙 그대로 자동 플레이
## 실행: HOME=$(mktemp -d) godot --headless --path . -s res://tools/balance_sim.gd -- [runs] [seed] [need|nosell|greedy|greedyall|base] [bread|pigeon|sparrow] [intro2]
## 출력: 메타 프리셋별 1~10차 시위 도달률 / 1차 시도 돌파율 / 시위 시점 군단 중앙값 등
##
## 봇 정책 ("평균적인 플레이어" 가정 · 의도적으로 단순하게):
##  - 공원: 가방 먹이를 순서대로 전부 투척
##  - 마켓(need): 시위 당일이 아니고 돈이 ₩6,000 미만이면 변종 → 희귀 → 영웅 → 기본종 순으로 (하루 3건, 거래당 부족분만큼) 판매하되,
##          판매 후 군단이 이번 목표의 1.3배 아래로 내려가면 멈춤
##          먹이는 큰 것부터 살 수 있는 만큼 구매, 장비는 우선순위표로 빈 슬롯/상위 교체만 구매,
##          ₩15,000 이상이면 새로고침 1회 후 다시 구매
##  - 집: 택배 전부 언박싱 → 쥐 2택1은 큰 먹이 → 장비 정책대로 장착/버리기 → 자동 채우기 → 잠들기
##  - 이벤트: A 선택(돈이 모자라면 B)
##  - 유일(tier 4)은 greedyall 정책에서만 판매 (나머지 정책은 오라 유지를 위해 보유)
## ============================================================================

const EQUIP_PRIORITY: Array[String] = [
	"hat_catband", "acc_bell", "top_tank", "hat_baker", "top_apron", "bag_backpack",
	"acc_clip", "bag_lunch", "bag_plastic", "acc_cheese", "acc_phone", "hat_chick",
	"top_padding", "hat_captain", "top_vest", "bag_carrot", "hat_shades", "top_hoodie",
	"acc_coin", "bag_costco",
]
const BREAD_PRIORITY: Array[String] = [
	"hat_baker", "top_apron", "bag_backpack", "acc_coin", "acc_clip", "top_tank", "bag_lunch",
	"acc_phone", "hat_chick", "bag_plastic", "top_hoodie", "bag_carrot",
]
const MAX_DAYS: int = 80

var GS: Node
## 판매 정책 (3번째 인자): need(기본) = 돈이 부족할 때만 변종·희귀부터 판매 / nosell = 동물 판매 안 함 /
## greedy = 변종·희귀·영웅을 매일 전부 판매 (ADR-013 이전의 '공짜 돈' 플레이가 막혔는지 확인용) /
## greedyall = greedy + 유일까지 판매 (₩12,000 vs 영구 오라 비교용)
var intro_bonus: float = 0.0
var policy: String = "need"
var bread_only: bool = false
var focus: String = ""   # "pigeon" / "sparrow" / "" (빵 빌드 내 비둘기·참새 몰빵)
var bread_rerolls: int = 3

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	GS = root.get_node("GameState")
	GS.save_enabled = false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 200
	var base_seed: int = int(args[1]) if args.size() > 1 else 20261213
	policy = args[2] if args.size() > 2 else "need"
	# 4번째 인자 "intro2": 실제 게임의 오프닝 단골 비둘기 +2마리(complete_intro_throw)까지 반영
	intro_bonus = 2.0 if args.has("intro2") else 0.0
	# "bread": 비둘기·참새(빵 전용) 빌드 — 빵만 구매, 부족하면 새로고침(최대 3회), 쥐 먹이도 빵 우선, 빵 장비 우선
	bread_only = args.has("bread") or args.has("pigeon") or args.has("sparrow")
	# "pigeon": 소금빵 우선 + 비둘기 장비 / "sparrow": 소금빵 안 삼 + 참새 장비 (둘 다 빵 전용)
	focus = "pigeon" if args.has("pigeon") else ("sparrow" if args.has("sparrow") else "")
	var pol_name: Dictionary = {"need": "돈이 부족할 때만 판매", "nosell": "동물 판매 안 함", "greedy": "변종·희귀·영웅 매일 전부 판매 (유일 보유)", "greedyall": "유일 포함 특수 개체 매일 전부 판매", "base": "기본 비둘기·참새만 빵값만큼 소량 판매 (군단 3% 이내 · 권장 기준)"}
	print("봇 정책: %s" % str(pol_name.get(policy, policy)))

	var presets: Array[Dictionary] = [
		{"name": "메타 Lv.0 (첫 판)", "meta": {}},
		{"name": "메타 중반 (가방2·시드3·희귀3·시세3·단골3)",
			"meta": {"meta_bag": 2, "meta_cash": 3, "meta_rare": 3, "meta_gold": 3, "meta_start_army": 3}},
		{"name": "메타 만렙", "meta": {"meta_bag": 2, "meta_cash": 5, "meta_rare": 5, "meta_gold": 5, "meta_start_army": 5}},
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
	var uniq_total: int = 0
	var uniq_dist: Array[int] = [0, 0, 0, 0]       # 0 / 1 / 2 / 3+ 마리
	var uniq_family: Dictionary = {}               # base -> 소환한 판 수
	var uniq_first_day: Array[int] = []            # 첫 유일 소환일
	var uniq_by_deadline: Array[float] = []        # 차수별 1차 시도 시위 시점 누적 소환 수 합
	var uniq_by_deadline_n: Array[int] = []
	for _j in range(n_dl):
		uniq_by_deadline.append(0.0)
		uniq_by_deadline_n.append(0)

	for r in range(runs):
		seed(base_seed + r * 7919)
		GS.meta_levels = (preset["meta"] as Dictionary).duplicate()
		GS._setup_fresh_run(true)
		GS.title_active = false
		GS.intro_throw_pending = false
		if intro_bonus > 0.0:
			GS.add_creature("pigeon_base", intro_bonus)
		var attempts: Dictionary = {}
		var first_uniq_day: int = -1
		var day_guard: int = 0
		while day_guard < MAX_DAYS * 4:
			day_guard += 1
			match GS.phase:
				GS.Phase.PARK_DAY:
					bag_fill_sum += float(GS.get_bag_used_slots()) / float(GS.get_bag_capacity())
					total_days += 1
					_play_park()
					if first_uniq_day < 0 and GS.get_summoned_unique_count() > 0:
						first_uniq_day = GS.total_day
				GS.Phase.PHONE_MARKET:
					_play_market()
					if GS.phase == GS.Phase.PROTEST:
						var di: int = GS.deadline_idx
						var a: int = int(attempts.get(di, 0)) + 1
						attempts[di] = a
						var ok: bool = bool(GS.last_protest_result.get("success", false))
						if a == 1:
							reached[di] += 1
							uniq_by_deadline[di] += float(GS.get_summoned_unique_count())
							uniq_by_deadline_n[di] += 1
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
		var us: int = GS.get_summoned_unique_count()
		uniq_total += us
		uniq_dist[mini(us, 3)] += 1
		for k in GS.summoned_uniques.keys():
			uniq_family[str(k)] = int(uniq_family.get(str(k), 0)) + 1
		if first_uniq_day > 0:
			uniq_first_day.append(first_uniq_day)

	print("")
	print("==== %s · %d판 ====" % [str(preset["name"]), runs])
	print("엔딩(999,999,999) 달성: %d/%d (%.1f%%)%s" % [victories, runs, 100.0 * victories / runs,
		("  · 평균 %.1f일" % _mean_i(victory_days)) if not victory_days.is_empty() else ""])
	print("비상 식빵을 받은 밤: %.1f%% · 평균 가방 채움률: %.0f%%" % [100.0 * emergency_days / maxf(1.0, total_days), 100.0 * bag_fill_sum / maxf(1.0, total_days)])
	print("유일 평균 소환: %.2f마리/판 · 분포 0마리 %.0f%% / 1마리 %.0f%% / 2마리 %.0f%% / 3마리+ %.0f%% · 첫 소환 평균 %s일차" % [
		float(uniq_total) / runs, 100.0 * uniq_dist[0] / runs, 100.0 * uniq_dist[1] / runs, 100.0 * uniq_dist[2] / runs, 100.0 * uniq_dist[3] / runs,
		("%.1f" % _mean_i(uniq_first_day)) if not uniq_first_day.is_empty() else "-"])
	var fam_txt: Array[String] = []
	for sp in ["pigeon", "sparrow", "crow", "seagull", "rat", "cat"]:
		fam_txt.append("%s %.0f%%" % [sp, 100.0 * int(uniq_family.get(sp, 0)) / runs])
	print("   계열별 소환 판 비율: " + " · ".join(fam_txt))
	print("| 차수 | 목표 | 도달률 | 1차 시도 돌파율 | 누적 돌파 | 1차 시도 군단 중앙값 | 목표 대비 | 시위 시점 유일 평균 |")
	print("| :-: | --: | --: | --: | --: | --: | --: | --: |")
	for i in range(n_dl):
		var tgt: float = float(IncData.DEADLINES[i]["target"])
		var arr: Array = army_at_first_try[i]
		var med: float = _median(arr)
		var ft: String = ("%.0f%%" % (100.0 * first_try_clear[i] / reached[i])) if reached[i] > 0 else "-"
		var ratio: String = ("×%.2f" % (med / tgt)) if not arr.is_empty() else "-"
		var ud: String = ("%.2f" % (uniq_by_deadline[i] / uniq_by_deadline_n[i])) if uniq_by_deadline_n[i] > 0 else "-"
		print("| %d차 | %s | %.0f%% | %s | %.0f%% | %s | %s | %s |" % [i + 1, IncData.fmt_num(tgt),
			100.0 * reached[i] / runs, ft, 100.0 * cleared[i] / runs,
			IncData.fmt_num(med) if not arr.is_empty() else "-", ratio, ud])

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
	if policy == "greedy" or policy == "greedyall":
		# ADR-016: 하루 판매 3건 → 총액이 큰 묶음부터 3건 (각 종을 전부 한 번에)
		var max_tier: int = 4 if policy == "greedyall" else 3
		var cands: Array = []
		for c in IncData.CREATURES:
			if int(c["tier"]) >= 1 and int(c["tier"]) <= max_tier:
				var cid: String = str(c["id"])
				var n: float = float(GS.army_counts.get(cid, 0.0))
				if n >= 1.0:
					cands.append([n * float(GS.get_creature_sell_unit_price(cid)), cid, n])
		cands.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
		for cd in cands:
			if GS.get_market_sales_left() <= 0:
				break
			GS.sell_creature_on_market(str(cd[1]), float(cd[2]))
	elif policy == "base":
		# 빵 빌드 현실 정책: 특수 개체는 보유, 기본 비둘기·참새만 '빵값만큼' 소량 판매 (군단의 SIM_BASE_PCT% 이내)
		var want_money: float = 12000.0
		var pct: float = 0.03
		var cap_n: float = floor(GS.get_total_army() * pct)
		for cid in ["pigeon_base", "sparrow_base"]:
			if GS.money >= want_money or GS.get_market_sales_left() <= 0 or cap_n < 1.0:
				break
			var have: float = float(GS.army_counts.get(cid, 0.0))
			var unit: int = GS.get_creature_sell_unit_price(cid)
			var n_sell: float = minf(minf(have, cap_n), ceil((want_money - float(GS.money)) / float(maxi(1, unit))))
			if n_sell >= 1.0:
				GS.sell_creature_on_market(cid, n_sell)
				cap_n -= n_sell
	elif policy == "need" and GS.day_in_cycle < 3:
		# 돈이 ₩6,000 미만이면 변종 → 희귀 → 영웅 → 기본종 순으로, 부족분만큼 한 거래로 묶어 판매 (하루 3건)
		var floor_army: float = target * 1.3
		var order: Array = []
		for t in [1, 2, 3, 0]:
			for c in IncData.CREATURES:
				if int(c["tier"]) == t:
					order.append(str(c["id"]))
		for cid in order:
			if GS.money >= 6000 or GS.get_market_sales_left() <= 0:
				break
			var have: float = float(GS.army_counts.get(cid, 0.0))
			if have < 1.0:
				continue
			var unit: int = GS.get_creature_sell_unit_price(cid)
			var n_sell: float = minf(have, ceil(float(6000 - GS.money) / float(maxi(1, unit))))
			# 군단 하한을 지키는 선까지 줄임
			while n_sell >= 1.0 and GS.get_total_army() - (n_sell + GS.preview_sell_departure(cid, n_sell)) < floor_army:
				n_sell = floor(n_sell * 0.5)
			if n_sell >= 1.0:
				GS.sell_creature_on_market(cid, n_sell)
	_buy_market_items()
	if bread_only:
		var rr: int = 0
		while rr < bread_rerolls and _bread_slots_short() and GS.money >= 1000 + 1800 and GS.reroll_market():
			rr += 1
			_buy_market_items()
	elif GS.money >= 15000 and GS.reroll_market():
		_buy_market_items()
	GS.finish_phone_market()

func _bread_slots_short() -> bool:
	var have: int = 0
	for b in GS.pantry_baits:
		have += int(IncData.get_bait(b)["size"])
	for p in GS.pending_parcels:
		if str(p.get("kind", "")) == "bait":
			have += int(IncData.get_bait(str(p["id"]))["size"])
	return have < GS.get_bag_capacity() * 2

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
	order.sort_custom(func(a, b): return _bait_key(GS.market_baits[a]) > _bait_key(GS.market_baits[b]))
	for i in order:
		if have_slots >= want_slots:
			break
		var bid: String = GS.market_baits[i]
		if bread_only and str(IncData.get_bait(bid)["family"]) != "bread":
			continue
		if focus == "sparrow" and bid == "bread_salt":
			continue
		if focus == "pigeon" and bid == "bread_soboro":
			continue
		if GS.order_market_bait(i):
			have_slots += int(IncData.get_bait(bid)["size"])
	# 장비: 우선순위표 기준 업그레이드만
	for i in range(GS.market_equips.size()):
		var eid: String = str(GS.market_equips[i])
		if eid != "" and _equip_is_upgrade(eid) and GS.money >= int(IncData.get_equip(eid)["price"]) + 1500:
			GS.order_market_equip(i)

func _bait_key(bid: String) -> int:
	var k: int = int(IncData.get_bait(bid)["size"])
	if focus == "pigeon" and bid == "bread_salt":
		k += 10
	if focus == "sparrow" and bid == "bread_soboro":
		k += 10
	return k

const PIGEON_PRIORITY: Array[String] = ["hat_baker", "top_apron", "bag_backpack", "acc_coin", "acc_clip", "top_tank", "bag_lunch", "acc_phone", "bag_plastic", "bag_carrot"]
const SPARROW_PRIORITY: Array[String] = ["hat_chick", "top_hoodie", "bag_backpack", "acc_coin", "acc_clip", "top_tank", "acc_phone", "bag_plastic", "bag_carrot"]

func _rat_score(bid: String) -> int:
	var b: Dictionary = IncData.get_bait(bid)
	return int(b["size"]) + (10 if bread_only and str(b["family"]) == "bread" else 0)

func _equip_rank(eid: String) -> int:
	var pr: Array[String] = EQUIP_PRIORITY
	if bread_only:
		pr = PIGEON_PRIORITY if focus == "pigeon" else (SPARROW_PRIORITY if focus == "sparrow" else BREAD_PRIORITY)
	var r: int = pr.find(eid)
	return r if r >= 0 else 999

func _equip_is_upgrade(eid: String) -> bool:
	if bread_only and _equip_rank(eid) >= 999:
		return false   # 빵 빌드는 빌드에 안 맞는 장비를 사지 않음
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
				if _rat_score(GS.active_rat_choice[j]) > _rat_score(GS.active_rat_choice[best]):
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
