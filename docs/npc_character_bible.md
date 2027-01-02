# ✨ 《구구단》 서브컬쳐 NPC 4인 캐릭터 바이블 & 시그니처 2D 포트레이트 규격 (`ADR-030` · v2.0 확정 ✅)

> **🚨 핵심 아키텍처 전환 (`ADR-030` v2.0 — 2026-12-19 확정!)**:
> - **인간 NPC 3D 모델링 및 2.5D 전신 스탠딩 전면 폐지!** (3D 공간은 이미 퀄리티가 검증된 **광장 · 구포구청 · 동물 30종 · 먹이 18종 · 1인칭 손 · 302호 자취방**에만 100% 집중!)
> - **인간 NPC 4인 연출 = 시그니처 `1+3` 볼드 잉크 · 하프톤 · 흰 다이컷 스티커 2D 대화 포트레이트 (`512×512` RGBA, 캐릭터당 3표정) + 3D 소품/음향/조명 연출 전용!**
> - **공식 포트레이트 시그니처 화풍 (`1+3` Pop-Ink Halftone Sticker)**:
>   - 굵고 강약 있는 순흑 잉크 외곽선 + 짙은 그래픽 먹그림자 & 하프톤 망점 + 2단 하드 셀 컬러 + **선명한 흰 다이컷 스티커 테두리** (크래프트 노트·포스트잇 아날로그 UI와 100% 통일!).
>   - 배포 경로: `docs/ui_assets/portraits/npc_<id>_<expr>.png` → `@JUICE`는 `assets/portraits/`로 복사 사용!

---

## 1. 👩‍🎨 4인 캐릭터 프로필 · 현장 소품/SFX 연출 · 2D 표정 3종 (`512×512` RGBA)

| # | ID & 상태 | 캐릭터 컨셉 & 역할 | 현장 연출 (3D 인간 스탠딩 없음!) | 2D 대화 표정 3종 (`assets/portraits/`) |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **`npc_baker`** ✅<br>*(이벤트 `grandma_basket`)* | **괴식 빵장인 누님**<br>*(새벽 4시 외모 무관심 · 늘어진 목선/양말 · 손 오븐 화상 흉터)* | 벤치 옆 에코백/괴식빵 소품 톡 + 하단 아날로그 대사창 | `neutral` (진한 다크서클 나른 반눈) · `smug` (**노란 동심원 광기 눈 + 손 화상 흉터!**) · `surprised` (**먹 그늘·점 동공 영혼 탈출 쇼크!**) |
| **2** | **`npc_rider`** ✅<br>*(이벤트 `rider_bag`)* | **시속 8km 안전 질주 야쿠르트 소녀**<br>*(질주 본능 이니셜D 텐션 · 실제론 법정 시속 8km/h 안전운전!)* | 화면 밖 **`삐리리~` 전동카트 후진음 SFX** + 요구르트 병 톡 + 하단 대사창 | `neutral` (선캡 위 선글라스 자신만만 썩소) · `wink` (**윙크 + 미니 구구르트 병 짠!**) · `surprised` (**비둘기한테 추월당해 선글라스 흘러내리며 급정거 경악!**) |
| **3** | **`npc_police`** ⏳<br>*(시위 실패 경고 · 훈방)* | **과잉무장 조류공포증 여순경**<br>*(구포지구대 FM 신입)* | 3D 광장 **빨강·파랑 경광등 + 노란 폴리스라인 테이프 + 호루라기 SFX** + 대사창 | `serious` (진지 FM 경례) · `flustered` (볼 빨개진 허당) · `panic` (**동공지진 조류공포 패닉!**) |
| **4** | **`npc_mayor`** ⏳<br>*(1~9차 시위 보스 · 엔딩)* | **구포구의 절대여제 · 구포구청장**<br>*(카리스마 오죠사마 → 멘붕 갭모에!)* | 구포구청 본청 **`삐— 칙—` 확성기 하울링 SFX** + 정면 3D 구포구청 비둘기 900마리 돌진 + 대사창 | `smug` (도도한 보스 썩소) · `angry` (안경 번쩍 호통!) · `panic` (**안경 비뚤어지고 울먹 항복!**) |

---

