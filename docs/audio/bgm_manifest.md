# 🎵 《구구단》 Lyria 4 실음원 BGM 매니페스트 & 루프 규격 (v1.0)

> **브랜치**: `design` (`@JUICE`가 `docs/audio/*.ogg`를 `assets/audio/bgm/`으로 복사해 `scripts/sfx_manager.gd`에 연동)
> **오디오 포맷**: `48,000 Hz` Stereo `OGG Vorbis` *(인코더 패딩 0ms · 샘플 정밀 위상 정렬 + 45ms 등전력 크로스페이드 처리 완료)*

---

## 1. 트랙 목록 & Godot 4 `AudioStreamOggVorbis` 루프 파라미터

| # | 파일명 (`assets/audio/bgm/`) | 적용 페이즈 / 공간 | 상태 | 길이 | `loop` | `loop_offset` (초) | 권장 볼륨 (`volume_db`) |
| :-: | :--- | :--- | :---: | --: | :---: | --: | --: |
| **1** | **`bgm_park_day.ogg`** | **☀️ 타이틀 & 공원 낮 (`TITLE` · `PARK`)** | ✅ 등록 완료 | `45.559s` | `true` | **`11.875271`** *(114 BPM · 16마디 `33.683s` 루프)* | `-10.0 dB` |
| **2** | **`bgm_market_evening.ogg`** | **📱 저녁 노을 · 구구마켓 (`PHONE_MARKET`)** | ✅ 등록 완료 | `48.354s` | `true` | **`11.428750`** *(104 BPM · 16마디 `36.925s` 루프)* | `-11.0 dB` |
| **3** | `bgm_room302_night.ogg` | **🏠 `302호` 자취방 밤 (`HOME_PREP`)** | 🔜 제작 예정 | — | `true` | TBD | `-12.0 dB` |
| **4** | `bgm_protest_march.ogg` | **🏛️ 구포구청 시위 (`PROTEST`)** | 🔜 제작 예정 | — | `true` | TBD | `-9.0 dB` |
| **5** | `bgm_ending_mayor.ogg` | **🏆 구구구청장 취임 엔딩 (`VICTORY`)** | 🔜 제작 예정 | — | `true` | TBD | `-9.0 dB` |

---

## 2. `@JUICE` Godot 4 연동 가이드 (`scripts/sfx_manager.gd`)
1. **경로 복사**: `docs/audio/bgm_park_day.ogg` → `assets/audio/bgm/bgm_park_day.ogg`
2. **심리스 인트로 + 무한 루프 설정**:
   - `AudioStreamOggVorbis` 로드 후 반드시 **`stream.loop = true`** 및 **`stream.loop_offset = 11.875271`** 설정!
   - 박수+기타 인트로(`0.00s ~ 11.875s`)가 1회 자연스럽게 재생된 뒤, `45.559s` 끝에서 `11.875271s`로 **0ms 틈 없이 무한 루프**된다.
3. **폴백 안전장치**: `.ogg` 파일이 없으면 기존 프로시저럴 `_wav_bgm`으로 자동 폴백해 헤드리스 테스트 및 미등록 페이즈에서도 오류 `0` 유지!
4. **페이즈 전환 크로스페이드 (향후 2~5번 트랙 추가 대비)**:
   - `GameState.phase_changed` 수신 시 페이즈에 맞는 트랙이 존재하면 **`0.6s` 볼륨 크로스페이드**로 부드럽게 전환 *(미등록 페이즈는 현재 재생 중인 `bgm_park_day.ogg` 유지)*.
