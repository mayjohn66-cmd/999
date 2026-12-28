extends Node

## ============================================================================
## 빌리전 v6.2 게임 상태 (Autoload: GameState) — ADR-042 · 044 · 046 · 047 · 048 · 049
## 날짜 · 페이즈 · 마감 · 게임오버 · 동물 판매가 없다. 광장 한 곳에서 실시간으로 돌아간다.
##
##   begin_throw() → bait_throw_started → (손과 먹이가 날아감) → resolve_throw(ctx)
##     → 비둘기가 늘고 result.coins가 바닥에 떨어짐 → 주우면 collect(값)
##   자동 살포기: dispenser_fired → dispenser_throw(id) → resolve_throw(ctx)   (먹이는 빵통에서 나온다)
##   휘파람: do_whistle() → 피버와 쿨타임. 앵무새가 있으면 잠시 뒤 whistle_echoed
##   동물 동료 28종은 배수를 올리지 않는다. 뒤지기 · 빵통 채우기 · 배달 · 선물처럼 귀찮은 일을 대신 한다.
##     helper_interval(id)마다 광장의 동물이 일하고, 다 하면 helper_find · helper_gift · fill_tank를 부른다.
##
## 연출은 시그널만 듣는다. 규칙과 숫자는 IncData와 이 파일에만 있다.
## 상태를 바꾸는 일은 던지기 · 휘파람 · 줍기 · 사기마다 함수 하나다 (나중에 함께하기를 붙일 때 그대로 감싼다).
## ============================================================================

const SAVE_PATH := "user://billigeon_v5_save.json"
const SAVE_VERSION := 7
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
signal upgrade_changed(id: String, level: int)
signal tool_changed(id: String)                        # 손에 든 도구가 바뀜 (사면 바로 든다)
signal tool_bought(id: String)
signal dispenser_grew(id: String, level: int)          # 살포기를 세우거나(1) 키움
signal dispenser_fired(dispenser_id: String, pieces: int)   # 살포기가 먹이를 뿌릴 때가 됨
signal tank_changed(id: String)                        # 살포기의 빵통이 비었거나 가득 찼음
signal bait_reordered(id: String, n: int)              # 코끼리 땃쥐가 떨어진 먹이를 주문했음
signal whistle_echoed                                  # 앵무새가 휘파람을 한 번 더 따라 불렀음
signal whistle_ready                                   # 휘파람을 다시 불 수 있음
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
var upgrades := {}
var tools := {}                 # 산 손 도구
var equipped_tool_id := IncData.START_TOOL
var dispensers := {}            # 광장에 세운 살포기 → 단계 (세우면 1)
var skins := {}                 # 스킨 → 켜짐
var auto_reorder := true        # 고른 먹이가 떨어지면 바로 주문 (코끼리 땃쥐가 온 뒤부터)
var counts := {}                # throws · picked(손수 주운 동전) · rummages · whistles · pets · buys
var liked := {}
var ending_seen := false
var play_seconds := 0.0

