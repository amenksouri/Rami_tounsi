class_name ChatPanel
extends PanelContainer
## Text chat, used in the waiting room and at the table.

var _log := RichTextLabel.new()
var _line := LineEdit.new()

func _ready() -> void:
	custom_minimum_size = Vector2(330, 0)
	add_theme_stylebox_override("panel", Look.box(Color(0.09, 0.06, 0.05, 0.95), Look.GOLD.darkened(0.35), 2, 12, 12))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	_log.custom_minimum_size = Vector2(300, 190)
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 16)
	col.add_child(_log)
	var quick := HFlowContainer.new()
	for p in Net.PHRASES:
		var b := Look.button(p, func(): Net.chat(p))
		b.add_theme_font_size_override("font_size", 13)
		quick.add_child(b)
	col.add_child(quick)
	_line.placeholder_text = Loc.t("chat_hint")
	_line.max_length = Net.CHAT_MAX
	_line.keep_editing_on_text_submit = true
	_line.text_submitted.connect(func(t):
		Net.chat(t)
		_line.clear())
	col.add_child(_line)
	if Look.phone:                    # stay above the on-screen keyboard
		col.move_child(_line, 0)
		_log.custom_minimum_size.y = 130
	for m in Net.chat_log:
		_add(m.name, m.text)
	Net.said.connect(func(_s, who, text): _add(who, text))

func _add(who: String, text: String) -> void:
	# add_text never interprets markup, so messages cannot restyle the panel
	_log.push_color(Look.GOLD)
	_log.add_text(who + " : ")
	_log.pop()
	_log.add_text(text + "\n")

func focus() -> void:
	_line.grab_focus()
	_line.edit()

func has_text_focus() -> bool:
	return _line.has_focus()
