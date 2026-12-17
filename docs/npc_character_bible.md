# ✨ 《구구단》 서브컬쳐 NPC 4인 캐릭터 바이블 & 3D 모델링 프롬프트 팩 (`ADR-030` · v1.0)

> **공식 라인업 시트**: [docs/references/event_npcs_lineup.jpg](references/event_npcs_lineup.jpg)
> **아트 디렉션 (`ADR-030`)**: **전원 여캐 · `5.5 ~ 6.2등신` 풀 서브컬쳐 애니메 셀셰이딩 3D** *(젠존제 · 블루아카이브급 고대비 실루엣 & 컬러코드 · 1인칭 시점 눈높이 대면 최적화!)*
> **타겟 폴더**: `assets/models/npcs/` (`npc_baker.glb` / `npc_rider.glb` / `npc_police.glb` / `npc_mayor.glb` · 소품은 Mixamo/Blender 리깅 후 손 본에 별도 부착!)

---

## 1. 👩‍🎨 4인 캐릭터 프로필 · 키 · 컬러코드 · 시그니처 기믹

| # | 파일명 (`assets/models/npcs/`) | 캐릭터 컨셉 & 역할 | 키 (1인칭 눈높이) | 컬러코드 | 성격 & 시그니처 기믹 |
| :-: | :--- | :--- | :---: | :---: | :--- |
| **1** | **`npc_baker.glb`**<br>*(이벤트 ID `grandma_basket` 호환)* | **괴식 빵 실험광 사장님**<br>*(새벽 4시 매드 베이커)* | **`168 cm`** | 크림 · 에스프레소 · **형광 민트/보라 포인트** | 진한 다크서클 + 광기 어린 실험 미소! **이마 실험 고글 + 머리 나무 밀대/거품기 X자 + 연구원 가운 위 밀가루·형광 반죽 얼룩 앞치마 + 앞치마 주머니 시험관(민초 발효액·캡사이신 시럽) & 스포이드!** *(비둘기가 30종 변종·유일로 진화하는 원흉!)* |
| **2** | **`npc_rider.glb`**<br>*(이벤트 ID `rider_bag`)* | **구포구 최속 폭주 배달소녀**<br>*(150cm 스트리트 치비 라이더)* | **`150 cm`** *(최단신!)* | **네온 옐로우** · 제트 블랙 · 핫핑크/오렌지 | 볼 반창고 + **상어이빨(야에바) 썩소** + 형광 브릿지 삐죽 트윈테일 + 오버핏 모에소매 폭주 파카 + **고양이귀 풀페이스 레이싱 헬멧** + 블랙/오렌지 테크 배달 백팩! |
| **3** | **`npc_police.glb`**<br>*(시위 실패 경고 · 훈방)* | **과잉무장 조류공포증 여순경**<br>*(구포지구대 FM 신입)* | **`162 cm`** | **아이스블루** · 청록 · 네이비 · **경고 노랑** | 백금발 보브컷 쿨뷰티 외형에 **극심한 새 공포증!** 삐딱한 경찰 정모 + **단속판을 방패처럼 끌어안고 동공지진·땀 뻘뻘 패닉**, 허리에 **노랑/검정 폴리스라인 경고 테이프 롤** & 호루라기 주렁주렁! |
| **4** | **`npc_mayor.glb`**<br>*(1~9차 시위 보스 · 취임 엔딩)* | **구포구의 절대여제 · 구포구청장**<br>*(카리스마 오죠사마 → 멘붕 갭모에!)* | **`176 cm`** *(최장신!)* | **퓨어 화이트** · 로열 네이비 · **크림슨 · 골드** | 와인 롱웨이브 + 금테 반무테 안경줄 + 도도한 보스 썩소! **황금 견장·붉은 안감 제독풍 롱코트**를 망토처럼 걸치고, 구청장 금빛 휘장 띠 + **금테 확성기**! *(9억 마리 비둘기 해일 앞에서는 망토 뜯기며 울먹 항복!)* |

---

## 2. 🧪 ①번 캐릭터 특화 세계관 — 《괴식 빵 실험광 사장님》 설정 & 대사 톤

