# 🔌 IMPL → JUICE 연동 가이드 (GameState · IncData)

> ⚠️ **[JUICE · 2026-12-25] v5.5 개편으로 이 문서의 내용은 대부분 옛것입니다.** 날짜 · 페이즈 · 가방 · 장터 판매가 없어졌습니다(ADR-042~044).
> - 지금 규칙과 시그널: `scripts/inc_state.gd` 머리말, 숫자와 문구: `scripts/inc_data.gd`
> - 지금 시험: `bash tests/run_v5.sh` → 마지막 줄 `V5_ALL_OK` (일부만: `bash tests/run_v5.sh rules coins`)
> - 옛 코드와 `impl_contract_test.gd`: `docs/archive/v4_day_loop/`
>
> **[IMPL] 관리 문서.** BOARD 여러 스레드(`THREAD-001`~`015`)에 흩어진 구현 쪽 계약을 한곳에 모았습니다.
> 연출 작업 전 `origin/implement`를 합친 뒤 이 문서만 보면 되도록 유지합니다. 계약이 바뀌면 IMPL이 이 문서와 BOARD를 함께 갱신합니다.
> 기준: `implement` 브랜치 · 계약 테스트 `tests/impl_contract_test.gd`

---

## 🖼️ 화면 뷰모델 (UI 조립용 — 먼저 보세요)

화면에 필요한 값·문구·활성 여부를 미리 계산해 주는 함수입니다. 화면별 사용법·와이어프레임은 [`UI_BUILD_GUIDE.md`](UI_BUILD_GUIDE.md).

| 화면 | 함수 |
| :--- | :--- |
| 공원 낮 HUD (+ 마켓 폰 바깥 HUD) | `get_park_hud_model()` |
| 구구마켓 동네 장터 | `get_market_shop_model()` |
| 구구마켓 동물 팔기 목록 / 판매 시트 | `get_market_sell_model()` / `get_sell_preview(cid, count)` |
| 마켓 폰 바깥 우하단 포스트잇 버튼 (ADR-027) | `get_market_cta_model()` → `text`(큰 글씨) + `sub_text`(택배 N개) |
| 302호 노트북 (ADR-028: `tabs` 3개 · `postit_lines` · `parcel_box_visible`) | `get_laptop_model()` |
| 공원 벤치 먹이 봉투 (ADR-026) | `get_bench_bait_model()` / `select_bench_bait(bait_id)` · HUD의 `goal_reached` = 달성! 도장 |
| [구구은행] 상단 배너 (ADR-027) | `get_bank_banner_model()` + 신호 `money_changed(delta, balance, reason)` |
| 구구마켓 동네생활 (ADR-027) | `get_community_model(category)` / `toggle_community_like(post_id)` |
| 구구마켓 나의 구구 (ADR-027) | `get_my_gugu_model()` |
| 책상 3D 택배상자 / 운송장 비교 팝업 (ADR-028) | `get_parcel_box_model()` / `get_unboxed_compare_model(idx)` |
| GG 브라우저 ② 구포 생물위키 / ③ 구포 민원24 | `get_wiki_model(tier_filter)` / `get_minwon_model()` |

## 0. 공통 원칙

| 원칙 | 내용 |
| :--- | :--- |
| 로직은 `GameState`, 표시는 JUICE | 연출 쪽에서 돈·군단·가방 값을 직접 바꾸지 않는다. 항상 `GameState` 함수를 호출한다. |
| 연출 회신 + 페일세이프 | 연출이 끝나면 `notify_*`/`finish_*`를 부른다. 못 불러도 IMPL이 정해진 시간 뒤 스스로 진행한다(아래 표). 두 번 불러도 1회만 처리된다. |
| 헤드리스는 0초 | `--headless`에서는 모든 페일세이프가 0초라 테스트가 연출 없이 끝까지 진행된다. |
| 데이터 기반 표시 | 이름·가격·칩·판매자 문구는 `IncData`에서 읽는다. 하드코딩 금지(ADR-018 지명 치환·번역 대비). |
| 숫자 표기 | 군단 등 큰 수: `IncData.fmt_num()`(버림 · `9.99억`) / 시위 목표: `IncData.fmt_target()`(`999,999,999`) / 돈: `IncData.fmt_won()` |
| 쓰지 말 것 | `fever_changed`(발생 안 함) · `intro_throw_pending` · `intro_throw_completed` · `complete_intro_throw()`(ADR-023 폐지, 호환용으로만 남음) |

