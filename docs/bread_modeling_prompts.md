# 🥖 《구구단》 빵 12종 3D 모델링 규격 & 신규 9종 ComfyUI/Image-to-3D 프롬프트 팩 (v1.0)

> **공식 라인업 원화**: [docs/references/bread_12_lineup.jpg](references/bread_12_lineup.jpg)
> **연관 문서**: [modeling_art_bible.md](modeling_art_bible.md) (v2.7 §3) · [animation_storyboard.md](animation_storyboard.md) (v1.5)
> **타겟 폴더**: `assets/models/baits/` (기존 3종: `bread_white.glb` · `bread_salt.glb` · `bread_baguette.glb` 유지 + **신규 9종 추가!**)

---

## 1. 🧱 3D 공통 제작 규격 & 최소 공수 `2·3등분` 메쉬 파이프라인

### 공통 Godot `.glb` 스펙
- **스타일**: 로우폴리 카툰 3D / PBR 클레이 베이커리 *(실사 포토 노이즈 금지 · 따뜻하고 먹음직스러운 파스텔-베이커리 색감)*
- **폴리곤 예산**: 통빵 `800 ~ 1,500 tris` (`ModelPhoto` 썸네일 & 1인칭 손바닥 클로즈업 겸용)
- **실제 크기 (1인칭 손바닥 기준 정규화)**:
  - **`1칸` (4종)**: 가로/길이 약 **`0.11 ~ 0.14 m`**
  - **`2칸` (4종)**: 가로/길이 약 **`0.16 ~ 0.21 m`**
  - **`3칸` (4종)**: 가로/길이 약 **`0.24 ~ 0.34 m`**
- **원점(Origin)**: 오브젝트 정중앙 (`(0, 0, 0)`), 정면 `-Z`

### 💡 최소 공수 `2·3등분` 분할 메쉬 제작법 *(AI로 조각까지 따로 뽑지 마세요!)*
> AI로 통빵과 반쪽을 따로 생성하면 색감·비율이 어긋납니다. **신규 9종은 '통빵 1개씩'만 생성**하고, 2·3칸 분할 메쉬는 Blender에서 칼질 1~2번으로 1분 컷 처리합니다!

1. **`1칸` 빵 4종** (`bread_white`, `bread_morning`, `bread_croissant`, `bread_garlic`):
   - **통빵 `.glb` 1개만 필요!** *(1클릭에 오른손으로 빠르게 쥐어뜯어 소진 → 별도 분할 메쉬 불필요)*
2. **`2칸` 빵 4종** (`bread_salt`, `bread_soboro`, `bread_redbean`, `bread_twist`):
   - Blender에서 통빵 `.glb` 가운데를 **Bisect(1회 절단)** → 단면 `Fill` + 속살 컬러(크림색 `#FFF5D6`, **단팥빵만 진한 팥앙금 `#4A1E24`!**) 지정 → **`<id>_half.glb`** 1개 추가 저장!
   - 인게임 `split_2` 상태 = `<id>_half.glb` 2개를 양손에 들고 1클릭 후 1개만 왼손 유지!
3. **`3칸` 빵 4종** (`bread_baguette`, `bread_castella`, `bread_pizza`, `bread_loaf`):
   - Blender에서 통빵을 **3등분(Bisect 2회)** → **`<id>_third.glb`** *(1토막)* + **`<id>_twothird.glb`** *(2토막 남음)* 저장!
   - 특히 **`bread_loaf` (대왕 통식빵)**는 **3봉우리 골짜기 경계**를 따라 2번 자르면 봉우리 1개씩 딱 떨어지는 완벽한 3등분!
4. **공중 투척 부스러기 (`crumb`)**: 별도 모델링 불필요 — 공통 저폴리 크럼 메쉬에 아래 빵별 대표 크럼 컬러 1개만 매핑!

| # | 파일명 (`assets/models/baits/`) | 빵 이름 | 칸수 | 상태 | 분할 메쉬 | 크럼 파티클 대표색 |
| :-: | :--- | :--- | :-: | :---: | :--- | :---: |
| 1 | `bread_white.glb` | 식빵 | 1칸 | ✅ 기존 | 통빵만 | `#FFF4D2` |
| 2 | **`bread_morning.glb`** | **모닝빵** | 1칸 | 🆕 신규 | 통빵만 | `#FFE7A8` |
| 3 | **`bread_croissant.glb`** | **크루아상** | 1칸 | 🆕 신규 | 통빵만 | `#F2B45C` |
| 4 | **`bread_garlic.glb`** | **마늘빵 (러스크)** | 1칸 | 🆕 신규 | 통빵만 | `#F5D26E` + 초록 파슬리 |
| 5 | `bread_salt.glb` | 소금빵 | 2칸 | ✅ 기존 | `+ _half.glb` | `#F7E3B5` + 하얀 소금 |
| 6 | **`bread_soboro.glb`** | **소보로빵** | 2칸 | 🆕 신규 | `+ _half.glb` | `#C7813A` (소보로 크럼블) |
| 7 | **`bread_redbean.glb`** | **단팥빵** | 2칸 | 🆕 신규 | `+ _half.glb` *(팥 단면!)* | `#FFF1CC` + `#4A1E24` |
| 8 | **`bread_twist.glb`** | **설탕 꽈배기** | 2칸 | 🆕 신규 | `+ _half.glb` | `#FFFFFF` (설탕가루!) |
| 9 | `bread_baguette.glb` | 긴 바게트 | 3칸 | ✅ 기존 | `+ _third / _twothird` | `#E8B872` |
| 10 | **`bread_castella.glb`** | **통 카스테라** | 3칸 | 🆕 신규 | `+ _third / _twothird` | `#FFE066` (샛노란 스펀지) |
| 11 | **`bread_pizza.glb`** | **대형 피자빵** | 3칸 | 🆕 신규 | `+ _third / _twothird` | `#E85D4A` + `#FFD43B` |
| 12 | **`bread_loaf.glb`** | **대왕 통식빵** | 3칸 | 🆕 신규 | `+ _third / _twothird` *(3봉우리!)* | `#FFF4D2` + 황금가루 |

