extends Node

## ============================================================================
## 빌리전 v5.8 게임 상태 (Autoload: GameState) — ADR-042 · 043 · 044 · 046 · 047 · 048 · 049
## 날짜 · 페이즈 · 마감 · 게임오버 · 동물 판매가 없다. 광장 한 곳에서 실시간으로 돌아간다.
##
##   begin_throw() → bait_throw_started → (손과 먹이가 날아감) → resolve_throw(ctx)
##     → 비둘기가 늘고 result.coins가 바닥에 떨어짐 → 주우면 collect(값)
##   쥐와 햄스터: worker_throw(id) → resolve_throw(ctx)   (먹이는 공짜)
##   자동 살포기: dispenser_fired → dispenser_throw(id) → resolve_throw(ctx)   (먹이는 공짜)
##   떼로 느는 것은 비둘기뿐이다. 나머지 동물 28종은 조건을 채우면 한 마리씩 와서 살며 늘 보너스를 준다.
##
## 연출은 시그널만 듣는다. 규칙과 숫자는 IncData와 이 파일에만 있다.
## 상태를 바꾸는 일은 던지기 · 휘파람 · 줍기 · 사기마다 함수 하나다 (나중에 함께하기를 붙일 때 그대로 감싼다).
## ============================================================================

const SAVE_PATH := "user://billigeon_v5_save.json"
const SAVE_VERSION := 6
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
signal pigeons_changed(total: int, added: int)
signal money_changed(balance: int, delta: int, reason: String)
signal stock_changed
signal bait_throw_started(ctx: Dictionary)
signal throw_resolved(ctx: Dictionary, result: Dictionary)
signal milestone_reached(stage: int)                   # 1 ~ 9
signal goal_reached                                    # 10억 마리 (한 번만)
signal tier_unlocked(index: int)                       # 새 종류의 비둘기가 처음 온다 (1 ~ 7)
signal companion_unlocked(id: String)                  # 동물 동료가 처음 온다 (28종, 한 번씩)
signal worker_grew(id: String, level: int)
signal upgrade_changed(id: String, level: int)
signal tool_changed(id: String)                        # 손에 든 도구가 바뀜 (사면 바로 든다)
signal tool_bought(id: String)
signal dispenser_grew(id: String, level: int)          # 살포기를 세우거나(1) 키움
signal dispenser_fired(dispenser_id: String, pieces: int)   # 살포기가 먹이를 뿌릴 때가 됨
signal fever_changed(mult: float, seconds: float)
signal skin_unlocked(id: String)
signal skin_changed(id: String, on: bool)
signal settings_changed(key: String, value: Variant)
signal title_pickup_started
signal title_dismissed
signal title_requested

# --- 저장되는 값 -------------------------------------------------------------
var pigeons := 0
var money := 0
var money_earned := 0           # 지금까지 번 돈
var ground_value := 0           # 바닥에 떨어져 아직 줍지 않은 동전 값
var stock := {}                 # 먹이 → 남은 던지기 횟수
var selected_bait := IncData.START_BAIT
var stage := 0                  # 지난 마일스톤 수
var companions := {}            # 와 있는 동료 → 온 순서
var levels := {}                # 일하는 동료 → 단계 (오면 1)
var hearts := {}                # 길쥐 · 길고양이 → 캣콜링으로 쌓은 정
var upgrades := {}
var tools := {}                 # 산 손 도구
var equipped_tool_id := IncData.START_TOOL
var dispensers := {}            # 광장에 세운 살포기 → 단계 (세우면 1)
var skins := {}                 # 스킨 → 켜짐
var counts := {}                # throws · picked(손수 주운 동전) · rummages · whistles · calls · pets · buys
var liked := {}
var ending_seen := false
var play_seconds := 0.0