### 페일세이프 표

| 단계 | 시작 신호 | JUICE 회신 | 페일세이프 |
| :--- | :--- | :--- | :--- |
| 먹이 투척 정산 (ADR-008) | `bait_throw_started(ctx)` | `resolve_park_throw(ctx)` (착지 시) | 3.0s |
| 하루 마감 → 마켓 (ADR-008) | `day_auto_finish_ready` | `notify_throw_sequence_finished()` | 4.0s |
| 마켓 퇴장 (ADR-015) | `market_exit_started(next_phase)` | `notify_market_exit_finished()` | 2.5s |
| 타이틀 → Day 1 (ADR-023) | `title_pickup_started` | `finish_title_transition()` | 8.0s |
| 302호 복도 입실 (ADR-009) | `home_entry_started(has_parcels)` | `set_home_input_locked(false)` | 없음 (잠금 해제 필수) |

---

## 1. 타이틀 & 오프닝 (ADR-023)

```
[시작하기] start_new_game_from_title()   → title_opening_sms = true  → title_pickup_started
[이어하기] continue_game_from_title()    → title_opening_sms = false → title_pickup_started
   (JUICE: true면 📱 47연속 불합격 SMS 오프닝, false면 바로 진입)
연출 끝/클릭 스킵 → finish_title_transition()  → title_dismissed → phase_changed(PARK_DAY) · 첫 저장
```

- 인트로 빵 단계·보상 +2마리는 **폐지**. 새 런은 바로 `PARK_DAY` Day 1.
- `title_active` / `title_transitioning` 중에는 `begin_park_throw()`가 거부된다 → **타이틀 심심풀이 빵은 `GameState`를 부르지 말고 연출만**(보상·소모 0).

## 2. 공원 낮 — 먹이 투척 (ADR-008)

```
select_bag_bait(idx) → begin_park_throw() → ctx {bait_def, pieces, is_first, is_last, throw_id, bag_idx, tank, clip}
   bait_throw_started(ctx)
   (JUICE: 손 모션이 끝나 다음 투척을 받아도 되면) unlock_park_throw(ctx.throw_id)
   (JUICE: 착지 시) resolve_park_throw(ctx)  → bait_throw_resolved(bait_def, events)
마지막 먹이 정산 → day_auto_finish_ready → (연출 끝) notify_throw_sequence_finished() → PHONE_MARKET
```

- 연속 투척: 날아가는 중에도 `throw_input_locked == false`면 다음 투척 가능. 정산은 `throw_id`별 1회.
- `events[i]`: `kind`(`"creature"` 등) · `creature_id` · `tier`(0~4) · `piece_idx` · `army_after` · `is_new_discovery` → 생물 합류 연출 분기에 사용.
- 랜드마크 변신: `landmark_transformed(landmark_id, name)`. 아침 냥이 선물: `morning_cat_gift(summary_lines, total_added)`.

## 3. 저녁 구구마켓 (ADR-015 · ADR-019 · ADR-020)

| 용도 | API |
| :--- | :--- |
| 장비 구매 / 먹이 담기 / 새로고침 | `order_market_equip(slot)` · `order_market_bait(slot)` · `reroll_market()` · `get_market_reroll_cost()` |
| 목록 데이터 | `market_equips` · `market_baits` → `IncData.get_equip(id)` / `IncData.get_bait(id)` |
| 상세 시트 문구 (ADR-019) | 각 항목의 `short_tag` · `seller` · `manner_temp`(float, ℃) · `market_flavor` |
| 동네 메타 `끌올 N분 전 · ♡ N` | 데이터 없음 — JUICE가 연출용으로 생성 |
| 1일 판매 한도 | `get_market_sales_left()` (하루 3건) |
| **판매 바텀시트 (ADR-020)** | `get_sell_preview(cid, count)` → `count`(클램핑) · `max` · `half` · `unit_price` · `money` · `departed` · `army_now` · `army_after` · `target` · `is_unique` · `can_sell` · `reason` |
| 판매 실행 | `sell_creature_on_market(cid, count)` → 결과는 `last_sale = {creature_id, sold, money, departed, unique_lost}` |
| 마켓 종료 | `finish_phone_market()` → `market_exit_started(next_phase)` → (연출 끝) `notify_market_exit_finished()` |

