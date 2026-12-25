extends Node

## ============================================================================
## 빌리전 v5.5 게임 상태 (Autoload: GameState) — ADR-042 · ADR-043 · ADR-044
## 날짜 · 페이즈 · 마감 · 게임오버 · 동물 판매가 없다. 광장 한 곳에서 실시간으로 돌아간다.
##
##   begin_throw() → bait_throw_started → (손과 먹이가 날아감) → resolve_throw(ctx)
##     → 새가 늘고 result.coins가 바닥에 떨어짐 → 주우면 collect(값)
##   쥐 도우미: helper_throw(id) → resolve_throw(ctx)   (먹이는 공짜)
##
## 연출은 시그널만 듣는다. 규칙과 숫자는 IncData와 이 파일에만 있다.
## ============================================================================

const SAVE_PATH := "user://billigeon_v5_save.json"
const SAVE_VERSION := 5
const AUTOSAVE_SECONDS := 12.0
## 기기 설정은 저장 파일과 따로 둔다 (새 게임을 시작해도 남는다)
const SETTINGS_PATH := "user://gugudan_settings.cfg"
const SWARM_DENSITY_SCALE: Array[float] = [0.5, 0.75, 1.0]   # ADR-021 군집 밀도
const SWARM_DENSITY_NAMES: Array[String] = ["낮음", "보통", "높음"]
const SETTING_DEFAULTS := {"swarm_density": 1, "window_mode": 0, "resolution": 0,
	"master_vol": 85, "bgm_vol": 70, "sfx_vol": 90, "look_speed": 50}
const SETTING_RANGES := {"swarm_density": [0, 2], "window_mode": [0, 1], "resolution": [0, 2],
	"master_vol": [0, 100], "bgm_vol": [0, 100], "sfx_vol": [0, 100], "look_speed": [0, 100]}

signal state_changed                                   # 화면을 새로 그릴 일이 있음 (한 프레임에 한 번)
signal birds_changed(total: int, added: int)
signal money_changed(balance: int, delta: int, reason: String)
signal stock_changed
signal bait_throw_started(ctx: Dictionary)
signal throw_resolved(ctx: Dictionary, result: Dictionary)
signal milestone_reached(stage: int)                   # 1 ~ 9
signal goal_reached                                    # 10억 마리 (한 번만)
signal helper_changed(id: String, level: int)
signal upgrade_changed(id: String, level: int)
signal equip_bought(id: String)
signal collector_arrived(id: String)
signal fever_changed(mult: float, seconds: float)
signal skin_changed(id: String, on: bool)
signal settings_changed(key: String, value: Variant)
signal title_pickup_started
signal title_dismissed
signal title_requested

# --- 저장되는 값 -------------------------------------------------------------
var birds := {}                 # 계열 → 마릿수
var money := 0
var money_earned := 0           # 지금까지 번 돈 (월가 독수리 조건)
var ground_value := 0           # 바닥에 떨어져 아직 줍지 않은 동전 값
var stock := {}                 # 먹이 → 남은 던지기 횟수
var selected_bait := IncData.START_BAIT
var stage := 0                  # 지난 마일스톤 수
var helpers := {}               # 도우미 → 단계
var hearts := {}                # 도우미 → 캣콜링으로 쌓은 정
var upgrades := {}
var equips := {}
var collectors := {}            # 도감 동물 → 온 순서
var skins := {}                 # 스킨 → 켜짐
var counts := {}                # bread · snack · feed · throws · buys · coins · rummages · whistles · calls · pets
var liked := {}
var ending_seen := false
var play_seconds := 0.0