# --- 저장하지 않는 값 ---------------------------------------------------------
var throw_locked := false
var call_wait := 0.0
var whistle_wait := 0.0         # 다음 휘파람 피버까지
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
var _carry := 0.0               # 소수점 아래 마릿수
var _fevers := {}               # 이유 → [배율, 남은 초]
var _perks := {}                # 보너스 종류 → 와 있는 동료들의 값
var _auto_wait := {}            # 살포기 → 다음에 뿌리기까지 남은 초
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
	whistle_wait = maxf(0.0, whistle_wait - delta)
	if not _fevers.is_empty():
		var before := fever_mult()
		for key: String in _fevers.keys():
			_fevers[key][1] -= delta
			if _fevers[key][1] <= 0.0:
				_fevers.erase(key)
		if fever_mult() != before:
			fever_changed.emit(fever_mult(), fever_seconds())
	for id: String in dispensers:
		_auto_wait[id] = float(_auto_wait.get(id, IncData.get_dispenser(id).every)) - delta
		while _auto_wait[id] <= 0.0:
			_auto_wait[id] += IncData.get_dispenser(id).every
			dispenser_fired.emit(id, dispenser_pieces(id))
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
	pigeons = 0
	_carry = 0.0
	money = 0
	money_earned = 0
	ground_value = 0
	stock = {IncData.START_BAIT: IncData.START_STOCK}
	selected_bait = IncData.START_BAIT
	stage = 0
	companions = {}
	levels = {}
	hearts = {}
	_perks = {}
	upgrades = {}
	tools = {}
	equipped_tool_id = IncData.START_TOOL
	dispensers = {}
	_auto_wait = {}
	skins = {}
	counts = {}
	liked = {}
	ending_seen = false
	play_seconds = 0.0
	throw_locked = false
	call_wait = 0.0
	whistle_wait = 0.0
	_pending = {}
	_fevers = {}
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
func has_companion(id: String) -> bool:
	return companions.has(id)

func worker_level(id: String) -> int:
	return int(levels.get(id, 0))

func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func has_tool(id: String) -> bool:
	return id == IncData.START_TOOL or tools.has(id)

## 지금 손에 든 도구
func tool() -> Dictionary:
	return IncData.get_tool(equipped_tool_id)

func dispenser_level(id: String) -> int:
	return int(dispensers.get(id, 0))

func count(id: String) -> int:
	return int(counts.get(id, 0))

func _tally(id: String, by := 1) -> void:
	counts[id] = count(id) + by

## 와 있는 동료들의 보너스. 배수는 서로 곱하고(perk), 확률과 할인은 더한다(perk_sum).
func _perk_values(kind: String) -> Array:
	if _perks.is_empty():
		_perks[""] = []
		for def in IncData.companions():
			if companions.has(def.id):
				_perks.get_or_add(def.kind, []).append(def.value)
	return _perks.get(kind, [])

func perk(kind: String) -> float:
	var m := 1.0
	for value: float in _perk_values(kind):
		m *= value
	return m

func perk_sum(kind: String) -> float:
	var sum := 0.0
	for value: float in _perk_values(kind):
		sum += value
	return sum

## 내 스펙 열두 가지의 값. level을 주면 그 단계일 때를 미리 셈한다 (폰의 "지금 → 다음").
func ability(stat: String, level := -1) -> float:
	var def := IncData.upgrade_for(stat)
	var more: float = def.step * (upgrade_level(def.id) if level < 0 else level)
	match stat:
		"player_move_speed": return IncData.WALK + more                                # 걷는 속도(m/s). 달릴 때도 같은 만큼 는다
		"coin_pickup_radius": return IncData.PICK_RADIUS + more                        # 동전을 줍는 거리(m)
		"rummage_cooldown_mult": return IncData.RUMMAGE_COOLDOWN * (1.0 + more)        # 뒤진 곳이 다시 차는 시간(초)
		"whistle_radius": return (IncData.WHISTLE_RADIUS + more) * perk("whistle_radius_mult")
		"whistle_fever_mult": return (IncData.WHISTLE_FEVER + more) * perk("whistle_fever_mult")
		"whistle_fever_duration": return IncData.WHISTLE_FEVER_SECONDS + more
		"extra_throw_pieces", "pigeons_per_piece_bonus", "bait_stack_bonus": return more
	return 1.0 + more                                                                  # 나머지는 곱하는 값이다

## 이번 식사로 늘어나는 비둘기 = (먹이 기본 마릿수 + 빵 향기) × 도구나 살포기 × 동료들 × 피버
func bird_mult() -> float:
	return fever_mult() * perk("pigeon_gain_mult") * perk("pigeons_per_piece_mult") * perk("all_gain_mult") * perk("all_global_mult")

func coin_mult() -> float:
	return perk("coin_value_mult") * perk("all_coin_mult") * perk("all_global_mult")

