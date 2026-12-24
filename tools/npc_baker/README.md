# 빵집 사장님 (`npc_baker`)

원화 시트와 노멀맵 4장을 보고 Three.js 코드로만 만든 3D 캐릭터입니다. 브라우저에서 돌려 보고, 단추 하나로 Godot용 `.glb`를 내보냅니다. 형태, 텍스처, 뼈대, 동작이 모두 `src/`의 코드에서 나옵니다.

> **공원 광장에 시험 배치되어 있습니다(`THREAD-031`).** 게임이 쓰는 파일은 `assets/models/npcs/npc_baker_toon.glb`이고, 세우는 코드는 `scripts/npc_standee.gd`입니다. 같은 폴더의 `npc_baker.glb`는 이 모델이 아니라 예전 파일이니 덮어쓰지 않게 조심해 주세요.

## 열기

- **바로 보기**: `npc_baker_preview.html`을 더블클릭합니다. 서버도 인터넷도 필요 없습니다.
- **코드를 고치면서 보기**: 이 폴더에서 아래 명령을 실행하고 <http://localhost:8000>을 엽니다. `index.html`은 `src/`의 모듈을 읽기 때문에 더블클릭으로는 열리지 않습니다.

```bash
python3 -m http.server 8000
```

## 화면

| 항목 | 하는 일 |
| :--- | :--- |
| 끌기 · 휠 · 두 손가락 | 돌려 보기, 확대 |
| 동작 | `Idle`(숨쉬기, 고개와 팔의 흔들림, 눈 깜빡임) · `Greet`(손을 흔들며 고개 인사) |
| 시점 | 정면 · 비스듬히 · 옆 · 뒤 · 얼굴 |
| 재질 | 툰(기본) · PBR(Godot에서 보이는 모습에 가깝습니다) · Unlit |
| 외곽선 · 옆머리 번 · 와이어프레임 · 뼈대 | 켜고 끄기. 번은 초상화에 있는 머리로, 켠 채로 내보내면 파일에도 들어갑니다 |
| 빛 방향 | 툰 그림자가 지는 쪽 |

## `npc_baker.glb` 내보내기

**Export npc_baker.glb**를 누르면 뼈대, 두 동작, 텍스처가 모두 든 파일 하나를 내려받습니다. 이 폴더의 `npc_baker.glb`는 기본 설정으로 내보낸 결과입니다.

| 설정 | 삼각형 | 크기 |
| :--- | ---: | ---: |
| 기본 (외곽선 포함) | 47,763 + 외곽선 41,993 | 5.8 MB |
| 옆머리 번 | 51,221 + 외곽선 45,451 | 6.1 MB |
| 외곽선 끄기 + Unlit 재질 | 47,763 | 2.9 MB |
| 옆머리 번 + 게임 툰 셰이더용 | 51,221 + 외곽선 45,451 | 4.2 MB |

미리보기의 툰 셰이더는 `.glb`에 담을 수 없습니다. 대신 주름과 턱 밑 그늘까지 텍스처에 그려 두었고, 외곽선은 뒤집힌 메쉬로 넣었습니다. 그래서 별도 셰이더 없이도 비슷하게 보입니다. 조명과 상관없이 원화 색 그대로 보이게 하려면 **Unlit 재질**로 내보냅니다.

**게임 툰 셰이더용**을 켜면 이 게임의 셰이더에 맞춘 `npc_baker_toon.glb`가 나옵니다. 다른 프로젝트에서는 쓰지 않습니다.

## Godot 4.7에서 쓰기

파일을 프로젝트에 끌어다 놓으면 됩니다. 임포트 설정은 바꿀 것이 없습니다.

```gdscript
var baker: Node3D = preload("res://npc_baker.glb").instantiate()
add_child(baker)

var anim: AnimationPlayer = baker.get_node("AnimationPlayer")
anim.play("Idle")        # 8초, 저절로 반복됩니다
anim.play("Greet", 0.2)  # 3초, 한 번
anim.queue("Idle")       # 인사가 끝나면 다시 쉬는 동작
```

- **방향**: 앞이 +Z입니다. 누군가를 바라보게 할 때는 `baker.look_at(대상, Vector3.UP, true)`로 씁니다.
- **외곽선**: `Baker_Line` 메쉬입니다. 멀리 있을 때 `visible = false`로 끄면 삼각형이 절반 가까이 줄어듭니다.
- **표정**: `Baker_Head`의 `blend_shapes/Smile`과 `blend_shapes/Blink`(0~1)입니다. 두 동작이 이 값을 함께 움직이므로, 직접 바꾸려면 동작을 멈추거나 그 트랙을 빼야 합니다.
- **뼈 이름**: 몸의 19개는 Godot의 `SkeletonProfileHumanoid`와 같아서 다른 휴머노이드 동작을 리타기팅하기 쉽습니다.