# --- 저장하지 않는 값 ---------------------------------------------------------
var throw_locked := false
var call_wait := 0.0
var has_saved_run := false
var save_enabled := true
var settings := SETTING_DEFAULTS.duplicate()
var settings_save_enabled := true
var paused := false             # 메뉴가 열려 있음
var title_active := true
var title_transitioning := false
var title_opening_sms := false
var title_transition_failsafe_sec := 8.0
var throw_failsafe_sec := 5.0   # 연출이 정산을 부르지 못해도 먹이를 잃지 않게
var _title_serial := 0
var _throw_serial := 0
var _pending := {}              # 던진 번호 → ctx
var _carry := {}                # 소수점 아래 마릿수
var _fevers := {}               # 이유 → [배율, 남은 초]
var _calico := 0.0
var _touched := false
var _dirty := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		title_transition_failsafe_sec = 0.0
	_rng.randomize()
	_load_settings()
	reset_run()
	has_saved_run = FileAccess.file_exists(SAVE_PATH)

func _process(delta: float) -> void:
	advance(delta)

func in_play() -> bool:
	return not title_active and not title_transitioning

## 시간이 흐르면 바뀌는 것 전부. 시뮬레이션은 _process 대신 이것만 부른다.
func advance(delta: float) -> void:
	if not in_play() or paused:
		return
	play_seconds += delta
	call_wait = maxf(0.0, call_wait - delta)
	var level := helper_level("cat_calico")
	if level > 0:
		_calico += delta
		if _calico >= IncData.CALICO_EVERY:
			_calico = 0.0
			start_fever("calico", IncData.CALICO_MULT, IncData.CALICO_SECONDS + level - 1)
	if not _fevers.is_empty():
		var before := fever_mult()
		for key: String in _fevers.keys():
			_fevers[key][1] -= delta
			if _fevers[key][1] <= 0.0:
				_fevers.erase(key)
		if fever_mult() != before:
			fever_changed.emit(fever_mult(), fever_seconds())
	_dirty += delta
	if _dirty >= AUTOSAVE_SECONDS:
		save_game()

func _touch() -> void:
	if _touched:
		return
	_touched = true
	(func() -> void:
		_touched = false
		state_changed.emit()).call_deferred()

## ============================================================================
## 새 판 · 타이틀
## ============================================================================
func reset_run() -> void:
	birds = {}
	_carry = {}
	for id in IncData.SPECIES_IDS:
		birds[id] = 0
		_carry[id] = 0.0
	money = 0
	money_earned = 0
	ground_value = 0
	stock = {IncData.START_BAIT: IncData.START_STOCK}
	selected_bait = IncData.START_BAIT
	stage = 0
	helpers = {}
	hearts = {}
	upgrades = {}
	equips = {}
	collectors = {}
	skins = {}
	counts = {}
	liked = {}
	ending_seen = false
	play_seconds = 0.0
	throw_locked = false
	call_wait = 0.0
	_pending = {}
	_fevers = {}
	_calico = 0.0
	_dirty = 0.0
	paused = false
	_touch()

func start_new_game_from_title() -> void:
	reset_run()
	_begin_title_transition(true)

func continue_game_from_title() -> void:
	if load_game():
		_begin_title_transition(false)
	else:
		start_new_game_from_title()

## 새 게임이면 불합격 문자 장면을 보여 준 뒤, 이어하기면 바로 광장으로 간다.
## 연출이 끝나면 finish_title_transition()을 부른다. 부르지 않아도 몇 초 뒤 시작한다.
func _begin_title_transition(sms: bool) -> void:
	title_opening_sms = sms
	title_transitioning = true
	_title_serial += 1
	title_pickup_started.emit()
	_arm(title_transition_failsafe_sec, _on_title_failsafe.bind(_title_serial))

func _on_title_failsafe(serial: int) -> void:
	if serial == _title_serial and title_transitioning:
		finish_title_transition()

func finish_title_transition() -> void:
	if not title_active and not title_transitioning:
		return
	title_transitioning = false
	title_active = false
	title_opening_sms = false
	title_dismissed.emit()
	save_game()
	_touch()

func save_before_leaving() -> void:
	if in_play():
		save_game()

func return_to_title() -> void:
	if not in_play():
		return
	save_before_leaving()
	title_active = true
	reset_run()
	title_requested.emit()

