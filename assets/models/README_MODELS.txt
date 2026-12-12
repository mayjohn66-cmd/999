# 🎁 구구단 커스텀 로우폴리 3D 모델(.glb) 드롭인 폴더

여기에 Blender / Blockbench / 로컬 AI(Hunyuan3D-2mini, TripoSR)로 만든 `.glb` 파일을
아래 파일명으로 넣어두면, **코드 수정 없이 자동으로 크기·지면 정렬 + 검정 카툰 외곽선이 입혀져 게임에 반영됩니다!**

## 지원 파일명 목록
- `hero_gugu.glb`       — 🧑 주인공 쉬었음 청년 김구구 (타이틀 스마트폰 줍기 연출)
- `pigeon.glb`          — 🕊️ 기본 도시 비둘기 (타이틀 관찰캠 & 기본 새)
- `chicken_pigeon.glb`  — 🍗 뚱뚱한 닭둘기 (명당)
- `magpie.glb`          — 🦅 연남동 까치 (명당)
- `seagull.glb`         — 🌊 한강 갈매기 (명당)
- `sparrow.glb`         — 🐦 참새 (타이틀 관찰캠)
- `turtle_dove.glb`     — 🕊️ 멧비둘기 (타이틀 관찰캠)
- `rat.glb`             — 🐭 황금 치즈 쥐 (명당)
- `cat.glb`             — 🐱 연남동 치즈 길고양이 (명당)
- `citizen.glb`         — 🚶 소금빵 든 산책 시민 (명당)
- `scooter.glb`         — 🛵 치킨 배달 오토바이 (×6.0 스킬샷)
- `inspector.glb`       — 👮 마포구청 단속반 (압수 위험)

## 권장 로우폴리 규격
- 앞 방향: **-Z** (Blender에서 +Y 방향을 보게 두고 glTF 내보내기하면 자동 일치)
- 폴리곤 수: 새/소품 **200~800 tris**, 캐릭터/오토바이 **1,500~2,500 tris**
- 셰이딩: Blender에서 `Shade Flat` 적용 후 `.glb`로 내보내면 카툰 로우폴리 맛이 가장 잘 삽니다!
