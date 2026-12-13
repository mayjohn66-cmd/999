# 1인칭 손가락 리그

`assets/models/first_person/right_clean.glb`는 팔1, `left_clean.glb`는 팔2에서 생성했다. 원본 손가락 사이를 분리하고 표면을 다시 구성한 뒤 피부와 소매의 색을 작은 팔레트로 통일했다. 각 파일에 메시와 텍스처, 스킨, 뼈 22개, 애니메이션 4개가 들어 있다.

## 관절 선택

`Forearm → Wrist` 아래에서 `Thumb`, `Index`, `Middle`, `Ring`, `Little` 중 하나를 고른다. 각 손가락의 `_1`은 손바닥에 가까운 관절, `_2`는 중간 관절, `_3`은 끝 관절이다. 엄지는 각각 CMC, MCP, IP에 대응한다. `_Tip`은 위치 확인용이며 변형 가중치가 없다.

## Godot에서 직접 움직이기

```gdscript
const Hand = preload("res://scripts/finger_rig.gd")
var right := Hand.new(1) # 왼손은 -1

func _ready() -> void:
    add_child(right.model)
    right.set_joint(Hand.Finger.INDEX, 2, -12.0)
    right.pose(Hand.Finger.THUMB, Vector3(4, 8, 6))
```

각도 단위는 도이며, 원본의 살짝 구부린 자세가 0이다. 로컬 X축 양의 각도는 굽힘, 음의 각도는 펴기다. `set_joint`의 마지막 선택 인수는 로컬 Z축 벌림 각도다. `reset()`은 손가락을 기준 자세로 복원한다. 기존 게임에서 마켓과 투척은 매 프레임 자세를 갱신하므로 직접 지정하는 값은 `hold_phone` 또는 `hold_food` 호출 뒤에 적용한다.

## 미리보기와 재생성

GLB의 AnimationPlayer에서 `FingerCheck`는 엄지부터 새끼까지 차례로 펴고, `Grip`, `Release`, `Tap`은 각각 쥐기, 펴기, 엄지 누르기를 시연한다. 애니메이션과 코드가 같은 뼈를 동시에 덮어쓰지 않도록 한쪽만 재생한다. 붙어 있던 손가락 사이를 분리한 저폴리 메시라 크게 꺾으면 관절 주름이 눈에 띌 수 있다.

- Blender 5.2에서 프로젝트 루트를 기준으로 `blender -b --factory-startup --python-exit-code 1 -P tools/rig_player_hands.py`를 실행하면 원본인 `right.glb`, `left.glb`에서 두 리깅 파일을 재생성한다. 리깅 파일을 직접 수정했다면 재생성 전에 따로 보관한다.
- `godot --headless --import` 후 `godot --headless -s tests/juice_fingers.gd`로 관절별 가중치, 손끝 이동, 다른 손가락의 독립성, 초기화 결과를 검사한다.
