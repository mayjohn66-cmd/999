extends Node

## ============================================================================
## - 빵 동작에는 WAV 샘플을 쓰고 나머지 효과음은 실시간 합성합니다.
## - 외부 음원 파일 없이 16-bit PCM WAV를 실시간 합성해 즉시 찰진 청각 피드백 제공!
## - 연쇄 콤보 시 펜타토닉 음계로 피치가 상승하는 클로버핏/발라트로식 띠링! 쾌감!
## ============================================================================

const SAMPLE_RATE := 22050
const BGM_CROSSFADE_SEC := 0.6
const BGM_TRACKS := {
	"park": {"path": "res://assets/audio/bgm/bgm_park_day.ogg", "loop_offset": 11.875271, "vol_db": -10.0},
	"market": {"path": "res://assets/audio/bgm/bgm_market_evening.ogg", "loop_offset": 11.428750, "vol_db": -11.0},
	"room": {"path": "res://assets/audio/bgm/bgm_room302_night.ogg", "loop_offset": 0.0, "vol_db": -12.0},
	"protest": {"path": "res://assets/audio/bgm/bgm_protest_march.ogg", "loop_offset": 0.0, "vol_db": -9.0},
	"victory": {"path": "res://assets/audio/bgm/bgm_ending_mayor.ogg", "loop_offset": 0.0, "vol_db": -8.0},
	"panic": {"path": "res://assets/audio/bgm/bgm_ending_panic.ogg", "loop_offset": 0.0, "vol_db": -10.0},
}

var muted: bool = false
var _bgm_player: AudioStreamPlayer
var _bgm_player_alt: AudioStreamPlayer
var _bgm_streams: Dictionary = {}
var _bgm_current_key: String = ""
var _bgm_fade_tween: Tween
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0

var _wav_coo: AudioStreamWAV
var _wav_bread: AudioStreamWAV
var _wav_shock: AudioStreamWAV
var _wav_yelp: AudioStreamWAV
var _wav_break: AudioStreamWAV
var _wav_click: AudioStreamWAV
var _wav_bgm: AudioStreamWAV

const CUES := [
	"coin_drop",
	"coin_pickup",
	"whistle_call",
	"pigeon_coo",
	"wing_flap_flock",
	"rummage_bush",
	"rummage_coin_find",
	"catcall_psps",
	"toast_stamp_pop",
	"ui_buy_chime",
	"toast_rare_fanfare",
	"phone_open",
	"phone_tab_tap",
	"rat_toss",
	"animal_cat_meow",
	"animal_dog_bark",
	"animal_bird_chirp",
	"animal_duck",
	"animal_owl",
	"step_plaza",
	"pigeon_swarm_roar",
	"ending_surrender_fanfare",
	"stinger_whoosh",
	"orbit_latch",
	"orbit_slam",
]
const CALLS := {"chirp":"animal_bird_chirp", "quack":"animal_duck", "hoot":"animal_owl",
	"bark":"animal_dog_bark", "meow":"animal_cat_meow"}
var _clips := {}
var _last_cue := {}
var _coin_base := 1.
var _fx_rng := RandomNumberGenerator.new()
var _outdoors := AudioStreamPlayer.new()

func _load_cues() -> void:
	for id in CUES:
		_clips[id] = load("res://assets/audio/sfx/%s.wav" % id)
	_outdoors.stream = _load_bgm_ogg("res://assets/audio/sfx/amb_plaza_day.ogg", 0.)
	_outdoors.bus = "SFX"
	_outdoors.volume_db = -22.
	add_child(_outdoors)

func plaza_ambience(active: bool) -> void:
	var wanted := active and not muted and DisplayServer.get_name() != "headless"
	if wanted != _outdoors.playing:
		_outdoors.playing = wanted

func vary() -> float:
	return _fx_rng.randf_range(.92, 1.08)

# Cap simultaneous pickups and distant companion chatter independently of simulation RNG.
func cue(id: String, db: float, pitch := 1., gap_ms := 0) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	if gap_ms > 0:
		var now := Time.get_ticks_msec()
		if now - int(_last_cue.get(id, -gap_ms)) < gap_ms:
			return
		_last_cue[id] = now
	_play(_clips[id], db, pitch)

func stop_finale_cues() -> void:
	for player in _sfx_pool:
		if player.stream in [_clips["pigeon_swarm_roar"], _clips["ending_surrender_fanfare"]]:
			player.stop()

func play_plaza_step(run: bool) -> void:
	cue("step_plaza", -18. if run else -21., vary())

func _ready() -> void:
	_ensure_buses()
	_load_cues()
	for _i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -15.0
	_bgm_player.bus = "BGM"
	add_child(_bgm_player)

	_bgm_player_alt = AudioStreamPlayer.new()
	_bgm_player_alt.volume_db = -80.0
	_bgm_player_alt.bus = "BGM"
	add_child(_bgm_player_alt)
	apply_volumes()
	GameState.settings_changed.connect(func(key: String, _v: Variant):
		if key.ends_with("_vol"):
			apply_volumes()
	)

	_generate_all_sounds()
	for key in BGM_TRACKS.keys():
		var cfg: Dictionary = BGM_TRACKS[key]
		var st := _load_bgm_ogg(str(cfg["path"]), float(cfg["loop_offset"]))
		if st != null:
			_bgm_streams[key] = st

	if DisplayServer.get_name() == "headless":
		return
	_brewing = WorkerThreadPool.add_task(_brew_all, false, "plaza sounds")
	play_music("park", false)
	GameState.fever_changed.connect(func(mult: float, _seconds: float) -> void:
		_bgm_player.pitch_scale = 1.08 if mult > 1.0 else 1.0
	)

