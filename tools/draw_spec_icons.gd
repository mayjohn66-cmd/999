extends SceneTree
## 폰 "내 스펙" 카드 열두 장의 그림을 그린다 → assets/ui/ui_spec_<능력>.png (128×128)
##   HOME=$(mktemp -d) godot --headless --path . -s res://tools/draw_spec_icons.gd
## 이름은 player_upgrades.csv의 stat_key다. 굵은 먹선(6px)에 단색을 채우는 그림체로 통일했다.

const INK := "#1e1e24"
const NOTE := "<ellipse cx='%s' cy='%s' rx='15' ry='12' transform='rotate(-22 %s %s)' fill='%s'/>"

func _initialize() -> void:
	var bad := 0
	for stat: String in ART:
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='128' height='128' viewBox='0 0 128 128'>" \
			+ "<g stroke='%s' stroke-width='6' stroke-linejoin='round' stroke-linecap='round' fill='none'>%s</g></svg>" % [INK, ART[stat]]
		var img := Image.new()
		if img.load_svg_from_string(svg, 4.) != OK:
			bad += 1
			push_error("그리지 못함: " + stat)
			continue
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/ui/ui_spec_%s.png" % stat)
	for def in IncData.upgrades():
		if not ART.has(def.stat):
			bad += 1
			push_error("그림이 없는 능력: " + def.stat)
	print("내 스펙 그림 %d장" % ART.size())
	quit(1 if bad else 0)

## 동전: 가운데 원화 표시까지 (x, y, 반지름)
static func _coin(x: float, y: float, r: float) -> String:
	var k := r / 18.
	return "<circle cx='%s' cy='%s' r='%s' fill='#ffd23f'/>" % [x, y, r] \
		+ "<path transform='translate(%s %s) scale(%s)' stroke='#9a5b00' stroke-width='3.6' d='M-9 -6 L-5 7 L0 -5 L5 7 L9 -6 M-11 0 H11'/>" % [x, y, k]

static func _star(x: float, y: float, r: float, color := "#ffffff") -> String:
	var q := r * .26
	return "<path stroke-width='4.5' fill='%s' d='M%s %s L%s %s L%s %s L%s %s L%s %s L%s %s L%s %s L%s %s Z'/>" % [color,
		x, y - r, x + q, y - q, x + r, y, x + q, y + q, x, y + r, x - q, y + q, x - r, y, x - q, y - q]

