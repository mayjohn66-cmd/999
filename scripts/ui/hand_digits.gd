extends Control
class_name HandDigits
## Felt-pen hand-written numbers built from ui_hand_digits_atlas.png (ADR-026).
## Only `0-9 , / ₩ + - ×` and spaces are drawn; anything else is skipped.
## `reveal` (0..1) writes the glyphs left to right like a pen stroke.

const ATLAS: Texture2D = preload("res://assets/ui/ui_hand_digits_atlas.png")
const CELL := Vector2(128, 160)
const TOP := 22.0          # top of the digit ink inside a cell
const DIGIT_H := 116.0     # digit ink height in atlas pixels
# glyph -> [col, row, x0, x1] (vertical placement keeps the artist's cell layout)
const GLYPHS := {
	"0": [0, 0, 25, 102], "1": [1, 0, 43, 85], "2": [2, 0, 27, 101], "3": [3, 0, 27, 100],
	"4": [4, 0, 22, 105], "5": [5, 0, 28, 100], "6": [6, 0, 27, 101], "7": [7, 0, 27, 101],
	"8": [0, 1, 27, 100], "9": [1, 1, 27, 100], ",": [2, 1, 52, 76], "/": [3, 1, 39, 88],
	"₩": [4, 1, 14, 114], "+": [5, 1, 30, 97], "-": [6, 1, 34, 93], "×": [7, 1, 36, 92],
}

var text := "":
	set(v):
		if v == text:
			return
		text = v
		_relayout()
var glyph_h := 40.0:
	set(v):
		glyph_h = v
		_relayout()
var ink := Color("#20283c"):
	set(v):
		ink = v
		queue_redraw()
var reveal := 1.0:
	set(v):
		reveal = clampf(v, 0.0, 1.0)
		queue_redraw()
var underline := false
var underline_color := Color("#20283c")
var align_right := false
var max_width := 0.0  # > 0: shrink glyphs so the text fits (9 digit numbers).
var _scale := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func text_width(t: String, h: float) -> float:
	var s := h / DIGIT_H
	var w := 0.0
	for ch in t:
		if ch == " ":
			w += h * 0.32
		elif GLYPHS.has(ch):
			var g: Array = GLYPHS[ch]
			w += (float(g[3] - g[2]) + 6.0) * s
	return w

func _relayout() -> void:
	_scale = 1.0
	var w := text_width(text, glyph_h)
	if max_width > 0.0 and w > max_width:
		_scale = max_width / w
		w = max_width
	custom_minimum_size = Vector2(w, glyph_h * _scale * 1.25)
	queue_redraw()

func _draw() -> void:
	var h := glyph_h * _scale
	var s := h / DIGIT_H
	var total := text_width(text, glyph_h) * _scale
	var x := size.x - total if align_right else 0.0
	var x0 := x
	var chars: Array = []
	for ch in text:
		if ch == " " or GLYPHS.has(ch):
			chars.append(ch)
	var n := maxf(1.0, float(chars.size()))
	for i in chars.size():
		var ch: String = chars[i]
		if ch == " ":
			x += h * 0.32
			continue
		var g: Array = GLYPHS[ch]
		var gw := float(g[3] - g[2])
		var p := clampf(reveal * n - float(i), 0.0, 1.0)
		if p > 0.0:
			var src := Rect2(g[0] * CELL.x + g[2], g[1] * CELL.y, gw * p, CELL.y)
			var dst := Rect2(x, -TOP * s, gw * p * s, CELL.y * s)
			draw_texture_rect_region(ATLAS, dst, src, ink)
		x += (gw + 6.0) * s
	if underline and reveal > 0.0:
		var y := h + 4.0 * _scale
		var end := lerpf(x0, x0 + total, reveal)
		draw_line(Vector2(x0 - 2, y), Vector2(end, y - 1.5), underline_color, maxf(2.0, 3.0 * _scale), true)
