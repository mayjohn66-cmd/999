# 🧩 UI 구현 러프 가이드 (화면별 바인딩 · 컴포넌트 레시피)

> ⚠️ **[JUICE · 2026-12-25] v5.5 개편으로 이 문서의 내용은 대부분 옛것입니다.** 날짜 · 페이즈 · 가방 · 장터 판매가 없어졌습니다(ADR-042~044).
> - 지금 규칙과 시그널: `scripts/inc_state.gd` 머리말, 숫자와 문구: `scripts/inc_data.gd`
> - 지금 시험: `bash tests/run_v5.sh` → 마지막 줄 `V5_ALL_OK` (일부만: `bash tests/run_v5.sh rules coins`)
> - 옛 코드와 `impl_contract_test.gd`: `docs/archive/v4_day_loop/`
>
> **[IMPL] 관리 문서.** `ui_layout_spec.md`(v3.1 · 디자인 원본)를 **실제로 조립할 때** 필요한 것만 뽑은 작업용 가이드입니다.
> 목표: 연출(`@JUICE`)은 **배치·질감·애니메이션만** 하고, “이 버튼 언제 꺼지지?”, “이 숫자 어떻게 계산하지?” 같은 규칙은 전부 IMPL 뷰모델이 대신 계산합니다.
> 디자인이 충돌하면 항상 `ui_layout_spec.md`가 우선입니다. API 전체 목록은 [`IMPL_API_GUIDE.md`](IMPL_API_GUIDE.md).

---

## 0. 작업 방식 (가장 중요)

```gdscript
func _ready():
    GameState.state_changed.connect(_refresh)
    GameState.phase_changed.connect(func(_p): _refresh())

func _refresh():
    var m: Dictionary = GameState.get_park_hud_model()   # ← 화면별 뷰모델 1개
    _army_lbl.text  = m.army_text                         # 값은 그대로 꽂기만
    _stamp_lbl.text = m.stamp_text
    _throw_btn.disabled = not m.can_throw                 # 활성 조건도 계산돼서 옴
```

| 규칙 | 내용 |
| :--- | :--- |
| **뷰모델 → 그리기** | 화면마다 `GameState.get_*_model()` 하나만 부르고, 값·문구·활성 여부를 그대로 꽂는다. 규칙을 화면 코드에서 다시 계산하지 않는다. |
| **새로 그리기 타이밍** | `state_changed` / `phase_changed`에서 다시 그린다. 행 목록은 통째로 다시 만들어도 된다(최대 수십 개). |
| **클릭 = 함수 1개** | 버튼은 아래 표의 “클릭 시” 함수 하나만 부른다. 성공하면 IMPL이 `state_changed`를 보내므로 화면은 자동 갱신. |
| **문구에 이모지 금지** | 뷰모델 문구는 이모지 없이 내려온다(ADR-024, 테스트로 보장). 아이콘이 필요하면 단색 SVG/도장으로 옆에 붙인다. |
| **숫자 포맷** | 이미 `*_text` 필드로 포맷돼서 온다. 직접 포맷할 땐 `IncData.fmt_num` / `fmt_target` / `fmt_won`. |
| **잠금 상태** | 연출 중 잠금(`market_exit_pending`, `home_input_locked`, `throw_input_locked`)은 뷰모델의 `can_*` / `enabled`에 이미 반영돼 있다. |

---

## 1. 공통 컴포넌트 레시피 (ADR-024 아날로그 종이)

기존 `UISkin.box(bg, radius, pad, depth, edge, width)`만으로 대부분 만들 수 있습니다. **새 함수가 필요하면 아래 이름을 추천**합니다(`ui_skin.gd`에 추가).