# --- 저장하지 않는 값 ---------------------------------------------------------
var throw_locked := false
var whistle_cooldown_remaining := 0.0   # 휘파람을 다시 불 수 있을 때까지 남은 초
var fever_left := 0.0           # 휘파람 피버가 남은 초
var has_saved_run := false
var save_enabled := true
var settings := SETTING_DEFAULTS.duplicate()
var settings_save_enabled := true
var paused := false             # 메뉴가 열려 있거나 새 손님을 소개하는 중
var title_active := true
var title_transitioning := false
var title_opening_sms := false
var title_transition_failsafe_sec := 8.0
var throw_failsafe_sec := 5.0   # 연출이 정산을 부르지 못해도 먹이를 잃지 않게. 광장이 멈춘 동안은 세지 않는다
var _title_serial := 0
var _throw_serial := 0
var _pending := {}              # 던진 번호 → ctx
var _carry := 0.0               # 소수점 아래 마릿수
var _echo_wait := 0.0           # 앵무새가 따라 부르기까지 남은 초 (0 = 없음)
var _tossed := {}               # 먹이 → 맨손 한 줌 가운데 던진 조각
var _auto_wait := {}            # 살포기 → 다음에 뿌리기까지 남은 초
var _tanks := {}                # 살포기 → 빵통에 남은 횟수 (없으면 가득)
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
	if whistle_cooldown_remaining > 0.0:
		whistle_cooldown_remaining = maxf(0.0, whistle_cooldown_remaining - delta)
		if whistle_cooldown_remaining == 0.0:
			whistle_ready.emit()
	if _echo_wait > 0.0:
		_echo_wait = maxf(0.0, _echo_wait - delta)
		if _echo_wait == 0.0:
			_whistle_fever()
			whistle_echoed.emit()
	if fever_left > 0.0:
		fever_left = maxf(0.0, fever_left - delta)
		if fever_left == 0.0:
			fever_changed.emit(1.0, 0.0)
	for ctx: Dictionary in _pending.values():
		ctx.late -= delta
		if ctx.late <= 0.0:
			resolve_throw(ctx)
	for id: String in dispensers:
		_auto_wait[id] = float(_auto_wait.get(id, IncData.get_dispenser(id).every)) - delta
		while _auto_wait[id] <= 0.0:
			_auto_wait[id] += IncData.get_dispenser(id).every
			if tank_of(id) > 0:
				_tanks[id] = tank_of(id) - 1
				dispenser_fired.emit(id, int(IncData.get_dispenser(id).pieces))
				if _tanks[id] == 0:
					tank_changed.emit(id)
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
	upgrades = {}
	tools = {}
	equipped_tool_id = IncData.START_TOOL
	dispensers = {}
	_auto_wait = {}
	_tanks = {}
	_tossed = {}
	auto_reorder = true
	skins = {}
	counts = {}
	liked = {}
	ending_seen = false
	play_seconds = 0.0
	throw_locked = false
	whistle_cooldown_remaining = 0.0
	_echo_wait = 0.0
	_pending = {}
	fever_left = 0.0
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
## 능력 계산
## ============================================================================
func has_companion(id: String) -> bool:
	return companions.has(id)

## 이 일(animal_companions.csv의 qol_type)을 해 주는 동료가 와 있는지
func helps(kind: String) -> bool:
	return companions.has(IncData.companion_for(kind).get("id", ""))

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

## 내 스펙 열세 가지의 값. level을 주면 그 단계일 때를 미리 셈한다 (폰의 "지금 → 다음").
func ability(stat: String, level := -1) -> float:
	var def := IncData.upgrade_for(stat)
	var more: float = def.step * (upgrade_level(def.id) if level < 0 else level)
	match stat:
		"player_move_speed": return IncData.WALK + more                                # 걷는 속도(m/s). 달릴 때도 같은 만큼 는다
		"coin_pickup_radius": return IncData.PICK_RADIUS + more                        # 동전을 줍는 거리(m)
		"rummage_cooldown_mult": return IncData.RUMMAGE_COOLDOWN * (1.0 + more)        # 뒤진 곳이 다시 차는 시간(초)
		"whistle_radius": return IncData.WHISTLE_RADIUS + more
		"whistle_fever_mult": return IncData.WHISTLE_FEVER + more
		"whistle_fever_duration": return IncData.WHISTLE_FEVER_SECONDS + more
		"whistle_cooldown_mult": return IncData.WHISTLE_COOLDOWN * (1.0 + more)        # 다시 불 때까지(초)
		"bait_bag_capacity_mult":                                                      # 가방에 담을 수 있는 먹이
			var n := upgrade_level(def.id) if level < 0 else level
			return IncData.BAG_MAX if n >= def.max else floorf(IncData.BAG * pow(def.step, n))
		"extra_throw_pieces", "pigeons_per_piece_bonus": return more
	return 1.0 + more                                                                  # 나머지는 곱하는 값이다

## 던지는 빠르기: 내 스펙 "빠른 손목 스냅" × 손에 든 도구
func throw_speed() -> float:
	return tool().rate / ability("throw_cooldown_mult")

