extends Node

## ============================================================================
## 빌리전 v7 게임 상태 (Autoload: GameState) — ADR-042 · 044 · 046 · 047 · 048 · 049 · 051
## 하루가 한 판이다. 아침마다 광장은 0마리로 열리고, 정해진 시간 동안 비둘기를 모은다.
##
##   start_day() → day_started → advance()가 남은 시간을 줄인다 → end_day() → day_ended(오늘 장부)
##     → 스마트폰에서 정비 (buy_… · equip_…) → start_day() …
##     돈과 산 것, 동물 동료, 하루 최고 기록(best)은 남고 오늘 모은 수(pigeons)만 아침마다 0이 된다.
##     하루에 10억 마리를 모으면 goal_reached. 시장님이 항복한다.
##   begin_throw(n) → bait_throw_started → (손과 먹이가 날아감) → resolve_throw(ctx)
##     → 비둘기가 늘고 result.coins가 바닥에 떨어짐 → 주우면 collect(값)
##     먹이는 한 번 사면 끝없이 던진다. 도구마다 한 번에 던지는 수가 다르고, 꾹 눌러 와르르를 배우면 charged(누른 시간)만큼 모아 던진다.
##   자동 살포기: 아침마다 switch_on(id)으로 켜면 예열한 뒤 저녁까지 돈다 → dispenser_fired(id, ctx) → resolve_throw(ctx)
##     손으로 몇 번 켜고 나면 담당 동물이 찾아와, 다음 날부터 아침마다 대신 켜 둔다.
##   필살기: begin_ultimate() → ultimate_started → (궤도 바게트가 떨어짐) → resolve_throw(ctx) → 피버
##   휘파람: do_whistle() → 피버와 쿨타임. 앵무새가 있으면 잠시 뒤 whistle_echoed
##   스킬 개조: 스킬을 배우거나 써 보면 mod_due()가 그 묶음의 이름을 준다. 이웃이 찾아와 셋을 권하고 pick_mod(id)로 하나를 고른다.
##     고른 것은 던지기 · 휘파람 · 살포기 · 필살기의 규칙을 바꾼다. 어디가 바뀌는지는 has_mod(id)를 찾으면 된다.
##   동물 동료 28종은 배수를 올리지 않는다. 뒤지기 · 살포기 켜기 · 배달 · 선물처럼 귀찮은 일을 대신 한다.
##
## 연출은 시그널만 듣는다. 규칙과 숫자는 IncData와 이 파일에만 있다.
## 상태를 바꾸는 일은 던지기 · 휘파람 · 줍기 · 사기마다 함수 하나다 (나중에 함께하기를 붙일 때 그대로 감싼다).
## ============================================================================

const SAVE_PATH := "user://billigeon_v5_save.json"
const SAVE_VERSION := 10
const AUTOSAVE_SECONDS := 12.0
## 기기 설정은 저장 파일과 따로 둔다 (새 게임을 시작해도 남는다)
const SETTINGS_PATH := "user://gugudan_settings.cfg"
const SWARM_DENSITY_SCALE: Array[float] = [0.5, 0.75, 1.0]   # ADR-021 군집 밀도
const SETTING_DEFAULTS := {"swarm_density": 1, "window_mode": 0, "window_size": Vector2i(1280, 720),
	"bgm_vol": 70, "sfx_vol": 90, "look_speed": 50}
const SETTING_RANGES := {"swarm_density": [0, 2], "window_mode": [0, 1],
	"bgm_vol": [0, 100], "sfx_vol": [0, 100], "look_speed": [0, 100]}
const MASTER_VOLUME := 85         # 전체 음량은 정해 두고, 배경음과 효과음만 고르게 한다

signal state_changed                                   # 화면을 새로 그릴 일이 있음 (한 프레임에 한 번)
signal day_started(number: int)                        # 아침: 광장이 0마리로 열림
signal day_ended(result: Dictionary)                   # 저녁: 오늘 장부 (end_day를 보라)
signal pigeons_changed(today: int, added: int)
signal money_changed(balance: int, delta: int, reason: String)
signal bait_bought(id: String)
signal bait_changed(id: String)                        # 던질 먹이가 바뀜 (사면 바로 바뀐다)
signal bait_throw_started(ctx: Dictionary)
signal throw_resolved(ctx: Dictionary, result: Dictionary)
signal milestone_reached(stage: int)                   # 1 ~ 9
signal goal_reached                                    # 하루에 10억 마리 (한 번만)
signal tier_unlocked(index: int)                       # 새 종류의 비둘기가 처음 온다 (1 ~ 7)
signal companion_unlocked(id: String)                  # 동물 동료가 처음 온다 (28종, 한 번씩)
signal upgrade_changed(id: String, level: int)
signal tool_changed(id: String)                        # 손에 든 도구가 바뀜 (사면 바로 든다)
signal tool_bought(id: String)
signal dispenser_grew(id: String, level: int)          # 살포기를 세우거나(1) 키움
signal machine_switched(id: String, by_hand: bool)     # 살포기를 켰음. 아침마다 꺼져 있고, 담당 동물이 있으면 켜진 채로 시작한다
signal dispenser_fired(id: String, ctx: Dictionary)    # 켜 둔 살포기가 먹이를 뿌림
signal ultimate_grew(level: int)                       # 필살기를 사거나(1) 키움
signal ultimate_started(ctx: Dictionary)
signal ultimate_ready                                  # 필살기를 다시 쓸 수 있음
signal rush_changed(seconds: float)                    # 궤도 바게트가 떨어져 비둘기 대군이 몰려옴 (0 = 끝남)
signal aura_changed(seconds: float)                    # 꽂힌 바게트가 황금빛을 뿜기 시작함 (0 = 끝남)
signal mod_picked(id: String)                          # 스킬 개조를 골랐음
signal whistle_echoed                                  # 앵무새가 휘파람을 한 번 더 따라 불렀음
signal whistle_ready                                   # 휘파람을 다시 불 수 있음
signal whistle_snapped(birds: int, coins: Array[int])  # 즉발 기습 휘파람에 비둘기가 한꺼번에 몰려왔음
signal coin_rained(value: int)                         # 황금 동전 비: 하늘에서 금화가 떨어짐. 한 번의 값
signal fever_changed(mult: float, seconds: float)
signal skin_unlocked(id: String)
signal skin_changed(id: String, on: bool)
signal settings_changed(key: String, value: Variant)
signal title_pickup_started
signal title_dismissed
signal title_requested

# --- 저장되는 값 -------------------------------------------------------------
var day := 1                    # 오늘이 며칠째인지. 저녁 장부를 적고 나면 다음 날이 된다
var best := 0                   # 하루에 가장 많이 모은 비둘기. 동물 동료와 광장의 모습이 이것을 따라간다
var top_rate := 0.0             # 1초에 가장 많이 몰려온 비둘기
var money := 0
var money_earned := 0           # 지금까지 번 돈
var baits := {}                 # 산 먹이. 한 번 사면 끝없이 던진다
var selected_bait := IncData.START_BAIT
var stage := 0                  # 지난 마일스톤 수
var companions := {}            # 와 있는 동료 → 온 순서
var upgrades := {}
var tools := {}                 # 산 손 도구
var equipped_tool_id := IncData.START_TOOL
var ultimate := 0               # 필살기의 단계 (0 = 아직 없음)
var dispensers := {}            # 광장에 세운 살포기 → 단계 (세우면 1)
var skins := {}                 # 스킨 → 켜짐
var mods := {}                  # 고른 스킬 개조 → 고른 순서
var counts := {}                # throws · charged(모아 던지기) · picked(손수 주운 동전) · on_살포기(그것을 손으로 켠 날) · ultimates · rummages · whistles · pets
var ending_seen := false
var play_seconds := 0.0