## 게임에 있는 모델 바꾸기

`src/`를 고친 뒤 **옆머리 번**과 **게임 툰 셰이더용**을 켜고 내보낸 `npc_baker_toon.glb`를 `assets/models/npcs/`에 덮어씁니다. 번은 대화창 초상화의 머리와 맞추려고 켭니다.

이 파일은 게임의 셰이더 두 개와 짝입니다. 다른 재질로 보면 외곽선이 보이지 않습니다. 텍스처는 1024² 색 한 장이고 노멀맵은 없습니다.

| 셰이더 | 맡는 일 | 정점에 담긴 값 |
| :--- | :--- | :--- |
| `scripts/npc_toon.gdshader` | 겉면의 두 단계 그늘 | `COLOR` 그늘에서 곱할 색 · `UV2.x` 그늘이 지기 쉬운 정도 |
| `scripts/npc_toon_line.gdshader` | 외곽선. 멀리서도 끊기지 않게 굵기를 화면 픽셀로 잡습니다 | `Baker_Line`의 `NORMAL` 부푸는 방향 · `UV` 선 색 칸 · `UV2.x` 굵기 배율 |

## 규격

| | |
| :--- | :--- |
| 키 | 1.62 m (삐친 머리 끝까지 1.67 m), 발바닥이 Y = 0, 앞이 +Z |
| 메쉬 | `Baker_Head` 8,816 · `Baker_Hair` 11,659 · `Baker_Body` 27,288 삼각형, 외곽선 `Baker_Line` |
| 텍스처 | 2048² 한 장에 전체 색, 같은 배치의 노멀맵 한 장 |
| 뼈 30개 | 몸 19 (`Hips` `Spine` `Chest` `Neck` `Head`, 좌우 `Shoulder` `UpperArm` `LowerArm` `Hand` `UpperLeg` `LowerLeg` `Foot`) + 머리 6 (`Hair_*`) + 치마 4 (`Skirt_*`) + 리본 1 (`ApronBow`) |
| 동작 | `Idle` 8초 반복 · `Greet` 3초 |

원화 시트의 정면 그림은 앞치마 리본이 양옆으로 삐져나오지만, 뒷면 그림은 리본이 작아서 앞에서 보일 수 없습니다. 이 모델은 뒷면과 옆면 그림을 따랐습니다.

## 고치기

| 파일 | 내용 |
| :--- | :--- |
| `src/parts/face.js` | 얼굴 입체. 눈썹뼈, 눈두덩, 코, 볼, 입술, 턱을 mm 단위 식으로 따로 얹습니다. 눈꺼풀과 홍채의 높이는 여기 있는 `EYE` 표입니다 |
| `src/parts/skull.js` | 얼굴 살갗의 면. 눈과 입을 고리로 감싸고 턱선에 면의 모서리를 맞춥니다 |
| `src/parts/head.js` · `src/parts/ear.js` | 눈알, 눈꺼풀, 속눈썹 · 귀 |
| `src/parts/scalp.js` | 머리카락이 기대는 머리 모양. 얼굴과 따로 두었으니, 여기를 고치면 머리카락이 움직입니다 |
| `src/parts/`의 나머지 | 머리카락, 몸, 앞치마, 치마, 팔, 신발의 형태 |
| `src/paint_*.js` | 얼굴, 귀, 피부, 머리카락, 옷, 소품의 그림 |
| `src/atlas.js` · `src/textures.js` | 텍스처 배치, 색과 노멀맵 만들기 |
| `src/rig.js` · `src/anim.js` | 뼈대와 정점 무게, `Idle`과 `Greet` |
| `src/materials.js` | 툰 셰이더와 외곽선 (빛 단계, 경계 폭, 선 굵기) |
| `src/export.js` | `.glb` 내보내기 |
| `src/main.js` · `src/stage.js` · `src/style.css` | 미리보기 앱 |

`src/`를 고친 뒤에는 한 파일짜리 미리보기를 다시 묶습니다. Node.js가 필요하고, 처음 한 번은 esbuild를 내려받습니다.

```bash
node bundle.mjs
```

`vendor/`는 three.js r188입니다(MIT, `vendor/LICENSE`). 이 폴더에는 `.gdignore`가 있어 Godot이 읽지 않습니다.
