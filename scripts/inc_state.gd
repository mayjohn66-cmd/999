extends Node

## ============================================================================
## 빌리전 v6.8 게임 상태 (Autoload: GameState) — ADR-042 · 044 · 046 · 047 · 048 · 049
## 날짜 · 페이즈 · 마감 · 게임오버 · 동물 판매가 없다. 광장 한 곳에서 실시간으로 돌아간다.
##
##   begin_throw(n) → bait_throw_started → (손과 먹이가 날아감) → resolve_throw(ctx)
##     → 비둘기가 늘고 result.coins가 바닥에 떨어짐 → 주우면 collect(값)
##     도구마다 한 번에 쓰는 먹이가 다르고, 꾹 눌러 와르르를 배우면 charged(누른 시간)만큼 모아 던진다.
##   자동 살포기: fill_tank(id)로 가방의 먹이를 빵통에 옮겨 담으면 돈다 → dispenser_fired(id, ctx) → resolve_throw(ctx)
##   필살기: begin_ultimate() → ultimate_started → (궤도 바게트가 떨어짐) → resolve_throw(ctx) → 피버
##   휘파람: do_whistle() → 피버와 쿨타임. 앵무새가 있으면 잠시 뒤 whistle_echoed
##   스킬 개조: 비둘기가 1천 · 1만 · … · 1억 마리를 넘을 때마다 offer_mods()로 카드 셋을 내밀고 pick_mod(id)로 하나를 고른다.
##     고른 카드는 던지기 · 필살기 · 휘파람 · 살포기의 규칙을 바꾼다. 어디가 바뀌는지는 has_mod(id)를 찾으면 된다.
##   동물 동료 28종은 배수를 올리지 않는다. 뒤지기 · 빵통 채우기 · 배달 · 선물처럼 귀찮은 일을 대신 한다.
##     helper_interval(id)마다 광장의 동물이 일하고, 다 하면 helper_find · helper_gift를 부른다.
##     빵통은 처음에 손으로 채운다. 채운 먹이가 어느 만큼 쌓이면 담당 동물이 찾아와, pack_errand(id)로 가방에서 빵을 챙겨 deliver_errand(id)로 붓는다.
##
## 연출은 시그널만 듣는다. 규칙과 숫자는 IncData와 이 파일에만 있다.
## 상태를 바꾸는 일은 던지기 · 휘파람 · 줍기 · 사기마다 함수 하나다 (나중에 함께하기를 붙일 때 그대로 감싼다).
## ============================================================================

const SAVE_PATH := "user://billigeon_v5_save.json"
const SAVE_VERSION := 9
const OLD_WON := 5                # v8까지는 비둘기 한 마리에 ₩10이었다. 지금은 ₩50이라, 그때 모은 돈도 이만큼 늘려 잇는다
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
signal dispenser_fired(id: String, ctx: Dictionary)    # 살포기가 빵통의 먹이를 뿌림
signal tank_changed(id: String)                        # 살포기의 빵통이 비었거나 빵이 들어왔음
signal tank_fed(id: String, n: int)                    # 손으로 빵통에 먹이를 부었음
signal ultimate_grew(level: int)                       # 필살기를 사거나(1) 키움
signal ultimate_started(ctx: Dictionary)
signal ultimate_ready                                  # 필살기를 다시 쓸 수 있음
signal rush_changed(seconds: float)                    # 궤도 바게트가 떨어져 비둘기 대군이 몰려옴 (0 = 끝남)
signal aura_changed(seconds: float)                    # 꽂힌 바게트가 황금빛을 뿜기 시작함 (0 = 끝남)
signal mod_picked(id: String)                          # 스킬 개조 카드를 골랐음
signal bait_reordered(id: String, n: int)              # 코끼리 땃쥐가 떨어진 먹이를 주문했음
signal whistle_echoed                                  # 앵무새가 휘파람을 한 번 더 따라 불렀음
signal whistle_ready                                   # 휘파람을 다시 불 수 있음
signal whistle_snapped(birds: int, coins: Array[int])  # 즉발 기습 휘파람에 비둘기가 한꺼번에 몰려왔음
signal coin_rained(value: int)                         # 황금 음표 샤워: 하늘에서 금화 하나가 떨어짐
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
var stock := {}                 # 먹이 → 가방에 남은 수
var selected_bait := IncData.START_BAIT
var stage := 0                  # 지난 마일스톤 수
var companions := {}            # 와 있는 동료 → 온 순서
var upgrades := {}
var tools := {}                 # 산 손 도구
var equipped_tool_id := IncData.START_TOOL
var ultimate := 0               # 필살기의 단계 (0 = 아직 없음)
var dispensers := {}            # 광장에 세운 살포기 → 단계 (세우면 1)
var tanks := {}                 # 살포기 → 빵통에 든 것 [[먹이, 수], …]. 먼저 넣은 것부터 나온다
var skins := {}                 # 스킨 → 켜짐
var auto_reorder := true        # 고른 먹이가 떨어지면 바로 주문 (코끼리 땃쥐가 온 뒤부터)
var mods := {}                  # 고른 스킬 개조 카드 → 고른 순서
var mod_offer: Array[String] = []       # 지금 내민 카드 셋. 고를 때까지 바뀌지 않는다 (껐다 켜도 같은 카드다)
var counts := {}                # throws · charged(모아 던지기) · picked(손수 주운 동전) · fills(손수 채운 빵통) · fed_살포기(거기에 손으로 넣은 먹이) · ultimates · rummages · whistles · pets · buys
var liked := {}
var ending_seen := false
var play_seconds := 0.0

