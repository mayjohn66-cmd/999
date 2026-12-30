# 구포구청 광장

`gupo_plaza.glb`는 청사, 양쪽 상가, 무대, 역 출구, 난간, 바닥 및 배경을 담고 `gupo_props.glb`는 교체 전 기본 소품을 담습니다. 프로젝트 루트에서 `python3 tools/build_plaza.py`를 실행하면 이 두 파일과 마을버스(`plaza_bus.glb`)만 다시 만듭니다. 소품 위치와 600개 착석 좌표는 `scripts/plaza_layout.gd`에 있습니다.

개별 모델은 이 폴더에 아래 이름으로 두고 Godot에서 임포트를 마친 뒤 씬을 다시 실행합니다. 게임에서는 파일이 있는 종류만 교체하며, 비어 있거나 메시가 없는 소품은 기본 모델로 표시합니다. 정면은 로컬 +Z, 위는 +Y입니다. 바닥 한가운데를 맞추고 아래 표의 높이에 맞게 고르게 키우거나 줄이므로, 어디에 어떤 크기로 만들어 두었어도 됩니다. 가로대와 등받이는 지정한 높이까지 올려야 새의 발이 닿습니다.

| 파일 | 높이(m) | 위치 |
|---|---:|---|
| `park_bench.glb` | 1.16 | 광장 양쪽 10개 |
| `park_tree_round.glb` | 3.72 | 화단과 가로수 67그루 |
| `park_lamppost.glb` | 3.60 | 광장과 길가 20개. 가로대에 비둘기가 앉는다 |
| `park_bush_cluster.glb` | 0.85 | 화단과 옥상 정원 59개 |
| `park_emblem_crest.glb` | 1.72 | 현관 중앙. 500만 마리부터는 비둘기 휘장이 그 위를 덮는다 |
| `park_car_compact.glb` | 1.41 | 서쪽 주차장의 차 4대와 둘레 길을 도는 차 |
| `park_vending.glb` | 1.853 | 동쪽 데크 옆 자판기. 오른쪽 아래가 동전 반환구 |
| `park_trash_bin.glb` | 0.948 | 벤치 옆 분리수거함 4개 |
| `park_mailbox.glb` | 1.349 | 큰길 쪽 입구의 왼쪽 |
| `park_nopigeon_sign.glb` | 1.452 | "비둘기 맛집" 입간판 옆. 꼭대기에 비둘기가 앉는다 |
| `park_fountain.glb` | 2.20 | 구청 앞의 분수대. 떨어지는 물은 `scripts/plaza_fountain.gd`가 그린다 |
| `park_bus_stop.glb` | 2.612 | 큰길 쪽 입구의 오른쪽 버스정류장. 의자가 광장을 본다 |
| `park_bus_sign.glb` | 2.42 | 정류장 옆 버스 표지판 |

## 부품으로 나뉜 모델

광장에 놓인 물건 열셋과 마을버스, 자동 살포기 넷(`assets/models/gear/prop_auto_*.glb`)은 이름 붙은 부품으로 나뉘어 있습니다. 블렌더에서 파일을 열면 부품마다 물체가 하나씩 보이고, 색마다 재질이 따로입니다. 부품을 떼어 펼친 그림은 `docs/captures/juice_model_parts_1_2026-12-30.webp`부터 `_3_`까지 세 장입니다.

### 고치거나 갈아 끼우기

1. 블렌더에서 **File > Import > glTF 2.0**으로 파일을 엽니다.
2. 부품을 고칩니다. 색은 재질의 Base Color만 바꾸면 됩니다. 다른 모양으로 바꾸려면 부품을 지우고 새 물체를 그 자리에 둡니다.
3. **File > Export > glTF 2.0**을 눌러 형식을 `glTF Binary (.glb)`로 두고, 같은 이름으로 덮어씁니다. 나머지는 처음 값 그대로 둡니다.
4. Godot을 켜면 새 파일을 읽어 들입니다. 게임을 실행하면 바뀌어 있습니다.

- 문과 뚜껑은 경첩에, 바퀴는 가운데에 물체의 원점(Origin)이 있습니다. 그대로 돌리면 열리고 구릅니다.
- 자물쇠처럼 딸린 부품은 앞문을 옮기면 함께 따라옵니다.
- 새 부품의 이름은 자유입니다. 자동 살포기에서 **움직이는 부품만 이름을 지켜야** 합니다: `Move`(도는 부분, 투석기는 팔), `Drawer`(배급기 서랍), `MuzzleLeft`와 `MuzzleRight`(포탑의 포구). 원점이 도는 축이 됩니다.
- 자동 살포기는 키를 맞춰 주지 않으므로 크기와 자리를 원래대로 두고, 앞은 -Z(블렌더에서 +Y)를 보게 합니다.
- 게임이 읽는 것은 재질의 색과 투명도, 색 그림(Base Color에 이은 이미지)입니다. 반사와 거칠기, 발광은 읽지 않습니다.
- 투명도가 1보다 작은 재질은 유리로, 이름이 `water`로 시작하면 분수대의 물낯으로 그립니다.
- `_sticker`가 붙은 재질은 빛을 받지 않는 그림입니다.
- 색이 다른 면 두 장을 똑같은 자리에 겹쳐 두면 게임에서 자글거립니다. 그림이나 띠를 얹을 때는 1mm쯤 띄웁니다.
- 벤치, 나무, 덤불, 가로등, 구청 문장, 승용차, 마을버스는 그늘까지 점의 색(Color Attribute)으로 칠해 둔 재질 `paint` 하나를 씁니다. 부품 하나의 색을 바꾸려면 그 부품에 새 재질을 주면 되고, 그늘은 게임이 넣습니다. 칠해 둔 얼룩을 살리면서 고치려면 Vertex Paint로 점의 색을 칠합니다.
- 도구(`tools/*.py`)를 다시 돌리면 손으로 고친 파일을 덮어씁니다. 고친 뒤에는 돌리지 마세요.

