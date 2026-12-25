extends RefCounted
## ADR-034 대화 연출용 출연진 · 이벤트 대본 (JUICE 쪽 표현 데이터).
## 게임 결과(choose_event_option)는 IMPL 그대로이고, 여기서는 "누가 어떤 얼굴로 무슨 말을 하는지"와
## 선택지 보상 칩만 정한다. IMPL이 이벤트 데이터에 `lines` / `choices`를 넣으면 그쪽이 우선한다.

const GREEN := Color("#3ADC9A")
const GOLD := Color("#FFCC38")
const COST := Color("#FF6B6B")

## 시그니처 컬러: 하단 바 상단 4px 선 · 이름표 리본 · ▼ NEXT 도장
const CAST := {
	"baker": {"name": "괴짜 빵장인", "aff": "모이동 골목빵집", "color": Color("#F27E34"),
		"portrait": "npc_baker", "card": "ui_bizcard_baker"},
	"rider": {"name": "시속 8km 야쿠르트 소녀", "aff": "구구르트 구포지점 · 안전운전", "color": Color("#FFC220"),
		"portrait": "npc_rider", "card": "ui_bizcard_rider"},
	"police": {"name": "여순경", "aff": "구포경찰서", "color": Color("#3B82F6"),
		"portrait": "", "card": "ui_bizcard_police"},
	"mayor": {"name": "구포구청장", "aff": "구포구청", "color": Color("#EF4444"),
		"portrait": "", "card": "ui_bizcard_mayor"},
	"gugu": {"name": "김구구", "aff": "302호 · 쉬었음 청년", "color": Color("#2ECC71"),
		"portrait": "", "card": "", "monologue": true},
	"grandma": {"name": "동네 할머니", "aff": "골목 평상", "color": Color("#E9C98F"),
		"portrait": "", "card": ""},
}

const SCRIPTS := {
	"grandma_basket": {
		"lines": [
			{"speaker": "gugu", "text": "집으로 돌아가는 골목. 빵봉투가 아까부터 찢어질 듯 아슬아슬하다..."},
			{"speaker": "grandma", "text": "\"학생, 빵봉투가 찢어지겠네. 이거 써!\""},
		],
		"choices": [
			{"text": "\"감사합니다!\"", "chips": [["가방 영구 +1칸", "green"]]},
			{"text": "\"빵만 주셔도...\"", "chips": [["소금빵 +2개", "gold"]]},
		],
	},
	"rider_bag": {
		"cast": {"right": "rider"},
		"lines": [
			{"speaker": "rider", "expr": "wink", "text": "\"편의점 앞에서 잠깐 쉬는 중이에요~ 남는 보온백 하나 있는데, 싸게 넘겨드릴까요?\""},
			{"speaker": "gugu", "text": "(보온백이면 먹이 가방이 한 칸 더 늘어난다...)"},
			{"speaker": "rider", "expr": "neutral", "text": "\"단, 비둘기한테 먹이기 전엔 안전거리 3m 확보! 약속이죠?\""},
		],
		"choices": [
			{"text": "₩2,500 주고 사기", "chips": [["-₩2,500", "cost"], ["가방 영구 +1칸", "green"]], "need_money": 2500},
			{"text": "거절하고 길가 택배 줍기", "chips": [["무료 장비 +1개", "gold"]]},
		],
	},
	"cat_meeting": {
		"lines": [
			{"speaker": "gugu", "text": "자취방 앞 골목에 동네 대장 삼색냥과 길냥이들이 둥글게 모여 회의 중이다!"},
			{"speaker": "gugu", "text": "(참치 캔이 하나 남아 있긴 한데...)"},
		],
		"choices": [
			{"text": "참치 나눠주기", "chips": [["내일 보은 +2배", "green"]]},
			{"text": "조용히 지나가기", "chips": [["+₩3,500", "gold"]]},
		],
	},
}

static func chip_color(kind: Variant) -> Color:
	if kind is Color:
		return kind
	match str(kind):
		"green": return GREEN
		"cost": return COST
	return GOLD

static func speaker(id: String) -> Dictionary:
	if CAST.has(id):
		return CAST[id]
	return {"name": id, "aff": "", "color": GOLD, "portrait": "", "card": ""}

## 이벤트 → 대화 대본. 데이터에 lines가 있으면 그대로, 없으면 위 대본, 그것도 없으면 title/desc로 만든다.
static func script_for(ev: Dictionary) -> Dictionary:
	var id := str(ev.get("id", ""))
	if ev.has("lines"):
		return {"cast": ev.get("cast", {}), "lines": ev.lines, "choices": ev.get("choices", _choices_from_labels(ev))}
	if SCRIPTS.has(id):
		return SCRIPTS[id]
	return {
		"lines": [{"speaker": "gugu", "text": str(ev.get("desc", ev.get("title", "")))}],
		"choices": _choices_from_labels(ev),
	}

## "문구 (보상!)" 꼴 라벨을 행동 문구 + 칩으로 나눈다.
static func _choices_from_labels(ev: Dictionary) -> Array:
	var out := []
	for key in ["opt_a_label", "opt_b_label"]:
		var raw := str(ev.get(key, ""))
		var text := raw
		var chips := []
		var open := raw.rfind("(")
		if open > 0 and raw.ends_with(")"):
			text = raw.substr(0, open).strip_edges()
			chips.append([raw.substr(open + 1, raw.length() - open - 2).trim_suffix("!").strip_edges(), "gold"])
		out.append({"text": text, "chips": chips})
	return out