## time_scale의 영향을 받지 않는 타이머. 0초 이하면 다음 순간 바로 부른다.
func _arm(sec: float, cb: Callable) -> void:
	if sec <= 0.0 or not is_inside_tree():
		cb.call_deferred()
	else:
		get_tree().create_timer(sec, true, false, true).timeout.connect(cb)

## ============================================================================
## 보너스 계산
## ============================================================================
func birds_total() -> int:
	var sum := 0
	for id in IncData.SPECIES_IDS:
		sum += int(birds[id])
	return sum

func helper_level(id: String) -> int:
	return int(helpers.get(id, 0))

func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func has_equip(id: String) -> bool:
	return equips.has(id)

func has_collector(id: String) -> bool:
	return collectors.has(id)

func count(id: String) -> int:
	return int(counts.get(id, 0))

func _tally(id: String, by := 1) -> void:
	counts[id] = count(id) + by

## 가진 장비의 보너스 합
func fx(key: String) -> float:
	var sum := 0.0
	for id: String in equips:
		sum += float(IncData.get_equip(id).get("fx", {}).get(key, 0.0))
	return sum

func hype() -> float:
	return 1.0 if stage == 0 else float(IncData.MILESTONES[stage - 1].hype)

func species_mult(id: String) -> float:
	var m := 1.0 + fx(id)
	if (id == "pigeon" and has_collector("hen")) or (id == "sparrow" and has_collector("bushtit")) \
			or (id == "seagull" and has_collector("duck")):
		m *= 1.5
	return m

func bird_mult() -> float:
	var m := hype() * fever_mult()
	var cheese := helper_level("cat_cheese")
	if cheese > 0:
		m *= 1.25 + .03 * (cheese - 1)
	if has_collector("lucky"):
		m *= 2.0
	return m

func coin_mult() -> float:
	var m := (1.0 + .15 * upgrade_level("coin")) * (1.0 + fx("coin"))
	var raccoon := helper_level("cat_raccoon")
	if raccoon > 0:
		m *= 2.0 + .1 * (raccoon - 1)
	if has_collector("lucky"):
		m *= 2.0
	return m

func chain_chance() -> float:
	return IncData.CHAIN_BASE + (IncData.CHAIN_PENGUIN if has_collector("penguin") else 0.0)

func throw_speed() -> float:
	return 1.0 + .12 * upgrade_level("speed")

func pick_radius() -> float:
	return IncData.PICK_RADIUS + IncData.PICK_STEP * upgrade_level("magnet")

func start_fever(why: String, mult: float, seconds: float) -> void:
	_fevers[why] = [mult, maxf(seconds, float(_fevers.get(why, [0.0, 0.0])[1]))]
	fever_changed.emit(fever_mult(), fever_seconds())
	_touch()

func fever_mult() -> float:
	var best := 1.0
	for f: Array in _fevers.values():
		best = maxf(best, f[0])
	return best

func fever_seconds() -> float:
	var left := 0.0
	for f: Array in _fevers.values():
		if f[0] == fever_mult():
			left = maxf(left, f[1])
	return left

## ============================================================================
## 먹이: 사기 · 고르기 · 던지기
## ============================================================================
func bait_open(id: String) -> bool:
	return stage >= int(IncData.get_bait(id).stage)

func bait_price(id: String) -> int:
	return roundi(float(IncData.get_bait(id).price) * (1.0 - fx("discount")))

## 덤을 포함해 한 묶음으로 던질 수 있는 횟수. 큰 빵은 남는 조각이 없게 크기의 배수로 준다.
func bait_clicks(id: String) -> int:
	var bait := IncData.get_bait(id)
	var size := int(bait.size)
	return ceili(float(bait.clicks) * (1.0 + fx("extra")) / size) * size

func buy_bait(id: String, bundles := 1) -> bool:
	var price := bait_price(id) * bundles
	if bundles < 1 or not bait_open(id) or money < price:
		return false
	var was_empty := stock_total() == 0
	_spend(price, "bait")
	stock[id] = stock_of(id) + bait_clicks(id) * bundles
	_tally("buys")
	if was_empty or stock_of(selected_bait) == 0:
		selected_bait = id
	stock_changed.emit()
	_touch()
	return true