### 부품 이름

| 파일 | 부품 |
|---|---|
| `park_vending` 자판기 | `Case` 몸통, `Feet` 발, `Trim` 크림색 띠, `Grille` 아래 줄무늬, `Showcase` 진열장 속, `ShowFrame` 진열장 테, `Shelf1`~`3` 선반(딸린 `Can01`~`21` 음료 캔), `Poster` 광고판, `Panel` 조작판, `Lever` 반환 레버, `Outlet` 꺼내는 곳, `Flap` 꺼내는 곳 덮개, `CoinReturn` 동전 반환구, `Coin` 동전 |
| `park_trash_bin` 분리수거함 | `BinGreen`·`BinNavy` 통, `DoorGreen`·`DoorNavy` 앞문, `LidGreen`·`LidNavy` 뚜껑, `Rim` 위쪽 테, `Feet` 발 |
| `park_mailbox` 우체통 | `Case` 몸통, `Roof` 지붕, `Door` 앞문(딸린 `Letter` 편지 그림, `Lock` 자물쇠), `SlotLeft`·`SlotRight` 넣는 구멍, `Leg` 다리, `Base` 바닥판 |
| `park_nopigeon_sign` 먹이 금지 표지판 | `Board` 표지판(딸린 `Pigeon` 비둘기 그림, `Ban` 금지 표시), `Clamps` 기둥에 묶은 띠, `Pole` 기둥, `Foot` 받침돌 |
| `park_fountain` 분수대 | `Curb` 밑돌, `Wall` 벽, `Coping` 갓돌, `Floor` 바닥, `Pillar` 아래 기둥, `BowlMid` 가운데 접시, `Stem` 윗기둥, `BowlTop` 위 접시, `Finial` 꼭지, `Pool1`~`3` 물낯 |
| `park_bus_stop` 버스정류장 | `Roof` 지붕, `Light1`~`2` 천장의 등, `Post1`~`4` 기둥, `RailsLeft`·`RailsRight`·`RailsBack` 가로대, `GlassLeft`·`GlassRight`·`GlassBack1`~`3` 유리, `RouteMap` 노선도 판, `Seat` 나무 의자, `SeatLeg1`~`2` 의자 다리, `Arrivals` 도착 안내판 |
| `park_bus_sign` 버스 표지판 | `BusPlate` 버스 그림판, `NamePlate` 정류장 이름판, `Timetable` 노선표, `Pole` 기둥, `Foot` 받침돌 |
| `park_bench` 벤치 | `Seat1`~`4` 앉는 널, `Back1`~`4` 등받이 널, `Spine` 가운데 받침, `SideLeft`·`SideRight` 무쇠 다리와 팔걸이 |
| `park_tree_round` 나무 | `Trunk` 줄기, `Root1`~`5` 뿌리, `Branch1`~`4` 가지, `Leaf1`~`9` 잎 덩어리 |
| `park_bush_cluster` 덤불 | `Leaf1`~`5` 잎 덩어리(저마다 딸린 `Flowers1`~`5` 꽃) |
| `park_lamppost` 가로등 | `Base` 받침, `Column` 아래 기둥, `Pole` 긴 기둥, `Collar1`~`3` 고리, `Arm` 가로대, `Holder` 등 받침, `Globe` 등, `Ribs` 등을 두른 살, `Cap` 지붕 |
| `park_emblem_crest` 구청 문장 | `Plate` 둥근 판, `Ray1`~`9` 햇살, `Sun` 가운데 해, `OuterFeathers…`·`InnerFeathers…`·`LongFeather…` 양쪽의 깃 |
| `park_car_compact` 승용차 | `Belt` 차체 허리, `Doors` 문, `Cabin` 지붕과 기둥, `Underbody` 바닥, `Wheel1`~`4` 바퀴, `Arch1`~`4` 바퀴 덮개, `BumperFront`·`BumperRear` 범퍼, `Windshield`·`RearWindow`·`WindowsLeft`·`WindowsRight` 유리, 양쪽의 `Mirror…` 거울, `Headlight…` 앞등, `Vent…` 바람구멍, `Taillight…` 뒷등, `Grille` 그릴, `PlateFront`·`PlateRear` 번호판, `Antenna` 안테나 |
| `plaza_bus` 마을버스 | `Shell` 차체, `Door` 문, `WindowLeft1`~`4`·`WindowRight1`~`5` 창문, `Windshield`·`RearWindow` 유리, `RouteSign` 행선판, 바퀴 넷 `WheelFront…`·`WheelRear…`, 바퀴 덮개 `ArchFront…`·`ArchRear…`, 양쪽의 `Mirror…`·`Headlight…`·`Taillight…`, `Grille` 그릴, `BumperFront`·`BumperRear` 범퍼, `Plate` 번호판, `Cooler` 지붕의 에어컨 |
| `prop_auto_sprinkler` 스프링클러 | `Leg1`~`4` 다리, `Socket` 가운데 기둥, **`Move`** 도는 부분(딸린 `Head` 머리, `Nozzle1`~`4` 분사구, `Jar` 빵가루 병, `JarLid` 병뚜껑) |
| `prop_auto_catapult` 투석기 | 양쪽의 `Rail…` 긴 받침, `Post…` 기둥, `Braces…` 버팀목, `Wheel…` 바퀴, `Beam1`~`3` 아래 가로대, `Stop` 팔이 부딪히는 가로대, `Axle` 축, `Rope` 밧줄 다발, **`Move`** 넘어가는 부분(딸린 `Arm` 팔, `ArmRope` 팔의 밧줄, `Cup` 바가지) |
| `prop_auto_kiosk` 무인 배급기 | `Cabinet` 몸통, `Frame` 노란 틀, `Awning` 차양, `Plinth` 받침, `Window` 진열창, `WindowBread1`~`8` 빵, `Sign` 식빵 간판, `SideArtLeft`·`SideArtRight` 옆면의 식빵 그림, `Button1`~`2` 단추, `CoinSlot` 돈 넣는 곳, `BackDoor` 뒷문, `DrawerBay` 서랍 자리, **`Drawer`** 서랍(딸린 `DrawerBread1`~`3` 빵) |
| `prop_auto_turret` 회전 포탑 | `Base` 받침, `Turntable` 받침 위의 판, **`Move`** 도는 부분(딸린 `Neck` 목, `Yoke` 떠받치는 받침, `Hull` 몸통, `Sight` 조준대, `BarrelLeft`·`BarrelRight` 포신, **`MuzzleLeft`**·**`MuzzleRight`** 포구, `TankLeft`·`TankRight` 공기통, `Crate` 빵 상자와 `Bread1`~`6` 빵, `Siren` 경광등) |