## 한 번에 더 날아가는 먹이 조각. 내 스펙과 줄무늬 다람쥐는 사람이 던질 때만, 고슴도치는 쥐든 살포기든 누가 던져도 보탠다.
func extra_pieces(by_hand: bool) -> int:
	var n := int(ability("extra_throw_pieces")) if by_hand else 0
	for def in IncData.companions():
		if def.kind == "extra_bait_piece" and companions.has(def.id) and (by_hand or def.id != "chipmunk"):
			n += int(def.value)
	return n

## 던지는 빠르기: 내 스펙 "빠른 손목 스냅" × 손에 든 도구
func throw_speed() -> float:
	return tool().rate / ability("throw_cooldown_mult")

func pick_radius() -> float:
	return ability("coin_pickup_radius")

func whistle_radius() -> float:
	return ability("whistle_radius")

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
	return roundi(float(IncData.get_bait(id).price) * (1.0 - perk_sum("bait_cost_discount")))

## 덤을 포함해 한 묶음으로 던질 수 있는 횟수. 큰 빵은 남는 조각이 없게 크기의 배수로 준다.
func bait_clicks(id: String) -> int:
	var bait := IncData.get_bait(id)
	var size := int(bait.size)
	return ceili((float(bait.clicks) + ability("bait_stack_bonus")) / size) * size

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
	stock[id] = stock_of(id) - 1
	_throw_serial += 1
	throw_locked = true
	_tally("throws")
	var last := stock_of(id) == 0
	if last:
		stock.erase(id)
	var ctx := {
		"throw_id": _throw_serial, "bait_def": bait, "helper": "", "tool": tool(), "power": hand_power(), "share": 1.0,
		"coins": hand_coins(), "pieces": int(tool().pieces) + extra_pieces(true), "portion": portion, "portions": int(bait.size), "is_last": last,
	}
	_pending[_throw_serial] = ctx
	if last:
		var left := stock_list()
		if not left.is_empty():
			selected_bait = left[0]
	stock_changed.emit()
	bait_throw_started.emit(ctx)
	_arm(throw_failsafe_sec, _settle_late.bind(_throw_serial))
	_check_companions()
	_touch()
	return ctx

## 손이 다음 먹이를 집을 수 있게 됐다. 날아가는 먹이의 정산과는 따로 풀린다.
func unlock_throw(throw_id: int) -> void:
	if throw_id == _throw_serial:
		throw_locked = false

func _settle_late(throw_id: int) -> void:
	if _pending.has(throw_id):
		resolve_throw(_pending[throw_id])

## 쥐와 햄스터가 던질 먹이. 먹이는 공짜고 재고를 쓰지 않는다.
func worker_throw(id: String) -> Dictionary:
	var food: String = IncData.get_worker(id).get("food", "")
	var level := worker_level(id)
	if level < 1 or food == "":
		return {}
	var more := extra_pieces(false)
	return {"throw_id": -1, "bait_def": best_bait(food), "helper": id, "power": perk("auto_throw_pigeon_mult") * (1.0 + IncData.PIECE * more),
		"share": IncData.THROW_SHARE * (1.0 + IncData.THROW_LEVEL * (level - 1)), "coins": IncData.THROW_COINS, "pieces": 1 + more}

## 살포기가 한 번 뿌리는 빵. 먹이는 공짜고 재고를 쓰지 않는다. level을 주면 그 단계일 때를 미리 셈한다.
func dispenser_throw(id: String, level := dispenser_level(id)) -> Dictionary:
	if level < 1:
		return {}
	return {"throw_id": -1, "bait_def": best_bait("bread"), "helper": id, "share": IncData.DISPENSER_SHARE, "coins": IncData.DISPENSER_COINS,
		"power": IncData.get_dispenser(id).birds * (1.0 + IncData.DISPENSER_LEVEL * (level - 1)) * (1.0 + IncData.PIECE * extra_pieces(false)),
		"pieces": dispenser_pieces(id)}

func dispenser_pieces(id: String) -> int:
	return int(IncData.get_dispenser(id).pieces) + extra_pieces(false)

## 사람이 한 번 던지면 오는 비둘기의 배율: 손에 든 도구 × 더 날아가는 조각
func hand_power() -> float:
	return tool().birds * (1.0 + IncData.PIECE * extra_pieces(true))

## 사람이 한 번 던져 떨어지는 동전의 배율. 빨리 쏘는 도구는 그만큼 한 번에 떨어지는 동전이 적다.
func hand_coins() -> float:
	var gear := tool()
	return IncData.TOOL_COINS[gear.tier - 1] / gear.rate