# --- 오늘 하루 (저장하지 않는다. 낮에 끄면 그날 아침부터 다시 한다) -------------------------
var day_on := false             # 광장이 열려 있다
var day_seconds := 0.0          # 오늘 하루의 길이
var day_left := 0.0             # 저녁까지 남은 초
var clock_held := false         # 화면을 다 덮는 장면(궤도 바게트) 동안 하루를 멈춰 둔다
var pigeons := 0                # 오늘 모은 비둘기
var best_before := 0            # 오늘 아침까지의 최고 기록
var day_won := 0                # 오늘 번 돈
var rate := 0.0                 # 지금 1초에 몰려오는 비둘기
var ground_value := 0           # 바닥에 떨어져 아직 줍지 않은 동전 값
var machines := {}              # 켜 둔 살포기 → 예열이 끝나기까지 남은 초
var throw_locked := false
var whistle_cooldown_remaining := 0.0   # 휘파람을 다시 불 수 있을 때까지 남은 초
var whistle_waited := 0.0       # 다시 불 수 있게 된 뒤로 참은 초. 즉발 기습 휘파람은 참은 만큼 더 많이 온다
var fever_left := 0.0           # 휘파람 피버가 남은 초
var ultimate_left := 0.0        # 필살기를 다시 쓸 수 있을 때까지 남은 초
var rush_left := 0.0            # 비둘기 대군 폭주가 남은 초
var aura_left := 0.0            # 꽂힌 바게트의 황금빛이 남은 초 (잔향 오오라)

# --- 그 밖 -------------------------------------------------------------------
var has_saved_run := false
var save_enabled := true
var settings := SETTING_DEFAULTS.duplicate()
var settings_save_enabled := true
var paused := false             # 메뉴나 도감이 열려 있거나 새 손님을 소개하는 중
var title_active := true
var title_transitioning := false
var title_opening_sms := false
var title_transition_failsafe_sec := 8.0
var throw_failsafe_sec := 5.0   # 연출이 정산을 부르지 못해도 던진 몫을 잃지 않게. 광장이 멈춘 동안은 세지 않는다
var _title_serial := 0
var _throw_serial := 0
var _locked_by := 0             # 지금 손을 쓰고 있는 던지기의 번호
var _pending := {}              # 던진 번호 → ctx
var _carry := 0.0               # 소수점 아래 마릿수
var _echo_wait := 0.0           # 앵무새가 따라 부르기까지 남은 초 (0 = 없음)
var _rain_wait := 0.0           # 다음 금화가 떨어지기까지 남은 초 (황금 동전 비)
var _torn := {}                 # 먹이 → 큰 빵에서 이미 뜯어 던진 조각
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

## 하루에 10억 마리를 막 채웠다. 엔딩이 시작될 때까지 하루가 더 흐르지 않는다.
func won() -> bool:
	return day_on and not ending_seen and pigeons >= IncData.GOAL

## 시간이 흐르면 바뀌는 것 전부. 시뮬레이션은 _process 대신 이것만 부른다.
func advance(delta: float) -> void:
	if not in_play() or paused:
		return
	play_seconds += delta
	if day_on:
		_live(delta)
	_dirty += delta
	if _dirty >= AUTOSAVE_SECONDS:
		save_game()

func _live(delta: float) -> void:
	for ctx: Dictionary in _pending.values():
		ctx.late -= delta
		if ctx.late <= 0.0:
			resolve_throw(ctx)
	if clock_held or won():
		return
	rate *= exp(-delta / IncData.RATE_SPAN)
	if whistle_cooldown_remaining > 0.0:
		whistle_cooldown_remaining = maxf(0.0, whistle_cooldown_remaining - delta)
		if whistle_cooldown_remaining == 0.0:
			whistle_ready.emit()
	else:
		whistle_waited = minf(whistle_waited + delta, IncData.SNAP_WAIT)
	if _echo_wait > 0.0:
		_echo_wait = maxf(0.0, _echo_wait - delta)
		if _echo_wait == 0.0:
			_whistle_fever(0.0, IncData.SNAP_ECHO)
			whistle_echoed.emit()
	if fever_left > 0.0:
		if has_mod("mod_whistle_coinrain"):
			_rain_wait -= delta
			while _rain_wait <= 0.0:
				_rain_wait += IncData.RAIN_EVERY
				_rain()
		fever_left = maxf(0.0, fever_left - delta)
		if fever_left == 0.0:
			fever_changed.emit(1.0, 0.0)
	if aura_left > 0.0:
		aura_left = maxf(0.0, aura_left - delta)
		if aura_left == 0.0:
			aura_changed.emit(0.0)
	if rush_left > 0.0:
		rush_left = maxf(0.0, rush_left - delta)
		if rush_left == 0.0:
			rush_changed.emit(0.0)
	if ultimate_left > 0.0:
		ultimate_left = maxf(0.0, ultimate_left - delta)
		if ultimate_left == 0.0:
			ultimate_ready.emit()
	for id: String in machines:
		if machines[id] > 0.0:
			machines[id] = maxf(0.0, machines[id] - delta)
			continue
		_auto_wait[id] -= delta
		while _auto_wait[id] <= 0.0:
			_auto_wait[id] += dispenser_every(id)
			_spread(id)
	day_left = maxf(0.0, day_left - delta)
	if day_left == 0.0:
		end_day()

func _touch() -> void:
	if _touched:
		return
	_touched = true
	(func() -> void:
		_touched = false
		state_changed.emit()).call_deferred()

## ============================================================================
## 하루
## ============================================================================
## 오늘 하루의 길이(초): "여유로운 산책"과 참새 · 토끼의 선물
func day_length() -> float:
	var seconds := ability("day_duration_sec")
	for def in IncData.companions():
		if has_companion(def.id):
			seconds += bonus_time(def.id)
	return seconds

## 이 동물이 아침마다 늘려 주는 시간(초)
func bonus_time(id: String) -> float:
	var def := IncData.get_companion(id)
	return float(def.value) if String(def.kind).begins_with("gift_bonus_time") else 0.0

## 아침: 광장은 0마리로 열린다. 살포기는 꺼져 있고, 담당 동물이 와 있는 것만 켜진 채로 시작한다.
func start_day() -> void:
	if day_on or not in_play():
		return
	clear_plaza()
	best_before = best
	day_won = 0
	day_seconds = day_length()
	day_left = day_seconds
	day_on = true
	var fresh := helps("morning_quick_prep")
	whistle_cooldown_remaining = 0.0 if fresh or day == 1 else ability("whistle_cooldown_mult") * IncData.MORNING_WAIT
	ultimate_left = 0.0 if fresh or ultimate == 0 else ultimate_cooldown() * IncData.MORNING_WAIT
	for def in IncData.dispensers():
		if has_companion(def.helper):
			switch_on(def.id, false)
	save_game()
	day_started.emit(day)
	_touch()