| 컴포넌트 | 추천 함수 | 레시피 (`UISkin.box` 인자) | 쓰는 곳 |
| :--- | :--- | :--- | :--- |
| 마분지 피켓 | `UISkin.paper(host, tilt=-1.5)` | `box(Color("#f5ead3"), 1, 10, 4, Color("#261e16"), 3)` + `rotation_degrees = tilt` | 공원 좌상단 군단 피켓, 302호 카드 |
| 포스트잇 | `UISkin.postit(host, tilt=1.6)` | `box(Color("#ffe875"), 0, 8, 4, Color("#261e16"), 2)` | 자금, 타이틀 `시작하기`(`#ffe066` + 글씨 `#c92a2a`) |
| 골판지 트레이 | `UISkin.carton(host)` | `box(Color("#d9b88c"), 2, 8, 5, Color("#261e16"), 3)` | 공원 하단 먹이 트레이 |
| 종이 딱지 버튼 | `UISkin.paper_button(b, color)` | 기존 `button()`과 같되 `radius 0~2`, hover `-2px`·`-1°`, pressed `+3px`·그림자 1px | 타이틀 메뉴, `[장비]` `[메뉴]` |
| 마스킹테이프 | `UISkin.tape(host, corner)` | 반투명 `Color(1,0.97,0.88,0.65)` 직사각 `ColorRect` 40×14, `±8~15°`, `mouse_filter = IGNORE` | 피켓·딱지 모서리 |
| 빨간 고무도장 | `UISkin.stamp(label, text)` | 원형: `box(Color(0,0,0,0), 99, 6, 0, Color("#c92a2a"), 3)` + 글씨 `#c92a2a` `Black Han Sans`, `rotation ±6~10°` | `4차 D-2`, `[999,999,999!]`, 민원 도장 |
| 앱 카드 (폰 안만) | 기존 `box(Color.WHITE, 12, 8, 0, Color("#e9ecef"), 1)` | 폰 앱은 둥근 모서리 유지 | 구구마켓 행 |

- **삐뚤어짐은 장식에만**: 회전은 `Control.rotation_degrees`로, **클릭 판정이 필요한 버튼은 2° 이내**로(그 이상이면 클릭 영역이 어긋나 보임). `pivot_offset = size * 0.5` 잊지 말기.
- **글꼴**: 숫자·도장·타이틀 `UISkin.TITLE`(Black Han Sans) / 버튼·라벨 `UISkin.BODY`(Jua). `Noto Sans KR`은 아직 프로젝트에 없음 → 보조 설명도 우선 `Jua`.
- **잉크 색**: 종이 세계 `#261e16`, 폰·타이틀 워드마크 `#1e1e24`(`UISkin.INK`).

---

## 2. 화면별 바인딩 표

### 2-1. 타이틀 (ADR-023 · ADR-024)

```
┌───────────────────────────────────────────────┐
│ 구구단 [999,999,999!]  ← 흰 워드마크 + 빨간 도장 │
│ 쉬었음 청년의 비둘기 … 한 달 구청 정복기           │
│                                               │
│      (광장 아무 데나 클릭 = 심심풀이 빵)            │
│                             ┌ 시작하기 ┐ (포스트잇) │
│                             ├ 이어하기 ┤          │
│                             ├ 설정     ┤          │
│                             └ 종료     ┘          │
└───────────────────────────────────────────────┘
```

| 요소 | 값 / 조건 | 클릭 시 |
| :--- | :--- | :--- |
| 제목 문자열 | **상수 1곳**(예: `UISkin.GAME_TITLE`)에 두기 — 정식 제목 미정 | — |
| `시작하기` | 항상 | `GameState.start_new_game_from_title()` |
| `이어하기` | `GameState.has_saved_run` | `GameState.continue_game_from_title()` |
| 광장 클릭 | `GameState.title_active and not GameState.title_transitioning` | **연출만**(GameState 호출 금지 — 호출해도 거부됨) |
| 오프닝 | `title_pickup_started`에서 `GameState.title_opening_sms`가 `true`면 SMS, 아니면 바로 | 끝/클릭 스킵 → `GameState.finish_title_transition()` |

### 2-2. 공원 낮 HUD — `get_park_hud_model()`

```
┌[피켓 -1.5°]─────────────┐                ┌[포스트잇]──┐[장비][메뉴]
│ 군단 5,000 / 9,999  (4차 D-1)도장 │                │ ₩12,400    │
│ ▓▓▓▓▓▓▓░░░░ 빗금 게이지   │                └────────────┘
│ 경고 ●○○                 │
└─────────────────────────┘
              [골판지 트레이:  식빵 | 소금빵 소금빵 | 참치캔 참치캔 참치캔 ]
```

| 요소 | 필드 | 비고 |
| :--- | :--- | :--- |
| 군단 / 목표 | `army_text` / `target_text` | 롤링 카운터는 `army`(float)로 보간 |
| 게이지 | `progress` (0~1) | |
| 도장 | `stamp_text` (`"4차 D-1"`, 마감날 `"4차 D-DAY"`) | `days_left == 0`이면 빨간 강조 |
| 경고 | `warnings` / `max_warnings` | 원 N개 중 채움 |
| 자금 | `money_text` | |
| 트레이 카드 | `tray[i]` = `idx` · `bait_id` · `name` · `size`(1~3칸 폭) · `slot_start` · `used` · `selected` | `used`는 흐리게, `selected`는 살짝 들어올림 |
| 카드 클릭 | `can_throw` | `GameState.select_bag_bait(idx)` 후 투척 → `begin_park_throw()` (투척 계약은 `IMPL_API_GUIDE.md` §2) |
| 연쇄 리본 | `bait_throw_resolved(bait_def, events)` | 이벤트별 칩, `tier >= 3`이면 금색 |