## 2. 🧪 ①번 캐릭터 특화 세계관 — 《괴식 빵 실험광 사장님》 설정 & 대사 톤

- **배경 설정**: 구포구청 골목 구석에서 새벽 4시마다 *"민트초코 마늘 발효 바게트"*, *"청양고추 연유 소보로"*, *"에너지드링크 숙성 대왕통식빵"*, *"멸치액젓 버터 크루아상"* 같은 **인간은 도저히 못 먹는 괴식 실험빵**을 굽는 천재 괴짜 빵장인.
- **세계관 핵심 연결**: 정작 인간 손님은 도망가는데, 주인공이 이 빵집 떨이·시제품을 광장에 뿌리자 **비둘기들이 광적으로 열광하며 닭둘기·메카비둘기·구구황제 등 30종으로 각성·진화**하기 시작한다!
- **귀갓길 이벤트 (`grandma_basket` ID 유지 · 표시 제목: `괴식 빵장인의 실험용 장바구니`)**:
  - **조우 대사**: *"어이 취준생… 어젯밤 민초-청양고추 발효에 또 실패(?)했는데, 인간 손님은 안 사고 비둘기들만 눈이 뒤집히더라고… 흐흐… 너 공원 실험 도와줄 겸 내 대용량 시제품 장바구니 챙겨가. 대신 비둘기 반응 보고서 써와…"*
  - **선택지 A**: `실험용 장바구니 수령` → **가방 영구 +1칸!**
  - **선택지 B**: `괴식 시제품 빵 2개 받기` → **소금빵/특수빵 2개 무료 지급!**

---

## 3. 🧱 ComfyUI 3D-친화 본체 & 소품 분리 제작 규칙 (Mixamo 리깅 1방 통과!)

> **리깅 지옥 원천 차단 4대 철칙**:
> 1. **머리카락 ↔ 팔 완전 분리**: 긴 머리가 양팔 뒤로 퍼지면 Image-to-3D가 팔뚝과 머리카락을 용접해 버린다. **하이 번 · 짧은 보브 · 등 뒤 깔끔한 업스타일**로 어깨·팔 주변을 100% 비운다!
> 2. **의상 1겹 실루엣**: 펄럭이는 3겹 롱가운·어깨 망토 코트 대신 **허리 위 쇼트 재킷 + 1겹 스커트/쇼츠**로 정리해 Mixamo 다리 본 관통(`Clipping`)을 `0%`로 막는다!
> 3. **얇은 철사·안경줄·늘어지는 끈 제거**: 거품기 철사·안경 체인·긴 백팩 스트랩은 3D 변환 시 뭉개지므로 생략하고 **굵고 닫힌 덩어리(Watertight)**만 유지한다!
> 4. **들고 쓰는 소품은 별도 `.glb` + `BoneAttachment3D`**: 장바구니·고양이귀 헬멧·단속판·확성기는 별도 저폴리 `.glb`로 뽑아 Godot `RightHand` 본에 부착한다!

- **단위 정규화**: 발바닥 `Y = 0.0`, 정면 `-Z`, 실제 키 그대로 출력 (`1.50m / 1.62m / 1.68m / 1.76m`) → 1인칭 카메라(`Y ≈ 1.58m`)와 자연스러운 시선 높이 차이 구현!

---

## 4. 🎨 4인 개별 ComfyUI / Image-to-3D용 **3D-친화 빈 손 A-포즈** 영문 프롬프트

> **공통 네거티브 프롬프트**:
> ```text
> long hair touching arms, hair behind arms, flapping long coat, cape over shoulders, thin wires, wire whisk, glasses chain, dangling straps, holding object, bag in hand, megaphone, clipboard, helmet in hand, props in hands, dramatic angle, side view, cropped feet, cropped head, ground shadow, drop shadow, dark background, gradient background, text, watermark, realistic skin, western cartoon, chibi, blurry, multiple characters
> ```
> **권장 설정**: `2:3 세로 (1024×1536)` · 순백 배경(`#FFFFFF`) · **정면 대칭 빈 손 45° A-포즈** · **Hunyuan3D / Tripo / Trellis / ComfyUI** 입력 최적화!