## 저녁: 시간이 다 됐거나 스스로 마쳤거나 10억 마리를 모았다. 오늘 장부를 돌려준다.
##   day 며칠째 · birds 모은 비둘기 · won 번 돈 · seconds 광장에 있던 시간 · rate 1초에 모은 비둘기
##   record 최고 기록을 새로 썼는지 · before 어제까지의 최고 기록 · goal 10억 마리를 모았는지 · gift 번 돈 가운데 갈매기가 물어 온 것
func end_day() -> Dictionary:
	if not day_on:
		return {}
	for ctx: Dictionary in _pending.values():      # 날아가던 먹이도 오늘 몫이다
		resolve_throw(ctx)
	var goal := won()
	var lived := maxf(1.0, day_seconds - day_left)
	day_on = false
	clock_held = false
	throw_locked = false
	# 바닥에 남은 동전은 급히 쓸어 담은 만큼만, 그리고 갈매기가 물어 온 것
	var gift := roundi(hand_worth() * lived * IncData.EVENING_GIFT / 10.0) * 10 if helps("gift_coin_15pct") else 0
	var late := roundi(ground_value * IncData.LEFTOVER / 10.0) * 10 + gift
	ground_value = 0
	if late > 0:
		_earn(late, "evening")
	var result := {"day": day, "birds": pigeons, "won": day_won, "seconds": lived, "rate": pigeons / lived,
		"record": pigeons > best_before, "before": best_before, "goal": goal, "gift": gift}
	day += 1
	_calm_down()
	save_game()
	day_ended.emit(result)
	_touch()
	return result

## 광장을 비운다 (시장님이 밤사이 비둘기를 쫓아냈다)
func clear_plaza() -> void:
	_calm_down()
	pigeons = 0
	_carry = 0.0
	ground_value = 0
	_torn = {}
	pigeons_changed.emit(0, 0)

func _calm_down() -> void:
	_pending = {}
	throw_locked = false
	machines = {}
	_auto_wait = {}
	rate = 0.0
	whistle_cooldown_remaining = 0.0
	whistle_waited = 0.0
	ultimate_left = 0.0
	_echo_wait = 0.0
	_rain_wait = 0.0
	if fever_left > 0.0:
		fever_left = 0.0
		fever_changed.emit(1.0, 0.0)
	if rush_left > 0.0:
		rush_left = 0.0
		rush_changed.emit(0.0)
	if aura_left > 0.0:
		aura_left = 0.0
		aura_changed.emit(0.0)

## ============================================================================
## 새 판 · 타이틀
## ============================================================================
func reset_run() -> void:
	day = 1
	day_on = false
	day_seconds = 0.0
	day_left = 0.0
	clock_held = false
	day_won = 0
	best = 0
	best_before = 0
	top_rate = 0.0
	pigeons = 0
	_carry = 0.0
	ground_value = 0
	money = 0
	money_earned = 0
	baits = {IncData.START_BAIT: true}
	selected_bait = IncData.START_BAIT
	stage = 0
	companions = {}
	upgrades = {}
	tools = {}
	equipped_tool_id = IncData.START_TOOL
	ultimate = 0
	dispensers = {}
	_torn = {}
	mods = {}
	skins = {}
	counts = {}
	ending_seen = false
	play_seconds = 0.0
	_dirty = 0.0
	paused = false
	_calm_down()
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

## 내 스펙 열다섯 가지의 값. level을 주면 그 단계일 때를 미리 셈한다 (폰의 "지금 → 다음").
func ability(stat: String, level := -1) -> float:
	var def := IncData.upgrade_for(stat)
	var more: float = def.step * (upgrade_level(def.id) if level < 0 else level)
	match stat:
		"player_move_speed": return IncData.WALK + more                                # 걷는 속도(m/s). 달릴 때도 같은 만큼 는다
		"coin_pickup_radius": return IncData.PICK_RADIUS + more                        # 동전을 줍는 거리(m)
		"day_duration_sec": return IncData.DAY + more                                  # 하루(초)
		"whistle_radius": return IncData.WHISTLE_RADIUS + more
		"whistle_fever_mult":
			var bonus: float = IncData.WHISTLE_FEVER + more - 1.0
			return 1.0 + bonus * (IncData.RAIN_FEVER if has_mod("mod_whistle_coinrain") else 1.0)
		"whistle_fever_duration": return (IncData.WHISTLE_FEVER_SECONDS + more) * (IncData.SYMPHONY_FEVER if has_mod("mod_whistle_symphony") else 1.0)
		"whistle_cooldown_mult":                                                       # 다시 불 때까지(초)
			return IncData.WHISTLE_COOLDOWN * (1.0 + more) * (IncData.SYMPHONY_COOLDOWN if has_mod("mod_whistle_symphony") else IncData.SNAP_COOLDOWN if has_mod("mod_whistle_snap") else 1.0)
		"extra_throw_pieces", "pigeons_per_piece_bonus", "charge_throw_max_pieces", "rummage_double_chance": return more
	return 1.0 + more                                                                  # 나머지는 곱하는 값이다

## 던지는 빠르기: 내 스펙 "빠른 손목 스냅" × 손에 든 도구 × 스킬 개조. single은 모으지 않고 톡 던질 때.
func throw_speed(single := true) -> float:
	var speed: float = tool().rate / ability("throw_cooldown_mult")
	if has_mod("mod_throw_minigun"):
		speed *= IncData.MINIGUN_SPEED
	elif single and has_mod("mod_throw_megaloaf"):
		speed /= IncData.MEGALOAF_SINGLE
	return speed

func pick_radius() -> float:
	return ability("coin_pickup_radius")

func whistle_radius() -> float:
	return ability("whistle_radius")

## 휘파람 피버와 비둘기 대군 폭주, 황금빛 오오라일 때 비둘기가 몇 배로 오는지
func fever_mult() -> float:
	return (ability("whistle_fever_mult") if fever_left > 0.0 else 1.0) * _rush()

## 궤도 바게트가 불러온 배율: 비둘기와 동전에 함께 곱한다
func _rush() -> float:
	return (IncData.RUSH if rush_left > 0.0 else 1.0) * (IncData.AURA if aura_left > 0.0 else 1.0)

## ============================================================================
## 먹이: 사기 · 장착하기 · 던지기
## ============================================================================
func has_bait(id: String) -> bool:
	return baits.has(id)

func bait_price(id: String) -> int:
	return int(IncData.get_bait(id).price)

## 한 번 사면 끝없이 던진다. 사면 바로 든다.
func buy_bait(id: String) -> bool:
	var price := bait_price(id)
	if has_bait(id) or money < price:
		return false
	_spend(price, "bait")
	baits[id] = true
	equip_bait(id)
	bait_bought.emit(id)
	return true

func equip_bait(id: String) -> bool:
	if not has_bait(id) or selected_bait == id:
		return false
	selected_bait = id
	bait_changed.emit(id)
	_touch()
	return true

## 지금 던지는 먹이
func selected_def() -> Dictionary:
	return IncData.get_bait(selected_bait)

## 큰 빵을 뜯어 던지는 중이면 몇 번째 조각인지 (0 = 새것)
func portion_of(id: String) -> int:
	return int(_torn.get(id, 0))