# --- 저장하지 않는 값 ---------------------------------------------------------
var throw_locked := false
var whistle_cooldown_remaining := 0.0   # 휘파람을 다시 불 수 있을 때까지 남은 초
var fever_left := 0.0           # 휘파람 피버가 남은 초
var ultimate_left := 0.0        # 필살기를 다시 쓸 수 있을 때까지 남은 초
var rush_left := 0.0            # 비둘기 대군 폭주가 남은 초
var aura_left := 0.0            # 꽂힌 바게트의 황금빛이 남은 초 (잔향 빵가루 오오라)
var has_saved_run := false
var save_enabled := true
var settings := SETTING_DEFAULTS.duplicate()
var settings_save_enabled := true
var paused := false             # 메뉴가 열려 있거나 새 손님을 소개하는 중
var machines_rest := false      # 엔딩 장면 동안 살포기는 빵을 쓰지 않고 쉰다
var title_active := true
var title_transitioning := false
var title_opening_sms := false
var title_transition_failsafe_sec := 8.0
var throw_failsafe_sec := 5.0   # 연출이 정산을 부르지 못해도 먹이를 잃지 않게. 광장이 멈춘 동안은 세지 않는다
var _title_serial := 0
var _throw_serial := 0
var _locked_by := 0             # 지금 손을 쓰고 있는 던지기의 번호
var _pending := {}              # 던진 번호 → ctx
var _carry := 0.0               # 소수점 아래 마릿수
var _echo_wait := 0.0           # 앵무새가 따라 부르기까지 남은 초 (0 = 없음)
var _rain_wait := 0.0           # 다음 금화가 떨어지기까지 남은 초 (황금 음표 샤워)
var _tossed := {}               # 먹이 → 맨손 한 줌 가운데 던진 조각
var _torn := {}                 # 먹이 → 큰 빵에서 이미 뜯어 던진 조각
var _auto_wait := {}            # 살포기 → 다음에 뿌리기까지 남은 초
var _errands := {}              # 살포기 → 담당 동물이 들고 오는 중인 빵 [[먹이, 수], …]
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
	for ctx: Dictionary in _pending.values():
		ctx.late -= delta
		if ctx.late <= 0.0:
			resolve_throw(ctx)
	for id: String in dispensers:
		if tanks.has(id) and not machines_rest:
			_auto_wait[id] = float(_auto_wait.get(id, IncData.TANK_START)) - delta
			while _auto_wait[id] <= 0.0 and tanks.has(id):
				_auto_wait[id] += dispenser_every(id)
				_spread(id)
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
	ultimate = 0
	dispensers = {}
	tanks = {}
	_auto_wait = {}
	_errands = {}
	_tossed = {}
	_torn = {}
	auto_reorder = true
	mods = {}
	mod_offer = []
	skins = {}
	counts = {}
	liked = {}
	ending_seen = false
	play_seconds = 0.0
	throw_locked = false
	whistle_cooldown_remaining = 0.0
	ultimate_left = 0.0
	rush_left = 0.0
	aura_left = 0.0
	_echo_wait = 0.0
	_rain_wait = 0.0
	_pending = {}
	fever_left = 0.0
	_dirty = 0.0
	paused = false
	machines_rest = false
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

## 내 스펙 열네 가지의 값. level을 주면 그 단계일 때를 미리 셈한다 (폰의 "지금 → 다음").
func ability(stat: String, level := -1) -> float:
	var def := IncData.upgrade_for(stat)
	var more: float = def.step * (upgrade_level(def.id) if level < 0 else level)
	match stat:
		"player_move_speed": return IncData.WALK + more                                # 걷는 속도(m/s). 달릴 때도 같은 만큼 는다
		"coin_pickup_radius": return IncData.PICK_RADIUS + more                        # 동전을 줍는 거리(m)
		"rummage_cooldown_mult": return IncData.RUMMAGE_COOLDOWN * (1.0 + more)        # 뒤진 곳이 다시 차는 시간(초)
		"whistle_radius": return IncData.WHISTLE_RADIUS + more
		"whistle_fever_mult":
			var bonus: float = IncData.WHISTLE_FEVER + more - 1.0
			return 1.0 + bonus * (IncData.RAIN_FEVER if has_mod("mod_whistle_coinrain") else 1.0)
		"whistle_fever_duration": return (IncData.WHISTLE_FEVER_SECONDS + more) * (IncData.SYMPHONY_FEVER if has_mod("mod_whistle_symphony") else 1.0)
		"whistle_cooldown_mult":                                                       # 다시 불 때까지(초)
			return IncData.WHISTLE_COOLDOWN * (1.0 + more) * (IncData.SYMPHONY_COOLDOWN if has_mod("mod_whistle_symphony") else IncData.SNAP_COOLDOWN if has_mod("mod_whistle_snap") else 1.0)
		"bait_bag_capacity_mult":                                                      # 가방에 담을 수 있는 먹이
			var n := upgrade_level(def.id) if level < 0 else level
			return IncData.BAG_MAX if n >= def.max else floorf(IncData.BAG * pow(def.step, n))
		"extra_throw_pieces", "pigeons_per_piece_bonus", "charge_throw_max_pieces": return more
	return 1.0 + more                                                                  # 나머지는 곱하는 값이다