### 1. 괴식 빵장인 누님 (`npc_baker.glb` · `168cm` · **`v8` 최종 확정!**) — *순수 제빵사 복장 + 외모 무관심 디테일 + 광기 눈/괴식 에코백!*
- **확정 시트 & 3면도**: `docs/references/npcs/baker_pack/npc_baker_character_sheet.jpg` (`standing / front / side / back` 개별 크롭 + `face_only / hair_only` 2분할 포함)
- **확정 외형 디테일 (`v8`)**:
  - **헤어·얼굴**: 묶지 않은 부스스 크림 화이트(`#F3ECE0`) 단발 + 정수리 바보털 1가닥 · 다크서클 + 하이라이트 없는 나른 반눈 *(흥분 시 `smug` 노란 동심원 광기 눈!)* · 고글/가운/반다나 없음.
  - **상의·앞치마**: 살짝 늘어나 헐렁해진 에스프레소 니트 목선 + 팔뚝까지 걷어 올린 소매 · 크림 앞치마(가슴 주머니 수첩·펜·온도계·크루아상 핀 + 아래쪽에 `슥슥` 문질러 닦은 자연스러운 밀가루 자국 · 손바닥 도장 없음!).
  - **손·손목 흉터**: 양손·손목·팔뚝 아랫부분에 제빵사 특유의 **은은한 선형 오븐 화상 흉터** 디테일!
  - **하의·양말·신발**: 수평 일자 다크브라운 플리츠 치마 + **늘어지고 쭈글쭈글하게 흘러내린 비대칭 양말**(오른발 긴 크림 양말 / 왼발 짧은 밤색 양말) + 브라운 로퍼.
  - **광기 연출 소품 (`BoneAttachment3D`)**: 에코백(`prop_baker_bag.jpg`)에서 괴식 실험빵(`prop_baker_weirdbread.jpg`)·밀대(`prop_baker_rollingpin.jpg`)를 꺼내 보여주는 방식!

### 2. 150cm 상어이빨 폭주 배달소녀 (`npc_rider.glb` · `150cm`) — *끈 제거 · 깔끔한 쇼츠 A-포즈!*
```text
Full-body front-facing symmetrical 45-degree A-pose 3D anime game character model of a tiny hyperactive 150cm street delivery rider girl in high-budget Korean/Japanese subculture style (Zenless Zone Zero and Blue Archive 3D cel-shaded aesthetic). Petite energetic 5.5-head proportions, empty open 5-finger hands held cleanly away from body. CRITICAL RIGGING-FRIENDLY SILHOUETTE: spiky short jet-black twintails with bright neon-yellow and hot-pink streaks staying strictly above shoulder level (ZERO hair touching arms), cute white band-aid on her cheek, glowing neon-orange eyes, cheeky shark-tooth grin. Wearing a fitted cropped vivid neon-yellow and matte-black street racing bomber jacket with clean flat hazard stripe graphics (NO dangling loose straps or backpack), white inner crop top, clean dark tactical cargo shorts with fitted thigh pouch, asymmetrical sporty knee socks, and chunky neon-yellow accented street sneakers. Clean crisp cel-shaded 3D game model render, watertight solid geometry, bright even diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no props in hands, no text.
```

### 3. 과잉무장 조류공포증 여순경 (`npc_police.glb` · `162cm`) — *턱선 보브컷 · 깔끔한 1겹 정복!*
```text
Full-body front-facing symmetrical 45-degree A-pose 3D anime game character model of an over-equipped bird-phobic Korean rookie police girl in high-budget Korean/Japanese subculture style (Blue Archive Valkyrie and Zenless Zone Zero 3D cel-shaded aesthetic). 6-head proportions, 162cm tall, empty open 5-finger hands held cleanly away from body. CRITICAL RIGGING-FRIENDLY SILHOUETTE: neat chin-length icy-platinum silver-blue bob hair staying completely clear of shoulders and arms, huge sparkling sapphire-blue eyes with cute flustered nervous blush, wearing a clean dark navy Korean police peaked cap with gold badge. Wearing a crisp tailored sky-teal Korean patrol uniform short-sleeve shirt with gold badge, dark navy necktie, shiny silver whistle flat against chest, clean single-layer dark navy pleated uniform skirt, fitted black tactical utility belt with compact pouches and a chunky yellow-and-black striped caution tape roll resting neatly against her hip, sleek black thigh-high socks, and polished black patrol boots. Clean crisp cel-shaded 3D game model render, watertight solid geometry, bright even diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no props in hands, no text.
```