func stock_of(id: String) -> int:
	return int(stock.get(id, 0))

func stock_total() -> int:
	var sum := 0
	for n: int in stock.values():
		sum += n
	return sum

## 먹이 바에 놓이는 순서: 가진 것만, 데이터 순서대로
func stock_list() -> Array[String]:
	var out: Array[String] = []
	for bait in IncData.BAITS:
		if stock_of(bait.id) > 0:
			out.append(bait.id)
	return out

func select_bait(id: String) -> bool:
	if stock_of(id) <= 0:
		return false
	if selected_bait != id:
		selected_bait = id
		stock_changed.emit()
		_touch()
	return true

func select_step(by: int) -> void:
	var list := stock_list()
	if not list.is_empty():
		select_bait(list[posmod(list.find(selected_bait) + by, list.size())])

func selected_def() -> Dictionary:
	return IncData.get_bait(selected_bait)

## 큰 빵을 뜯어 던지는 중이면 몇 번째 조각인지 (0 = 새것)
func portion_of(id: String) -> int:
	var size := int(IncData.get_bait(id).size)
	return posmod(-stock_of(id), size)

func can_throw() -> bool:
	return in_play() and not throw_locked and stock_of(selected_bait) > 0

func begin_throw() -> Dictionary:
	if not can_throw():
		return {}
	var id := selected_bait
	var bait := IncData.get_bait(id)
	var portion := portion_of(id)
	var free := _rng.randf() < fx("free")
	if not free:
		stock[id] = stock_of(id) - 1
	_throw_serial += 1
	throw_locked = true
	_tally("throws")
	_tally(bait.family)
	var last := stock_of(id) == 0
	if last:
		stock.erase(id)
	var ctx := {
		"throw_id": _throw_serial, "bait_def": bait, "helper": "", "share": 1.0 + .25 * upgrade_level("handful"),
		"pieces": 1 + mini(2, upgrade_level("handful")), "portion": portion, "portions": int(bait.size),
		"is_last": last, "tank": int(bait.size) == 3 and has_equip("top_tank"), "clip": free,
	}
	_pending[_throw_serial] = ctx
	if last:
		var left := stock_list()
		if not left.is_empty():
			selected_bait = left[0]
	stock_changed.emit()
	bait_throw_started.emit(ctx)
	_arm(throw_failsafe_sec, _settle_late.bind(_throw_serial))
	_check_collectors()
	_touch()
	return ctx

## 손이 다음 먹이를 집을 수 있게 됐다. 날아가는 먹이의 정산과는 따로 풀린다.
func unlock_throw(throw_id: int) -> void:
	if throw_id == _throw_serial:
		throw_locked = false

func _settle_late(throw_id: int) -> void:
	if _pending.has(throw_id):
		resolve_throw(_pending[throw_id])

## 쥐 도우미가 던질 먹이. 먹이는 공짜고 재고를 쓰지 않는다.
func helper_throw(id: String) -> Dictionary:
	var def := IncData.get_helper(id)
	var level := helper_level(id)
	if level < 1 or def.get("kind", "") != "rat":
		return {}
	var baits: Array = def.baits
	return {"throw_id": -1, "bait_def": IncData.get_bait(baits[_rng.randi() % baits.size()]), "helper": id,
		"share": IncData.RAT_SHARE * (1.0 + IncData.RAT_LEVEL * (level - 1)), "pieces": 1, "tank": false, "clip": false}

## 쥐가 다음 먹이를 던지기까지 걸리는 시간
func helper_interval(id: String) -> float:
	return float(IncData.get_helper(id).get("every", 3.0)) / (2.0 if has_collector("capybara") else 1.0) / (1.0 + fx("rat_speed"))

func helper_throws_twice() -> bool:
	return _rng.randf() < fx("rat_double")