- 슬라이더 `value_changed`마다 `get_sell_preview()`만 부르면 된다. 미리보기 숫자 = 실제 판매 결과(테스트로 보장).
- `reason`: `""`(판매 가능) · `"exit_pending"` · `"no_sales_left"` · `"none_owned"` · `"zero"`.
- 🌟유일은 `max == 1`, `is_unique == true` → 경고 박스. 팔면 `uniques_changed(ids)`로 오라 소멸.
- 퇴장 연출 중(`market_exit_pending`)에는 구매·판매·새로고침이 모두 거부된다.

## 4. 302호 밤 (ADR-009 · ADR-011 · ADR-025)

`phase_changed(HOME_PREP)` 시점에 아래 두 값이 이미 세팅되어 있다:

| 값 | 의미 |
| :--- | :--- |
| `home_use_hallway_cutscene` | `true` → 복도 문 앞 입실 컷신 / `false` → 바로 책상 착석 |
| `home_hallway_reason` | `"first_day"`(1일차 첫 귀가) · `"police_warning"`(시위 실패 훈방) · `""` |

```
복도 컷신 밤:  (문 클릭) begin_home_entry() → home_entry_started(has_parcels) → (연출 끝) set_home_input_locked(false)
평소 밤:       home_input_locked == false 로 시작 → 바로 노트북 조작
[내일 출격 / 잠들기]: (취침 연출 ~1.2s) → sleep_and_start_next_day()
```

- 로드하면 항상 책상에서 재개(`home_use_hallway_cutscene = false`, 연출 상태는 저장 안 함).
- 노트북 기능: `unbox_parcel(i)` · `unbox_all_parcels()` · `pick_rat_choice(i)` · `equip_unboxed(i, acc_slot)` · `discard_unboxed(i)` / 가방: `pack_pantry_bait(i)` · `unpack_bag_bait(i)` · `refill_yesterday_bag()` · `auto_fill_empty_bag_slots()` · `claim_emergency_rations()`.
- 가방 칸 연출: `bag_item_added` / `bag_item_removed(bait_id, slot_start, size)` · 일괄 변경 `bag_bulk_changed` · 거부 `bag_pack_rejected(bait_id, reason)`(`"full"` / `"size1_banned"` / `"invalid"`).
- `home_input_locked` 중에는 `sleep_and_start_next_day()`가 무시된다(취침 연출 중 잠가도 안전).

## 5. 시위 · 이벤트 · 엔딩

- 시위: `protest_resolved(success, warnings, target, army)` · 결과 `last_protest_result` → `continue_after_protest()`.
- 귀갓길 이벤트: `current_event` → `choose_event_option(opt_a)`(결과 문구 반환).
- 총 9차, 최종 `999,999,999`마리 · `deadline_idx` 0~8 · 목표·입소문·랜드마크는 `get_deadline_def()`.

## 6. 군단 규모 & 환경 점령 (ADR-021)

| 용도 | API |
| :--- | :--- |
| 전체 군단 | `get_total_army()` — 1 → 최종전 중앙값 약 13~15억(최대 25억대). **슬롯 배분은 `log10` 기반 권장** |
| 착석 구역 해금 | `deadline_idx` (판매 이탈로 군단이 잠깐 줄어도 해금 구역이 비지 않게) |
| 계열별 수 | `get_species_count(base)` · 개별 `army_counts[cid]` |
| 🌟유일 | `get_active_unique_ids()` · `uniques_changed(ids)` |
| 밀도 설정 | `get_swarm_density_scale()` → `0.5 / 0.75 / 1.0` (레이어 상한 × 값 = `visible_instance_count` 상한) |

## 6.5 ADR-026~028 새 화면 (2026-12-16)

**🏦 구구은행 배너** — `money_changed(delta, balance, reason)`가 돈이 움직일 때마다 옵니다(구매·새로고침 = 음수, 판매·배당·동전·보상 = 양수). 배너는 `get_bank_banner_model()`:
`{balance_text: "잔액 ₩12,000", last: {text: "입금 +₩7,800" | "출금 -₩5,800", is_deposit, label: "동물 판매", reason}}`. 폰을 켰을 때는 `last`로 최근 1건, 이후엔 신호로 `띠링!`.
`reason` 키: `vest_coin` `crow_coin` `eagle` `dividend` `reroll` `sell` `equip` `bait` `protest` `event_buy` `event_found` (`MONEY_REASONS`에 한글 라벨). 공원 낮 까마귀 동전도 같은 신호라 머리 위 `+₩1,500` 플로팅에 그대로 쓰면 됩니다.