## 던지는 빠르기: 내 스펙 "빠른 손목 스냅" × 손에 든 도구 × 스킬 개조. single은 모으지 않고 톡 던질 때.
func throw_speed(single := true) -> float:
	var speed: float = tool().rate / ability("throw_cooldown_mult")
	if has_mod("mod_throw_minigun"):
		speed *= IncData.MINIGUN_SPEED
	elif single and has_mod("mod_throw_megaloaf"):
		speed /= IncData.MEGALOAF_SINGLE
	return speed

func bag_size() -> int:
	return int(ability("bait_bag_capacity_mult"))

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
## 먹이: 사기 · 고르기 · 던지기
## ============================================================================
func bait_open(id: String) -> bool:
	return stage >= int(IncData.get_bait(id).stage)

## 하나의 값
func bait_won(id: String) -> int:
	return int(IncData.get_bait(id).won)

## 한 묶음에 든 수와 그 값
func pack_of(id: String) -> int:
	return int(IncData.get_bait(id).pack)

func pack_price(id: String) -> int:
	return pack_of(id) * bait_won(id)

func bag_room() -> int:
	return maxi(0, bag_size() - stock_total())

## want개를 사려 할 때 지금 정말로 담을 수 있는 수. 가방 자리와 돈이 닿는 만큼이다.
func affordable(id: String, want: int) -> int:
	return clampi(want, 0, mini(bag_room(), money / bait_won(id))) if bait_open(id) else 0

## 하나도 못 사는 까닭: "" 살 수 있음, "stage" 아직 열리지 않음, "bag" 가방에 자리가 없음, "money" 돈이 모자람
func buy_block(id: String) -> String:
	if not bait_open(id):
		return "stage"
	if bag_room() < 1:
		return "bag"
	return "money" if money < bait_won(id) else ""

## 먹이를 want개(적지 않으면 한 묶음)까지 산다. 자리나 돈이 모자라면 되는 만큼만 산다. 산 수를 돌려준다.
func buy_bait(id: String, want := -1) -> int:
	var n := affordable(id, pack_of(id) if want < 0 else want)
	if n < 1:
		return 0
	var was_empty := stock_of(selected_bait) == 0
	_spend(bait_won(id) * n, "bait")
	_tally("buys")
	_stock_up(id, n)
	if was_empty:
		selected_bait = id
	return n

func _stock_up(id: String, n: int) -> void:
	stock[id] = stock_of(id) + n
	stock_changed.emit()
	_touch()

## 가방에서 n개를 꺼낸다. 고른 먹이가 떨어지면 땃쥐가 주문하고, 아니면 남은 것 가운데 가장 좋은 것을 고른다.
func _use(id: String, n: int) -> void:
	stock[id] = stock_of(id) - n
	if stock[id] <= 0:
		stock.erase(id)
	if id == selected_bait and not _reorder() and not stock.has(id):
		var left := stock_list()
		if not left.is_empty():
			selected_bait = left[-1]
	stock_changed.emit()
	_touch()

## 코끼리 땃쥐: 고른 먹이가 한 번 던질 만큼도 남지 않으면 바로 주문해 가방을 절반까지 채운다. 돈이 모자라면 되는 만큼만 산다.
## 가방이 다른 먹이로 거의 차 있으면 사지 않는다 (가진 것부터 던진다). 동물이 빵통에 넣을 빵이 모자랄 때도(short) 주문한다.
func _reorder(short := false) -> bool:
	if not auto_reorder or not helps("auto_reorder_bait") or not short and stock_of(selected_bait) >= throw_least():
		return false
	var want := ceili(bag_size() * IncData.REORDER_PART)
	if bag_room() * 2 < want:
		return false
	var n := buy_bait(selected_bait, want)
	if n > 0:
		bait_reordered.emit(selected_bait, n)
	return n > 0

func set_auto_reorder(on: bool) -> void:
	auto_reorder = on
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