이름의 `Left`는 -X 쪽, `Right`는 +X 쪽입니다. 블렌더에서도 X축은 같습니다.

### 게임이 읽는 방식

부품을 하나씩 그리면 물건 하나를 수십 번에 나눠 그리게 됩니다. 그래서 `scripts/low_poly.gd`가 불러올 때 함께 움직이는 부품끼리 한 덩어리로 묶고, 재질의 색을 점에 옮겨 적습니다. 면이 해를 보는 만큼 밝기를 주는 일도, 광장 소품과 마을버스가 멀리 있을 때 적은 면으로 그릴 모양을 만드는 일도 여기서 합니다. 광장 소품은 `scripts/park_props.gd`, 마을버스는 `scripts/plaza_street.gd`, 자동 살포기는 `scripts/gear_models.gd`가 이것을 씁니다. `bash tests/run_v5.sh assets`가 부품이 빠짐없이 묶이는지, 갈아 끼운 부품을 그대로 읽는지 확인합니다.

## 만드는 도구

- `python3 tools/build_props.py [이름]`: 자판기부터 버스 표지판까지 일곱. 생김새는 기획에서 온 모델(`docs/models/props/prop_*.glb`)을 따랐습니다. 그 파일이 바뀌면 `tests/v5_assets.gd`가 알려 주므로, 새 생김새를 보고 도구를 고쳐 다시 돌립니다 (`tools/facet_seen.json`에 본 파일의 도장이 남습니다).
- `python3 tools/build_gear.py [이름]`: 자동 살포기 넷.
- `python3 tools/park_detail.py [이름]`: 벤치, 나무, 덤불, 가로등, 구청 문장, 승용차.
- `python3 tools/build_plaza.py`: 광장과 마을버스.

모두 `tools/facet.py`의 붓을 씁니다. 부품은 `part`, 상자는 `block`, 통은 `turned`, 막대는 `beam`과 `rod`, 구멍 난 벽은 `wall`과 `pocket`입니다. 높이와 자리는 `scripts/plaza_layout.gd`에 적습니다.

머리 위의 구름은 `python3 tools/build_clouds.py`가 빚은 조각(`sky_clouds.glb`)입니다. `scripts/plaza_sky.gd`가 여러 장을 이어 깔고 `scripts/clouds.gdshader`가 하늘에 펼칩니다. 날씨는 구름이 하늘을 덮은 정도(`cover`) 하나로 바뀝니다.
