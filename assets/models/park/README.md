# 구포구청 광장

`gupo_plaza.glb`는 청사, 양쪽 상가, 무대, 역 출구, 난간, 바닥 및 배경을 담고 `gupo_props.glb`는 교체 전 기본 소품을 담습니다. 프로젝트 루트에서 `python tools/build_plaza.py`를 실행하면 이 두 파일만 다시 만듭니다. 소품 위치와 600개 착석 좌표는 `scripts/plaza_layout.gd`에 있습니다.

개별 모델은 이 폴더에 아래 이름으로 두고 Godot에서 임포트를 마친 뒤 씬을 다시 실행합니다. 게임에서는 파일이 있는 종류만 교체하며, 비어 있거나 메시가 없는 소품은 기본 모델로 표시합니다. 정면은 로컬 +Z, 위는 +Y입니다. 여러 메시의 변환을 합산해 바닥 중앙을 맞추고 높이에 맞게 균일 확대·축소합니다. 가로대와 등받이는 지정한 높이까지 올려야 새의 발이 닿습니다.

| 파일 | 높이(m) | 위치 |
|---|---:|---|
| `park_bench.glb` | 1.16 | 광장 양쪽 10개와 플레이어 벤치 1개 |
| `park_tree_round.glb` | 3.72 | 양쪽 화단 16그루 |
| `park_lamppost.glb` | 3.60 | 가로대 8곳 |
| `park_bush_cluster.glb` | 0.85 | 화단과 옥상 정원 |
| `park_emblem_crest.glb` | 1.72 | 현관 중앙, 본청 점령 시 금색 |
| `park_car_compact.glb` | 1.41 | 서쪽 주차장 3대 |
| `park_statue_pigeon.glb` | 2.55 | 받침대를 포함한 광장 승리 보상 |
| `park_vending.glb` | 1.853 | 동쪽 데크 옆 자판기. 오른쪽 아래가 동전 반환구 |
| `park_trash_bin.glb` | 0.948 | 벤치 옆 분리수거함 4개 |
| `park_mailbox.glb` | 1.349 | 큰길 쪽 입구의 왼쪽 |
| `park_nopigeon_sign.glb` | 1.452 | "비둘기 맛집" 입간판 옆. 꼭대기에 비둘기가 앉는다 |
| `park_fountain.glb` | 2.20 | 동상과 마주 보는 분수대. 떨어지는 물은 `scripts/plaza_fountain.gd`가 그린다 |
| `park_bus_stop.glb` | 2.612 | 큰길 쪽 입구의 오른쪽 버스정류장. 의자가 광장을 본다 |
| `park_bus_sign.glb` | 2.42 | 정류장 옆 버스 표지판 (`python3 tools/build_bus_sign.py`) |

`tests/juice_plaza.tscn`은 실제 프로젝트 파일에 손대지 않고 임시 장면으로 교체 경로, 위치 보정, 점령과 초기화, 유일 동물 귀환을 확인합니다. `-- --capture` 인자로 실행하면 `user://`에 관찰용 화면도 기록합니다.

## 현재 광장에 사용한 원본

`공원의자`, `나무`, `가로등`, `덤불`, `심볼`, `차량`, `동상` GLB를 위 표 순서로 변환했습니다. 원본은 게임 실행에 필요하지 않습니다. 이 7개 원본에서만 다시 만들려면 NumPy가 설치된 Python 환경에서 `python tools/prepare_park.py "원본 폴더"`를 실행합니다. 같은 이름으로 교체한 모델도 덮어쓰므로 원본 7종을 다시 만들 때만 사용하세요.

자판기부터 버스정류장까지 여섯은 `docs/models/props/prop_*.glb`를 `python3 tools/pack_props.py`로 싼 것입니다 (`packed.json`에 받은 파일의 도장이 남습니다). 돌아가고 기운 모델을 바로 세우고, 색 그림만 1024로 줄여 담고, 번진 얼룩을 지웁니다. 정류장의 유리(`Glass`)와 분수대의 물낯(`Pool`)은 이름이 붙은 다른 메시라서 `scripts/park_props.gd`가 비치는 재질을 입힙니다. `.import`는 `assets/models/gear/gear_import.gd`로 그림을 압축합니다. 새 소품이 오면 `tools/pack_props.py`의 `PROPS`에 한 줄, `scripts/plaza_layout.gd`에 높이와 자리를 더합니다.

- 모델별 바닥 기울기와 정면을 보정하고 기본 색상 텍스처는 원본 PNG 그대로 유지합니다.
- 가로등의 뾰족한 하부와 깨진 유리면을 교체하고 상단에 새가 앉을 가로대를 붙였습니다. 심볼의 빈 원 안에는 날개와 해 문양을 넣었습니다.
- 낮과 저녁 색 보정은 `GupoPaint` 재질에 적용됩니다. 일반 교체 모델은 원래 재질을 사용합니다.
- 개발 빌드에서 F1~F5로 다섯 단계 군집, F6으로 시위 출격, F7로 실제 군단 표시를 확인합니다. 게임 메뉴의 밀도 설정으로 표시 수를 50%, 75%, 100%로 조절합니다.