func can_throw() -> bool:
	return in_play() and day_on and not throw_locked

## 한 번 던지는 데 걸리는 시간(초)
func throw_seconds(single := true) -> float:
	return IncData.THROW_SECONDS / throw_speed(single)

## 송풍기는 꾹 누르고 있는 동안 쉬지 않고 쏜다. 나머지는 꾹 눌러 와르르를 배우면 모았다가 놓을 때 던진다.
func streams() -> bool:
	return tool().mode == "hold_minigun"

func can_charge() -> bool:
	return not streams() and _charge_level() > 0

## 꾹 눌러 와르르를 배운 단계. 기관총 손목을 고르면 모으는 재주는 없어진다. 송풍기는 모으지 않고 바람이 세지는 도구라 그대로다.
func _charge_level() -> int:
	return 0 if has_mod("mod_throw_minigun") and not streams() else upgrade_level(IncData.upgrade_for("charge_throw_max_pieces").id)

## 한 번에 던지는 먹이의 수: 그냥 던지면 도구가 던지는 만큼, 꾹 누르면 most까지
func throw_least() -> int:
	return int(tool().breads)

func throw_most() -> int:
	var more := int(ability("charge_throw_max_pieces", _charge_level()))
	if streams():
		return IncData.BLOWER_MOST + _charge_level()
	return throw_least() - 1 + more if more > 0 else throw_least()

## 먹이 하나를 더 모으는 데 걸리는 시간(초)
func _charge_one() -> float:
	return (IncData.BLOWER_SPIN if streams() else IncData.CHARGE_PART * throw_seconds(false) / throw_least()) \
		* ability("charge_time_mult") * (IncData.FIREWORK_CHARGE if has_mod("mod_throw_firework") else 1.0)

## held초 동안 누르고 있으면 한 번에 던질 수. 소수점 아래는 다음 하나가 차오른 만큼이다 (조준점의 왼쪽 반원).
func charged(held: float) -> float:
	var past := held if streams() else maxf(0.0, held - IncData.CHARGE_AFTER)
	return minf(throw_most(), throw_least() + past / _charge_one())

## 끝까지 모아 던질 때 스킬 개조가 하는 일: "megaloaf" 한 덩어리로 뭉친다, "firework" 떨어져서 한 번 더 터진다, "" 없음.
func finisher() -> String:
	return "megaloaf" if has_mod("mod_throw_megaloaf") else "firework" if has_mod("mod_throw_firework") else ""

func _finish_birds(finish: String) -> float:
	return IncData.MEGALOAF_BIRDS if finish == "megaloaf" else IncData.FIREWORK_BIRDS if finish == "firework" else 1.0

## 지금 든 것으로 가득 모아 던지기를 이어 갈 때 1초에 오는 비둘기와 떨어지는 동전 (피버와 폭주는 뺀 것)
func hand_rate() -> float:
	return bait_birds(selected_def()) * _full_power() * _full_pace()

func hand_worth() -> float:
	return bait_coins(selected_def(), _full_power()) * _full_pace()

func _full_power() -> float:
	return hand_power() * (_finish_birds(finisher()) if throw_most() > throw_least() else 1.0)

func _full_pace() -> float:
	var n := throw_most()
	var wait := throw_seconds(n == throw_least())
	if not streams():
		wait += _charge_one() * (n - throw_least())
	return n / wait

## 도구로 톡 한 번 던질 때 떨어지는 동전
func throw_worth() -> float:
	return bait_coins(selected_def(), hand_power()) * throw_least()

## 먹이를 n개(적지 않으면 도구가 던지는 만큼) 던진다.
## 맨손으로 빨리 던지는 과자와 사료는 한 줌을 quick번에 나눠 던진다. 모아 던지면 한꺼번에 나간다.
func begin_throw(n := 0) -> Dictionary:
	if not can_throw():
		return {}
	var id := selected_bait
	var bait := IncData.get_bait(id)
	var used := clampi(n, throw_least(), throw_most())
	var single := used <= throw_least()
	var finish := finisher() if not single and used == throw_most() else ""
	var portion := portion_of(id)
	_torn[id] = (portion + 1) % int(bait.size) if used == 1 else 0
	_throw_serial += 1
	_locked_by = _throw_serial
	throw_locked = true
	_tally("throws")
	if not single:
		_tally("charged")
	var ctx := {
		"throw_id": _throw_serial, "bait_def": bait, "helper": "", "tool": tool(),
		"share": 1.0 / int(bait.quick) if used == 1 and equipped_tool_id == IncData.START_TOOL else float(used),
		"power": hand_power() * _finish_birds(finish),
		"pieces": int(tool().pieces) + int(ability("extra_throw_pieces")), "portion": portion, "portions": int(bait.size), "used": used,
		"late": throw_failsafe_sec, "speed": throw_speed(single), "finish": finish,
	}
	_pending[_throw_serial] = ctx
	bait_throw_started.emit(ctx)
	_check_companions()
	return ctx

## 손이 다음 먹이를 집을 수 있게 됐다. 날아가는 먹이의 정산과는 따로 풀린다.
func unlock_throw(throw_id: int) -> void:
	if throw_id == _locked_by:
		throw_locked = false

## 사람이 던진 먹이 하나마다 곱하는 배율: 손에 든 도구 × 더 날아가는 조각 (방치형 자동화를 고르면 조금 준다)
func hand_power() -> float:
	return tool().birds * _more_pieces() * (IncData.IDLE_HAND if has_mod("mod_disp_idleking") else 1.0)

func _more_pieces() -> float:
	return 1.0 + IncData.PIECE * ability("extra_throw_pieces")

## 먹이 하나에 모이는 비둘기 (도구와 피버를 곱하기 전)
func bait_birds(bait: Dictionary) -> float:
	return float(bait.birds) + ability("pigeons_per_piece_bonus")

## 이번 식사로 늘어나는 비둘기 = 먹이의 수 × (먹이의 비둘기 + 빵 향기) × 도구나 살포기 × 휘파람 피버. 소수점 아래까지 센다.
func birds_for(bait: Dictionary, share: float, power := 1.0) -> float:
	return bait_birds(bait) * share * power * fever_mult()

## 먹이 하나가 떨어뜨리는 동전 (power는 그것을 뿌린 도구나 살포기의 배율)
func bait_coins(bait: Dictionary, power := 1.0) -> float:
	return bait.won * pow(bait_birds(bait) / bait.birds * power, IncData.COIN_POWER)

## 이번 식사로 떨어지는 동전. 피버 때는 비둘기 대신 "황금 음표"가 값을 올린다.
func coins_for(bait: Dictionary, share: float, power := 1.0) -> float:
	return bait_coins(bait, power) * share * (ability("whistle_coin_mult") if fever_left > 0.0 else 1.0) * _rush()