## 큰 빵을 뜯어 던지는 중이면 몇 번째 조각인지 (0 = 새것). 몇 개 남지 않았으면 그만큼만 남은 빵을 든다.
func portion_of(id: String) -> int:
	return maxi(int(_torn.get(id, 0)), int(IncData.get_bait(id).size) - maxi(1, stock_of(id)))

func can_throw() -> bool:
	return in_play() and not throw_locked and stock_of(selected_bait) > 0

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

## 한 번에 던지는 먹이의 수: 그냥 던지면 도구가 쓰는 만큼, 꾹 누르면 most까지
func throw_least() -> int:
	return int(tool().breads)

func throw_most() -> int:
	var more := int(ability("charge_throw_max_pieces", _charge_level()))
	if streams():
		return IncData.BLOWER_MOST + _charge_level()
	return throw_least() - 1 + more if more > 0 else throw_least()

## held초 동안 누르고 있으면 한 번에 던질 수. 소수점 아래는 다음 하나가 차오른 만큼이다 (조준점의 왼쪽 반원).
func charged(held: float) -> float:
	var one := IncData.BLOWER_SPIN if streams() else IncData.CHARGE_PART * throw_seconds(false) / throw_least()
	if has_mod("mod_throw_firework"):
		one *= IncData.FIREWORK_CHARGE
	var past := held if streams() else maxf(0.0, held - IncData.CHARGE_AFTER)
	return minf(minf(throw_most(), maxi(1, stock_of(selected_bait))), throw_least() + past / one)

## 끝까지 모아 던질 때 스킬 개조가 하는 일: "megaloaf" 한 덩어리로 뭉친다, "firework" 떨어져서 한 번 더 터진다, "" 없음.
func finisher() -> String:
	return "megaloaf" if has_mod("mod_throw_megaloaf") else "firework" if has_mod("mod_throw_firework") else ""

func _finish_birds(finish: String) -> float:
	return IncData.MEGALOAF_BIRDS if finish == "megaloaf" else IncData.FIREWORK_BIRDS if finish == "firework" else 1.0

## 지금 살 수 있는 가장 좋은 먹이를 가득 모아 던지기를 이어 갈 때 1초에 오는 비둘기 (피버와 폭주는 뺀 것)
func hand_rate() -> float:
	var n := throw_most()
	var wait := throw_seconds(n == throw_least())
	if not streams():
		wait *= 1.0 + IncData.CHARGE_PART * (n - throw_least()) / throw_least() * (IncData.FIREWORK_CHARGE if has_mod("mod_throw_firework") else 1.0)
	return bait_birds(best_bait()) * n * hand_power() * (_finish_birds(finisher()) if n > throw_least() else 1.0) / wait

## 먹이를 n개(적지 않으면 도구가 쓰는 만큼) 던진다. 모자라면 남은 것을 다 던지고 그만큼만 온다.
## 맨손으로 빨리 던지는 과자와 사료는 하나를 quick번에 나눠 던진다. 다 던져야 하나가 준다.
func begin_throw(n := 0) -> Dictionary:
	if not can_throw():
		return {}
	var id := selected_bait
	var bait := IncData.get_bait(id)
	var portion := portion_of(id)
	var want := clampi(n, throw_least(), throw_most())
	var used := mini(want, stock_of(id))
	var finish := finisher() if used > throw_least() and want >= mini(throw_most(), stock_of(id)) else ""
	var share := float(used)
	var tossed := int(_tossed.get(id, 0))
	if equipped_tool_id == IncData.START_TOOL and int(bait.quick) > 1:
		if want == 1:
			tossed += 1
			share = 1.0 / bait.quick
			used = 1 if tossed >= int(bait.quick) else 0
		else:
			share -= float(tossed) / bait.quick      # 던지다 만 한 줌은 남은 만큼만 센다
		_tossed[id] = 0 if used > 0 else tossed
	if used > 0:
		_torn[id] = (portion + 1) % int(bait.size) if used == 1 else 0
	_throw_serial += 1
	_locked_by = _throw_serial
	throw_locked = true
	_tally("throws")
	if want > throw_least():
		_tally("charged")
	var last := stock_of(id) == used
	var ctx := {
		"throw_id": _throw_serial, "bait_def": bait, "helper": "", "tool": tool(), "share": share,
		"power": hand_power() * _finish_birds(finish),
		"pieces": int(tool().pieces) + int(ability("extra_throw_pieces")), "portion": portion, "portions": int(bait.size), "used": used, "is_last": last,
		"late": throw_failsafe_sec, "speed": throw_speed(want <= throw_least()), "finish": finish,
	}
	_pending[_throw_serial] = ctx
	_use(id, used)
	bait_throw_started.emit(ctx)
	_check_companions()
	return ctx

## 손이 다음 먹이를 집을 수 있게 됐다. 날아가는 먹이의 정산과는 따로 풀린다.
func unlock_throw(throw_id: int) -> void:
	if throw_id == _locked_by:
		throw_locked = false