## 이 먹이를 이만큼 던지면 오는 비둘기. 소수점 아래까지 센다.
func birds_for(bait: Dictionary, share: float, power := 1.0) -> float:
	return (float(bait.birds) + ability("pigeons_per_piece_bonus")) * share * power * bird_mult()

## 그 계열에서 지금 살 수 있는 가장 좋은 먹이. 마릿수가 같으면 나중에 열린 것을 고른다.
func best_bait(family: String) -> Dictionary:
	var best := {}
	for bait in IncData.BAITS:
		if bait.family == family and bait_open(bait.id) and int(bait.birds) >= int(best.get("birds", 0)):
			best = bait
	return best if not best.is_empty() else IncData.BAITS[0]

## 다음 먹이를 던지기까지 걸리는 시간
func worker_interval(id: String) -> float:
	return IncData.get_companion(id).value / perk("auto_throw_speed_mult")

## 동전 심부름을 얼마나 빨리 하는지 (1 = 갓 온 고양이)
func fetch_speed(id: String) -> float:
	return (1.0 + IncData.FETCH_LEVEL * maxi(0, worker_level(id) - 1)) * perk("harvest_speed_mult")

## 먹이가 땅에 닿아 비둘기들이 먹었다.
## 돌려주는 값: birds 늘어난 수, coins 떨어질 동전 값, lucky 부엉이 덕에 두 배로 왔는지
func resolve_throw(ctx: Dictionary) -> Dictionary:
	var by_hand: bool = ctx.helper == ""
	if by_hand:
		if not _pending.has(ctx.throw_id):
			return {}
		_pending.erase(ctx.throw_id)
		unlock_throw(ctx.throw_id)
	var bait: Dictionary = ctx.bait_def
	var lucky := _rng.randf() < perk_sum("tier_boost_chance")
	# 소수점 아래는 다음으로 넘긴다 (식빵 카드의 "+5"면 적어도 5마리)
	_carry += birds_for(bait, ctx.share, ctx.power) * (2.0 if lucky else 1.0)
	var gain := int(floorf(_carry + .000001))
	_carry = maxf(0.0, _carry - gain)
	var value := float(bait.coin) * float(ctx.share) * float(ctx.coins) * coin_mult()
	if _fevers.has("whistle"):
		value *= ability("whistle_coin_mult")
	var won := maxi(1, roundi(value / 10.0)) * 10
	ground_value += won
	var result := {"birds": gain, "coins": split_coins(won, IncData.TOOL_COIN_COUNT[ctx.tool.tier - 1] if by_hand else 1), "lucky": lucky}
	add_pigeons(gain)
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

func add_pigeons(n: int) -> void:
	if n <= 0:
		return
	var before := pigeons
	pigeons += n
	pigeons_changed.emit(pigeons, n)
	while stage < IncData.MILESTONES.size() and pigeons >= int(IncData.MILESTONES[stage].at):
		stage += 1
		milestone_reached.emit(stage)
		if stage == IncData.MILESTONES.size() and not ending_seen:
			goal_reached.emit()      # 엔딩을 다 보면 note_ending()이 불린다
	for tier in IncData.tiers():
		if before < tier.at and pigeons >= tier.at:
			tier_unlocked.emit(tier.index)
	for skin in IncData.SKINS:
		if before < skin.at and pigeons >= skin.at:
			skin_unlocked.emit(skin.id)
	_check_companions()
	_touch()

## ============================================================================
## 돈: 동전 줍기 · 뒤지기 · 길고양이 선물
## ============================================================================
func _earn(value: int, reason: String) -> void:
	money += value
	money_earned += value
	money_changed.emit(money, value, reason)
	_check_companions()
	_touch()

func _spend(value: int, reason: String) -> void:
	money -= value
	money_changed.emit(money, -value, reason)

## 동전을 주웠다. 고양이와 강아지가 물어 온 것은 손수 주운 수에 넣지 않는다.
func collect(value: int, by_hand := true) -> void:
	ground_value = maxi(0, ground_value - value)
	if by_hand:
		_tally("picked")
	_earn(value, "coin")