### 2-3. 저녁 구구마켓 · 동네 장터 — `get_market_shop_model()`

| 요소 | 필드 | 클릭 시 |
| :--- | :--- | :--- |
| 헤더 `↻ 갱신` | `reroll_text`(`"갱신 ₩1k"` / `"갱신 무료"`) · `can_reroll` | `GameState.reroll_market()` |
| 장비 행 ×3 | `equips[i]` = `name` · `slot_label` · `short_tag` · `seller` · `manner_temp` · `price_text` · `sold` · `can_buy` | `[구매]` → `GameState.order_market_equip(slot_idx)` |
| ┗ 구매 후 | `sold == true` → 회색 `거래완료` (행은 그대로 남음) | 버튼 비활성 |
| ┗ 상세 시트 | `market_flavor` · `desc` · `equipped_same_slot`(지금 같은 부위에 낀 장비 `[{id, name}]`, 소지품은 2칸) | 시트 `[주문하기]` = 같은 함수 |
| 먹이 카드 2×2 | `baits[i]` = `name` · `size_dots`(`■■□`) · `short_tag` · `price_text` · `sold` · `can_buy` · `pantry_count` | `[담기]` → `GameState.order_market_bait(slot_idx)` |
| 동네 메타 | 데이터 없음 — `끌올 N분 전 · ♡ N`은 연출용 랜덤(예: `hash(id + str(total_day))`) | — |
| 하단 CTA | `cta.text` · `cta.enabled` · `cta.is_protest` | `GameState.finish_phone_market()` |

- 폰 바깥 HUD(군단 피켓·자금 포스트잇)는 공원 HUD를 그대로 재사용(`get_park_hud_model()`).
- 돈 부족: `affordable == false`면 가격을 빨간 글씨로, `can_buy == false`면 버튼 비활성.

### 2-4. 저녁 구구마켓 · 동물 팔기 — `get_market_sell_model()` + `get_sell_preview()`

| 요소 | 필드 | 클릭 시 |
| :--- | :--- | :--- |
| 한도 바 | `dots`(`[true, false, false]` → `● ○ ○`) · `quota_text`(`"오늘 판매 1/3"`) | — |
| 보너스 칩 | `bonus_chips`(`["구구폰 +50%", "시세 +40%"]`) | — |
| 행 1줄 | `name` · `owned_text` · `depart_chip`(`""` / `"-5%"` / `"오라소멸"`) | 행 클릭 = 판매 시트 열기 |
| 행 2줄 | `unit_price_text` · `depart_one_text`(`"이탈 없음"` / `"1마리 이탈 -963"`) | |
| 등급 배지 | `tier_label` · `tier_color` (글씨는 항상 `#1e1e24`, 색은 배지에만) | |
| `[팔기]` | `can_sell` (`is_unique`면 빨간 테두리) | 판매 시트 열기 |

**판매 시트** (슬라이더 `value_changed`·입력 `text_changed`마다):

```gdscript
var p: Dictionary = GameState.get_sell_preview(cid, slider.value)
slider.max_value = p.max            # 눈금: 1 · p.half · p.max
money_lbl.text  = "+" + IncData.fmt_won(p.money)
leave_lbl.text  = "-" + IncData.fmt_num(p.departed)
after_lbl.text  = "%s ➔ %s / %s" % [IncData.fmt_num(p.army_now), IncData.fmt_num(p.army_after), IncData.fmt_target(p.target)]
sell_btn.disabled = not p.can_sell
# 확정: GameState.sell_creature_on_market(cid, p.count) → 시트 닫기
```

- `p.is_unique` → 슬라이더 숨기고 빨간 경고 박스 + `[영구 판매하기]`.
- `LineEdit`에 이상한 값(빈칸·문자·999999)이 들어와도 그대로 넘기면 됨 → `p.count`가 클램핑된 값.

### 2-5. 302호 책상 · 노트북 — `get_laptop_model()` (ADR-025)