## 사람이 던진 먹이 하나마다 곱하는 배율: 손에 든 도구 × 더 날아가는 조각 (방치형 완전 자동화를 고르면 조금 준다)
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

## 이번 식사로 떨어지는 동전 = 온 비둘기 × WON_PER_BIRD. 피버 때는 비둘기 대신 "황금 음표"가 값을 올린다.
func coins_for(bait: Dictionary, share: float, power := 1.0) -> float:
	return bait_birds(bait) * share * power * IncData.WON_PER_BIRD * (ability("whistle_coin_mult") if fever_left > 0.0 else 1.0) * _rush()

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
		if ctx.has("ultimate"):          # 궤도 바게트가 떨어지면 비둘기 대군이 몰려든다
			rush_left = IncData.RUSH_SECONDS
			rush_changed.emit(rush_left)
			_whistle_fever()
			if has_mod("mod_orbital_aura"):
				aura_left = IncData.AURA_SECONDS
				aura_changed.emit(aura_left)
	# 소수점 아래는 다음으로 넘긴다 (식빵 카드의 "+5"면 적어도 5마리)
	_carry += birds_for(ctx.bait_def, ctx.share, ctx.power)
	var gain := int(floorf(_carry + .000001))
	_carry = maxf(0.0, _carry - gain)
	var won := maxi(1, roundi(coins_for(ctx.bait_def, ctx.share, ctx.power) / 10.0)) * 10
	ground_value += won
	var pieces := 1
	if by_hand:
		pieces = IncData.TOOL_COIN_COUNT[ctx.tool.tier - 1] / int(ctx.get("shots", 1))
		if pieces > 1:                   # 모아 던지면 동전도 와르르 떨어진다
			pieces += clampi(ctx.used - int(ctx.tool.breads), 0, IncData.CHARGE_COINS)
	var result := {"birds": gain, "coins": split_coins(won, pieces)}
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

## 뒤져서 나오는 동전의 단위: 지금 살 수 있는 가장 좋은 먹이를 손에 든 도구로 던졌을 때를 따라 커진다 (처음에는 ₩100)
func find_unit() -> float:
	return best_bait().birds * IncData.WON_PER_BIRD * IncData.FIND_THROWS * tool().birds * tool().breads * ability("rummage_coin_mult")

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
	if has_mod("mod_whistle_snap"):
		_snap()
		return
	fever_left = ability("whistle_fever_duration")
	fever_changed.emit(fever_mult(), fever_left)
	_touch()

## 즉발 기습 휘파람: 피버 대신 한꺼번에 몰려오는 비둘기. 피버였다면 손으로 던져 더 왔을 만큼이고, 적어도 가득 모아 한 번 던진 만큼은 온다.
## 그래서 피버 비둘기와 피버 시간을 키우면 이것도 함께 는다.
func snap_birds(mult: float = ability("whistle_fever_mult"), seconds: float = ability("whistle_fever_duration")) -> int:
	var fever := minf(seconds, ability("whistle_cooldown_mult") / IncData.SNAP_COOLDOWN)
	var least := bait_birds(best_bait()) * throw_most() * hand_power()
	return maxi(1, roundi(maxf(least, hand_rate() * (mult - 1.0) * fever * IncData.SNAP_PART) * _rush()))

## 황금 음표를 키웠으면 몰려온 비둘기가 동전도 떨어뜨린다.
func snap_won(birds: int, mult: float = ability("whistle_coin_mult")) -> int:
	return roundi(birds * IncData.WON_PER_BIRD * (mult - 1.0) / 10.0) * 10

func _snap() -> void:
	var birds := snap_birds()
	var won := snap_won(birds)
	var coins: Array[int] = []
	if won > 0:
		ground_value += won
		coins = split_coins(won, 6)
	add_pigeons(birds)
	whistle_snapped.emit(birds, coins)
	_touch()

## 황금 음표 샤워로 떨어지는 금화 하나의 값: ₩500부터. 그동안 손으로 던져 버는 돈을 따라 커진다.
func rain_coin() -> int:
	return maxi(1, roundi(hand_rate() * IncData.WON_PER_BIRD * ability("whistle_coin_mult") * IncData.RAIN_PART * IncData.RAIN_EVERY / 500.0)) * 500

func _rain() -> void:
	var value := rain_coin()
	ground_value += value
	coin_rained.emit(value)

## ============================================================================
## 스킬 개조 카드 (v6.8): 비둘기가 1천 · 1만 · 10만 · 100만 · 1천만 · 1억 마리를 넘을 때마다 셋 가운데 하나를 고른다
## ============================================================================
func has_mod(id: String) -> bool:
	return mods.has(id)

## 그 묶음(throw · orbital · whistle · dispenser)에서 고른 카드. 아직이면 빈 이름.
func mod_in(group: String) -> String:
	for id: String in mods:
		if IncData.get_mod(id).group == group:
			return id
	return ""