## 벤치 밑 · 쓰레기통 · 화단 · 자판기 반환구: ₩100~500. 돈과 먹이가 0이어도 여기서 다시 시작한다.
func rummage() -> int:
	var value := roundi(_rng.randi_range(1, 5) * 10 * ability("rummage_coin_mult") * perk("rummage_bonus_mult") * coin_mult()) * 10
	_tally("rummages")
	_earn(value, "rummage")
	return value

## ============================================================================
## 캣콜링 (쭈쭈쭈~)
## ============================================================================
func can_call() -> bool:
	return in_play() and call_wait <= 0.0

func note_call() -> void:
	call_wait = IncData.CALL_COOLDOWN
	_tally("calls")

## 휘이이익~ 몇 번이고 불 수 있지만 피버는 한 번 터지면 잠시 쉰다. 피버가 터졌는지 돌려준다.
func do_whistle() -> bool:
	_tally("whistles")
	_check_companions()
	_touch()
	if whistle_wait > 0.0:
		return false
	whistle_wait = ability("whistle_fever_duration") + IncData.WHISTLE_REST
	start_fever("whistle", ability("whistle_fever_mult"), ability("whistle_fever_duration"))
	return true

## 다음에 얼굴을 내밀 아이: 아직 동료가 아닌 쥐나 고양이. 둘 다 동료면 이웃이 놀러 온다.
func next_stray() -> String:
	var pool: Array = IncData.STRAYS.filter(func(id: String) -> bool: return not companions.has(id))
	if pool.is_empty():
		pool = IncData.NEIGHBORS.keys()
	return pool[_rng.randi() % pool.size()]

## 다가온 길고양이 · 길쥐를 쓰다듬었다: 동전 선물, 짧은 피버, 정이 다 쌓이면 동료가 된다.
func pet_stray(id: String) -> Dictionary:
	var best := 0
	for bait in IncData.BAITS:
		if bait_open(bait.id):
			best = maxi(best, int(bait.coin))
	var gift := roundi(best * 3.0 * coin_mult() / 100.0) * 100
	start_fever("stray", IncData.STRAY_FEVER, IncData.STRAY_FEVER_SECONDS)
	var joined := false
	if id in IncData.STRAYS and not companions.has(id):
		hearts[id] = int(hearts.get(id, 0)) + 1
		joined = hearts[id] >= IncData.STRAY_HEARTS
		if joined:
			_welcome(id)
	ground_value += gift
	_tally("pets")
	_touch()
	return {"coins": split_coins(gift, 5), "joined": joined}

## ============================================================================
## 일하는 동료 키우기 · 내 스펙 · 손 도구 · 자동 살포기 · 스킨
## ============================================================================
func worker_price(id: String) -> int:
	return _round_price(float(IncData.get_worker(id).price) * pow(IncData.WORKER_GROW, maxi(0, worker_level(id) - 1)))

## 동전 줍는 동료는 FETCH_MAX까지, 던지는 동료는 끝없이 큰다.
func worker_maxed(id: String) -> bool:
	return IncData.get_worker(id).food == "" and worker_level(id) >= IncData.FETCH_MAX

func grow_worker(id: String) -> bool:
	var price := worker_price(id)
	if worker_level(id) < 1 or worker_maxed(id) or money < price:
		return false
	_spend(price, "worker")
	levels[id] = worker_level(id) + 1
	worker_grew.emit(id, levels[id])
	_touch()
	return true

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

## 도구를 사면 바로 손에 든다.
func buy_tool(id: String) -> bool:
	var price := int(IncData.get_tool(id).price)
	if has_tool(id) or money < price:
		return false
	_spend(price, "tool")
	tools[id] = true
	equip_tool(id)
	tool_bought.emit(id)
	return true

func equip_tool(id: String) -> bool:
	if not has_tool(id) or equipped_tool_id == id:
		return false
	equipped_tool_id = id
	tool_changed.emit(id)
	_touch()
	return true

func dispenser_maxed(id: String) -> bool:
	return dispenser_level(id) >= int(IncData.get_dispenser(id).max)

func dispenser_price(id: String) -> int:
	var def := IncData.get_dispenser(id)
	return _round_price(float(def.price) * pow(float(def.grow), dispenser_level(id)))

## 처음 사면 광장에 세우고, 그다음부터는 한 단계씩 키운다.
func buy_dispenser(id: String) -> bool:
	var price := dispenser_price(id)
	if dispenser_maxed(id) or money < price:
		return false
	_spend(price, "dispenser")
	dispensers[id] = dispenser_level(id) + 1
	dispenser_grew.emit(id, dispensers[id])
	_touch()
	return true