static var ART := {
	# 스텟
	"player_move_speed": "<path stroke-width='5' d='M8 52 H22 M4 68 H20 M10 84 H22'/>"
		+ "<path fill='#ff6a4d' d='M36 36 L60 32 C63 48 76 55 89 61 C104 67 116 70 116 88 H32 C30 70 37 54 36 36 Z'/>"
		+ "<path stroke='#ffffff' stroke-width='7' d='M52 84 L66 62'/><path stroke='#ffffff' stroke-width='5' d='M70 84 L80 68'/>"
		+ "<path stroke-width='5' d='M67 47 L74 39 M78 54 L85 46 M90 60 L96 53'/>"
		+ "<path fill='#ffffff' d='M30 86 H116 Q121 86 120 93 Q117 104 106 104 H40 Q28 104 28 93 Q28 86 32 86 Z'/>",
	"coin_pickup_radius": "<path fill='#f1463c' d='M26 44 V72 A38 38 0 0 0 102 72 V44 H78 V72 A14 14 0 0 1 50 72 V44 Z'/>"
		+ "<path fill='#ffffff' d='M26 44 H50 V60 H26 Z M78 44 H102 V60 H78 Z'/>" + _coin(64, 24, 15)
		+ "<path stroke-width='5' d='M34 32 L28 22 M94 32 L100 22'/>",
	"rummage_coin_mult": "<path stroke-width='21' d='M82 82 L107 107'/><path stroke='#d8924a' stroke-width='10' d='M82 82 L107 107'/>"
		+ "<circle cx='54' cy='54' r='37' fill='#dff3ff'/>" + _coin(54, 55, 20) + "<path stroke='#ffffff' stroke-width='5' d='M28 48 A28 28 0 0 1 42 29'/>"
		+ _star(104, 28, 15, "#ffe884"),
	"rummage_cooldown_mult": "<path fill='#ffd23f' d='M54 12 H74 V26 H54 Z'/><path stroke-width='7' d='M96 34 L104 26'/>"
		+ "<circle cx='64' cy='72' r='43' fill='#ffffff'/><path stroke='none' fill='#ff8d6b' d='M64 72 V40 A32 32 0 0 1 91.7 88 Z'/>"
		+ "<path stroke-width='5' d='M64 38 V43 M98 72 H93 M64 106 V101 M30 72 H35'/><path stroke-width='7' d='M64 72 V48 M64 72 L82 82'/>",
	# 먹이
	"extra_throw_pieces": "<g fill='#f7c274' stroke-width='5'><circle cx='64' cy='26' r='10'/><circle cx='44' cy='40' r='11'/><circle cx='84' cy='40' r='11'/>"
		+ "<circle cx='30' cy='60' r='11'/><circle cx='98' cy='60' r='11'/><circle cx='64' cy='52' r='13'/><circle cx='47' cy='68' r='12'/><circle cx='81' cy='68' r='12'/></g>"
		+ "<path fill='#ffd9b8' d='M12 66 C10 88 24 114 48 116 H82 C104 114 118 90 116 66 C110 62 104 66 102 74 C92 86 78 82 64 82 C50 82 36 86 26 74 C24 66 18 62 12 66 Z'/><path stroke-width='4.5' d='M42 94 C43 101 45 105 48 109 M57 95 V110 M71 95 V110 M86 94 C85 101 83 105 80 109'/>",
	"throw_cooldown_mult": "<path stroke-width='5' d='M10 34 H32 M4 58 H24 M12 96 H32'/><path fill='#ffcf2e' d='M80 8 L38 68 H64 L50 120 L104 52 H74 L92 8 Z'/>",
	"pigeons_per_piece_bonus": "<g stroke='#ff8a4c' stroke-width='7'><path d='M42 50 C32 40 52 32 42 18'/><path d='M64 46 C54 34 74 26 64 10'/><path d='M86 50 C76 40 96 32 86 18'/></g>"
		+ "<path fill='#f3b45a' d='M16 84 C14 66 34 60 64 60 C94 60 114 66 112 84 C112 92 108 94 106 96 V106 Q106 114 98 114 H30 Q22 114 22 106 V96 C20 94 16 92 16 84 Z'/>"
		+ "<path stroke='#fff0c9' stroke-width='6' d='M40 74 L34 88 M66 72 L60 88 M92 74 L86 88'/>",
	"bait_stack_bonus": "<path fill='#e9a24c' d='M70 62 L88 18 Q94 8 104 13 Q113 18 109 28 L95 64 Z'/><path stroke-width='4' d='M92 28 L102 32 M87 42 L97 46'/>"
		+ "<path fill='#7fd1ae' d='M22 54 H98 L104 116 H16 Z'/><path d='M42 68 V46 A18 18 0 0 1 78 46 V68'/>"
		+ "<circle cx='98' cy='98' r='21' fill='#ff6f0f'/><path stroke='#ffffff' stroke-width='7' d='M88 98 H108 M98 88 V108'/>",
	# 휘파람
	"whistle_radius": "<path fill='#38b0ee' d='M44 90 V28 C48 42 66 44 64 64 C60 54 52 52 50 52 V92 Z'/>" + NOTE % [35, 92, 35, 92, "#38b0ee"]
		+ "<g stroke='#38b0ee' stroke-width='7'><path d='M76 46 A32 32 0 0 1 76 90'/><path d='M90 34 A50 50 0 0 1 90 102'/><path d='M104 22 A68 68 0 0 1 104 114'/></g>",
	"whistle_fever_mult": "<path fill='#ff6236' d='M66 6 C70 32 104 46 104 80 A40 40 0 0 1 24 80 C24 60 38 52 40 34 C50 40 54 48 54 56 C64 46 68 26 66 6 Z'/>"
		+ "<path fill='#ffffff' stroke-width='5' d='M66 100 V58 L92 53 V94 M66 68 L92 63'/><g stroke-width='5'>"
		+ "<ellipse cx='58' cy='101' rx='11' ry='9' fill='#ffffff'/><ellipse cx='84' cy='95' rx='11' ry='9' fill='#ffffff'/></g>",
	"whistle_fever_duration": "<path fill='#b58cf2' d='M42 86 V20 C47 38 72 40 68 66 C64 53 54 50 48 50 V88 Z'/>" + NOTE % [32, 88, 32, 88, "#b58cf2"]
		+ "<circle cx='90' cy='88' r='29' fill='#ffffff'/><path stroke-width='6' d='M90 70 V88 L103 95'/>",
	"whistle_coin_mult": "<path fill='#ffcf2e' d='M42 92 V32 L100 20 V80 H92 V44 L50 53 V92 Z'/>" + NOTE % [35, 94, 35, 94, "#ffcf2e"] + NOTE % [85, 83, 85, 83, "#ffcf2e"]
		+ _star(20, 30, 14, "#ffffff") + _star(108, 108, 13, "#ffffff"),
}