## 아직 쓰지 않은 기회. 고를 카드가 없으면 남아 있다가, 새 스킬을 사면 그때 쓴다.
func mod_chances() -> int:
	return IncData.MOD_MARKS.filter(func(at: int) -> bool: return pigeons >= at).size() - mods.size()

## 이 카드가 바꾸는 스킬을 이미 가지고 있는지
func mod_ready(id: String) -> bool:
	var needs: String = IncData.get_mod(id).needs
	match needs:
		"none": return true
		"any_dispenser": return not dispensers.is_empty()
	return ultimate > 0 if needs == IncData.ultimate().id else upgrade_level(needs) > 0

## 지금 뽑을 수 있는 카드: 아직 없는 스킬의 것과 이미 하나를 고른 묶음은 빠진다.
func mod_pool() -> Array[String]:
	var out: Array[String] = []
	for def in IncData.mods():
		if mod_in(def.group) == "" and mod_ready(def.id):
			out.append(def.id)
	return out

## 카드 셋을 내민다. 묶음이 서로 다른 것부터 뽑고, 모자라면 남은 것으로 채운다. 고를 것이 없으면 빈 줄.
func offer_mods() -> Array[String]:
	var pool := mod_pool()
	if mod_chances() < 1 or pool.is_empty():
		return []
	mod_offer = mod_offer.filter(func(id: String) -> bool: return id in pool)
	if mod_offer.is_empty():
		var seen := []
		var rest: Array[String] = []
		while not pool.is_empty():
			var id: String = pool.pop_at(_rng.randi() % pool.size())
			var group: String = IncData.get_mod(id).group
			if group in seen:
				rest.append(id)
			else:
				seen.append(group)
				mod_offer.append(id)
		mod_offer.append_array(rest)
		mod_offer.resize(mini(mod_offer.size(), IncData.MOD_CARDS))
		save_game()
	return mod_offer

func pick_mod(id: String) -> bool:
	if not id in mod_offer or mod_chances() < 1:
		return false
	mods[id] = mods.size() + 1
	mod_offer = []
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

## 이제 쓸모없어진 강화 (기관총 손목을 고르면 꾹 눌러 와르르. 송풍기를 들었을 때만 바람이 세지므로 살 수 있다)
func upgrade_shut(id: String) -> bool:
	return has_mod("mod_throw_minigun") and not streams() and id == IncData.upgrade_for("charge_throw_max_pieces").id

## ============================================================================
## 동료가 대신 하는 일
## ============================================================================
## 동물이 얼마나 부지런한지 (1 = 보통). 카피바라가 오면 모두 25% 짧은 간격으로 일한다.
func helper_pace() -> float:
	var pace := 1.0 / (1.0 - float(IncData.companion_for("helper_harmony").value)) if helps("helper_harmony") else 1.0
	return pace * (IncData.IDLE_SPEED if has_mod("mod_disp_idleking") else 1.0)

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
	var n := maxi(IncData.GIFT_HANDFUL, throw_least())
	match IncData.get_companion(id).kind:
		"gift_coin_30pct", "gift_coin_100pct":
			var part := .3 if IncData.get_companion(id).kind == "gift_coin_30pct" else 1.0
			var gift := maxi(1, roundi(pack_price(bait.id) * part / 10.0)) * 10
			ground_value += gift
			return {"coins": split_coins(gift, 3)}
		"gift_random_unlocked_bait":
			var open := IncData.BAITS.filter(func(row: Dictionary) -> bool: return row.family != "feed" and bait_open(row.id))
			bait = open[_rng.randi() % open.size()]
			n = pack_of(bait.id)
		"gift_highest_bait":
			bait = best_bait()
			n = pack_of(bait.id)
	var was_empty := stock_total() == 0
	_stock_up(bait.id, n)
	if was_empty:
		select_bait(bait.id)
	return {"bait": bait.id, "n": n}

## ============================================================================
## 자동 살포기의 빵통: 가방의 먹이를 옮겨 담아야 돈다
## ============================================================================
## 몇 초마다 뿌리는지. 한 단계마다 같은 비율로 빨라진다.
func dispenser_every(id: String, level := dispenser_level(id)) -> float:
	var def := IncData.get_dispenser(id)
	return def.slow * pow(def.fast / def.slow, (maxi(level, 1) - 1.0) / (def.max - 1.0)) / _machine_speed()

func _machine_speed() -> float:
	return IncData.OVERCLOCK_SPEED if has_mod("mod_disp_overclock") else IncData.ECO_SPEED if has_mod("mod_disp_eco") else IncData.IDLE_SPEED if has_mod("mod_disp_idleking") else 1.0

## 한 번 뿌릴 때 쓰는 먹이와, 그 먹이가 제 몫을 하는 만큼 (오버클럭이면 더 쓰고도 비둘기는 그대로 온다)
func dispenser_breads(id: String) -> int:
	return ceili(int(IncData.get_dispenser(id).breads) * (IncData.OVERCLOCK_BREADS if has_mod("mod_disp_overclock") else 1.0))

