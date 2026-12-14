# 구포구청 광장

`gupo_plaza.glb`는 청사, 난간, 바닥 및 배경을 담고 `gupo_props.glb`는 교체 전 기본 소품을 담습니다. 프로젝트 루트에서 `python tools/build_plaza.py`를 실행하면 이 두 파일만 다시 만듭니다. 소품 위치와 600개 착석 좌표는 `scripts/plaza_layout.gd`에 있습니다.

개별 모델은 이 폴더에 아래 이름으로 두고 Godot에서 임포트를 마친 뒤 씬을 다시 실행합니다. 게임에서는 파일이 있는 종류만 교체하며, 비어 있거나 메시가 없는 소품은 기본 모델로 표시합니다. 정면은 로컬 +Z, 위는 +Y입니다. 여러 메시의 변환을 합산해 바닥 중앙을 맞추고 높이에 맞게 균일 확대·축소합니다. 가로대와 등받이는 지정한 높이까지 올려야 새의 발이 닿습니다.

| 파일 | 높이(m) | 위치 |
|---|---:|---|
| `park_bench.glb` | 1.16 | 광장 양쪽 10개와 플레이어 벤치 1개 |
| `park_tree_round.glb` | 3.72 | 양쪽 화단 16그루 |
| `park_lamppost.glb` | 3.60 | 가로대 8곳 |
| `park_bush_cluster.glb` | 0.85 | 화단과 옥상 정원 |
| `park_emblem_crest.glb` | 1.72 | 현관 중앙, 본청 점령 시 금색 |
| `park_car_compact.glb` | 1.41 | 서쪽 주차장 3대 |
| `park_trash_bin.glb` | 1.03 | 벤치 옆 4개 |
| `park_statue_pigeon.glb` | 2.55 | 받침대를 포함한 광장 승리 보상 |

`tests/juice_plaza.tscn`은 실제 프로젝트 파일에 손대지 않고 임시 장면으로 교체 경로, 위치 보정, 점령과 초기화, 유일 동물 귀환을 확인합니다. `-- --capture` 인자로 실행하면 `user://`에 관찰용 화면도 기록합니다.