func _load_bgm_ogg(res_path: String, loop_offset: float) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = load(res_path) as AudioStream
	if stream == null and FileAccess.file_exists(res_path):
		stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(res_path))
	if stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		ogg.loop = true
		ogg.loop_offset = loop_offset
	return stream

## 광장은 "park", 10억 마리 장면은 "victory"
func play_music(key: String, crossfade := true) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _bgm_streams.has(key):
		key = "fallback"
	if key == _bgm_current_key and _bgm_player.playing:
		return
	_bgm_current_key = key

	var next_stream: AudioStream = _bgm_streams.get(key, _wav_bgm)
	var target_vol: float = float(BGM_TRACKS[key]["vol_db"]) if BGM_TRACKS.has(key) else -15.0

	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()

	if not crossfade or not _bgm_player.playing:
		_bgm_player_alt.stop()
		_bgm_player.stream = next_stream
		_bgm_player.volume_db = target_vol
		_bgm_player.play()
		_bgm_player.stream_paused = muted
		return

	# Swap active/alt so the incoming track plays on _bgm_player while old track fades out cleanly
	var old_player := _bgm_player
	_bgm_player = _bgm_player_alt
	_bgm_player_alt = old_player

	_bgm_player.stream = next_stream
	_bgm_player.volume_db = -42.0
	_bgm_player.play()
	_bgm_player.stream_paused = muted

	_bgm_fade_tween = create_tween().set_parallel(true)
	_bgm_fade_tween.tween_property(_bgm_player, "volume_db", target_vol, BGM_CROSSFADE_SEC)
	_bgm_fade_tween.tween_property(old_player, "volume_db", -50.0, BGM_CROSSFADE_SEC)
	_bgm_fade_tween.chain().tween_callback(func() -> void:
		old_player.stop()
	)

## 음악을 뚝 끊거나(엔딩의 정적) 서서히 줄인다. play_music으로 다시 시작한다.
func stop_music(seconds := .25) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_bgm_current_key = ""
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	_bgm_fade_tween = create_tween().set_parallel(true)
	for player: AudioStreamPlayer in [_bgm_player, _bgm_player_alt]:
		_bgm_fade_tween.tween_property(player, "volume_db", -60.0, seconds)
	_bgm_fade_tween.chain().tween_callback(func() -> void:
		_bgm_player.stop()
		_bgm_player_alt.stop())