## 먹이가 땅에 닿아 새들이 먹었다.
## 돌려주는 값: birds 늘어난 수, by 계열별, coins 떨어질 동전 값, gold 황금 지폐 값, chain 친구를 데려왔는지
func resolve_throw(ctx: Dictionary) -> Dictionary:
	var by_hand: bool = ctx.helper == ""
	if by_hand:
		if not _pending.has(ctx.throw_id):
			return {}
		_pending.erase(ctx.throw_id)
		unlock_throw(ctx.throw_id)
	else:
		_tally(ctx.bait_def.family)      # 쥐가 던진 빵과 과자도 도감 조건에 들어간다
	var bait: Dictionary = ctx.bait_def
	var chain := _rng.randf() < chain_chance()
	var base := float(bait.birds) * float(ctx.share) * bird_mult() * (2.0 if chain else 1.0)
	base *= 1.0 + fx(bait.family) + (fx("big") if int(bait.size) == 3 else 0.0) + (0.0 if by_hand else fx("rat"))
	var parts := 0
	for w: int in bait.mix:
		parts += w
	var wish := {}
	for i in 4:
		if bait.mix[i] > 0:
			wish[IncData.SPECIES_IDS[i]] = base * bait.mix[i] / parts
	if has_collector("owl"):
		wish["sparrow"] = float(wish.get("sparrow", 0.0)) + base * IncData.OWL_SPARROWS
	# 소수점 아래는 다음으로 넘기되, 합은 버리지 않는다 (식빵 카드의 "+5"면 실제로 5마리)
	var by := {}
	var sum := 0
	var exact := 0.0
	for id: String in wish:
		wish[id] = float(wish[id]) * species_mult(id)
		exact += wish[id]
		_carry[id] += wish[id]
		var whole := maxi(0, int(floorf(_carry[id] + .000001)))
		_carry[id] -= whole
		if whole > 0:
			by[id] = whole
			sum += whole
	while sum < int(floorf(exact + .000001)):
		var most: String = wish.keys()[0]
		for id: String in wish:
			if _carry[id] > _carry[most]:
				most = id
		_carry[most] -= 1.0
		by[most] = int(by.get(most, 0)) + 1
		sum += 1
	var value := float(bait.coin) * float(ctx.share) * coin_mult()
	if bait.family == "snack":
		value *= 1.0 + fx("snack_coin")
	var gold := 0
	if has_collector("eagle") and _rng.randf() < IncData.EAGLE_CHANCE:
		gold = roundi(value * IncData.EAGLE_BILLS)
	var coins := split_coins(roundi(value), 3 if by_hand else 1)
	ground_value += roundi(value) + gold
	var result := {"birds": sum, "by": by, "coins": coins, "gold": gold, "chain": chain}
	add_birds(by)
	throw_resolved.emit(ctx, result)
	return result

## 동전 값을 눈에 보이는 몇 개로 나눈다. 합은 그대로다.
func split_coins(value: int, most: int) -> Array[int]:
	var n := clampi(value / 100, 1, most)
	var out: Array[int] = []
	var each := value / n
	for i in n:
		out.append(each if i > 0 else value - each * (n - 1))
	return out

## 엔딩을 끝까지 보았다(건너뛴 것도). 이제부터는 끝없이 이어진다.
func note_ending() -> void:
	ending_seen = true
	save_game()

func add_birds(by: Dictionary) -> void:
	var sum := 0
	for id: String in by:
		birds[id] = int(birds[id]) + int(by[id])
		sum += int(by[id])
	if sum == 0:
		return
	var total := birds_total()
	birds_changed.emit(total, sum)
	while stage < IncData.MILESTONES.size() and total >= int(IncData.MILESTONES[stage].at):
		stage += 1
		milestone_reached.emit(stage)
		if stage == IncData.MILESTONES.size() and not ending_seen:
			goal_reached.emit()      # 엔딩을 다 보면 note_ending()이 불린다
	_check_collectors()
	_touch()

## ============================================================================
## 돈: 동전 줍기 · 뒤지기 · 길고양이 선물
## ============================================================================
func _earn(value: int, reason: String) -> void:
	money += value
	money_earned += value
	money_changed.emit(money, value, reason)
	_check_collectors()
	_touch()