## 먹이가 땅에 닿아 비둘기들이 먹었다.
## 돌려주는 값: birds 늘어난 수, coins 떨어질 동전 값
func resolve_throw(ctx: Dictionary) -> Dictionary:
	var by_hand: bool = ctx.helper == ""
	if not day_on or by_hand and not _pending.has(ctx.throw_id):
		return {}
	if by_hand:
		_pending.erase(ctx.throw_id)
		unlock_throw(ctx.throw_id)
		if ctx.has("ultimate"):          # 궤도 바게트가 떨어지면 비둘기 대군이 몰려든다
			rush_left = IncData.RUSH_SECONDS
			rush_changed.emit(rush_left)
			_whistle_fever()
			if has_mod("mod_orbital_aura"):
				aura_left = IncData.AURA_SECONDS
				aura_changed.emit(aura_left)
	# 소수점 아래는 다음으로 넘긴다 (식빵 한 조각이면 적어도 한 마리)
	_carry += birds_for(ctx.bait_def, ctx.share, ctx.power)
	var gain := int(floorf(_carry + .000001))
	_carry = maxf(0.0, _carry - gain)
	var won_now := maxi(1, roundi(coins_for(ctx.bait_def, ctx.share, ctx.power) / 10.0)) * 10
	ground_value += won_now
	var pieces := 1
	if by_hand:
		pieces = IncData.TOOL_COIN_COUNT[ctx.tool.tier - 1] / int(ctx.get("shots", 1))
		if pieces > 1:                   # 모아 던지면 동전도 와르르 떨어진다
			pieces += clampi(ctx.used - int(ctx.tool.breads), 0, IncData.CHARGE_COINS)
	var result := {"birds": gain, "coins": split_coins(won_now, pieces)}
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

## 엔딩을 끝까지 보았다(건너뛴 것도). 이제부터는 10억 마리를 모아도 여느 날처럼 저녁이 온다.
func note_ending() -> void:
	ending_seen = true
	save_game()

func add_pigeons(n: int) -> void:
	if n <= 0 or not day_on:
		return
	var before := best
	pigeons += n
	best = maxi(best, pigeons)
	rate += n / IncData.RATE_SPAN
	top_rate = maxf(top_rate, rate)
	pigeons_changed.emit(pigeons, n)
	while stage < IncData.MILESTONES.size() and best >= int(IncData.MILESTONES[stage].at):
		stage += 1
		milestone_reached.emit(stage)
		if stage == IncData.MILESTONES.size() and not ending_seen:
			goal_reached.emit()      # 엔딩을 다 보면 note_ending()이 불린다
	for tier in IncData.tiers():
		if before < tier.at and best >= tier.at:
			tier_unlocked.emit(tier.index)
	for skin in IncData.SKINS:
		if before < skin.at and best >= skin.at:
			skin_unlocked.emit(skin.id)
	if best > before:
		_check_companions()
	_touch()

## ============================================================================
## 돈: 동전 줍기 · 뒤지기 · 이웃의 선물
## ============================================================================
func _earn(value: int, reason: String) -> void:
	money += value
	money_earned += value
	day_won += value
	money_changed.emit(money, value, reason)
	_touch()

func _spend(value: int, reason: String) -> void:
	money -= value
	money_changed.emit(money, -value, reason)

## 동전을 주웠다. 고양이와 강아지가 물어 온 것은 손수 주운 수에 넣지 않는다. 하루가 끝난 뒤에 닿은 것은 이미 장부에 적혔다.
func collect(value: int, by_hand := true) -> void:
	if not day_on:
		return
	ground_value = maxi(0, ground_value - value)
	if by_hand:
		_tally("picked")
	_earn(value, "coin")
	if by_hand:
		_check_companions()

## 뒤져서 나오는 동전의 단위: 지금 든 먹이를 손에 든 도구로 던졌을 때를 따라 커진다 (처음에는 ₩100)
func find_unit() -> float:
	var first: float = IncData.BAITS[0].won / IncData.THROW_SECONDS
	return IncData.FIND * pow(hand_worth() / first, IncData.FIND_POWER) * ability("rummage_coin_mult")

## 벤치 밑 · 쓰레기통 · 화단 · 자판기 반환구를 뒤졌다: 처음에는 ₩100~500. "재빠른 손놀림"을 키우면 이따금 두 배(lucky)가 나온다.
## 까마귀 · 까치 · 라쿤 · 너구리 · 수달 · 여우가 대신 뒤져도 똑같이 나온다.
func rummage() -> Dictionary:
	var lucky := _rng.randf() < ability("rummage_double_chance")
	var value := roundi(_rng.randi_range(1, 5) * find_unit() * (2.0 if lucky else 1.0) / 10.0) * 10
	_tally("rummages")
	_earn(value, "rummage")
	_check_companions()
	return {"won": value, "lucky": lucky}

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
	return in_play() and day_on and whistle_cooldown_remaining <= 0.0

## 휘이이익~ 피버가 터지고 쿨타임이 돈다. 아직 숨이 차면 false.
func do_whistle() -> bool:
	if not can_whistle():
		return false
	whistle_cooldown_remaining = ability("whistle_cooldown_mult")
	if helps("whistle_echo"):
		_echo_wait = IncData.companion_for("whistle_echo").value
	_whistle_fever(whistle_waited)
	whistle_waited = 0.0
	_tally("whistles")
	_check_companions()
	_touch()
	return true

func _whistle_fever(waited := 0.0, part := 1.0) -> void:
	if has_mod("mod_whistle_snap"):
		_snap(waited, part)
		return
	fever_left = ability("whistle_fever_duration")
	fever_changed.emit(fever_mult(), fever_left)
	_touch()

## 즉발 기습 휘파람: 피버 대신 한꺼번에 몰려오는 비둘기. 피버였다면 손으로 던져 더 왔을 만큼이고, 적어도 가득 모아 한 번 던진 만큼은 온다.
## 그래서 피버 비둘기와 피버 시간을 키우면 이것도 함께 는다. 다시 불 수 있게 된 뒤 참은(waited초) 만큼 더 온다: 쉴 새 없이 불지 않아도 손해가 아니다.
func snap_birds(mult: float = ability("whistle_fever_mult"), seconds: float = ability("whistle_fever_duration"), waited := 0.0) -> int:
	var fever := minf(seconds, ability("whistle_cooldown_mult") / IncData.SNAP_COOLDOWN)
	var least := bait_birds(selected_def()) * throw_most() * hand_power()
	var more := lerpf(1.0, IncData.SNAP_WAITED, pow(clampf(waited / IncData.SNAP_WAIT, 0.0, 1.0), 2.0))
	return maxi(1, roundi(maxf(least, hand_rate() * (mult - 1.0) * fever * IncData.SNAP_PART) * more * _rush()))

## 황금 음표를 키웠으면 몰려온 비둘기가 동전도 떨어뜨린다. 손으로 던져 그만큼 불렀을 때의 동전에 견준 값이다.
func snap_won(birds: int, mult: float = ability("whistle_coin_mult")) -> int:
	return roundi(birds * hand_worth() / hand_rate() * (mult - 1.0) / 10.0) * 10

func _snap(waited: float, part: float) -> void:
	var birds := maxi(1, roundi(snap_birds(ability("whistle_fever_mult"), ability("whistle_fever_duration"), waited) * part))
	var value := snap_won(birds)
	var coins: Array[int] = []
	if value > 0:
		ground_value += value
		coins = split_coins(value, 6)
	add_pigeons(birds)
	whistle_snapped.emit(birds, coins)
	_touch()

## 황금 동전 비로 한 번에 떨어지는 금화의 값: ₩500부터. 그동안 손으로 던져 버는 돈을 따라 커진다.
func rain_coin() -> int:
	return maxi(1, roundi(hand_worth() * ability("whistle_coin_mult") * IncData.RAIN_PART * IncData.RAIN_EVERY / 500.0)) * 500