## 배경음 · 효과음 0~100% → 오디오 버스 볼륨 (0% = 버스 음소거)
func _ensure_buses() -> void:
	for name in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, name)
			AudioServer.set_bus_send(i, "Master")

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(GameState.MASTER_VOLUME / 100.0))
	for pair in [["BGM", "bgm_vol"], ["SFX", "sfx_vol"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i < 0:
			continue
		var v := clampf(float(GameState.get_setting(pair[1], 100)) / 100.0, 0.0, 1.0)
		AudioServer.set_bus_mute(i, v <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))

func toggle_mute() -> bool:
	muted = not muted
	_bgm_player.stream_paused = muted
	if _bgm_player_alt != null:
		_bgm_player_alt.stream_paused = muted
	return muted

func _play(wav: AudioStreamWAV, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if muted or wav == null or DisplayServer.get_name() == "headless":
		return
	var p: AudioStreamPlayer = _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = wav
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func play_coo() -> void:
	cue("pigeon_coo", -13., vary(), 530)

func play_bread_pop() -> void:
	_play(_wav_bread, -7.0, randf_range(0.95, 1.18))

func play_shockwave() -> void:
	_play(_wav_shock, -2.5, randf_range(0.92, 1.05))

func play_citizen_yelp() -> void:
	_play(_wav_yelp, -6.5, randf_range(0.92, 1.22))

func play_boss_break() -> void:
	_play(_wav_break, -1.5, 1.0)

func play_ui_click() -> void:
	_play(_wav_click, -9.0, randf_range(0.96, 1.06))

## ============================================================================
## 16-bit PCM WAV 합성기
## ============================================================================
func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, clampi(roundi(samples[i] * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _generate_all_sounds() -> void:
	# 1) 비둘기 "구구~!" (2연속 부드러운 사인 워블)
	var n_coo := int(SAMPLE_RATE * 0.26)
	var s_coo := PackedFloat32Array()
	s_coo.resize(n_coo)
	var ph := 0.0
	for i in range(n_coo):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env := 0.0
		var freq := 420.0
		if t < 0.11:
			env = sin(t / 0.11 * PI)
			freq = 440.0 + sin(t * 48.0) * 35.0
		elif t > 0.13:
			var t2: float = t - 0.13
			env = sin(clampf(t2 / 0.13, 0.0, 1.0) * PI)
			freq = 390.0 + sin(t2 * 42.0) * 30.0
		ph += TAU * freq / float(SAMPLE_RATE)
		s_coo[i] = sin(ph) * env * 0.45
	_wav_coo = _make_wav(s_coo)

	# 2) 빵 투하/섭취 "뿅!"
	var n_br := int(SAMPLE_RATE * 0.11)
	var s_br := PackedFloat32Array()
	s_br.resize(n_br)
	ph = 0.0
	for i in range(n_br):
		var u: float = float(i) / float(n_br)
		var freq: float = lerpf(320.0, 760.0, u)
		ph += TAU * freq / float(SAMPLE_RATE)
		s_br[i] = sin(ph) * (1.0 - u) * 0.48
	_wav_bread = _make_wav(s_br)

	# 3) 충격파 "쿠웅!!" (베이스 드롭 + 노이즈 후쉬)
	var n_sh := int(SAMPLE_RATE * 0.36)
	var s_sh := PackedFloat32Array()
	s_sh.resize(n_sh)
	ph = 0.0
	for i in range(n_sh):
		var u: float = float(i) / float(n_sh)
		var freq: float = lerpf(190.0, 48.0, pow(u, 0.6))
		ph += TAU * freq / float(SAMPLE_RATE)
		var noise: float = randf_range(-1.0, 1.0) * exp(-u * 6.5) * 0.28
		s_sh[i] = clampf((sin(ph) * exp(-u * 4.0) * 0.72 + noise), -1.0, 1.0)
	_wav_shock = _make_wav(s_sh)

	# 4) 시민 놀람 "으악!" (귀여운 하이피치 삐약)
	var n_yl := int(SAMPLE_RATE * 0.14)
	var s_yl := PackedFloat32Array()
	s_yl.resize(n_yl)
	ph = 0.0
	for i in range(n_yl):
		var u: float = float(i) / float(n_yl)
		var freq: float = lerpf(620.0, 1080.0, sin(u * PI))
		ph += TAU * freq / float(SAMPLE_RATE)
		s_yl[i] = sin(ph) * sin(u * PI) * 0.42
	_wav_yelp = _make_wav(s_yl)

	# 5) 와장창 "와장창 + 빰빠밤!!"
	var n_bk := int(SAMPLE_RATE * 0.65)
	var s_bk := PackedFloat32Array()
	s_bk.resize(n_bk)
	var bk_notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	for i in range(n_bk):
		var t: float = float(i) / float(SAMPLE_RATE)
		var crash: float = randf_range(-1.0, 1.0) * exp(-t * 10.0) * 0.45
		var ni: int = clampi(int(t / 0.11), 0, 3)
		var f: float = bk_notes[ni]
		var fan: float = (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-maxf(0.0, t - 0.33) * 4.5) * 0.45
		s_bk[i] = clampf(crash + fan, -1.0, 1.0)
	_wav_break = _make_wav(s_bk)

	# 6) 화면 누르는 소리 톡!
	var n_cl := int(SAMPLE_RATE * 0.04)
	var s_cl := PackedFloat32Array()
	s_cl.resize(n_cl)
	for i in range(n_cl):
		var u: float = float(i) / float(n_cl)
		s_cl[i] = sin(TAU * 900.0 * float(i) / float(SAMPLE_RATE)) * (1.0 - u) * 0.35
	_wav_click = _make_wav(s_cl)

	# 10) 경쾌한 광장 산책 마림바 4마디 루프 BGM (120 BPM, 8초 루프!)
	var beat_sec := 0.25 # 8분음표 0.25초 -> 32스텝 = 8.0초
	var total_n := int(SAMPLE_RATE * beat_sec * 32.0)
	var s_bgm := PackedFloat32Array()
	s_bgm.resize(total_n)
	var melody: Array[float] = [
		523.25, 0.0, 659.25, 587.33, 523.25, 0.0, 783.99, 0.0,
		698.46, 0.0, 659.25, 587.33, 523.25, 587.33, 659.25, 0.0,
		523.25, 0.0, 659.25, 783.99, 880.00, 0.0, 783.99, 659.25,
		587.33, 659.25, 523.25, 0.0, 392.00, 0.0, 523.25, 0.0
	]
	var bass: Array[float] = [
		130.81, 0.0, 196.00, 0.0, 130.81, 0.0, 196.00, 0.0,
		174.61, 0.0, 130.81, 0.0, 196.00, 0.0, 146.83, 0.0,
		130.81, 0.0, 196.00, 0.0, 220.00, 0.0, 164.81, 0.0,
		146.83, 0.0, 196.00, 0.0, 130.81, 0.0, 196.00, 0.0
	]
	for i in range(total_n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var step: int = clampi(int(t / beat_sec), 0, 31)
		var st: float = t - float(step) * beat_sec
		var val := 0.0
		var mf: float = melody[step]
		if mf > 0.0:
			var menv: float = exp(-st * 11.0)
			val += (sin(TAU * mf * st) + 0.2 * sin(TAU * mf * 2.0 * st)) * menv * 0.24
		var bf: float = bass[step]
		if bf > 0.0:
			var benv: float = exp(-st * 8.0)
			val += sin(TAU * bf * st) * benv * 0.26
		s_bgm[i] = clampf(val, -0.95, 0.95)
	_wav_bgm = _make_wav(s_bgm, true)

var _rustle: AudioStreamWAV
var _foot: AudioStreamWAV
var _swipe: AudioStreamWAV
@onready var _bag_open: AudioStreamWAV = load("res://assets/audio/sfx/bag_open.wav")
@onready var _bag_reach: AudioStreamWAV = load("res://assets/audio/sfx/bag_reach.wav")
@onready var _snack_crunch: AudioStreamWAV = load("res://assets/audio/sfx/snack_crunch.wav")
@onready var _bread_rip: AudioStreamWAV = load("res://assets/audio/sfx/bread_tear.wav")
@onready var _crumb_sweep: AudioStreamWAV = load("res://assets/audio/sfx/bread_scatter.wav")

func play_pocket() -> void:
	if not _rustle:
		_rustle = _cloth_or_step(true)
	_play(_rustle, -6.0)
	play_ui_click()

## ADR-041 스팅어: 종이 한 장이 짧게 스치는 소리.
func play_paper_swipe() -> void:
	if not _swipe:
		var samples := PackedFloat32Array()
		samples.resize(int(SAMPLE_RATE * .35))
		var rng := RandomNumberGenerator.new()
		var air := 0.0
		for i in samples.size():
			var u := float(i) / samples.size()
			air = lerpf(air, rng.randf_range(-1, 1), .28 + .4 * u)
			samples[i] = air * pow(sin(PI * sqrt(u)), 1.6) * .5
		_swipe = _make_wav(samples)
	_play(_swipe, -9.0)

## 위치 카드가 찍히는 가벼운 "탁" (결산 도장보다 작고 높게)
func play_stinger_stamp(heavy := false) -> void:
	_play(_paper_wav("stamp"), -3.0 if heavy else -7.0, 0.95 if heavy else 1.25)

## 셔터 두 짝이 맞물리는 "철컥" / 폭발 구멍이 닫히는 소리
func play_step(pitch := 1.0) -> void:
	if not _foot:
		_foot = _cloth_or_step(false)
	_play(_foot, -4.0, pitch)

func _cloth_or_step(cloth: bool) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(SAMPLE_RATE * (0.32 if cloth else 0.16)))
	var noise := 0.0
	var rng := RandomNumberGenerator.new()
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		noise = lerpf(noise, rng.randf_range(-1, 1), 0.36 if cloth else 0.15)
		if cloth:
			samples[i] = noise * sin(PI * i / samples.size()) * 0.52
		else:
			samples[i] = (noise + 0.48 * sin(TAU * t * (112 - 185 * t))) * exp(-32 * t)
	return _make_wav(samples)

func play_bread_rip(piece := false) -> void:
	# Smaller pinches follow each other more quickly than the initial split.
	_play(_bread_rip, -10.0 if piece else -5.5, randf_range(1.24,1.39) if piece else randf_range(.95,1.04))

func play_slice_sweep(duration: float) -> void:
	# The stereo sweep spans 208 ms, followed by a short crumb tail.
	_play(_crumb_sweep, -5.0, clampf(.208 / maxf(duration,.01), .85, 1.2))

func play_scatter(family: String, size_index: int) -> void:
	if not _rustle:
		_rustle = _cloth_or_step(true)
	_play(_rustle,-7.0,1.95-size_index*.27)
	if family == "snack":
		_play(_wav_click,-12.0,1.7)

func play_bait_land(family: String, size_index: int) -> void:
	if family == "feed":
		play_step(1.4-size_index*.16)
	else:
		_play(_wav_bread,-6.0,(1.58 if family=="snack" else 1.12)-.10*size_index)

var _music_fade: Tween
var _sms_alert: AudioStreamWAV

func set_sms_focus(reading: bool) -> void:
	if _music_fade:
		_music_fade.kill()
	_music_fade = create_tween()
	var normal: float = float(BGM_TRACKS.get(_bgm_current_key, {}).get("vol_db", -15.0))
	_music_fade.tween_property(_bgm_player,"volume_db",-40.0 if reading else normal,.25 if reading else .48)


func play_sms_alert() -> void:
	if not _sms_alert:
		var samples := PackedFloat32Array()
		for i in int(SAMPLE_RATE*.98):
			var t := float(i)/SAMPLE_RATE
			var v := fmod(t,.23)
			var amp := 0.
			if t<.41 and v<.18:
				amp = (.38*sin(TAU*125*t)+.16*sin(TAU*250*t))*sin(PI*v/.18)
			for j in 2:
				var a := t-.42-.115*j
				if a>0:
					amp += .32*sin(TAU*(988+330*j)*a)*exp(-10*a)*smoothstep(0,.006,a)
			samples.append(amp)
		_sms_alert = _make_wav(samples)
	_play(_sms_alert,-3)

func play_wingbeats() -> void:
	if not _rustle:
		_rustle = _cloth_or_step(true)
	_play(_rustle,-7,1.85)
	get_tree().create_timer(.14).timeout.connect(_play.bind(_rustle,-10,2.0))
	get_tree().create_timer(.28).timeout.connect(_play.bind(_rustle,-14,1.92))

## --- ADR-026~028 paper / phone / desk sounds (synthesized, cached) ---------
var _paper_wavs: Dictionary = {}

func _paper_wav(kind: String) -> AudioStreamWAV:
	if _paper_wavs.has(kind):
		return _paper_wavs[kind]
	var dur: float = {"tear": .24, "stamp": .22, "ding": .5}[kind]
	var samples := PackedFloat32Array()
	samples.resize(int(SAMPLE_RATE * dur))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var prev := 0.0
	var lo := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var w := rng.randf_range(-1.0, 1.0)
		var hi := w - prev  # cheap high-pass for crisp paper
		prev = w
		lo = lerpf(lo, w, 0.08)
		var v := 0.0
		match kind:
			"tear":
				# rising rip: crackly high noise with grain bursts
				var grain := 0.55 + 0.45 * sin(TAU * t * (60.0 + 220.0 * t))
				v = hi * grain * minf(1.0, t * 40.0) * exp(-t * 7.5) * 0.55
			"stamp":
				v = (sin(TAU * t * (150.0 - 260.0 * t)) * 0.8 + lo * 1.4) * exp(-t * 26.0) * 0.7
			"ding":
				var f1 := 1318.5
				var f2 := 1760.0
				v = (sin(TAU * f1 * t) * exp(-t * 9.0) + (sin(TAU * f2 * (t - 0.11)) * exp(-(t - 0.11) * 7.0) if t > 0.11 else 0.0)) * 0.32
		samples[i] = clampf(v, -0.95, 0.95)
	var wav := _make_wav(samples)
	_paper_wavs[kind] = wav
	return wav

## SB-01/02 빵 찢기 · 과자 봉지 절취선 (juice): 종이 찢김을 높게 · 작게
func play_bag_open(quick := false) -> void:
	_play(_bag_open, -7.5, 1.48 if quick else 1.24)

func play_bag_reach(pitch := 1.0) -> void:
	_play(_bag_reach, -9.0, pitch)

func play_snack_crunch(second: bool) -> void:
	_play(_snack_crunch, -8.0, .96 if second else 1.05)

func play_chip_lid() -> void:
	_play(_paper_wav("tear"), -13.0, randf_range(1.45, 1.7))

func play_paper_tear() -> void:
	_play(_paper_wav("tear"), -5.0, randf_range(0.92, 1.1))

func play_stamp() -> void:
	_play(_paper_wav("stamp"), -1.5, randf_range(0.95, 1.05))

func play_bank_ding() -> void:
	_play(_paper_wav("ding"), -7.0, 1.0)

## ============================================================================
## 광장 소리: 휘파람 · 동전 · 뒤지기 · 쭈쭈쭈 · 야옹 · 찍찍 · 팡파르
## ============================================================================
var _plaza_wavs: Dictionary = {}

const PLAZA_SOUNDS := {
	"whistle": .78, "coin": .42, "drop": .12, "kiss": .52, "meow": .56, "squeak": .2,
	"purr": .8, "rummage": .5, "fanfare": 1.35, "heart": .42,
	"horn": .55, "cluck": .5, "quack": .34, "hoot": 1.0, "screech": .7, "honk": .5,
	"howl": .75, "rant": 1.7, "gasp": .34, "pop": .24, "roll": 1.5, "thud": .5,
	"rustle": .62, "clang": 1.1, "bell": 1.7,
	"chirp": .36, "caw": .62, "gull": .72, "bark": .40,
}
var _brewing := -1
var _stop_brewing := false

## 긴 소리는 만드는 데 0.1초 넘게 걸려 처음 울릴 때 화면이 멈칫한다. 게임이 켜지면 뒤에서 미리 만들어 둔다.
func _brew_all() -> void:
	for kind: String in PLAZA_SOUNDS:
		if _stop_brewing:
			return
		_keep.call_deferred(kind, _brew(kind))

func _keep(kind: String, wav: AudioStreamWAV) -> void:
	if not _plaza_wavs.has(kind):
		_plaza_wavs[kind] = wav

func _exit_tree() -> void:
	if _brewing >= 0:
		_stop_brewing = true
		WorkerThreadPool.wait_for_task_completion(_brewing)
		_brewing = -1

func _plaza_wav(kind: String) -> AudioStreamWAV:
	if not _plaza_wavs.has(kind):
		_plaza_wavs[kind] = _brew(kind)
	return _plaza_wavs[kind]

## 다른 스레드에서도 부르므로 여기서는 자기 변수만 쓴다.
func _brew(kind: String) -> AudioStreamWAV:
	var dur: float = PLAZA_SOUNDS[kind]
	var n := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var ph := 0.0
	var ph2 := 0.0
	var air := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var u := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"whistle":
				# 휘이이익~: 낮게 들어가 길게 올리고 끝에서 살짝 꺾는다
				var f := lerpf(1180.0, 1960.0, smoothstep(.0, .24, u)) + 330.0 * smoothstep(.55, .9, u) - 420.0 * smoothstep(.92, 1.0, u)
				f += 26.0 * sin(TAU * 6.1 * t) * smoothstep(.2, .5, u)
				ph += TAU * f / SAMPLE_RATE
				air = lerpf(air, w, .5)
				v = (sin(ph) * .5 + sin(ph * 2.0) * .05 + air * .055) * smoothstep(.0, .05, u) * (1.0 - smoothstep(.86, 1.0, u))
			"coin":
				# 챠링!
				var t2 := t - .062
				v = (sin(TAU * 1568.0 * t) + .4 * sin(TAU * 4186.0 * t)) * exp(-t * 34.0) * .3
				if t2 > 0.0:
					v += (sin(TAU * 2349.3 * t2) + .45 * sin(TAU * 4703.0 * t2) + .22 * sin(TAU * 7046.0 * t2)) * exp(-t2 * 11.0) * .3
			"drop":
				ph += TAU * lerpf(520.0, 1240.0, u) / SAMPLE_RATE
				v = sin(ph) * (1.0 - u) * .34
			"kiss":
				# 쭈쭈쭈~: 짧게 빨아들이는 소리 세 번, 마지막은 길게
				var k := mini(2, int(t / .155))
				var q := (t - k * .155) / (.105 if k < 2 else .19)
				if q < 1.0:
					ph += TAU * (820.0 + 1500.0 * q * q + 90.0 * k) / SAMPLE_RATE
					air = lerpf(air, w, .62)
					v = (sin(ph) * .34 + air * .3 * (1.0 - q)) * sin(PI * pow(q, .7))
			"meow":
				# 야~옹: 목소리 높이가 올라갔다 내려오고, 입을 벌렸다 다문다
				var f := lerpf(560.0, 830.0, smoothstep(0.0, .28, u)) - 300.0 * smoothstep(.38, 1.0, u) + 9.0 * sin(TAU * 7.0 * t)
				ph += TAU * f / SAMPLE_RATE
				var open := sin(PI * pow(u, .8))
				v = (sin(ph) * .5 + sin(ph * 2.0) * .42 * open + sin(ph * 3.0) * .3 * open * open + sin(ph * 4.0) * .13 * open) \
					* smoothstep(0.0, .1, u) * (1.0 - smoothstep(.72, 1.0, u)) * .36
			"squeak":
				var k := 0 if t < .095 else 1
				var q := clampf((t - k * .1) / .085, 0.0, 1.0)
				ph += TAU * (2350.0 + 900.0 * sin(PI * q) + 260.0 * k) / SAMPLE_RATE
				v = (sin(ph) + .25 * sin(ph * 2.0)) * sin(PI * q) * .22
			"purr":
				air = lerpf(air, w, .09)
				v = (air * 2.1 + .2 * sin(TAU * 52.0 * t)) * (.55 + .45 * sin(TAU * 24.0 * t)) * sin(PI * u) * .5
			"rummage":
				var grain := maxf(0.0, sin(TAU * 7.4 * t)) * (.5 + .5 * sin(TAU * 31.0 * t))
				air = lerpf(air, w, .42)
				v = air * grain * (1.0 - u) * .75
			"fanfare":
				# 빰 빠 빰 빠~암
				var at: Array[float] = [0.0, .15, .3, .45]
				var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
				for k in 4:
					var q := t - at[k]
					if q > 0.0:
						var env := smoothstep(0.0, .012, q) * exp(-q * (7.0 if k < 3 else 2.6))
						for h in 3:
							v += sin(TAU * notes[k] * (h + 1) * q) * env * [.2, .1, .055][h]
				if t > .45:
					v += (sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t)) * exp(-(t - .45) * 2.8) * .07
			"chirp":
				# 짹짹짹: 높은 데서 톡 떨어지는 짧은 소리 셋
				var k := mini(2, int(t / .115))
				var q := (t - k * .115) / .085
				if q < 1.0:
					ph += TAU * lerpf(5200.0 - 350.0 * k, 3300.0, pow(q, .6)) / SAMPLE_RATE
					v = (sin(ph) + .22 * sin(ph * 2.0)) * sin(PI * pow(q, .55)) * .20
			"caw", "gull":
				# 까악까악 / 끼룩끼룩: 목 쉰 소리 두 번. 갈매기는 더 높고 가운데가 솟는다
				var high := kind == "gull"
				var k := 0 if t < dur * .46 else 1
				var q := clampf((t - k * dur * .48) / (dur * .42), 0.0, 1.0)
				var f := lerpf(1180.0, 860.0, q) + 420.0 * sin(PI * q) if high else lerpf(560.0, 430.0, q) + 60.0 * sin(PI * q)
				ph += TAU * f / SAMPLE_RATE
				air = lerpf(air, w, .35)
				for h in range(1, 7):
					v += sin(ph * h + (0.0 if high else 1.6 * air)) * [.5, .62, .5, .34, .2, .12][h - 1]
				v *= (.78 + .22 * sin(TAU * (38.0 if high else 62.0) * t) + (.10 if high else .5) * air) * sin(PI * pow(q, .5)) * (.13 if high else .17)
			"bark":
				# 멍멍!
				var k := 0 if t < .19 else 1
				var q := (t - k * .2) / .15
				if q < 1.0:
					ph += TAU * (lerpf(520.0, 250.0, pow(q, .5)) + 40.0 * k) / SAMPLE_RATE
					air = lerpf(air, w, .4)
					for h in range(1, 6):
						v += sin(ph * h) * [.6, .55, .38, .2, .1][h - 1]
					v = (v + air * 1.1 * exp(-q * 7.0)) * smoothstep(0.0, .06, q) * exp(-q * 3.2) * .26
			"horn":
				# 빵빵: 짧게 두 번
				var q := fmod(t, .27)
				var on := smoothstep(0.0, .012, q) * (1.0 - smoothstep(.17, .2, q))
				v = (signf(sin(TAU * 415.3 * t)) * .5 + signf(sin(TAU * 523.25 * t)) * .5 + sin(TAU * 830.0 * t) * .4) * on * .2
			"cluck":
				# 꼬꼬댁
				var beats: Array[float] = [0.0, .12, .24]
				for k in 3:
					var q: float = (t - beats[k]) / (.085 if k < 2 else .24)
					if q > 0.0 and q < 1.0:
						var f := 620.0 + 180.0 * k + 520.0 * sin(PI * q) * (1.0 if k == 2 else .35)
						ph += TAU * f / SAMPLE_RATE
						v += (sin(ph) + .55 * sin(ph * 2.0) + .3 * sin(ph * 3.0)) * sin(PI * pow(q, .6)) * .24
			"quack":
				var q := fmod(t, .17) / .15
				if q < 1.0:
					ph += TAU * lerpf(520.0, 330.0, q) / SAMPLE_RATE
					v = signf(sin(ph)) * (.6 + .4 * sin(ph * 3.0)) * sin(PI * pow(q, .5)) * .22
			"hoot":
				# 소쩍~ 소쩍다
				var starts: Array[float] = [0.0, .3, .52]
				for k in 3:
					var q: float = (t - starts[k]) / [.2, .16, .36][k]
					if q > 0.0 and q < 1.0:
						ph += TAU * (float([640.0, 820.0, 690.0][k]) - 60.0 * q) / SAMPLE_RATE
						v += (sin(ph) + .12 * sin(ph * 2.0)) * sin(PI * pow(q, .55)) * .3
			"screech":
				ph += TAU * (lerpf(2600.0, 1500.0, smoothstep(.1, 1.0, u)) + 60.0 * sin(TAU * 34.0 * t)) / SAMPLE_RATE
				air = lerpf(air, w, .6)
				v = (sin(ph) * .5 + sin(ph * 2.0) * .2 + air * .2) * smoothstep(0.0, .06, u) * (1.0 - smoothstep(.55, 1.0, u)) * .34
			"honk":
				# 펭귄: 꾸엑
				ph += TAU * lerpf(300.0, 420.0, sin(PI * u)) / SAMPLE_RATE
				v = (signf(sin(ph)) * .5 + sin(ph * 2.0) * .4) * (.7 + .3 * sin(TAU * 27.0 * t)) * sin(PI * pow(u, .6)) * .24
			"howl":
				# 삐이익: 확성기가 우는 소리
				ph += TAU * (2350.0 + 260.0 * smoothstep(0.0, .5, u) + 18.0 * sin(TAU * 9.0 * t)) / SAMPLE_RATE
				v = (sin(ph) + .3 * sin(ph * 2.0)) * smoothstep(0.0, .35, u) * (1.0 - smoothstep(.82, 1.0, u)) * .22
			"rant":
				# 확성기 너머로 와다다 쏟아내는 말: 모음 두 울림을 바꿔 가며 뭉갠다
				var k := int(t / .118)
				var q := fmod(t, .118) / .118
				ph += TAU * (330.0 + 46.0 * sin(k * 2.4) - 40.0 * q + (70.0 if k % 5 == 3 else 0.0)) / SAMPLE_RATE
				var f1: float = [820.0, 520.0, 660.0, 430.0][(k * 7 + 1) % 4]
				var f2: float = [1350.0, 2050.0, 1050.0, 2400.0][(k * 5 + 2) % 4]
				for h in range(2, 9):
					var f := 330.0 * h
					v += sin(ph * h) * (exp(-pow((f - f1) / 260.0, 2.0)) + .7 * exp(-pow((f - f2) / 380.0, 2.0)))
				v = clampf(v * 1.5, -.55, .55) * smoothstep(0.0, .14, q) * (1.0 - smoothstep(.70, 1.0, q)) * (0.0 if k % 9 == 8 else 1.0) * .52
			"gasp":
				# 헉
				ph += TAU * lerpf(420.0, 760.0, u) / SAMPLE_RATE
				air = lerpf(air, w, .5)
				v = (sin(ph) * .22 + sin(ph * 2.0) * .12 + air * .5) * sin(PI * pow(u, .6)) * .7
			"pop":
				# 뿅
				ph += TAU * lerpf(300.0, 1500.0, u * u) / SAMPLE_RATE
				v = (sin(ph) + .2 * sin(ph * 2.0)) * sin(PI * pow(u, .45)) * .42
			"roll":
				# 두구두구: 점점 커지는 작은북
				var q := fmod(t, .052) / .052
				air = lerpf(air, w, .55)
				v = (air * .9 + sin(TAU * 190.0 * t) * .35) * exp(-q * 4.2) * lerpf(.10, .52, u)
			"thud":
				ph += TAU * lerpf(150.0, 42.0, smoothstep(0.0, .4, u)) / SAMPLE_RATE
				air = lerpf(air, w, .16)
				v = (sin(ph) * .85 + air * 1.1 * exp(-t * 30.0)) * exp(-t * 9.0) * .8
			"rustle":
				# 사라락: 잎이 두 번 쓸린다
				air = lerpf(air, w, .72)
				ph2 = lerpf(ph2, air, .16)
				v = (air - ph2) * (pow(sin(PI * minf(1.0, u * 1.9)), 2.0) + .55 * pow(sin(PI * clampf(u * 1.9 - .85, 0.0, 1.0)), 2.0)) \
					* (.55 + .45 * sin(TAU * 23.0 * t + 2.0 * sin(TAU * 5.0 * t))) * .55
			"clang":
				# 댕: 쇠기둥은 배음이 어긋난다
				for row: Array in [[486.0, .34, 6.0], [1322.0, .22, 9.0], [2590.0, .12, 15.0], [4270.0, .06, 24.0]]:
					v += sin(TAU * float(row[0]) * t) * float(row[1]) * exp(-t * float(row[2]))
				v = v * smoothstep(0.0, .002, t) + w * exp(-t * 420.0) * .16
			"bell":
				# 데엥~: 속이 빈 청동 동상
				for row: Array in [[233.1, .30, 2.6], [466.2, .22, 3.6], [554.4, .16, 4.4], [932.3, .10, 7.0], [1396.0, .05, 11.0]]:
					v += sin(TAU * float(row[0]) * t * (1.0 + .0012 * sin(TAU * 5.0 * t))) * float(row[1]) * exp(-t * float(row[2]))
				v = v * smoothstep(0.0, .003, t) + w * exp(-t * 300.0) * .10
			"heart":
				ph += TAU * (740.0 if u < .42 else 988.0) / SAMPLE_RATE
				ph2 = fmod(t, dur * .42)
				v = sin(ph) * exp(-ph2 * 11.0) * .34
		samples[i] = clampf(v, -.95, .95)
	return _make_wav(samples)

func play_whistle(pitch := 1.0) -> void:
	cue("whistle_call", -11., pitch)

## 이어서 주울수록 음이 올라간다
func play_coin(combo := 1, friend := false) -> void:
	if combo <= 1:
		_coin_base = vary()
	var semi: Array[float] = [0.0, 2.0, 4.0, 5.0, 7.0, 9.0, 11.0, 12.0]
	cue("coin_pickup", -13. if friend else -8., _coin_base * pow(2., semi[clampi(combo - 1, 0, 7)] / 12.), 48)

func play_coin_drop() -> void:
	cue("coin_drop", -10., vary(), 78)

func play_kiss_call() -> void:
	cue("catcall_psps", -9., vary())

func play_meow(pitch := 1.0, far := 0.0) -> void:
	cue("animal_cat_meow", -10. - far, pitch * vary(), 400)

func play_squeak(pitch := 1.0, far := 0.0) -> void:
	_play(_plaza_wav("squeak"), -10.0 - far, pitch * randf_range(.94, 1.08))

func play_purr() -> void:
	_play(_plaza_wav("purr"), -4.0)

func play_rummage() -> void:
	cue("rummage_bush", -8., vary(), 160)

func play_heart() -> void:
	_play(_plaza_wav("heart"), -8.0)

func play_horn() -> void:
	_play(_plaza_wav("horn"), -9.0)

## 동료의 울음소리: chirp 참새 · caw 까마귀 · gull 갈매기 · cluck 닭 · quack 오리 · hoot 부엉이 · honk 펭귄
## · squeak 쥐 · meow 고양이 · bark 개 · whistle 앵무새의 휘파람 흉내
func play_call(kind: String, far := 0.0, pitch := 1.0) -> void:
	if CALLS.has(kind):
		var db := -15. if kind in ["hoot","chirp"] else -10.
		cue(CALLS[kind], db - far, pitch * vary(), 250)
	else:
		_play(_plaza_wav(kind), -7.0 - far, pitch * vary())

## 엔딩의 소리: howl 확성기 울음 · rant 다다다 · gasp 헉 · pop 뿅 · roll 두구두구 · thud 쿵
## 소품의 소리: rustle 나뭇잎 · clang 가로등 · bell 동상
func play_scene(kind: String, db := -5.0, pitch := 1.0) -> void:
	_play(_plaza_wav(kind), db, pitch)

func play_fanfare(pitch := 1.0) -> void:
	_play(_plaza_wav("fanfare"), -4.0, pitch)