func bag_size() -> int:
	return int(ability("bait_bag_capacity_mult"))

func pick_radius() -> float:
	return ability("coin_pickup_radius")

func whistle_radius() -> float:
	return ability("whistle_radius")

## 휘파람 피버일 때 비둘기가 몇 배로 오는지
func fever_mult() -> float:
	return ability("whistle_fever_mult") if fever_left > 0.0 else 1.0

## ============================================================================
## 먹이: 사기 · 고르기 · 던지기
## ============================================================================
func bait_open(id: String) -> bool:
	return stage >= int(IncData.get_bait(id).stage)

func bait_price(id: String) -> int:
	return int(IncData.get_bait(id).price)

## 한 묶음으로 던질 수 있는 횟수. 큰 빵은 남는 조각이 없게 크기의 배수다.
func bait_clicks(id: String) -> int:
	return int(IncData.get_bait(id).clicks)

func bag_room() -> int:
	return maxi(0, bag_size() - stock_total())

## 못 사는 까닭: "" 살 수 있음, "stage" 아직 열리지 않음, "bag" 가방에 자리가 없음, "money" 돈이 모자람
func buy_block(id: String, bundles := 1) -> String:
	if bundles < 1 or not bait_open(id):
		return "stage"
	if bait_clicks(id) * bundles > bag_room():
		return "bag"
	return "money" if money < bait_price(id) * bundles else ""

## 가방과 돈이 닿는 데까지 몇 묶음을 살 수 있는지
func bundles_most(id: String) -> int:
	return mini(bag_room() / bait_clicks(id), money / bait_price(id)) if bait_open(id) else 0

func buy_bait(id: String, bundles := 1) -> bool:
	if buy_block(id, bundles) != "":
		return false
	var was_empty := stock_total() == 0
	_spend(bait_price(id) * bundles, "bait")
	_tally("buys")
	_stock_up(id, bait_clicks(id) * bundles)
	if was_empty or stock_of(selected_bait) == 0:
		selected_bait = id
	return true

func _stock_up(id: String, n: int) -> void:
	stock[id] = stock_of(id) + n
	stock_changed.emit()
	_touch()

## 코끼리 땃쥐: 고른 먹이가 다 떨어지면 같은 것을 한 묶음 바로 주문한다. 돈이나 자리가 모자라면 억지로 사지 않고 기다린다.
func _reorder() -> bool:
	if not auto_reorder or not helps("auto_reorder_bait") or stock_of(selected_bait) > 0 or not buy_bait(selected_bait):
		return false
	bait_reordered.emit(selected_bait, bait_clicks(selected_bait))
	return true

func set_auto_reorder(on: bool) -> void:
	auto_reorder = on
	if stock_total() == 0:
		_reorder()
	_touch()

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

## 맨손으로 빨리 던지는 과자와 사료는 한 줌(재고 하나)을 quick번에 나눠 던진다. 다 던져야 재고가 준다.
func begin_throw() -> Dictionary:
	if not can_throw():
		return {}
	var id := selected_bait
	var bait := IncData.get_bait(id)
	var portion := portion_of(id)
	var tosses := int(bait.quick) if equipped_tool_id == IncData.START_TOOL else 1
	var tossed := int(_tossed.get(id, 0)) + 1 if tosses > 1 else tosses
	var used := 1 if tossed >= tosses else 0
	_tossed[id] = 0 if used else tossed
	stock[id] = stock_of(id) - used
	_throw_serial += 1
	throw_locked = true
	_tally("throws")
	var last := stock_of(id) == 0
	if last:
		stock.erase(id)
	var ctx := {
		"throw_id": _throw_serial, "bait_def": bait, "helper": "", "tool": tool(), "power": hand_power(), "share": 1.0 / tosses,
		"pieces": int(tool().pieces) + int(ability("extra_throw_pieces")), "portion": portion, "portions": int(bait.size), "used": used, "is_last": last,
		"late": throw_failsafe_sec,
	}
	_pending[_throw_serial] = ctx
	if last and not _reorder():
		var left := stock_list()
		if not left.is_empty():
			selected_bait = left[0]
	stock_changed.emit()
	bait_throw_started.emit(ctx)
	_check_companions()
	_touch()
	return ctx