**🥖 벤치 먹이 봉투** — `get_bench_bait_model().groups` = 남은 먹이를 종류별로 묶은 행 `{bait_id, name, size, count, count_text: "×2", selected}`(가방 순서). 클릭 → `select_bench_bait(bait_id)`. 투척은 그대로 `begin_park_throw()`(광장 클릭/`Space`). **고른 종류를 다 쓸 때까지 같은 종류가 나가고, 다 쓰면 다음 종류로 자동 이동**(로직에서 보장). 다 쓴 종류는 `groups`에서 빠집니다.

**💬 동네생활** — `get_community_model("all" | "news" | "question" | "sighting")`:
`categories`(칩 4개) · `posts[]{id, tag, dong, text, photo: ""|"plaza"|"rooftop"|"sky", is_question, meta_text: "구포동 · 3분 전", likes, liked, comments}`.
차수 구간(1~3 / 4~6 / 7~9차)의 글 전부 + 이전 구간 글 2개 = 4~7개, 사진 글이 맨 위. 같은 날은 몇 번 열어도 같은 목록. `toggle_community_like(id)` → 공감 상태 반환(그날만 유지, 게임 효과 없음). `photo == "sky"`는 아직 사진 에셋이 없으니 군집 스냅샷이 생기기 전엔 사진 없이 표시.

**👤 나의 구구** — `get_my_gugu_model()`: `profile_text` · `equips[5]{slot_label: 모자/상의/가방/소지품 1/소지품 2, name, short_tag, desc, empty}` · `uniques[]{name, aura}` · `has_uniques`(false면 하단 블록 숨김).

**📦 책상 택배상자 · 운송장 팝업** — 상자 표시/배지: `get_parcel_box_model()` (`visible`, `badge`). 클릭 → 기존대로 `unbox_parcel(i)`(먹이는 창고로 바로, 장비는 `unboxed_equips`로).
장비 팝업: `get_unboxed_compare_model(idx)` → `new` vs `current[]`, `use_text`(교체면 "사용하기 (교체 장착 · 기존 폐기)"), `discard_text`, `warn_text`, `needs_acc_choice`(소지품 2칸이 다 찼을 때만 true → `current`의 두 칸 중 하나를 골라 `equip_unboxed(idx, 1|2)`). 버리기 = `discard_unboxed(idx)`.

**💻 노트북** — `get_laptop_model()`에 `tabs`(bag/wiki/minwon, 제목·URL), `default_tab: "bag"`, `postit_lines`(베젤 포스트잇 3줄), `parcel_box_visible` 추가.
생물위키 `get_wiki_model(-1|0..4)`: `cards[30]`(못 만난 생물은 `name "???"`), `filters[6]`(전체 + 5등급, 마지막 라벨 "유일 6대장", 등급별 found/total), `columns: 5`.
민원24 `get_minwon_model()`: `rows[]{name, desc, lv_text, is_max(→ 승인완료 도장), cost_text, can_apply}` → 신청은 기존 `buy_meta_upgrade(id)`.

## 7. 기기 설정 (런 세이브와 분리)

- `get_setting(key)` / `set_setting(key, value)` → `user://gugudan_settings.cfg`, 변경 시 `settings_changed(key, value)`.
- 현재 키: `"swarm_density"`(0 낮음 / 1 보통 / 2 높음, 기본 1 = 보통 75% · THREAD-011 확정). 음소거 등도 같은 API로 저장 가능.

---

## 8. 체크리스트 (JUICE PR 전)

- [ ] `origin/implement` 최신을 합쳤다
- [ ] 위 회신 함수를 연출 끝에서 부른다(안 불러도 진행되지만 타이밍이 어긋남)
- [ ] 폐지된 API(`intro_throw_*`, `fever_changed`)에 새로 연결하지 않았다
- [ ] 숫자는 `fmt_num` / `fmt_target` / `fmt_won`, 문구는 `IncData`에서 읽는다
- [ ] `godot --headless --path . -s res://tests/impl_contract_test.gd` → `IMPL_CONTRACT_OK`