## 먹이 하나마다 곱하는 배율
func dispenser_power(id: String) -> float:
	var def := IncData.get_dispenser(id)
	return float(def.birds) * float(def.breads) / dispenser_breads(id) * (IncData.ECO_BIRDS if has_mod("mod_disp_eco") else 1.0)

func tank_size(id: String, level := dispenser_level(id)) -> int:
	var def := IncData.get_dispenser(id)
	return int((def.tank + def.tank_grow * (maxi(level, 1) - 1)) * (IncData.TANK_BONUS if helps("dispenser_capacity") else 1.0))

func tank_of(id: String) -> int:
	return _sum_rows(tanks.get(id, []))

## 다음에 나갈 먹이. 비었으면 빈 이름.
func tank_food(id: String) -> String:
	return tanks[id][0][0] if tanks.has(id) else ""

func tank_room(id: String) -> int:
	return maxi(0, tank_size(id) - tank_of(id))

func tank_low(id: String) -> bool:
	return dispenser_level(id) > 0 and tank_of(id) <= tank_size(id) * IncData.TANK_LOW

static func _sum_rows(rows: Array) -> int:
	var sum := 0
	for row: Array in rows:
		sum += int(row[1])
	return sum

## 손으로 채우기: 고른 먹이를 들어가는 만큼 붓는다. 부은 수를 돌려준다.
func fill_tank(id: String) -> int:
	var bait := selected_bait
	var n := mini(tank_room(id), stock_of(bait)) if dispenser_level(id) > 0 else 0
	if n > 0:
		_tally("fills")
		_tally("fed_" + id, n)
		_use(bait, n)
		_pour(id, bait, n)
		tank_fed.emit(id, n)
		_check_companions()
	return n

## 지금까지 손으로 이 살포기에 넣은 먹이 수. 이만큼 채워 주면 담당 동물이 찾아와 대신 채운다.
func hand_fed(id: String) -> int:
	return count("fed_" + id)

func _pour(id: String, bait: String, n: int) -> void:
	var rows: Array = tanks.get(id, [])
	if rows.is_empty():
		_auto_wait[id] = IncData.TANK_START
	if not rows.is_empty() and rows[-1][0] == bait:
		rows[-1][1] += n
	else:
		rows.append([bait, n])
	tanks[id] = rows
	tank_changed.emit(id)

## 빵통이 절반 아래로 줄었고, 담당 동물이 가져갈 빵이 몇 번 뿌릴 만큼은 되는지: 손에 들지 않은 먹이는 모두, 고른 먹이는 절반까지.
## 조금씩 가져가면 쉴 새 없이 오가며 가방을 바닥내므로, 그만큼이 안 되면 기다린다.
func errand_ready(id: String) -> bool:
	if not tank_low(id) or _errands.has(id):
		return false
	var least := dispenser_breads(id) * IncData.ERRAND_LEAST
	return stock_total() - ceili(stock_of(selected_bait) * .5) >= least \
		or helps("auto_reorder_bait") and auto_reorder and affordable(selected_bait, ceili(bag_size() * IncData.REORDER_PART)) >= least

## 담당 동물이 가방에서 빵을 챙긴다. 챙긴 수를 돌려준다.
func pack_errand(id: String) -> int:
	var room := tank_room(id)
	var load: Array = []
	for bait in stock_list():
		var n := mini(room, stock_of(bait))
		if bait != selected_bait and n > 0:
			load.append([bait, n])
			room -= n
	for row: Array in load:
		_use(row[0], row[1])
	if room > stock_of(selected_bait) / 2:
		_reorder(true)
	var half := mini(room, stock_of(selected_bait) / 2)
	if half > 0:
		load.append([selected_bait, half])
		_use(selected_bait, half)
	if not load.is_empty():
		_errands[id] = load
	return _sum_rows(load)

## 담당 동물이 들고 있는 먹이 (여러 가지면 첫 번째). 없으면 빈 이름.
func errand_food(id: String) -> String:
	return _errands[id][0][0] if _errands.has(id) else ""

## 챙겨 온 빵을 빵통에 붓는다.
func deliver_errand(id: String) -> void:
	for row: Array in _errands.get(id, []):
		_pour(id, row[0], row[1])
	_errands.erase(id)

## 들고 가던 빵을 가방에 돌려놓는다.
func cancel_errand(id: String) -> void:
	for row: Array in _errands.get(id, []):
		_stock_up(row[0], row[1])
	_errands.erase(id)