## 손이 다음 먹이를 집을 수 있게 됐다. 날아가는 먹이의 정산과는 따로 풀린다.
func unlock_throw(throw_id: int) -> void:
	if throw_id == _throw_serial:
		throw_locked = false

## 살포기가 한 번 뿌리는 빵. 재고는 쓰지 않고 빵통에서 나온다. level을 주면 그 단계일 때를 미리 셈한다.
func dispenser_throw(id: String, level := dispenser_level(id)) -> Dictionary:
	if level < 1:
		return {}
	var def := IncData.get_dispenser(id)
	return {"throw_id": -1, "bait_def": best_bait("bread"), "helper": id, "share": IncData.DISPENSER_SHARE,
		"power": def.birds * pow(IncData.DISPENSER_GROW, level - 1), "pieces": int(def.pieces)}

## 사람이 한 번 던지면 오는 비둘기의 배율: 손에 든 도구 × 더 날아가는 조각
func hand_power() -> float:
	return tool().birds * (1.0 + IncData.PIECE * ability("extra_throw_pieces"))

## 이 먹이에 모이는 비둘기 (도구와 피버를 곱하기 전)
func bait_birds(bait: Dictionary) -> float:
	return float(bait.birds) * (1.0 + ability("pigeons_per_piece_bonus") / IncData.POWER_BIRDS)

## 이번 식사로 늘어나는 비둘기 = (먹이의 비둘기 + 빵 향기) × 도구나 살포기 × 휘파람 피버. 소수점 아래까지 센다.
func birds_for(bait: Dictionary, share: float, power := 1.0) -> float:
	return bait_birds(bait) * share * power * fever_mult()

## 이번 식사로 떨어지는 동전 = 온 비둘기 × WON_PER_BIRD. 피버 때는 비둘기 대신 "황금 음표"가 값을 올린다.
func coins_for(bait: Dictionary, share: float, power := 1.0) -> float:
	return bait_birds(bait) * share * power * IncData.WON_PER_BIRD * (ability("whistle_coin_mult") if fever_left > 0.0 else 1.0)

## 지금 살 수 있는 가장 좋은 먹이. family를 비우면 모든 먹이에서 고른다. 마릿수가 같으면 나중에 열린 것이 좋다.
func best_bait(family := "") -> Dictionary:
	var best := {}
	for bait in IncData.BAITS:
		if (family == "" or bait.family == family) and bait_open(bait.id) and int(bait.birds) >= int(best.get("birds", 0)):
			best = bait
	return best if not best.is_empty() else IncData.BAITS[0]

## 먹이가 땅에 닿아 비둘기들이 먹었다.
## 돌려주는 값: birds 늘어난 수, coins 떨어질 동전 값
func resolve_throw(ctx: Dictionary) -> Dictionary:
	var by_hand: bool = ctx.helper == ""
	if by_hand:
		if not _pending.has(ctx.throw_id):
			return {}
		_pending.erase(ctx.throw_id)
		unlock_throw(ctx.throw_id)
	# 소수점 아래는 다음으로 넘긴다 (식빵 카드의 "+5"면 적어도 5마리)
	_carry += birds_for(ctx.bait_def, ctx.share, ctx.power)
	var gain := int(floorf(_carry + .000001))
	_carry = maxf(0.0, _carry - gain)
	var won := maxi(1, roundi(coins_for(ctx.bait_def, ctx.share, ctx.power) / 10.0)) * 10
	ground_value += won
	var result := {"birds": gain, "coins": split_coins(won, IncData.TOOL_COIN_COUNT[ctx.tool.tier - 1] if by_hand else 1)}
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
## 돈: 동전 줍기 · 뒤지기 · 이웃의 선물
## ============================================================================
func _earn(value: int, reason: String) -> void:
	money += value
	money_earned += value
	money_changed.emit(money, value, reason)
	_check_companions()
	if stock_total() == 0:
		_reorder()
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