func _rain() -> void:
	var value := rain_coin()
	ground_value += value
	coin_rained.emit(value)

## ============================================================================
## 스킬 개조: 스킬을 배우거나 써 보면 이웃이 찾아와 셋을 권한다. 하나를 고르면 그 묶음은 끝이고, 바꿀 수 없다
## ============================================================================
func has_mod(id: String) -> bool:
	return mods.has(id)

## 그 묶음(throw · whistle · dispenser · orbital)에서 고른 것. 아직이면 빈 이름.
func mod_in(group: String) -> String:
	for id: String in mods:
		if IncData.get_mod(id).group == group:
			return id
	return ""

## 이웃이 찾아오기까지 [해 본 만큼, 해 볼 만큼]. 스킬을 사야 하는 것은 [0, 1]에서 [1, 1]이 되고, 휘파람은 표에 적힌 만큼 불어 봐야 한다 (whistle_10).
func mod_steps(group: String) -> Array[int]:
	var needs: String = IncData.mods_in(group)[0].needs
	if needs.begins_with("whistle_"):
		return [count("whistles"), needs.trim_prefix("whistle_").to_int()]
	var have := not dispensers.is_empty() if needs == "any_dispenser" else ultimate > 0 if needs == IncData.ultimate().id else upgrade_level(needs) > 0
	return [int(have), 1]

## 이 묶음을 권하러 올 때가 되었는지 (이미 골랐으면 오지 않는다)
func mod_ready(group: String) -> bool:
	if mod_in(group) != "":
		return false
	var steps := mod_steps(group)
	return steps[0] >= steps[1]

## 지금 찾아올 이웃이 권하는 묶음. 여럿이면 표에서 앞의 것부터. 없으면 빈 이름.
func mod_due() -> String:
	for group in IncData.mod_groups():
		if mod_ready(group):
			return group
	return ""

func pick_mod(id: String) -> bool:
	var def := IncData.get_mod(id)
	if def.is_empty() or not mod_ready(def.group):
		return false
	mods[id] = mods.size() + 1
	# 돌고 있던 것도 새 규칙에 맞춘다
	if id == "mod_whistle_snap" and fever_left > 0.0:
		fever_left = 0.0
		fever_changed.emit(1.0, 0.0)
	whistle_cooldown_remaining = minf(whistle_cooldown_remaining, ability("whistle_cooldown_mult"))
	ultimate_left = minf(ultimate_left, ultimate_cooldown())
	for machine: String in _auto_wait:
		_auto_wait[machine] = minf(_auto_wait[machine], dispenser_every(machine))
	mod_picked.emit(id)
	_touch()
	save_game()
	return true

## 이제 쓸모없어진 강화 (기관총 손목을 고르면 꾹 눌러 와르르와 빠른 모으기. 송풍기를 들었을 때만 바람이 세지므로 살 수 있다)
func upgrade_shut(id: String) -> bool:
	return has_mod("mod_throw_minigun") and not streams() and IncData.get_upgrade(id).stat in ["charge_throw_max_pieces", "charge_time_mult"]

## ============================================================================
## 동료가 대신 하는 일
## ============================================================================
## 동물이 얼마나 부지런한지 (1 = 보통). 카피바라가 오면 모두 25% 짧은 간격으로 일한다.
func helper_pace() -> float:
	var pace := 1.0 / (1.0 - float(IncData.companion_for("helper_harmony").value)) if helps("helper_harmony") else 1.0
	return pace * (IncData.IDLE_SPEED if has_mod("mod_disp_idleking") else 1.0)

## 몇 초마다 다음 곳을 뒤지거나 선물을 물어 오는지
func helper_interval(id: String) -> float:
	var every: float = IncData.get_companion(id).value
	return (every if every > 1.0 else IncData.SEARCH_EVERY) / helper_pace()

## 뱁새와 펭귄이 물어 온 동전들: 지금 든 것으로 열 번 던질 때 떨어지는 동전의 30%와 100%
func helper_gift(id: String) -> Array[int]:
	var part := .3 if IncData.get_companion(id).kind == "gift_coin_30pct" else 1.0
	var gift := maxi(1, roundi(throw_worth() * IncData.SET_THROWS * part / 10.0)) * 10
	ground_value += gift
	_touch()
	return split_coins(gift, 3)

## ============================================================================
## 자동 살포기: 아침마다 켜야 돈다. 켜 두면 저녁까지 지금 든 먹이를 끝없이 뿌린다
## ============================================================================
## 켠다. 켜진 것을 또 켤 수는 없다. 담당 동물이 켠 것(by_hand = false)은 손으로 켠 날에 넣지 않는다.
func switch_on(id: String, by_hand := true) -> bool:
	if not day_on or dispenser_level(id) < 1 or machines.has(id):
		return false
	machines[id] = warm_up()
	_auto_wait[id] = 0.0
	if by_hand:
		_tally("on_" + id)
	machine_switched.emit(id, by_hand)
	if by_hand:
		_check_companions()
	_touch()
	return true

func machine_on(id: String) -> bool:
	return machines.has(id)

## 켜고 나서 첫 먹이가 나오기까지(초). 고슴도치가 있으면 기다리지 않는다. 오버클럭은 시동이 조금 더 걸린다.
func warm_up() -> float:
	return (0.0 if helps("dispenser_warmup_skip") else IncData.WARM_UP) + (IncData.OVERCLOCK_WARM if has_mod("mod_disp_overclock") else 0.0)

## 지금까지 이 살포기를 손으로 켠 날. 이만큼 켜 주면 담당 동물이 찾아와 대신 켠다.
func hand_switched(id: String) -> int:
	return count("on_" + id)

## 몇 초마다 뿌리는지. 한 단계마다 같은 비율로 빨라진다.
func dispenser_every(id: String, level := dispenser_level(id)) -> float:
	var def := IncData.get_dispenser(id)
	return def.slow * pow(def.fast / def.slow, (maxi(level, 1) - 1.0) / (def.max - 1.0)) / _machine_speed()

func _machine_speed() -> float:
	return IncData.OVERCLOCK_SPEED if has_mod("mod_disp_overclock") else IncData.ECO_SPEED if has_mod("mod_disp_eco") else IncData.IDLE_SPEED if has_mod("mod_disp_idleking") else 1.0

## 먹이 하나마다 곱하는 배율
func dispenser_power(id: String) -> float:
	return float(IncData.get_dispenser(id).birds) * (IncData.ECO_BIRDS if has_mod("mod_disp_eco") else 1.0)

func _spread(id: String) -> void:
	var def := IncData.get_dispenser(id)
	dispenser_fired.emit(id, {"throw_id": -1, "bait_def": selected_def(), "helper": id, "share": float(def.breads), "power": dispenser_power(id),
		"pieces": int(def.pieces), "used": int(def.breads)})

## ============================================================================
## 필살기: 궤도 바게트 (Q)
## ============================================================================
func ultimate_maxed() -> bool:
	return ultimate >= IncData.ULTIMATE_MAX

func ultimate_price() -> int:
	return _round_price(float(IncData.ultimate().price) * pow(IncData.ULTIMATE_GROW, ultimate))

