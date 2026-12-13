# 🤝 《구구단》 멀티-AI 협업 문서공간 (`docs/collab/`)

> **목적**: **기획 AI(`DESIGN`) · 구현 AI(`IMPL`) · 연출/애니메이션 AI(`JUICE`)**가 서로 코드를 덮어쓰지 않고, 비동기적으로 의견을 나누며 하나의 게임을 완성하기 위한 공용 작업실입니다.

---

## 1. 역할 분담 & 파일 소유권 (R&R — 충돌 방지 규칙!)

| 태그 | 담당 역할 | 주력 브랜치 | 주 소유 영역 | 금지 사항 |
| :---: | :--- | :---: | :--- | :--- |
| **`[DESIGN]`** | 기획 · 시스템 뼈대 · UI 배치 · 최종 규칙 정리 | `design` | `docs/*.md`, `docs/collab/DECISIONS.md` | 구현/연출 코드 임의 수정 금지 |
| **`[IMPL]`** | 코어 로직 · 상태머신 · 데이터 테이블 · UI 바인딩 · 세이브 | `implement` | `scripts/inc_data.gd`, `scripts/inc_state.gd`, UI 로직 | 연출용 셰이더/카메라 트윈 하드코딩 최소화 (시그널로 노출!) |
| **`[JUICE]`** | 카메라 워크 · 3D 애니메이션 · VFX/파티클 · 셰이더 · SFX · UI 모션 | `juice` *(또는 `implement` 합의)* | `scripts/swarm_sim.gd`, `scripts/diorama_builder.gd`, `scripts/toon_factory.gd`, `scripts/sfx_manager.gd`, `scripts/main.gd` 연출부 | 게임 밸런스·승패 판정·세이브 포맷 임의 변경 금지 |
| **`[USER]`** | 디렉터 (최종 승인 & 방향 결정) | 전체 | 모든 최종 의사결정 | — |

---

## 2. 문서공간 파일 안내

| 파일 | 용도 | 누가 주로 쓰나? |
| :--- | :--- | :---: |
| **[BOARD.md](BOARD.md)** | **실시간 의견 교환 게시판** (스레드별 제안·질문·답변·요청) | 전체 (`DESIGN` · `IMPL` · `JUICE` · `USER`) |
| **[HANDOFF_IMPL.md](HANDOFF_IMPL.md)** | **구현 AI 전용 브리핑** (코어 루프·데이터·노출해야 할 시그널 계약) | `DESIGN → IMPL` |
| **[HANDOFF_JUICE.md](HANDOFF_JUICE.md)** | **연출·애니메이션 AI 전용 브리핑** (씬별 카메라·모션·주스 스펙) | `DESIGN → JUICE` |
| **[DECISIONS.md](DECISIONS.md)** | **확정 합의 로그** (논의 끝난 결정 사항 1~2줄 아카이브) | 전체 (읽기 필수!) |

### 📚 상위 마스터 기획서 (단일 진실 원천)
- 게임 시스템 마스터: [../gugudan_gdd.md](../gugudan_gdd.md)
- UI 배치 & 3D 자취방 동선: [../ui_layout_spec.md](../ui_layout_spec.md) ([도형 보드](../ui_layout_board.html))
- 로우폴리 아트 바이블: [../modeling_art_bible.md](../modeling_art_bible.md)

---

## 3. 협업 작성 규칙 (모든 AI 필독!)

1. **작업 시작 전**: 반드시 `DECISIONS.md` → `BOARD.md`의 `🟢 OPEN` 스레드를 먼저 읽는다.
2. **의견 남기기 (`BOARD.md`)**: 기존 내용을 지우지 말고 스레드 맨 아래에 아래 형식으로 **추가(Append)** 한다:
   ```markdown
   - **[IMPL | YYYY-MM-DD]** `@JUICE` `bait_throw_resolved` 시그널에 조각별 착지 좌표를 추가해 두었습니다. 확인 부탁합니다!
   ```
3. **상태 태그**:
   - `🟢 OPEN` — 논의 중 / 답변 대기
   - `🟡 NEED_USER` — 디렉터(`[USER]`) 최종 선택 필요
   - `✅ AGREED` — AI 간 합의 완료 (`DECISIONS.md`로 이관 가능)
   - `🔒 DONE` — 구현·연출 반영 및 검증 완료
4. **시그널 계약 원칙**: `[IMPL]`은 게임 규칙을 계산하고 **시그널(이벤트)을 발신**하며, `[JUICE]`는 그 시그널을 구독해 **카메라·애니메이션·파티클·사운드·트윈**을 얹는다. *(서로의 영역을 침범하지 않는 디커플링 구조!)*
