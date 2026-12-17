# ✨ 《구구단》 서브컬쳐 NPC 4인 캐릭터 바이블 & 3D-친화 하이브리드 제작 규격 (`ADR-030` · v1.1)

> **공식 라인업 시트**: [docs/references/event_npcs_lineup.jpg](references/event_npcs_lineup.jpg) · **빵장인 컨셉 원화**: [docs/references/npcs/npc_baker_concept.jpg](references/npcs/npc_baker_concept.jpg)
> **확정 제작 파이프라인 (`ADR-030` 하이브리드)**:
> 1. **3D 본체 (ComfyUI / Hunyuan3D / Tripo → Mixamo 자동 리깅)**: **팔·머리카락 완전 분리 + 1겹 실루엣 + 얇은 철사/줄 제거**된 **'3D-친화 빈 손 A-포즈'** 원화로 `.glb` 출력 (`assets/models/npcs/`) → 몸짓(`Idle / Wave / Panic`) 담당!
> 2. **표정 연출 (페르소나 · 블루아카이브식 2D 서브컬쳐 표정 포트레이트!)**: 3D 블렌드쉐입 공수 `0`! 대사창에 **캐릭터별 고화질 2D 표정 3종(`neutral` · `smile/smug` · `panic/flustered`)** PNG(`assets/portraits/npc_<id>_<expr>.png`)를 띄워 서브컬쳐 매력과 표정 연기 200% 확보!

---

## 1. 👩‍🎨 4인 캐릭터 프로필 · 키 · 컬러코드 · 2D 표정 3종 구성

| # | 파일명 (`assets/models/npcs/`) | 캐릭터 컨셉 & 역할 | 키 (1인칭 눈높이) | 컬러코드 | 2D 대화 표정 3종 (`assets/portraits/`) |
| :-: | :--- | :--- | :---: | :---: | :--- |
| **1** | **`npc_baker.glb`**<br>*(이벤트 ID `grandma_basket` 호환)* | **괴식 빵 실험광 사장님**<br>*(새벽 4시 매드 베이커)* | **`168 cm`** | 크림 · 에스프레소 · **형광 민트/보라** | `neutral` (다크서클 나른 반눈) · `smug` (광기 어린 실험 미소) · `surprised` (신메뉴 성공 경악!) |
| **2** | **`npc_rider.glb`**<br>*(이벤트 ID `rider_bag`)* | **구포구 최속 폭주 배달소녀**<br>*(150cm 스트리트 치비 라이더)* | **`150 cm`** *(최단신!)* | **네온 옐로우** · 제트 블랙 · 핫핑크/오렌지 | `neutral` (상어이빨 썩소) · `wink` (윙크·브이 하이퍼) · `surprised` (비둘기 떼 급정거 당황!) |
| **3** | **`npc_police.glb`**<br>*(시위 실패 경고 · 훈방)* | **과잉무장 조류공포증 여순경**<br>*(구포지구대 FM 신입)* | **`162 cm`** | **아이스블루** · 청록 · 네이비 · **경고 노랑** | `serious` (진지 FM 경례) · `flustered` (볼 빨개진 허당) · `panic` (**동공지진 땀 뻘뻘 조류공포 패닉!**) |
| **4** | **`npc_mayor.glb`**<br>*(1~9차 시위 보스 · 취임 엔딩)* | **구포구의 절대여제 · 구포구청장**<br>*(카리스마 오죠사마 → 멘붕 갭모에!)* | **`176 cm`** *(최장신!)* | **퓨어 화이트** · 로열 네이비 · **크림슨 · 골드** | `smug` (도도한 보스 썩소) · `angry` (안경 번쩍 호통!) · `panic` (**안경 비뚤어지고 울먹 항복!**) |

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

### 1. 괴식 빵 실험광 사장님 (`npc_baker.glb` · `168cm`) — *팔·머리 분리 + 쇼트 랩재킷 1겹!*
```text
Full-body front-facing symmetrical 45-degree A-pose 3D anime game character model of a quirky mad-scientist bakery girl in high-budget Korean/Japanese subculture style (Zenless Zone Zero and Blue Archive 3D cel-shaded aesthetic). 6-head proportions, 168cm tall, empty open 5-finger hands held cleanly away from body. CRITICAL RIGGING-FRIENDLY SILHOUETTE: messy cream-white hair is tied completely UP into a chunky high bun with short ear-length bangs only (ZERO long hair touching shoulders or arms); pierced through the bun is ONE chunky thick wooden rolling pin only (NO thin metal wire whisk); chunky brass-and-acrylic scientist lab goggles resting neatly on her forehead. Adorable dark circles under half-lidded golden-amber eyes, tiny flour smudge on cheek, cheeky mad-scientist grin. Wearing a fitted waist-length white cropped lab jacket (rolled cuffs showing espresso knit sleeves) over a clean single-layer cream-and-terracotta bakery apron dress dusted with flour and tiny neon-mint and purple dough splashes, two chunky sculpted glowing test tubes (mint and purple) tucked flat in the chest pocket, single clean knee-length dark brown skirt hem, mismatched socks (cream and terracotta), and sturdy brown clogs. Clean crisp cel-shaded 3D game model render, watertight solid geometry, bright even diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no props in hands, no text.
```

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