## 뒤져서 나오는 동전의 단위: 지금 살 수 있는 가장 좋은 먹이를 손에 든 도구로 한 번 던졌을 때 떨어지는 동전 (처음에는 ₩100)
func find_unit() -> float:
	return best_bait().birds * IncData.WON_PER_BIRD * tool().birds * ability("rummage_coin_mult")

## 벤치 밑 · 쓰레기통 · 화단 · 자판기 반환구: 처음에는 ₩100~500. 돈과 먹이가 0이어도 여기서 다시 시작한다.
func rummage() -> int:
	var value := roundi(_rng.randi_range(1, 5) * find_unit() / 10.0) * 10
	_tally("rummages")
	_earn(value, "rummage")
	return value

## 휘파람 소리에 얼굴을 내민 이웃 (동료가 되지는 않는다)
func next_stray() -> String:
	var pool: Array = IncData.NEIGHBORS.keys()
	return pool[_rng.randi() % pool.size()]

## 다가온 이웃을 쓰다듬었다: 바닥에 놓고 가는 동전들
func pet_stray() -> Array[int]:
	var gift := roundi(find_unit() * 3.0 / 100.0) * 100
	ground_value += gift
	_tally("pets")
	_touch()
	return split_coins(gift, 5)

## ============================================================================
## 휘파람
## ============================================================================
func can_whistle() -> bool:
	return in_play() and whistle_cooldown_remaining <= 0.0

## 휘이이익~ 피버가 터지고 쿨타임이 돈다. 아직 숨이 차면 false.
func do_whistle() -> bool:
	if whistle_cooldown_remaining > 0.0:
		return false
	whistle_cooldown_remaining = ability("whistle_cooldown_mult")
	if helps("whistle_echo"):
		_echo_wait = IncData.companion_for("whistle_echo").value
	_whistle_fever()
	_tally("whistles")
	_check_companions()
	_touch()
	return true

func _whistle_fever() -> void:
	fever_left = ability("whistle_fever_duration")
	fever_changed.emit(fever_mult(), fever_left)
	_touch()

## ============================================================================
## 동료가 대신 하는 일
## ============================================================================
## 동물이 얼마나 부지런한지 (1 = 보통). 카피바라가 오면 모두 25% 짧은 간격으로 일한다.
func helper_pace() -> float:
	return 1.0 / (1.0 - float(IncData.companion_for("helper_harmony").value)) if helps("helper_harmony") else 1.0

## 몇 초마다 뒤지거나 선물하는지
func helper_interval(id: String) -> float:
	return float(IncData.get_companion(id).value) / helper_pace()

## 까마귀 · 까치 · 라쿤 · 너구리 · 수달 · 여우가 맡은 곳을 대신 뒤졌다
func helper_find() -> int:
	var value := maxi(1, roundi(_rng.randi_range(1, 5) * find_unit() * IncData.HELPER_FIND / 10.0)) * 10
	_earn(value, "find")
	return value

## 참새 · 갈매기 · 토끼는 먹이를(bait와 n, 가방이 가득 차도 받는다), 뱁새 · 펭귄은 동전을(coins) 물어 왔다
func helper_gift(id: String) -> Dictionary:
	var bait := IncData.get_bait(selected_bait)
	var n := ceili(float(IncData.GIFT_HANDFUL) / bait.size) * int(bait.size)
	match IncData.get_companion(id).kind:
		"gift_coin_30pct", "gift_coin_100pct":
			var part := .3 if IncData.get_companion(id).kind == "gift_coin_30pct" else 1.0
			var gift := maxi(1, roundi(bait.price * part / 10.0)) * 10
			ground_value += gift
			return {"coins": split_coins(gift, 3)}
		"gift_random_unlocked_bait":
			var open := IncData.BAITS.filter(func(row: Dictionary) -> bool: return row.family != "feed" and bait_open(row.id))
			bait = open[_rng.randi() % open.size()]
			n = int(bait.clicks)
		"gift_highest_bait":
			bait = best_bait()
			n = int(bait.clicks)
	var was_empty := stock_total() == 0
	_stock_up(bait.id, n)
	if was_empty:
		select_bait(bait.id)
	return {"bait": bait.id, "n": n}

