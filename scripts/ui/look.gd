class_name Look
extends RefCounted
## Shared interface style.

const GOLD := Color(0.93, 0.74, 0.36)
const CREAM := Color(0.97, 0.93, 0.84)
const RED := Color(0.62, 0.1, 0.13)

static var phone := false      # bigger buttons and touch-friendly layout

static func is_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "phone" in OS.get_cmdline_user_args()

static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 10, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var bg := Color(0.11, 0.07, 0.06, 0.94)
	t.set_stylebox("panel", "PanelContainer", box(bg, GOLD.darkened(0.35), 2, 14, 22))
	for st in [["normal", RED], ["hover", RED.lightened(0.14)], ["pressed", RED.darkened(0.25)], ["disabled", Color(0.25, 0.21, 0.2, 0.75)], ["hover_pressed", RED]]:
		for type in ["Button", "OptionButton"]:
			var b := box(st[1], GOLD.darkened(0.2) if st[0] != "disabled" else Color(0.4, 0.35, 0.3, 0.6), 1, 8, 8)
			b.content_margin_left = 16
			b.content_margin_right = 16
			t.set_stylebox(st[0], type, b)
			if type == "OptionButton":
				t.set_stylebox(st[0] + "_mirrored", type, b)      # same look in right-to-left screens
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(st, "CheckBox", box(Color(1, 1, 1, 0.09), Color.TRANSPARENT, 0, 6, 6))
	for type in ["Button", "OptionButton", "CheckBox", "Label", "LineEdit"]:
		t.set_color("font_color", type, CREAM)
	t.set_stylebox("focus", "Button", box(Color.TRANSPARENT, GOLD, 2, 8, 8))
	t.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.03, 0.03), GOLD.darkened(0.4), 1, 8, 9))
	t.set_color("default_color", "RichTextLabel", CREAM)
	return t

## Arabic letters for the Tunisian texts and the chat; browsers have no system fonts to fall back on.
static func add_arabic() -> void:
	ThemeDB.fallback_font.fallbacks = [load("res://assets/fonts/Vazirmatn-Regular.woff2")] as Array[Font]

static func title_font() -> Font:
	if Loc.lang == "tn":
		return load("res://assets/fonts/Vazirmatn-Bold.woff2")
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Liberation Serif", "serif"])
	f.font_weight = 700
	return f

static func label(text: String, size := 18, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, action: Callable, width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = width
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b
