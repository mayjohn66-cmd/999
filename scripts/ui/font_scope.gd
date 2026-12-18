extends Node
class_name FontScope
## ui_layout_spec v3.8: per-device digital fonts. Every Control under the scope root that
## uses the paper fonts (Jua → regular, BlackHanSans → bold) or no font override is
## switched to the device font, including nodes the pages rebuild later.
##   phone screens  → Pretendard Medium / Bold
##   laptop screen  → NanumGothic Regular / Bold

const JUA := preload("res://assets/fonts/Jua-Regular.ttf")
const BLACK_HAN := preload("res://assets/fonts/BlackHanSans-Regular.ttf")
const PHONE_REGULAR := preload("res://assets/fonts/Pretendard-Medium.otf")
const PHONE_BOLD := preload("res://assets/fonts/Pretendard-Bold.otf")
const LAPTOP_REGULAR := preload("res://assets/fonts/NanumGothic-Regular.ttf")
const LAPTOP_BOLD := preload("res://assets/fonts/NanumGothic-Bold.ttf")

## Nodes (and their subtrees) tagged with this meta keep their paper font.
const KEEP_META := &"paper_font"

var regular: Font
var bold: Font
var _root: Node
var _pending: Array[Node] = []
var _queued := false

static func attach(root: Node, regular_font: Font, bold_font: Font) -> FontScope:
	var s := FontScope.new()
	s.name = "FontScope"
	s.regular = regular_font
	s.bold = bold_font
	s._root = root
	root.add_child(s)
	return s

static func phone(root: Node) -> FontScope:
	return attach(root, PHONE_REGULAR, PHONE_BOLD)

static func laptop(root: Node) -> FontScope:
	return attach(root, LAPTOP_REGULAR, LAPTOP_BOLD)

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	apply(_root)

func _on_node_added(n: Node) -> void:
	if n is Control and _root.is_ancestor_of(n):
		_pending.append(n)
		if not _queued:
			_queued = true
			_flush.call_deferred()

func _flush() -> void:
	_queued = false
	for n in _pending:
		if is_instance_valid(n) and n.is_inside_tree():
			_apply_one(n as Control)
	_pending.clear()

func apply(n: Node) -> void:
	if n is Control:
		_apply_one(n)
	for c in n.get_children():
		apply(c)

func _kept(c: Node) -> bool:
	var n := c
	while n and n != _root:
		if n.has_meta(KEEP_META):
			return true
		n = n.get_parent()
	return false

func _apply_one(c: Control) -> void:
	if not (c is Label or c is Button or c is LineEdit or c is RichTextLabel):
		return
	if _kept(c):
		return
	var key := &"normal_font" if c is RichTextLabel else &"font"
	if c.has_theme_font_override(key):
		var f := c.get_theme_font(key)
		if f == BLACK_HAN:
			c.add_theme_font_override(key, bold)
		elif f == JUA:
			c.add_theme_font_override(key, regular)
	else:
		c.add_theme_font_override(key, regular)