## 앞의 두 자리만 남긴 깔끔한 값 (₩13,482 → ₩13,000)
func _round_price(v: float) -> int:
	var unit := maxf(10.0, pow(10.0, floorf(log(v) / log(10.0)) - 1.0))
	return int(roundf(v / unit) * unit)

func skin_open(id: String) -> bool:
	return pigeons >= int(IncData.get_skin(id).at)

func skin_on(id: String) -> bool:
	return bool(skins.get(id, false))

func set_skin(id: String, on: bool) -> void:
	if not skin_open(id) or skin_on(id) == on:
		return
	skins[id] = on
	skin_changed.emit(id, on)
	_touch()

## ============================================================================
## 동물 동료 28종: 조건을 채우면 반드시 온다
## ============================================================================
const PROGRESS := {"throws_total": "throws", "coins_picked": "picked", "whistle_count": "whistles", "rummage_count": "rummages"}

func companion_progress(id: String) -> int:
	var by: String = IncData.get_companion(id).by
	return pigeons if by == "pigeons_total" else count(PROGRESS[by])

func _check_companions() -> void:
	for def in IncData.companions():
		if not companions.has(def.id) and companion_progress(def.id) >= def.need:
			_welcome(def.id)

func _welcome(id: String) -> void:
	_join(id)
	companion_unlocked.emit(id)
	_touch()

func _join(id: String) -> void:
	if not companions.has(id):
		companions[id] = companions.size() + 1
	_perks = {}
	if not IncData.get_worker(id).is_empty():
		levels[id] = maxi(1, worker_level(id))

## ============================================================================
## 동네생활: 비둘기가 늘수록 새 글이 보인다 (구경만 하고 보상은 없다)
## ============================================================================
func community_feed(limit := 12) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	for post in IncData.community_posts():
		if float(post.min_army) <= pigeons and not String(post.text).contains("302호"):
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
		bag[ctx.bait_def.id] = int(bag.get(ctx.bait_def.id, 0)) + 1
	# JSON의 숫자는 실수라 큰 정수가 어긋난다. 마릿수와 돈은 글자로 적는다.
	var out := {"version": SAVE_VERSION, "stock": bag, "selected": selected_bait, "stage": stage, "companions": companions,
		"levels": levels, "hearts": hearts, "upgrades": upgrades, "tools": tools.keys(), "equipped_tool_id": equipped_tool_id, "dispensers": dispensers, "skins": skins,
		"liked": liked.keys(), "ending_seen": ending_seen, "play_seconds": play_seconds,
		"pigeons": str(pigeons), "money": str(money), "earned": str(money_earned), "ground": str(ground_value)}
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
	if not data is Dictionary:
		return {}
	match int(data.get("version", 0)):
		SAVE_VERSION: return data
		5: return _from_v5(data)
	return {}

## v5.5 저장을 잇는다: 네 종의 새는 모두 비둘기가 되고, 키우던 도우미는 같은 일을 하는 동료에게 단계를 물려준다.
## 없어진 도우미에게 쓴 돈은 돌려준다.
const V5_GROW := 1.75
const V5_HELPERS := {"rat_base": ["rat", 1200], "rat_hamster": ["hamster", 8000], "cat_base": ["cat", 2500],
	"cat_cheese": ["", 15_000], "rat_shrew": ["", 50_000], "cat_raccoon": ["", 120_000], "rat_chef": ["", 400_000], "cat_calico": ["", 900_000]}