func _spend(value: int, reason: String) -> void:
	money -= value
	money_changed.emit(money, -value, reason)

func collect(value: int, coins := 1) -> void:
	ground_value = maxi(0, ground_value - value)
	_tally("coins", coins)
	_earn(value, "coin")

## 벤치 밑 · 쓰레기통 · 화단 · 자판기 반환구: ₩100~500. 돈과 먹이가 0이어도 여기서 다시 시작한다.
func rummage() -> int:
	var value := _rng.randi_range(1, 5) * 100 * int(1.0 + fx("rummage"))
	_tally("rummages")
	_earn(value, "rummage")
	return value

## ============================================================================
## 캣콜링 (쭈쭈쭈~)
## ============================================================================
func call_cooldown() -> float:
	return IncData.CALL_COOLDOWN * (1.0 - fx("call"))

func can_call() -> bool:
	return in_play() and call_wait <= 0.0

func note_call() -> void:
	call_wait = call_cooldown()
	_tally("calls")

func note_whistle() -> void:
	_tally("whistles")

## 다음에 얼굴을 내밀 동물: 아직 동료가 아닌 도우미 중 하나. 다 모았으면 아무나 놀러 온다.
func next_stray() -> Dictionary:
	var pool: Array[Dictionary] = []
	for def in IncData.HELPERS:
		if stage >= int(def.stage) and helper_level(def.id) == 0:
			pool.append(def)
	if pool.is_empty():
		pool = [IncData.get_helper("cat_base"), IncData.get_helper("rat_base")]
	return pool[_rng.randi() % pool.size()]

func hearts_needed(id: String) -> int:
	return 1 + 2 * maxi(1, int(IncData.get_helper(id).stage))

## 다가온 길고양이·길쥐를 쓰다듬었다: 동전 선물, 짧은 피버, 정이 다 쌓이면 동료가 된다.
func pet_stray(id: String) -> Dictionary:
	var best := 0
	for bait in IncData.BAITS:
		if bait_open(bait.id):
			best = maxi(best, int(bait.coin))
	var gift := roundi(best * 3.0 * coin_mult() * (1.0 + fx("gift")) / 100.0) * 100
	start_fever("stray", IncData.STRAY_FEVER, IncData.STRAY_FEVER_SECONDS)
	var joined := false
	var need := hearts_needed(id)
	if helper_level(id) == 0:
		hearts[id] = int(hearts.get(id, 0)) + 1
		joined = hearts[id] >= need
		if joined:
			_set_helper(id, 1)
	ground_value += gift
	_tally("pets")
	_touch()
	return {"coins": split_coins(gift, 5), "hearts": mini(need, int(hearts.get(id, need))), "need": need, "joined": joined}

## ============================================================================
## 도우미 · 투척 강화 · 장비 · 스킨
## ============================================================================
func helper_open(id: String) -> bool:
	return stage >= int(IncData.get_helper(id).stage) or helper_level(id) > 0

func helper_price(id: String) -> int:
	return _round_price(float(IncData.get_helper(id).price) * pow(IncData.HELPER_GROW, helper_level(id)))

func buy_helper(id: String) -> bool:
	var price := helper_price(id)
	if not helper_open(id) or money < price:
		return false
	_spend(price, "helper")
	_set_helper(id, helper_level(id) + 1)
	return true

func _set_helper(id: String, level: int) -> void:
	helpers[id] = level
	helper_changed.emit(id, level)
	_check_collectors()
	_touch()

func upgrade_maxed(id: String) -> bool:
	return upgrade_level(id) >= int(IncData.get_upgrade(id).max)

func upgrade_price(id: String) -> int:
	var def := IncData.get_upgrade(id)
	return _round_price(float(def.price) * pow(float(def.grow), upgrade_level(id)))