## 한 번 쓰고 다시 쓸 수 있을 때까지(초)
func ultimate_cooldown(level := ultimate) -> float:
	return (IncData.ULTIMATE_COOLDOWN - IncData.ULTIMATE_FASTER * (maxi(level, 1) - 1)) \
		* (IncData.HEAVY_COOLDOWN if has_mod("mod_orbital_heavy") else IncData.TRIPLE_COOLDOWN if has_mod("mod_orbital_triple") else 1.0)

## 먹이 하나의 힘이 맨손의 몇 배인지 (3연타면 세 발을 더한 것)
func ultimate_blow(level := ultimate) -> float:
	return IncData.ultimate().birds * (1.0 + IncData.ULTIMATE_POWER * (maxi(level, 1) - 1)) \
		* (IncData.HEAVY_BIRDS if has_mod("mod_orbital_heavy") else IncData.AURA_HIT if has_mod("mod_orbital_aura") else 3.0 * IncData.TRIPLE_BIRDS if has_mod("mod_orbital_triple") else 1.0)

## 먹이 하나마다 곱하는 배율
func ultimate_power(level := ultimate) -> float:
	return ultimate_blow(level) * _more_pieces()

func buy_ultimate() -> bool:
	var price := ultimate_price()
	if ultimate_maxed() or money < price:
		return false
	_spend(price, "ultimate")
	ultimate += 1
	ultimate_grew.emit(ultimate)
	_touch()
	return true

func can_ultimate() -> bool:
	return in_play() and day_on and not won() and ultimate > 0 and ultimate_left <= 0.0

## 지금 든 먹이 100개를 뭉쳐 하늘로 올린다. 손에 든 도구는 그대로 쓴다.
## 3연타 폭격이면 셋으로 나뉘어 떨어진다. 둘째와 셋째는 첫째의 more에 들어 있고, 저마다 떨어질 때 정산한다.
func begin_ultimate() -> Dictionary:
	if not can_ultimate():
		return {}
	var used := int(IncData.ultimate().breads)
	var shots := 3 if has_mod("mod_orbital_triple") else 1
	var ctx := {}
	var left := used
	for i in shots:
		_throw_serial += 1
		var part := ceili(float(left) / (shots - i))
		left -= part
		var one := {"throw_id": _throw_serial, "bait_def": selected_def(), "helper": "", "tool": IncData.ultimate(), "power": ultimate_power(),
			"share": float(used) / shots, "pieces": 1, "used": part, "ultimate": ultimate, "late": throw_failsafe_sec + i, "shot": i, "shots": shots, "more": []}
		_pending[_throw_serial] = one
		if i == 0:
			ctx = one
		else:
			ctx.more.append(one)
	ultimate_left = ultimate_cooldown()
	_tally("ultimates")
	ultimate_started.emit(ctx)
	_touch()
	return ctx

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
	if upgrade_maxed(id) or upgrade_shut(id) or money < price:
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

## 앞의 세 자리만 남긴 깔끔한 값 (₩13,482 → ₩13,500)
func _round_price(v: float) -> int:
	var unit := maxf(10.0, pow(10.0, floorf(log(v) / log(10.0)) - 2.0))
	return int(roundf(v / unit) * unit)

func skin_open(id: String) -> bool:
	return best >= int(IncData.get_skin(id).at)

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

## 오는 조건이 지금 얼마나 찼는지. pigeons_total은 하루 최고 기록, switched_on은 그 동물이 맡을 살포기를 손으로 켠 날이다 (살포기를 사야 셀 수 있다).
func companion_progress(id: String) -> int:
	var by: String = IncData.get_companion(id).by
	match by:
		"pigeons_total": return best
		"switched_on": return hand_switched(IncData.machine_of(id))
	return count(PROGRESS[by])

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
## 저장
## ============================================================================
func to_save() -> Dictionary:
	# JSON의 숫자는 실수라 큰 정수가 어긋난다. 마릿수와 돈은 글자로 적는다.
	var out := {"version": SAVE_VERSION, "day": day, "baits": baits.keys(), "selected": selected_bait, "stage": stage, "companions": companions,
		"upgrades": upgrades, "tools": tools.keys(), "equipped_tool_id": equipped_tool_id, "ultimate": ultimate,
		"dispensers": dispensers, "skins": skins, "mods": mods, "ending_seen": ending_seen, "play_seconds": play_seconds, "top_rate": top_rate,
		"best": str(best), "money": str(money), "earned": str(money_earned)}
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
		9, 8, 7, 6: return _from_v9(data)
		5: return _from_v9(_from_v5(data))
	return {}

func load_game() -> bool:
	var data := read_save()
	if data.is_empty():
		return false
	from_save(data)
	return true

func from_save(data: Dictionary) -> void:
	reset_run()
	day = maxi(1, int(data.get("day", 1)))
	best = maxi(0, int(str(data.get("best", "0"))))
	top_rate = maxf(0.0, float(data.get("top_rate", 0.0)))
	money = maxi(0, int(str(data.get("money", "0"))))
	money_earned = maxi(money, int(str(data.get("earned", "0"))))
	for id: Variant in data.get("baits", []):
		if not IncData._find(IncData.BAITS, str(id)).is_empty():
			baits[str(id)] = true
	equip_bait(str(data.get("selected", IncData.START_BAIT)))
	stage = clampi(int(data.get("stage", 0)), 0, IncData.MILESTONES.size())
	companions = _levels(data.get("companions", {}), IncData.companions())
	upgrades = _levels(data.get("upgrades", {}), IncData.upgrades())
	for id: String in upgrades:
		upgrades[id] = mini(upgrades[id], int(IncData.get_upgrade(id).max))
	for id: Variant in data.get("tools", []):
		if not IncData.get_tool(str(id)).is_empty():
			tools[str(id)] = true
	equip_tool(str(data.get("equipped_tool_id", IncData.START_TOOL)))
	ultimate = clampi(int(data.get("ultimate", 0)), 0, IncData.ULTIMATE_MAX)
	dispensers = _levels(data.get("dispensers", {}), IncData.dispensers())
	for id: String in dispensers:
		dispensers[id] = mini(dispensers[id], int(IncData.get_dispenser(id).max))
	var picked := _levels(data.get("mods", {}), IncData.mods())
	var order := picked.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return picked[a] < picked[b])
	for id: String in order:
		if mod_in(IncData.get_mod(id).group) == "":
			mods[id] = mods.size() + 1
	for id: String in data.get("skins", {}):
		if not IncData.get_skin(id).is_empty() and skin_open(id):
			skins[id] = bool(data.skins[id])
	for id: String in data.get("counts", {}):
		counts[id] = int(str(data.counts[id]))
	# 이미 조건을 채운 동료는 조용히 와 있다 (예전 저장이나 고친 표 때문에 알림이 쏟아지지 않게)
	for def in IncData.companions():
		if companions.has(def.id) or companion_progress(def.id) >= def.need:
			_join(def.id)
	ending_seen = bool(data.get("ending_seen", false))
	play_seconds = float(data.get("play_seconds", 0.0))
	_touch()

func _levels(from: Dictionary, rows: Array) -> Dictionary:
	var out := {}
	for id: String in from:
		if not IncData._find(rows, id).is_empty() and int(from[id]) > 0:
			out[id] = int(from[id])
	return out