## 빵통: 살포기는 여기 든 빵을 뿌린다. 처음 세우면 가득 차 있다.
func tank_size(id: String) -> int:
	return ceili(IncData.TANK_SECONDS / IncData.get_dispenser(id).every) * (2 if helps("dispenser_capacity") else 1)

func tank_of(id: String) -> int:
	return int(_tanks.get(id, tank_size(id)))

func tank_low(id: String) -> bool:
	return dispenser_level(id) > 0 and tank_of(id) <= tank_size(id) * IncData.TANK_LOW

func fill_tank(id: String) -> void:
	_tanks[id] = tank_size(id)
	tank_changed.emit(id)

## ============================================================================
## 내 스펙 · 손 도구 · 자동 살포기 · 스킨
## ============================================================================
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
		if ctx.used:
			bag[ctx.bait_def.id] = int(bag.get(ctx.bait_def.id, 0)) + 1
	# JSON의 숫자는 실수라 큰 정수가 어긋난다. 마릿수와 돈은 글자로 적는다.
	var out := {"version": SAVE_VERSION, "stock": bag, "selected": selected_bait, "stage": stage, "companions": companions,
		"upgrades": upgrades, "tools": tools.keys(), "equipped_tool_id": equipped_tool_id, "dispensers": dispensers, "skins": skins, "auto_reorder": auto_reorder,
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
		SAVE_VERSION, 6: return data
		5: return _from_v5(data)
	return {}

## v5.5 저장을 잇는다: 네 종의 새는 모두 비둘기가 되고, 도우미 가운데 지금도 있는 셋은 동료로 남는다.
## 도우미를 키우는 데 쓴 돈은 돌려준다.
const V5_GROW := 1.75
const V5_HELPERS := {"rat_base": ["rat", 1200], "rat_hamster": ["hamster", 8000], "cat_base": ["cat", 2500],
	"cat_cheese": ["", 15_000], "rat_shrew": ["", 50_000], "cat_raccoon": ["", 120_000], "rat_chef": ["", 400_000], "cat_calico": ["", 900_000]}
static func _from_v5(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	var sum := 0
	for n: Variant in old.get("birds", {}).values():
		sum += maxi(0, int(str(n)))
	var back := 0.0
	data.companions = {}
	for id: String in old.get("helpers", {}):
		var level := maxi(0, int(old.helpers[id]))
		if V5_HELPERS.has(id) and level > 0:
			back += V5_HELPERS[id][1] * (pow(V5_GROW, level) - 1.0) / (V5_GROW - 1.0)
			if V5_HELPERS[id][0] != "":
				data.companions[V5_HELPERS[id][0]] = data.companions.size() + 1
	data.pigeons = str(sum)
	data.money = str(int(str(old.get("money", "0"))) + roundi(back))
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
	for id: String in OLD_WORKERS:
		money += roundi(OLD_WORKERS[id] * (pow(2.2, maxi(0, int(data.get("levels", {}).get(id, 0)) - 1)) - 1.0) / 1.2)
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
	auto_reorder = bool(data.get("auto_reorder", true))
	for id: String in data.get("skins", {}):
		if not IncData.get_skin(id).is_empty() and skin_open(id):
			skins[id] = bool(data.skins[id])
	for id: String in data.get("counts", {}):
		counts[id] = int(str(data.counts[id]))
	# 이미 조건을 채운 동료는 조용히 와 있다 (예전 저장이나 고친 표 때문에 알림이 쏟아지지 않게)
	for def in IncData.companions():
		if companions.has(def.id) or companion_progress(def.id) >= def.need:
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

## v6 저장까지 돈으로 키우던 도우미 넷(처음 값). 이제 동물은 키우지 않으므로 거기에 쓴 돈은 돌려준다.
const OLD_WORKERS := {"rat": 1500, "hamster": 4000, "cat": 2500, "dog": 3000}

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