func buy_upgrade(id: String) -> bool:
	var price := upgrade_price(id)
	if upgrade_maxed(id) or money < price:
		return false
	_spend(price, "upgrade")
	upgrades[id] = upgrade_level(id) + 1
	upgrade_changed.emit(id, upgrades[id])
	_touch()
	return true

func buy_equip(id: String) -> bool:
	var price := int(IncData.get_equip(id).price)
	if has_equip(id) or money < price:
		return false
	_spend(price, "equip")
	equips[id] = true
	equip_bought.emit(id)
	_touch()
	return true

## 앞의 두 자리만 남긴 깔끔한 값 (₩13,482 → ₩13,000)
func _round_price(v: float) -> int:
	var unit := maxf(10.0, pow(10.0, floorf(log(v) / log(10.0)) - 1.0))
	return int(roundf(v / unit) * unit)

func skin_open(id: String) -> bool:
	return has_collector(IncData.get_skin(id).from)

func skin_on(id: String) -> bool:
	return bool(skins.get(id, false))

func set_skin(id: String, on: bool) -> void:
	if not skin_open(id) or skin_on(id) == on:
		return
	skins[id] = on
	skin_changed.emit(id, on)
	_touch()

func helper_kinds(kind: String) -> int:
	var n := 0
	for def in IncData.HELPERS:
		n += int(def.kind == kind and helper_level(def.id) > 0)
	return n

## ============================================================================
## 수집 도감: 조건을 채우면 반드시 온다
## ============================================================================
func collector_progress(id: String) -> int:
	match id:
		"hen": return count("bread")
		"bushtit", "owl": return int(birds.sparrow)
		"duck": return count("snack")
		"eagle": return money_earned
		"capybara": return helper_kinds("rat")
		"penguin": return int(birds.seagull)
		"lucky": return count("coins")
		"santa": return int(birds.pigeon)
	return 0

func _collector_ready(id: String) -> bool:
	if collector_progress(id) < int(IncData.get_collector(id).need):
		return false
	match id:
		"penguin": return bait_open("feed_tuna")
		"lucky": return helper_kinds("cat") >= 3
	return true

func _check_collectors() -> void:
	for def in IncData.COLLECTORS:
		if not has_collector(def.id) and _collector_ready(def.id):
			collectors[def.id] = collectors.size() + 1
			collector_arrived.emit(def.id)
			_touch()

## ============================================================================
## 동네생활: 새가 늘수록 새 글이 보인다 (구경만 하고 보상은 없다)
## ============================================================================
func community_feed(limit := 12) -> Array[Dictionary]:
	var total := birds_total()
	var open: Array[Dictionary] = []
	for post in IncData.community_posts():
		if float(post.min_army) <= total and not String(post.text).contains("302호"):
			open.append(post)
	open.reverse()
	return open.slice(0, limit)

func toggle_like(id: String) -> bool:
	if liked.has(id):
		liked.erase(id)
	else:
		liked[id] = true
	return liked.has(id)

## ============================================================================
## 저장
## ============================================================================
func to_save() -> Dictionary:
	# 아직 날아가는 먹이는 던지기 전으로 적는다. 바로 이때 꺼도 잃지 않는다.
	var bag := stock.duplicate()
	for ctx: Dictionary in _pending.values():
		if not ctx.clip:
			bag[ctx.bait_def.id] = int(bag.get(ctx.bait_def.id, 0)) + 1
	var out := {"version": SAVE_VERSION, "stock": bag, "selected": selected_bait, "stage": stage, "helpers": helpers,
		"hearts": hearts, "upgrades": upgrades, "equips": equips.keys(), "collectors": collectors, "skins": skins,
		"liked": liked.keys(), "ending_seen": ending_seen, "play_seconds": play_seconds,
		"total": str(birds_total()), "money": str(money), "earned": str(money_earned), "ground": str(ground_value)}
	# JSON의 숫자는 실수라 큰 정수가 어긋난다. 마릿수와 돈은 글자로 적는다.
	var flock := {}
	for id: String in birds:
		flock[id] = str(birds[id])
	out["birds"] = flock
	var tally := {}
	for id: String in counts:
		tally[id] = str(counts[id])
	out["counts"] = tally
	return out