### 4. 구포구의 절대여제 · 구포구청장 (`npc_mayor.glb` · `176cm`) — *업스타일 + 팔 낀 제독 쇼트재킷 1겹!*
```text
Full-body front-facing symmetrical 45-degree A-pose 3D anime game character model of a regal, charismatic final-boss Korean District Mayor anime woman in high-budget Korean/Japanese subculture style (Honkai Star Rail and Blue Archive 3D cel-shaded aesthetic). Tall commanding 6.2-head proportions, 176cm tall, empty open 5-finger hands held cleanly away from body. CRITICAL RIGGING-FRIENDLY SILHOUETTE: glossy deep crimson-burgundy hair styled cleanly UP into an elegant regal braided chignon updo (ZERO long hair touching shoulders or arms), sharp proud ruby-red eyes behind clean sleek gold-rimmed half-glasses (NO dangling glasses chain), confident haughty smirk. Wearing a tailored waist-length pure-white and royal-navy military-style admiral jacket worn properly with arms cleanly through the sleeves (NO flapping shoulder cape!), chunky sculpted gold epaulettes on shoulders, crimson ribbon cravat at collar, flat gold-trimmed diagonal ceremonial Mayor sash across chest, sleek single-layer high-waisted navy pencil skirt, sheer dark tights, and polished navy-and-gold heels. Clean crisp cel-shaded 3D game model render, watertight solid geometry, bright even diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no props in hands, no text.
```

---

## 5. 🛸 4번째 신규 2D 서브컬쳐 NPC 확정 — 「우주 관광객」 (`npc_alien`, `ADR-052` · `ADR-054`)

- **역할**: **4차 궤도 바게트(`orbital_max`)** 만렙 진화 이벤트 전담 *(기존 빵집 사장님 2차 중복 해소 → 4인 각자 1개 스킬 전담!)*
- **컨셉 (A안 확정 — 어설픈 지구인 위장 관광객)**:
  - 지구 명물 "비둘기 10억 마리"가 우주에서도 보여서 구경 온 4차원 서브컬쳐 외계인 소녀.
  - 본인은 완벽하게 지구인 관광객으로 위장했다고 굳게 믿고 있지만, **머리 위 빛나는 더듬이 2개를 숨기는 걸 깜빡했고 별빛 눈동자도 대놓고 외계인**!
- **확정 외형 (`ADR-052` 굵은 각진 선화 + 고대비 웜/쿨 셀 채색 · 맨손 바스트업)**:
  - **피부·얼굴**: 밝은 서브컬쳐 인간형 피부톤 *(초록 외계인 배제!)* · **보라/마젠타 눈동자 안에 황금 4각 별빛 동공**
  - **헤어**: **민트-시안 ↔ 연보라 투톤 롱 웨이브 헤어** *(기존 단발·양갈래·울프컷과 100% 차별화)* + 정수리에서 삐죽 솟은 **빛나는 외계 더듬이 2개**
  - **복장**: 흰 이너 티셔츠 위에 걸쳐 입은 **화려한 파스텔/네온 하와이안 셔츠** + 어깨에 살짝 걸친 반투명 홀로그램 사이버 재킷 + 목에 건 **레트로 필름 카메라** *(손에는 아무것도 쥐지 않음!)*
- **3표정 구성 (`npc_alien_{neutral,smug,surprised}.png`, `512×512` RGBA, 쿼터 해제 후 출력 예정)**:
  - `neutral`: 별 눈동자로 지구 광장을 호기심 가득 바라보는 4차원 천진난만 미소 (더듬이 쫑긋)
  - `smug`: UFO 출력을 장난감처럼 만지며 신난 장난꾸러기 윙크/미소 (빈 손 허리)
  - `surprised`: *"어?! 더듬이 들켰나?!"* / *"출력 너무 세게 올렸나?!"* 쿨-인디고 쇼크 음영 + 두 빈 손 들썩 당황!