static func _from_v5(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	var sum := 0
	for n: Variant in old.get("birds", {}).values():
		sum += maxi(0, int(str(n)))
	var back := 0.0
	var grown := {}
	for id: String in old.get("helpers", {}):
		if V5_HELPERS.has(id):
			var level := maxi(0, int(old.helpers[id]))
			if V5_HELPERS[id][0] != "" and level > 0:
				grown[V5_HELPERS[id][0]] = level
			else:
				back += V5_HELPERS[id][1] * (pow(V5_GROW, level) - 1.0) / (V5_GROW - 1.0)
	data.pigeons = str(sum)
	data.money = str(int(str(old.get("money", "0"))) + roundi(back))
	data.levels = grown
	data.companions = {}
	data.hearts = {}
	data.counts = old.get("counts", {}).duplicate()
	data.counts.picked = data.counts.get("coins", "0")
	return data

func load_game() -> bool:
	var data := read_save()
	if data.is_empty():
		return false
	from_save(data)
	return true

func from_save(data: Dictionary) -> void:
	reset_run()
	pigeons = maxi(0, int(str(data.get("pigeons", "0"))))
	money = maxi(0, int(str(data.get("money", "0"))))
	money_earned = maxi(money, int(str(data.get("earned", "0"))))
	ground_value = maxi(0, int(str(data.get("ground", "0"))))
	stock = {}
	for id: String in data.get("stock", {}):
		if not IncData._find(IncData.BAITS, id).is_empty() and int(data.stock[id]) > 0:
			stock[id] = int(data.stock[id])
	stage = clampi(int(data.get("stage", 0)), 0, IncData.MILESTONES.size())
	companions = _levels(data.get("companions", {}), IncData.companions())
	levels = _levels(data.get("levels", {}), IncData.WORKERS)
	hearts = _levels(data.get("hearts", {}), IncData.WORKERS)
	upgrades = _levels(data.get("upgrades", {}), IncData.upgrades())
	_carry_upgrades(data.get("upgrades", {}))
	for id: String in upgrades:
		upgrades[id] = mini(upgrades[id], int(IncData.get_upgrade(id).max))
	for id: String in data.get("equips", []):
		money += int(OLD_EQUIPS.get(id, 0))
	for id: String in data.get("tools", []):
		if not IncData.get_tool(id).is_empty():
			tools[id] = true
	equip_tool(str(data.get("equipped_tool_id", IncData.START_TOOL)))
	dispensers = _levels(data.get("dispensers", {}), IncData.dispensers())
	for id: String in dispensers:
		dispensers[id] = mini(dispensers[id], int(IncData.get_dispenser(id).max))
	for id: String in data.get("skins", {}):
		if not IncData.get_skin(id).is_empty() and skin_open(id):
			skins[id] = bool(data.skins[id])
	for id: String in data.get("counts", {}):
		counts[id] = int(str(data.counts[id]))
	# 이미 조건을 채운 동료는 조용히 와 있다 (예전 저장이나 고친 표 때문에 알림이 쏟아지지 않게)
	for def in IncData.companions():
		if companions.has(def.id) or levels.has(def.id) or companion_progress(def.id) >= def.need:
			_join(def.id)
	for id: String in data.get("liked", []):
		liked[id] = true
	ending_seen = bool(data.get("ending_seen", false))
	play_seconds = float(data.get("play_seconds", 0.0))
	selected_bait = str(data.get("selected", IncData.START_BAIT))
	if stock_of(selected_bait) == 0:
		var left := stock_list()
		selected_bait = left[0] if not left.is_empty() else IncData.START_BAIT
	_touch()

## ADR-048로 없어진 옷과 소지품 20종. 거기에 쓴 돈은 돌려준다.
const OLD_EQUIPS := {"hat_chick": 11_000, "hat_captain": 49_000, "hat_catband": 220_000, "hat_shades": 1_600_000, "hat_baker": 12_000_000,
	"top_hoodie": 6500, "top_vest": 30_000, "top_apron": 360_000, "top_padding": 4_500_000, "top_tank": 54_000_000,
	"bag_plastic": 4000, "bag_carrot": 130_000, "bag_backpack": 980_000, "bag_lunch": 7_400_000, "bag_costco": 20_000_000,
	"acc_coin": 18_000, "acc_phone": 80_000, "acc_bell": 600_000, "acc_cheese": 2_700_000, "acc_clip": 33_000_000}

## ADR-047 전에 키우던 강화 넷을 잇는다: 하는 일이 같은 능력에 단계를 물려주고, 없어진 "반짝 동전"에 쓴 돈은 돌려준다.
const OLD_UPGRADES := {"magnet": "upg_stat_coin_magnet", "handful": "upg_bait_pieces", "speed": "upg_bait_rate"}
func _carry_upgrades(old: Dictionary) -> void:
	for id: String in OLD_UPGRADES:
		if int(old.get(id, 0)) > 0:
			upgrades[OLD_UPGRADES[id]] = maxi(int(old[id]), upgrade_level(OLD_UPGRADES[id]))
	money += roundi(1500.0 * (pow(2.8, maxi(0, int(old.get("coin", 0)))) - 1.0) / 1.8)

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