---

## 2. 🎨 신규 빵 9종 ComfyUI / Image-to-3D 원화 생성 프롬프트

> **공통 네거티브 프롬프트 (전 9종 공통 복붙)**:
> ```text
> plate, tray, napkin, hands, table, crumbs on floor, drop shadow, dark background, gradient background, text, watermark, logo, photorealistic noise, multiple objects, cut pieces, blurry, low quality
> ```
> **권장 설정**: `1:1 정사각 (1024×1024)` · 순백 배경(`#FFFFFF`) 단일 오브젝트 · **Hunyuan3D / Tripo / Trellis** 입력 최적화 (그림자·접시·손·배경 소품 전부 배제!)

### [1칸 · 신규 3종]

#### 2. 모닝빵 (`bread_morning.glb`)
```text
Single 3D game asset icon of a cute plump Korean bakery morning butter dinner roll bun, smooth glossy golden-brown round top and soft pale cream belly, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, warm appetizing bakery colors, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

#### 3. 크루아상 (`bread_croissant.glb`) — *※ 5번 소금빵과 구분되도록 강한 C자 초승달 강조!*
```text
Single 3D game asset icon of a classic French crescent croissant with a strongly curved C-shape silhouette and clearly sculpted flaky layered golden-brown pastry ridges, pointed curved tips, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, warm rich golden-amber colors, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

#### 4. 마늘빵 러스크 (`bread_garlic.glb`)
```text
Single 3D game asset icon of one thick diagonal baguette garlic bread rusk slice, toasted golden-brown crust rim, topped with bright yellow-gold garlic butter spread and chunky vivid green chopped parsley flecks, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, crisp appetizing colors, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

---

### [2칸 · 신규 3종]

#### 6. 소보로빵 (`bread_soboro.glb`)
```text
Single 3D game asset icon of a plump round Korean soboro streusel bread bun, top fully covered in bold chunky sculpted cracked golden-brown peanut-cookie crumble pieces like a turtle-shell pattern, soft pale tan bottom rim, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, warm golden-brown tones, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

#### 7. 단팥빵 (`bread_redbean.glb`) — *※ 도넛 구멍 금지! 얕게 눌린 배꼽 + 검은 깨!*
```text
Single 3D game asset icon of a plump slightly flattened round Korean sweet red bean bun (anpan), smooth glossy warm chestnut-brown crust, NO center hole, only a very shallow gently pressed dimple in the center sprinkled with distinct black sesame seeds, soft pale golden side rim, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

#### 8. 설탕 꽈배기 (`bread_twist.glb`)
```text
Single 3D game asset icon of a Korean golden-fried braided twisted donut (kkwabaegi), three thick plump intertwined dough twists in an elongated diagonal shape, warmly browned dough dusted with bright white sparkling sugar crystals along the top ridges, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

---

### [3칸 · 신규 3종]

#### 10. 통 카스테라 (`bread_castella.glb`)
```text
Single 3D game asset icon of a large rectangular brick-shaped whole Korean castella sponge cake loaf, smooth rich dark caramel-brown flat top crust, super vibrant fluffy bright butter-yellow sponge cake sides, crisp stylized slightly beveled rectangular edges, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

#### 11. 대형 피자빵 (`bread_pizza.glb`)
```text
Single 3D game asset icon of a large oval Korean neighborhood bakery pizza bread, plump golden-brown braided dough rim cradling chunky sculpted toppings: vivid red tomato sauce base, cute thick pink ham sausage rounds, bright yellow sweet corn kernels, vivid green bell pepper rings, and smooth melted creamy-yellow cheese drizzle, chunky stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```

#### 12. 대왕 통식빵 (`bread_loaf.glb`) — *※ 3등분용 3봉우리 산형 통식빵!*
```text
Single 3D game asset icon of a massive whole uncut Korean bakery pullman mountain bread loaf with THREE distinct plump rounded mountain domes side-by-side along the top, rich glossy golden-brown baked crust on top and warm tan sides, grand chunky boxy proportions, stylized low-poly cartoon 3D PBR clay style like Animal Crossing and Overcooked, clean closed watertight geometry, centered 3/4 isometric studio view, isolated on pure solid white #FFFFFF background, even soft studio lighting, no shadow, no plate, no text.
```