- **배경 설정**: 구포구청 골목 구석에서 새벽 4시마다 *"민트초코 마늘 발효 바게트"*, *"청양고추 연유 소보로"*, *"에너지드링크 숙성 대왕통식빵"*, *"멸치액젓 버터 크루아상"* 같은 **인간은 도저히 못 먹는 괴식 실험빵**을 굽는 천재 괴짜 빵장인.
- **세계관 핵심 연결**: 정작 인간 손님은 도망가는데, 주인공이 이 빵집 떨이·시제품을 광장에 뿌리자 **비둘기들이 광적으로 열광하며 닭둘기·메카비둘기·구구황제 등 30종으로 각성·진화**하기 시작한다!
- **귀갓길 이벤트 (`grandma_basket` ID 유지 · 표시 제목: `괴식 빵장인의 실험용 장바구니`)**:
  - **조우 대사**: *"어이 취준생… 어젯밤 민초-청양고추 발효에 또 실패(?)했는데, 인간 손님은 안 사고 비둘기들만 눈이 뒤집히더라고… 흐흐… 너 공원 실험 도와줄 겸 내 대용량 시제품 장바구니 챙겨가. 대신 비둘기 반응 보고서 써와…"*
  - **선택지 A**: `실험용 장바구니 수령` → **가방 영구 +1칸!**
  - **선택지 B**: `괴식 시제품 빵 2개 받기` → **소금빵/특수빵 2개 무료 지급!**

---

## 3. 🧱 3D 모델링 · 리깅 공통 규격 (`assets/models/npcs/`)

- **권장 포즈**: **빈 손 대칭 A-포즈 (`Symmetrical A-Pose`, 팔 `35~45°` 벌림, 다리 약간 벌림, 정면 직시)** → Mixamo / Blender Rigify 자동 리깅 100% 깔끔!
- **소품 분리 원칙**: 장바구니·고양이귀 헬멧·단속판·확성기는 캐릭터 몸통에 붙이지 않고 별도 `.glb` 소품으로 제작해 손/등 본에 부착 *(건네주기·방패 막기·확성기 외치기 애니메이션 가능!)*
- **폴리곤 & 셰이딩**: 캐릭터당 **`8,000 ~ 15,000 tris`** (로우폴리~미드폴리 서브컬쳐 3D, Godot `Style C` 플랫 툰 셰이더 + `#1e1e24` 얇은 잉크 외곽선, 텍스처 1K~2K 알베도)
- **단위 정규화**: 발바닥 `Y = 0.0`, 정면 `-Z`, 실제 키 그대로 출력 (`1.50m / 1.62m / 1.68m / 1.76m`) → 1인칭 카메라(`Y ≈ 1.58m`)와 자연스러운 시선 높이 차이 구현!

---

## 4. 🎨 4인 개별 3D 모델 출력용 ComfyUI / Image-to-3D (빈 손 A-포즈) 영문 프롬프트

> **공통 네거티브 프롬프트**:
> ```text
> holding object, bag in hand, megaphone, clipboard, helmet in hand, props in hands, dramatic angle, side view, cropped feet, cropped head, ground shadow, drop shadow, dark background, gradient background, text, watermark, realistic skin, western cartoon, chibi, blurry, multiple characters
> ```
> **권장 설정**: `2:3 세로 (1024×1536)` · 순백 배경(`#FFFFFF`) · **정면 대칭 빈 손 A-포즈** · **Hunyuan3D / Tripo / Trellis / Rodin** 입력 최적화!

### 1. 괴식 빵 실험광 사장님 (`npc_baker.glb`)
```text
Full-body front-facing symmetrical A-pose 3D anime game character model of a quirky mad-scientist bakery girl in high-budget Korean/Japanese subculture style (Zenless Zone Zero and Blue Archive 3D cel-shaded aesthetic). 6-head anime proportions, 168cm tall, empty open hands held cleanly away from body at 40-degree A-pose. Wild fluffy messy cream-white long hair tied into a loose high bun pierced in an X-shape by a small wooden rolling pin and a metal whisk, brass-and-acrylic scientist lab goggles resting up on her forehead, heavy adorable dark circles under half-lidded glowing golden-amber eyes with a mischievous mad-scientist grin. Wearing a white scientist lab coat layered underneath a cream-and-terracotta bakery apron dusted with flour and tiny glowing neon-mint and purple dough stains, apron chest pockets neatly stuffed with miniature colorful glowing syrup test tubes (mint-green and violet) and a tiny eyedropper, dark espresso knit sleeves, asymmetrical pleated midi skirt, mismatched cozy socks, and brown leather clogs. Clean crisp cel-shaded 3D anime game model render, even bright diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no objects in hands, no text.
```

