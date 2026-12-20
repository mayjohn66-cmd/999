extends RefCounted
class_name FoodArt

## ============================================================================
## 먹이 9종(1~3칸) 카툰 SVG 일러스트 텍스처 빌더 (Godot ThorVG 내장 래스터라이저 활용)
## - 각 먹이의 실제 크기(1칸 정사각 / 2칸 중형 / 3칸 길쭉) 비율에 맞춰 선명한 2D 이미지 생성!
## ============================================================================

static var _cache: Dictionary = {}

const FOOD_BG_COLORS: Dictionary = {
	"bread_white": Color("#3b2f21"),
	"bread_salt": Color("#42311b"),
	"bread_soboro": Color("#44301a"),
	"bread_baguette": Color("#472c18"),
	"snack_shrimp": Color("#3f2420"),
	"snack_chips": Color("#3d351a"),
	"snack_popcorn": Color("#422229"),
	"feed_kibble": Color("#332520"),
	"feed_cheese": Color("#423718"),
	"feed_tuna": Color("#1a2f42"),
}

const FOOD_SVGS: Dictionary = {
	"bread_white": '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="64" viewBox="0 0 64 56"><rect x="10" y="15" width="44" height="33" rx="8" fill="#d48c46" stroke="#1e1e24" stroke-width="3.2"/><rect x="14" y="19" width="36" height="25" rx="5" fill="#f7e7c6"/><path d="M12 17 Q32 4 52 17" fill="#d48c46" stroke="#1e1e24" stroke-width="3.2"/></svg>',
	"bread_soboro": '<svg xmlns="http://www.w3.org/2000/svg" width="150" height="64" viewBox="0 0 120 56"><ellipse cx="60" cy="32" rx="46" ry="18" fill="#e8b46a" stroke="#1e1e24" stroke-width="3.2"/><path d="M18 30 Q60 6 102 30" fill="#c7813a" stroke="#1e1e24" stroke-width="3.2"/><circle cx="40" cy="22" r="4" fill="#a8652a"/><circle cx="56" cy="17" r="4.5" fill="#a8652a"/><circle cx="72" cy="19" r="4" fill="#a8652a"/><circle cx="86" cy="25" r="3.5" fill="#a8652a"/><circle cx="30" cy="28" r="3" fill="#a8652a"/></svg>',
	"bread_salt": '<svg xmlns="http://www.w3.org/2000/svg" width="150" height="64" viewBox="0 0 120 56"><ellipse cx="60" cy="30" rx="48" ry="18" fill="#e6a13a" stroke="#1e1e24" stroke-width="3.2"/><path d="M36 15 Q42 30 36 45 M60 12 Q66 30 60 48 M84 15 Q90 30 84 45" stroke="#b36b16" stroke-width="3.2" fill="none"/><circle cx="52" cy="23" r="2.8" fill="#ffffff"/><circle cx="67" cy="26" r="2.8" fill="#ffffff"/><circle cx="75" cy="21" r="2.4" fill="#ffffff"/></svg>',
	"bread_baguette": '<svg xmlns="http://www.w3.org/2000/svg" width="230" height="64" viewBox="0 0 184 56"><rect x="8" y="14" width="168" height="28" rx="14" fill="#d9822b" stroke="#1e1e24" stroke-width="3.2"/><path d="M36 17 L52 39 M72 17 L88 39 M108 17 L124 39 M144 17 L160 39" stroke="#f7d794" stroke-width="4.2" stroke-linecap="round"/></svg>',
	"snack_shrimp": '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="64" viewBox="0 0 64 56"><rect x="14" y="8" width="36" height="40" rx="5" fill="#e76f51" stroke="#1e1e24" stroke-width="3.2"/><rect x="18" y="18" width="28" height="18" rx="3" fill="#ffd166"/><path d="M23 27 L41 27" stroke="#c92a2a" stroke-width="3.8" stroke-linecap="round"/></svg>',
	"snack_chips": '<svg xmlns="http://www.w3.org/2000/svg" width="150" height="64" viewBox="0 0 120 56"><rect x="14" y="10" width="92" height="36" rx="7" fill="#3a86ff" stroke="#1e1e24" stroke-width="3.2"/><ellipse cx="60" cy="28" rx="22" ry="11" fill="#ffe066" stroke="#b37400" stroke-width="2.5"/><path d="M22 14 L26 22 M96 14 L92 22" stroke="#ffffff" stroke-width="2.6"/></svg>',
	"snack_popcorn": '<svg xmlns="http://www.w3.org/2000/svg" width="230" height="64" viewBox="0 0 184 56"><polygon points="34,20 150,20 138,50 46,50" fill="#ffffff" stroke="#1e1e24" stroke-width="3.2"/><path d="M58 20 L62 50 M84 20 L84 50 M106 20 L106 50 M128 20 L124 50" stroke="#e63946" stroke-width="8"/><circle cx="54" cy="17" r="9" fill="#fff3b0" stroke="#1e1e24" stroke-width="2.6"/><circle cx="76" cy="14" r="10" fill="#ffe066" stroke="#1e1e24" stroke-width="2.6"/><circle cx="102" cy="15" r="10" fill="#fff3b0" stroke="#1e1e24" stroke-width="2.6"/><circle cx="128" cy="17" r="9" fill="#ffe066" stroke="#1e1e24" stroke-width="2.6"/></svg>',
	"feed_kibble": '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="64" viewBox="0 0 64 56"><polygon points="10,44 18,22 46,22 54,44" fill="#4ea8de" stroke="#1e1e24" stroke-width="3.2"/><circle cx="26" cy="20" r="5" fill="#8d5b34" stroke="#1e1e24" stroke-width="2.2"/><circle cx="36" cy="18" r="5" fill="#a66e44" stroke="#1e1e24" stroke-width="2.2"/><circle cx="32" cy="23" r="5" fill="#704626" stroke="#1e1e24" stroke-width="2.2"/></svg>',
	"feed_cheese": '<svg xmlns="http://www.w3.org/2000/svg" width="150" height="64" viewBox="0 0 120 56"><polygon points="16,44 98,44 106,16 32,12" fill="#ffd166" stroke="#1e1e24" stroke-width="3.2"/><circle cx="46" cy="30" r="6" fill="#d99b1e"/><circle cx="76" cy="24" r="5" fill="#d99b1e"/><circle cx="84" cy="36" r="4" fill="#d99b1e"/></svg>',
	"feed_tuna": '<svg xmlns="http://www.w3.org/2000/svg" width="230" height="64" viewBox="0 0 184 56"><rect x="14" y="14" width="156" height="30" rx="8" fill="#4ea8de" stroke="#1e1e24" stroke-width="3.2"/><ellipse cx="92" cy="14" rx="78" ry="6" fill="#dce5f2" stroke="#1e1e24" stroke-width="2.6"/><path d="M58 30 Q92 18 122 30 Q92 42 58 30 Z" fill="#ffd166" stroke="#1e1e24" stroke-width="2.2"/><polygon points="122,30 134,23 134,37" fill="#ffd166" stroke="#1e1e24" stroke-width="2.2"/></svg>',
}

static func get_bg_color(bait_id: String) -> Color:
	return FOOD_BG_COLORS.get(bait_id, Color("#242b3d"))

static func get_texture(bait_id: String) -> Texture2D:
	if _cache.has(bait_id):
		return _cache[bait_id]
	var svg_str: String = str(FOOD_SVGS.get(bait_id, FOOD_SVGS["bread_white"]))
	var img := Image.new()
	var err: int = img.load_svg_from_string(svg_str, 1.5)
	if err == OK and not img.is_empty():
		var tex := ImageTexture.create_from_image(img)
		_cache[bait_id] = tex
		return tex
	# 안전 폴백: 단색 사각형
	var fb := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	fb.fill(IncData.get_bait(bait_id)["color"])
	var fb_tex := ImageTexture.create_from_image(fb)
	_cache[bait_id] = fb_tex
	return fb_tex
