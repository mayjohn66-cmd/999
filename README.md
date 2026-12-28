<p align="center"><img src="assets/ui/ui_title_logo.png" width="440" alt="Billigeon"></p>

# Billigeon (빌리전)

구포구청 앞 광장을 걸어 다니며 빵을 뿌려 **비둘기 10억 마리**를 모으는 1인칭 힐링 게임입니다.
날짜도, 마감도, 게임오버도 없습니다. 10억 마리까지는 2~3시간쯤 걸립니다.

![휘파람을 불자 구청 뒤로 무지개가 뜨고 비둘기가 모여든 광장](docs/captures/readme_plaza_2026-12-28.webp)

## 이렇게 놉니다

1. 먹이를 뿌리면 비둘기가 몰려와 먹고, 동전을 떨어뜨립니다.
2. 동전은 가까이 가면 저절로 주워집니다.
3. 모은 돈으로 스마트폰의 `구구마켓`에서 더 좋은 먹이와 도구를 삽니다.
4. 비둘기가 늘수록 새로운 비둘기와 동물이 찾아오고, 흐리던 하늘이 맑아집니다.
5. 10억 마리가 모이면 엔딩이 나옵니다. 그 뒤로도 이어서 놀 수 있습니다.

## 조작

| 누르는 것 | 하는 일 |
| :--- | :--- |
| `W` `A` `S` `D` | 걷기. `Shift`를 함께 누르면 달리기 |
| 마우스 | 둘러보기 |
| 왼쪽 클릭 | 먹이 뿌리기. 누르고 있으면 계속 뿌립니다 |
| 왼쪽 클릭 (가까이에서 보면서) | 벤치나 쓰레기통 뒤지기, 동물 쓰다듬기 |
| 오른쪽 클릭 | 휘파람. 5초 동안 비둘기와 동전이 1.5배가 됩니다. 15초마다 불 수 있습니다 |
| 마우스 휠, 숫자 키 | 먹이 고르기 |
| `Tab` | 구구마켓 열고 닫기 |
| `Esc` | 메뉴 |

## 들어 있는 것

- **비둘기 8종**: 길비둘기부터 무지개 천사 비둘기까지, 모은 수에 따라 새로 찾아옵니다.
- **동물 동료 28종**: 살포기에 빵을 채우고, 동전을 물어다 주고, 가끔 먹이를 선물합니다.
- **먹이 18가지와 손 도구 8단계**: 맨손, 소쿠리, 새총, 바주카를 지나 궤도 바게트 호출기까지 있습니다.
- **자동 살포기 4종과 내 스펙 13가지**: 모두 스마트폰에서 사고 키웁니다.
- **아홉 단계로 달라지는 광장**: 깃발이 걸리고, 비둘기상이 서고, 구청 간판이 바뀝니다.

## 실행하기

**Windows에서 바로 켜기**: `juice` 브랜치에서 `play_latest.bat`을 더블클릭하면 최신본을 받고 게임을 켭니다.
다른 PC에서는 이 파일의 마지막 두 줄에 적힌 Godot 경로를 그 PC에 맞게 고쳐 주세요.

**직접 켜기**: Godot 4.7.1이 필요합니다([Windows용 받기](https://downloads.godotengine.org/?version=4.7.1&flavor=stable&slug=win64.exe.zip&platform=windows.64)). 아래의 `godot` 자리에는 받은 실행 파일의 경로를 적습니다. 처음 한 번은 `--import`로 그림과 모델을 불러와야 합니다.

```bash
git clone -b juice https://github.com/mayjohn66-cmd/999
cd 999
godot --path . --import
godot --path .
```

## 테스트하기

```bash
bash tests/run_v5.sh                # 전부 (1~2분)
bash tests/run_v5.sh rules toast    # 필요한 것만
godot --headless --path . -s res://tools/balance_sim.gd -- busy    # 10억 마리까지 몇 분 걸리는지
```

Godot 실행 파일 이름이 `godot`이 아니면 첫 두 줄 앞에 `GODOT=경로`를 붙입니다.

## 폴더

| 폴더 | 내용 |
| :--- | :--- |
| `scenes/` `scripts/` | 게임. 규칙은 `scripts/inc_state.gd`와 `scripts/inc_data.gd`, 화면은 `scripts/ui/`에 있습니다 |
| `assets/` | 게임이 읽는 그림, 모델, 소리, 글꼴, 표 |
| `tests/` `tools/` | 테스트, 그리고 모델과 표를 만드는 도구 |
| `docs/` | 기획 문서와 원본 그림, 모델, 표 |

글꼴의 사용 조건은 `assets/fonts/` 안의 `OFL`, `NOTICE` 파일에 있습니다.

## 브랜치

| 브랜치 | 내용 |
| :--- | :--- |
| `juice` | 가장 새로운 게임. 연출과 규칙을 모두 여기에서 고칩니다 |
| `design` | 기획 문서와 원본 그림, 모델 |
| `implement` | 규칙을 따로 만들던 자리. 지금은 쉬고 있습니다 |
| `main` | 통합본. 새 내용은 `juice`에 먼저 들어갑니다 |

## 문서

- [기획서](docs/gugudan_gdd.md): 규칙과 전체 구성
- [움직임 명세](docs/animation_spec.md): 도구, 살포기, 동물, 날씨, 엔딩의 동작과 시간
- [UX 원칙](docs/ux_principles.md): 화면에 쓰는 말과 단추의 기준
- [아트 바이블](docs/modeling_art_bible.md) · [효과음 목록](docs/audio_sfx_spec.md) · [데이터 원본](docs/data)
- 함께 일하는 방법: [협업 안내](docs/collab/README.md) · [게시판](docs/collab/BOARD.md) · [확정 기록](docs/collab/DECISIONS.md)

302호 방이나 30일 마감이 나오는 문서([화면 배치](docs/ui_layout_spec.md) 등)는 예전 기획(v4)입니다.
