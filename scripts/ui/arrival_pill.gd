extends RefCounted
## ADR-039 2차: 공원 도착 · 보너스 알림 3단 (docs/references/arrival_toast_spec.png)
##  normal = 박스 없는 흰 글씨 + 먹선 · rare = 다크 리본 + 등급색 막대 · bonus = 노랑 배너 + 주황 꼬리표

const InkUI = preload("res://scripts/ui/ink_ui.gd")
const TIER_COLORS := [Color.WHITE, Color("#4ade80"), Color("#38bdf8"), Color("#c084fc"), Color("#ffd648")]

static func style_of(ev: Dictionary) -> String:
	var tier := int(ev.get("tier", 0))
	if bool(ev.get("is_double", false)) or str(ev.get("kind", "creature")) != "creature" or tier == 4 or str(ev.get("bait_found", "")) != "":
		return "bonus"
	return "rare" if tier > 0 else "normal"

static func build(ev: Dictionary) -> Control:
	var words := str(ev.get("headline", ""))
	var tier := clampi(int(ev.get("tier", 0)), 0, 4)
	var style := style_of(ev)
	if style == "normal":
		var open := InkUI.label(words, 30, Color.WHITE)
		InkUI.outline(open, 9, InkUI.INK, 2)
		open.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		return open
	var bonus := style == "bonus"
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", InkUI.sheet(InkUI.YELLOW if bonus else InkUI.SHEET, 6, 5 if bonus else 4))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var tint: Color = InkUI.ORANGE if bonus else TIER_COLORS[tier]
	if not bonus:
		var bar := ColorRect.new()
		bar.color = tint
		bar.custom_minimum_size.x = 8
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#f3efe8")
	frame.border_color = InkUI.INK if bonus else tint
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6 if bonus else 22)
	frame.set_content_margin_all(2)
	card.add_theme_stylebox_override("panel", frame)
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var photo := TextureRect.new()
	photo.texture = ModelPhoto.creature(str(ev.get("creature_id", "")))
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.size = Vector2(76, 76)        # the studio shot leaves wide margins: zoom in on the animal
	photo.position = Vector2(-18, -17)
	var window := Control.new()
	window.custom_minimum_size = Vector2(40, 40)
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(photo)
	card.add_child(window)
	row.add_child(card)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	var tag := InkUI.label(("유일!" if tier == 4 and not bool(ev.get("is_double", false)) else "보너스!") if bonus else IncData.TIER_LABELS[tier],
		13, Color.WHITE if bonus else InkUI.INK)
	var chip := StyleBoxFlat.new()
	chip.bg_color = tint
	chip.set_corner_radius_all(4)
	chip.content_margin_left = 7
	chip.content_margin_right = 7
	tag.add_theme_stylebox_override("normal", chip)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(tag)
	col.add_child(InkUI.label(words, 20, InkUI.INK if bonus else InkUI.OFFWHITE))
	var end := Control.new()
	end.custom_minimum_size.x = 6
	end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(end)
	return p