func save_game() -> void:
	_dirty = 0.0
	if not save_enabled:
		return
	# 다 쓴 뒤에 이름을 바꿔서, 저장 중에 꺼져도 예전 저장이 남는다.
	var f := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("저장 실패: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(to_save()))
	f.close()
	if DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH) == OK:
		has_saved_run = true

static func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return data if data is Dictionary and int(data.get("version", 0)) == SAVE_VERSION else {}

func load_game() -> bool:
	var data := read_save()
	if data.is_empty():
		return false
	from_save(data)
	return true

func from_save(data: Dictionary) -> void:
	reset_run()
	for id in IncData.SPECIES_IDS:
		birds[id] = maxi(0, int(str(data.get("birds", {}).get(id, "0"))))
	money = maxi(0, int(str(data.get("money", "0"))))
	money_earned = maxi(money, int(str(data.get("earned", "0"))))
	ground_value = maxi(0, int(str(data.get("ground", "0"))))
	stock = {}
	for id: String in data.get("stock", {}):
		if not IncData._find(IncData.BAITS, id).is_empty() and int(data.stock[id]) > 0:
			stock[id] = int(data.stock[id])
	stage = clampi(int(data.get("stage", 0)), 0, IncData.MILESTONES.size())
	helpers = _levels(data.get("helpers", {}), IncData.HELPERS)
	hearts = _levels(data.get("hearts", {}), IncData.HELPERS)
	upgrades = _levels(data.get("upgrades", {}), IncData.UPGRADES)
	for id: String in upgrades:
		upgrades[id] = mini(upgrades[id], int(IncData.get_upgrade(id).max))
	for id: String in data.get("equips", []):
		if not IncData.get_equip(id).is_empty():
			equips[id] = true
	collectors = _levels(data.get("collectors", {}), IncData.COLLECTORS)
	for id: String in data.get("skins", {}):
		if not IncData.get_skin(id).is_empty() and skin_open(id):
			skins[id] = bool(data.skins[id])
	for id: String in data.get("counts", {}):
		counts[id] = int(str(data.counts[id]))
	for id: String in data.get("liked", []):
		liked[id] = true
	ending_seen = bool(data.get("ending_seen", false))
	play_seconds = float(data.get("play_seconds", 0.0))
	selected_bait = str(data.get("selected", IncData.START_BAIT))
	if stock_of(selected_bait) == 0:
		var left := stock_list()
		selected_bait = left[0] if not left.is_empty() else IncData.START_BAIT
	_touch()

func _levels(from: Dictionary, rows: Array) -> Dictionary:
	var out := {}
	for id: String in from:
		if not IncData._find(rows, id).is_empty() and int(from[id]) > 0:
			out[id] = int(from[id])
	return out

## ============================================================================
## 기기 설정
## ============================================================================
func _load_settings() -> void:
	settings = SETTING_DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(SETTINGS_PATH) == OK and file.has_section("settings"):
		for key in file.get_section_keys("settings"):
			settings[key] = file.get_value("settings", key)
	for key: String in SETTING_RANGES:
		settings[key] = clampi(int(settings[key]), SETTING_RANGES[key][0], SETTING_RANGES[key][1])

func get_setting(key: String, default_value: Variant = null) -> Variant:
	return settings.get(key, SETTING_DEFAULTS.get(key, default_value))

func set_setting(key: String, value: Variant) -> void:
	if SETTING_RANGES.has(key):
		value = clampi(int(value), SETTING_RANGES[key][0], SETTING_RANGES[key][1])
	if settings.get(key) == value:
		return
	settings[key] = value
	if settings_save_enabled:
		var file := ConfigFile.new()
		for k: String in settings:
			file.set_value("settings", k, settings[k])
		file.save(SETTINGS_PATH)
	settings_changed.emit(key, value)

func get_swarm_density_scale() -> float:
	return SWARM_DENSITY_SCALE[int(get_setting("swarm_density"))]