### 2. 150cm 상어이빨 폭주 배달소녀 (`npc_rider.glb`)
```text
Full-body front-facing symmetrical A-pose 3D anime game character model of a tiny hyperactive 150cm street delivery rider girl in high-budget Korean/Japanese subculture style (Zenless Zone Zero and Blue Archive 3D cel-shaded aesthetic). Petite energetic 5.5-head anime proportions, empty open hands held cleanly away from body at 40-degree A-pose. Spiky jet-black twintails with bright electric neon-yellow and hot-pink hair streaks, cute white band-aid on her cheek, glowing neon-orange anime eyes, cheeky shark-tooth grin. Wearing a massively oversized vivid neon-yellow and matte-black street racing bomber jacket with hazard stripes, techwear straps, white crop inner shirt, dark tactical cargo shorts with thigh pouch strap, asymmetrical knee socks, and chunky neon-yellow accented street sneakers (helmet and backpack omitted for clean rigging). Clean crisp cel-shaded 3D anime game model render, even bright diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no objects in hands, no text.
```

### 3. 과잉무장 조류공포증 여순경 (`npc_police.glb`)
```text
Full-body front-facing symmetrical A-pose 3D anime game character model of an over-equipped bird-phobic Korean rookie police girl in high-budget Korean/Japanese subculture style (Blue Archive Valkyrie and Zenless Zone Zero 3D cel-shaded aesthetic). 6-head anime proportions, 162cm tall, empty open hands held cleanly away from body at 40-degree A-pose. Neat icy-platinum silver-blue bob hair with sharp bangs, huge sparkling sapphire-blue eyes with a cute flustered nervous expression and tiny blush, wearing a slightly oversized dark navy Korean police peaked cap with gold emblem. Wearing a crisp tailored sky-teal Korean patrol uniform shirt with gold badge, dark navy necktie, shiny silver whistles on lanyards around her neck, fitted dark navy pleated uniform skirt, overloaded black tactical utility belt with pouches and a distinctive bright yellow-and-black striped caution tape roll hanging from her hip, sleek black thigh-high socks, and polished black lace-up patrol boots. Clean crisp cel-shaded 3D anime game model render, even bright diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no objects in hands, no text.
```

### 4. 구포구의 절대여제 · 구포구청장 (`npc_mayor.glb`)
```text
Full-body front-facing symmetrical A-pose 3D anime game character model of a regal, charismatic final-boss Korean District Mayor anime woman in high-budget Korean/Japanese subculture style (Honkai Star Rail and Blue Archive 3D cel-shaded aesthetic). Tall commanding 6.2-head anime proportions, 176cm tall, empty open hands held cleanly away from body at 40-degree A-pose. Flowing wavy deep crimson-burgundy long hair fading to warm gold tips with glossy highlights, sharp proud ruby-red anime eyes behind sleek gold-rimmed half-glasses with fine gold chain, confident haughty smirk. Wearing a crisp tailored white collared blouse with a bold scarlet ribbon cravat, a gleaming gold-trimmed diagonal ceremonial Mayor sash across her chest, a dramatic pure-white and royal-navy military-style admiral long coat with large gold braided epaulettes and bright crimson lining worn fitted neatly over her shoulders (arms cleanly through sleeves for clean rigging), sleek high-waisted navy pencil skirt with subtle side slit, sheer dark tights, and polished navy-and-gold heels. Clean crisp cel-shaded 3D anime game model render, even bright diffuse studio lighting, pure solid flat white #FFFFFF background, ZERO ground shadow, no objects in hands, no text.
```
