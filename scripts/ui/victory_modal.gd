class_name VictoryModal
extends PanelContainer

signal next_chapter_requested(next_ch: int)
signal retry_requested
signal return_town_requested
signal closed

var _title_lbl: Label = null
var _body_lbl: RichTextLabel = null
var _next_btn: Button = null
var _retry_btn: Button = null
var _next_chapter_num: int = 0

func setup() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -290
	offset_right = 290
	offset_top = -170
	offset_bottom = 170
	visible = false

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.94, 0.87, 0.98)
	sb.border_color = Color(0.84, 0.64, 0.22, 0.96)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	add_theme_stylebox_override("panel", sb)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color("#19403e"))
	v.add_child(_title_lbl)

	_body_lbl = RichTextLabel.new()
	_body_lbl.bbcode_enabled = true
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_color_override("default_color", Color("#2a241b"))
	v.add_child(_body_lbl)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	_next_btn = Button.new()
	_next_btn.text = "直赴下一章"
	_next_btn.pressed.connect(func() -> void:
		var nc: int = _next_chapter_num
		close_modal()
		if nc > 0:
			next_chapter_requested.emit(nc)
	)
	row.add_child(_next_btn)

	_retry_btn = Button.new()
	_retry_btn.text = "再战本章"
	_retry_btn.pressed.connect(func() -> void:
		close_modal()
		retry_requested.emit()
	)
	row.add_child(_retry_btn)

	var home_btn: Button = Button.new()
	home_btn.text = "凯旋归镇"
	home_btn.pressed.connect(func() -> void:
		close_modal()
		return_town_requested.emit()
	)
	row.add_child(home_btn)

func show_victory(title: String, body_bbcode: String, next_chapter_num: int = 0, show_retry: bool = true) -> void:
	_title_lbl.text = title
	_body_lbl.text = body_bbcode
	_next_chapter_num = next_chapter_num
	_next_btn.visible = next_chapter_num > 0
	_retry_btn.visible = show_retry
	visible = true

func close_modal() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