## 살포기가 빵통에 먼저 든 먹이부터 한 번 뿌린다. 모자라면 남은 만큼만.
func _spread(id: String) -> void:
	var def := IncData.get_dispenser(id)
	var row: Array = tanks[id][0]
	var n := mini(int(row[1]), dispenser_breads(id))
	row[1] -= n
	if row[1] < 1:
		tanks[id].pop_front()
	if tanks[id].is_empty():
		tanks.erase(id)
	dispenser_fired.emit(id, {"throw_id": -1, "bait_def": IncData.get_bait(row[0]), "helper": id, "share": float(n), "power": dispenser_power(id),
		"pieces": int(def.pieces), "used": n})
	if not tanks.has(id):
		tank_changed.emit(id)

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
	return in_play() and ultimate > 0 and ultimate_left <= 0.0 and stock_of(selected_bait) > 0

## 고른 먹이 100개(모자라면 있는 만큼)를 뭉쳐 하늘로 올린다. 손에 든 도구는 그대로 쓴다.
## 3연타 융단이면 셋으로 나뉘어 떨어진다. 둘째와 셋째는 첫째의 more에 들어 있고, 저마다 떨어질 때 정산한다.
func begin_ultimate() -> Dictionary:
	if not can_ultimate():
		return {}
	var id := selected_bait
	var used := mini(int(IncData.ultimate().breads), stock_of(id))
	var shots := 3 if has_mod("mod_orbital_triple") else 1
	var ctx := {}
	var left := used
	for i in shots:
		_throw_serial += 1
		var part := ceili(float(left) / (shots - i))
		left -= part
		var one := {"throw_id": _throw_serial, "bait_def": IncData.get_bait(id), "helper": "", "tool": IncData.ultimate(), "power": ultimate_power(),
			"share": float(used) / shots, "pieces": 1, "used": part, "ultimate": ultimate, "late": throw_failsafe_sec + i, "shot": i, "shots": shots, "more": []}
		_pending[_throw_serial] = one
		if i == 0:
			ctx = one
		else:
			ctx.more.append(one)
	ultimate_left = ultimate_cooldown()
	_tally("ultimates")
	_use(id, used)
	ultimate_started.emit(ctx)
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

## 오는 조건이 지금 얼마나 찼는지. hopper_filled는 그 동물이 맡을 살포기에 손으로 넣은 먹이 수다 (살포기를 사야 셀 수 있다).
func companion_progress(id: String) -> int:
	var by: String = IncData.get_companion(id).by
	match by:
		"pigeons_total": return pigeons
		"hopper_filled": return hand_fed(IncData.machine_of(id))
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
		if ctx.used > 0:
			bag[ctx.bait_def.id] = int(bag.get(ctx.bait_def.id, 0)) + int(ctx.used)
	for rows: Array in _errands.values():
		for row: Array in rows:
			bag[row[0]] = int(bag.get(row[0], 0)) + int(row[1])
	# JSON의 숫자는 실수라 큰 정수가 어긋난다. 마릿수와 돈은 글자로 적는다.
	var out := {"version": SAVE_VERSION, "stock": bag, "selected": selected_bait, "stage": stage, "companions": companions,
		"upgrades": upgrades, "tools": tools.keys(), "equipped_tool_id": equipped_tool_id, "ultimate": ultimate,
		"dispensers": dispensers, "tanks": tanks, "skins": skins, "auto_reorder": auto_reorder, "mods": mods, "offer": mod_offer,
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
		SAVE_VERSION, 8, 7, 6: return data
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
	var held := str(data.get("equipped_tool_id", IncData.START_TOOL))
	ultimate = clampi(int(data.get("ultimate", 0)), 0, IncData.ULTIMATE_MAX)
	if IncData.ultimate().id in data.get("tools", []):      # v7까지는 궤도 호출기도 손에 드는 도구였다
		ultimate = maxi(ultimate, 1)
	if held == IncData.ultimate().id:
		for tool in IncData.tools():
			if has_tool(tool.id):
				held = tool.id
	equip_tool(held)
	dispensers = _levels(data.get("dispensers", {}), IncData.dispensers())
	for id: String in dispensers:
		dispensers[id] = mini(dispensers[id], int(IncData.get_dispenser(id).max))
		if data.has("tanks"):
			for row: Variant in data.tanks.get(id, []):
				if row is Array and row.size() == 2 and not IncData._find(IncData.BAITS, str(row[0])).is_empty() and int(row[1]) > 0:
					_pour(id, str(row[0]), int(row[1]))
		else:
			_pour(id, best_bait("bread").id, tank_size(id))      # v7까지는 빵통을 공짜로 채웠다
	auto_reorder = bool(data.get("auto_reorder", true))
	var picked := _levels(data.get("mods", {}), IncData.mods())
	var order := picked.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return picked[a] < picked[b])
	for id: String in order:
		if mod_in(IncData.get_mod(id).group) == "":
			mods[id] = mods.size() + 1
	for id: Variant in data.get("offer", []):
		if not IncData.get_mod(str(id)).is_empty():
			mod_offer.append(str(id))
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
	if int(data.get("version", SAVE_VERSION)) < 9:       # 돈의 크기가 바뀌었다. 돌려준 돈까지 모두 함께 늘린다
		money *= OLD_WON
		money_earned *= OLD_WON
		ground_value *= OLD_WON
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