## ----------------------------------------------------------------------------
## 예전 저장 잇기: 판마다 하나씩 거쳐 온다
## ----------------------------------------------------------------------------
## v9까지는 날짜 없이 비둘기를 모으고 먹이를 사서 썼다 (ADR-051 전). 돈과 산 것, 와 있는 동료, 지나온 마일스톤을 그대로 들고 첫날을 맞는다.
## 그때 살 수 있던 먹이는 모두 내 것이 되고, 없어진 에코백에 쓴 돈은 돌려준다. 하루 기록은 여기서부터 새로 쓴다.
const OLD_OPEN := {"bread_morning": 1, "bread_salt": 1, "bread_soboro": 2, "snack_shrimp": 2, "bread_croissant": 3, "bread_garlic": 3, "snack_chips": 3,
	"bread_redbean": 4, "bread_twist": 4, "feed_cheese": 4, "feed_kibble": 5, "bread_baguette": 5, "bread_castella": 5, "snack_popcorn": 5,
	"bread_pizza": 6, "feed_tuna": 6, "bread_loaf": 7}
const OLD_BAG := "upg_bait_bag_bonus"
const OLD_WON := 5                # v8까지는 비둘기 한 마리에 ₩10이었다. 지금은 ₩50이라, 그때 모은 돈도 이만큼 늘려 잇는다
static func _from_v9(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	var money := maxi(0, int(str(old.get("money", "0"))))
	var earned := maxi(0, int(str(old.get("earned", "0"))))
	var ups: Dictionary = data.get("upgrades", {})
	if int(old.get("version", 0)) < 8:                     # 옷과 소지품, 돈으로 키우던 도우미
		for id: Variant in old.get("equips", []):
			money += int(OLD_EQUIPS.get(str(id), 0))
		for id: String in OLD_WORKERS:
			money += roundi(OLD_WORKERS[id] * (pow(2.2, maxi(0, int(old.get("levels", {}).get(id, 0)) - 1)) - 1.0) / 1.2)
		for id: String in OLD_UPGRADES:
			if int(ups.get(id, 0)) > 0:
				ups[OLD_UPGRADES[id]] = maxi(int(ups[id]), int(ups.get(OLD_UPGRADES[id], 0)))
		money += roundi(1500.0 * (pow(2.8, maxi(0, int(ups.get("coin", 0)))) - 1.0) / 1.8)
	if int(old.get("version", 0)) < 9:
		money *= OLD_WON
		earned *= OLD_WON
	money += roundi(1800.0 * (pow(3.32, maxi(0, int(ups.get(OLD_BAG, 0)))) - 1.0) / 2.32)
	data.money = str(money)
	data.earned = str(maxi(money, earned))
	data.upgrades = ups
	data.baits = OLD_OPEN.keys().filter(func(id: String) -> bool: return int(old.get("stage", 0)) >= OLD_OPEN[id])
	var top := IncData.START_BAIT
	for id: String in data.baits:
		if IncData.get_bait(id).birds > IncData.get_bait(top).birds:
			top = id
	data.selected = top
	var tools: Array = data.get("tools", []).duplicate()
	if IncData.ultimate().id in tools:                     # v7까지는 궤도 호출기도 손에 드는 도구였다
		data.ultimate = maxi(1, int(old.get("ultimate", 0)))
	if str(old.get("equipped_tool_id", "")) == IncData.ultimate().id:
		for tool in IncData.tools():
			if tool.id in tools:
				data.equipped_tool_id = tool.id
	return data

## v5.5: 네 종의 새는 모두 비둘기가 되고, 도우미 가운데 지금도 있는 셋은 동료로 남는다. 도우미를 키우는 데 쓴 돈은 돌려준다.
const V5_GROW := 1.75
const V5_HELPERS := {"rat_base": ["rat", 1200], "rat_hamster": ["hamster", 8000], "cat_base": ["cat", 2500],
	"cat_cheese": ["", 15_000], "rat_shrew": ["", 50_000], "cat_raccoon": ["", 120_000], "rat_chef": ["", 400_000], "cat_calico": ["", 900_000]}
static func _from_v5(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	var back := 0.0
	data.companions = {}
	for id: String in old.get("helpers", {}):
		var level := maxi(0, int(old.helpers[id]))
		if V5_HELPERS.has(id) and level > 0:
			back += V5_HELPERS[id][1] * (pow(V5_GROW, level) - 1.0) / (V5_GROW - 1.0)
			if V5_HELPERS[id][0] != "":
				data.companions[V5_HELPERS[id][0]] = data.companions.size() + 1
	data.money = str(int(str(old.get("money", "0"))) + roundi(back))
	data.counts = old.get("counts", {}).duplicate()
	data.counts.picked = data.counts.get("coins", "0")
	return data

## ADR-048로 없어진 옷과 소지품 20종. 거기에 쓴 돈은 돌려준다.
const OLD_EQUIPS := {"hat_chick": 11_000, "hat_captain": 49_000, "hat_catband": 220_000, "hat_shades": 1_600_000, "hat_baker": 12_000_000,
	"top_hoodie": 6500, "top_vest": 30_000, "top_apron": 360_000, "top_padding": 4_500_000, "top_tank": 54_000_000,
	"bag_plastic": 4000, "bag_carrot": 130_000, "bag_backpack": 980_000, "bag_lunch": 7_400_000, "bag_costco": 20_000_000,
	"acc_coin": 18_000, "acc_phone": 80_000, "acc_bell": 600_000, "acc_cheese": 2_700_000, "acc_clip": 33_000_000}

## v6 저장까지 돈으로 키우던 도우미 넷(처음 값). 이제 동물은 키우지 않으므로 거기에 쓴 돈은 돌려준다.
const OLD_WORKERS := {"rat": 1500, "hamster": 4000, "cat": 2500, "dog": 3000}

## ADR-047 전에 키우던 강화: 하는 일이 같은 능력에 단계를 물려주고, 없어진 "반짝 동전"에 쓴 돈은 돌려준다.
const OLD_UPGRADES := {"magnet": "upg_stat_coin_magnet", "handful": "upg_bait_pieces", "speed": "upg_bait_rate"}

## ============================================================================
## 기기 설정
## ============================================================================
func _load_settings() -> void:
	settings = SETTING_DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(SETTINGS_PATH) == OK and file.has_section("settings"):
		for key in file.get_section_keys("settings"):
			settings[key] = file.get_value("settings", key)
		_from_old_settings()
	for key: String in SETTING_RANGES:
		settings[key] = clampi(int(settings[key]), SETTING_RANGES[key][0], SETTING_RANGES[key][1])

## v6까지 따로 고르던 전체 음량과 해상도를 지금 설정으로 옮긴다. 듣던 크기와 보던 창이 그대로 이어진다.
func _from_old_settings() -> void:
	if settings.has("master_vol"):
		for key in ["bgm_vol", "sfx_vol"]:
			settings[key] = clampi(roundi(float(settings[key]) * float(settings.master_vol) / MASTER_VOLUME), 0, 100)
		settings.erase("master_vol")
	if settings.has("resolution"):
		settings.window_size = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)][clampi(int(settings.resolution), 0, 2)]
		settings.erase("resolution")
	if not settings.window_size is Vector2i or settings.window_size.x < 320 or settings.window_size.y < 180:
		settings.window_size = SETTING_DEFAULTS.window_size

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