| 요소 | 필드 | 클릭 시 |
| :--- | :--- | :--- |
| 진입 방식 | `hallway`(복도 컷신?) · `hallway_reason`(`"first_day"` / `"police_warning"`) | 복도면 `begin_home_entry()` → 끝에 `set_home_input_locked(false)` |
| `택배 뜯기` 탭 배지 | `parcel_badge`(빨간 숫자) · `has_rat_choice` · `unboxed_waiting` | `unbox_parcel(i)` / `unbox_all_parcels()` / `pick_rat_choice(i)` / `equip_unboxed(i, slot)` / `discard_unboxed(i)` |
| `가방 싸기` 탭 | `bag_used_slots` / `bag_capacity` · `pantry_count` · `can_refill_yesterday` | `pack_pantry_bait(i)` · `unpack_bag_bait(i)` · `refill_yesterday_bag()` · `auto_fill_empty_bag_slots()` |
| `내 정보/도감/민원` 탭 | `discovered` / `species_total` · `stamps` | 업그레이드 `buy_meta_upgrade(mid)` |
| `[내일 출격 / 잠들기]` | `sleep_enabled`(누를 수 있음) · `sleep_note`(1줄 안내, 없으면 `""`) · `tomorrow_text`(`"2일차 · 1차 시위 D-1"`) | 취침 연출 → `sleep_and_start_next_day()` |

- `sleep_ready == false`여도 **강행 가능**(디자인 규칙) — 단, 가방·창고가 모두 비면 잠들어도 진행이 막히므로 `notes`의 안내를 꼭 보여 주기.
- 가방 칸 연출은 `bag_item_added` / `bag_item_removed(bait_id, slot_start, size)` 시그널(1칸 = 1 슬롯, 5칸마다 줄바꿈).

### 2-6. 시위 결과 · 엔딩

| 화면 | 값 | 클릭 시 |
| :--- | :--- | :--- |
| 시위 결과 | `GameState.last_protest_result` = `success` · `title` · `quote` · `army` · `target` · `reward` · `stamp_gain` · `warnings` · `max_warnings` | `continue_after_protest()` |
| 귀갓길 이벤트 | `GameState.current_event` = `title` · `desc` · `opt_a_label` · `opt_b_label` | `choose_event_option(true/false)` → 반환 문구 토스트 |
| 엔딩/게임오버 | `phase == VICTORY / GAME_OVER` · `total_day` · `discovered.size()` · `stamps` · `run_earned_stamps` | `restart_full_run()` |

- `IncData` 원본 데이터(생물·먹이·장비·이벤트·시위·업그레이드)와 투척·택배·이벤트 결과 문구는 **이모지 0개**이고 `icon` 필드도 없습니다(THREAD-014 확정). 그림이 필요하면 `id`로 3D 모델 사진 썸네일(ADR-028)을 쓰세요. `★ ✕ ✓ ♡ ■ □ ○ ● ▶`는 텍스트 기호라 남겨 두었습니다.

---

## 3. 바텀시트 · 팝업 공통 동작 (ADR-019 · ADR-020)

| 닫기 방법 | 처리 |
| :--- | :--- |
| ① 우클릭 · ② 바깥(딤드) 클릭 · ③ `ESC` · ④ `[✕]`/완료 | 모두 같은 `_close_sheet()` 하나로 |

- `ESC` 우선순위: **열린 시트 → 마켓 화면 → 설정 메뉴** 순으로 하나씩만 닫기.
- 시트가 열려 있는 동안 뒤 목록 클릭은 막기(딤드 `mouse_filter = STOP`).
- 시트 안 숫자도 `state_changed`에 맞춰 다시 그리기(구매·판매 직후 값이 바뀜).

## 4. 빈 상태 · 예외 문구 (러프)

| 상황 | 판단 | 추천 문구 |
| :--- | :--- | :--- |
| 장터 다 삼 | `equips`·`baits` 전부 `sold` | `오늘 물건은 다 팔렸어요` |
| 팔 동물 없음 | `rows.is_empty()` | `아직 팔 친구가 없어요` |
| 판매 한도 소진 | `sales_left == 0` | `오늘 판매글은 다 올렸어요 (내일 3건)` |
| 돈 부족 | `affordable == false` | 가격만 빨간색 (문구 없음) |
| 택배 없음 | `parcel_badge == 0` | `오늘 온 택배가 없어요` |

## 5. 추천 작업 순서 (부담 줄이기)

1. `UISkin`에 §1 레시피 함수 4개(`paper` · `postit` · `stamp` · `paper_button`)부터 → 이후 화면은 조립만.
2. **공원 HUD**(매일 보는 화면, 뷰모델 1개로 끝) → 3. **마켓 장터/팔기**(목록 + 시트 1종 공용) → 4. **노트북**(탭 4개) → 5. 타이틀/오프닝 → 6. 결과·엔딩.
- 각 단계마다 `godot --headless --path . -s res://tests/impl_contract_test.gd` 통과 확인(뷰모델 값은 여기서 검증됨).
