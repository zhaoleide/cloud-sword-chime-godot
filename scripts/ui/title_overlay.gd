class_name TitleOverlay
extends Control

signal continue_requested
signal new_game_requested
signal settings_changed

var _font: Font = null
var _slot_btns: Array[Button] = []
var _slot_summary_lbl: Label = null
var _delete_slot_btn: Button = null
var _continue_btn: Button = null
var _new_btn: Button = null
var _bgm_btn: Button = null
var _sfx_btn: Button = null
var _sens_slider: HSlider = null
var _sens_lbl: Label = null

func setup(font: Font) -> void:
	_font = font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	# Soft mist backdrop leaving the live 3D town softly visible behind
	var mist: ColorRect = ColorRect.new()
	mist.color = Color(0.05, 0.11, 0.13, 0.56)
	add_child(mist)
	mist.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 500)
	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = Color(0.96, 0.93, 0.86, 0.95)
	card_sb.border_color = Color(0.76, 0.58, 0.22, 0.95)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(14)
	card_sb.content_margin_left = 32
	card_sb.content_margin_right = 32
	card_sb.content_margin_top = 24
	card_sb.content_margin_bottom = 22
	card_sb.shadow_color = Color(0.02, 0.06, 0.08, 0.45)
	card_sb.shadow_size = 18
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	# Title Crest
	var crest: Label = Label.new()
	crest.text = "— 仙途三界 · 剑鸣九霄 —"
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.add_theme_font_size_override("font_size", 13)
	crest.add_theme_color_override("font_color", Color("#256b67"))
	v.add_child(crest)

	var title_lbl: Label = Label.new()
	title_lbl.text = "云  剑  鸣"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 50)
	title_lbl.add_theme_color_override("font_color", Color("#173b3a"))
	title_lbl.add_theme_color_override("font_outline_color", Color("#e6c470"))
	title_lbl.add_theme_constant_override("outline_size", 3)
	v.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "国风水墨动作修仙 · 四界十二章 · 五大秘境 · 精英词缀 · 三档位存档"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", Color("#514534"))
	v.add_child(sub_lbl)

	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)

	# 3-slot save switcher
	var slot_row: HBoxContainer = HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 8)
	v.add_child(slot_row)
	_slot_btns.clear()
	for s_i: int in range(1, GameState.MAX_SAVE_SLOTS + 1):
		var sb: Button = Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 48)
		var cap_slot: int = s_i
		sb.pressed.connect(func() -> void:
			GameState.select_save_slot(cap_slot)
			refresh_state()
		)
		slot_row.add_child(sb)
		_slot_btns.append(sb)

	_slot_summary_lbl = Label.new()
	_slot_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_summary_lbl.add_theme_font_size_override("font_size", 12)
	_slot_summary_lbl.add_theme_color_override("font_color", Color("#3a3329"))
	v.add_child(_slot_summary_lbl)

	var btn_box: VBoxContainer = VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 8)
	v.add_child(btn_box)

	_continue_btn = Button.new()
	_continue_btn.text = "继续修行（档位 1）"
	_continue_btn.custom_minimum_size = Vector2(0, 44)
	_style_btn(_continue_btn, Color("#1e625e"), Color("#e0b84c"), 16)
	_continue_btn.pressed.connect(func() -> void: continue_requested.emit())
	btn_box.add_child(_continue_btn)

	var new_row: HBoxContainer = HBoxContainer.new()
	new_row.add_theme_constant_override("separation", 8)
	btn_box.add_child(new_row)

	_new_btn = Button.new()
	_new_btn.text = "踏入仙途"
	_new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_btn.custom_minimum_size = Vector2(0, 42)
	_style_btn(_new_btn, Color("#9e5a22"), Color("#e3be68"), 15)
	_new_btn.pressed.connect(func() -> void: new_game_requested.emit())
	new_row.add_child(_new_btn)

	_delete_slot_btn = Button.new()
	_delete_slot_btn.text = "清空当前档位"
	_delete_slot_btn.custom_minimum_size = Vector2(126, 42)
	_style_btn(_delete_slot_btn, Color("#7d3328"), Color("#c99d4a"), 13)
	_delete_slot_btn.pressed.connect(func() -> void:
		if GameState.delete_save_slot(GameState.active_save_slot):
			GameState.notice_requested.emit("已清空档位 %d 存档" % GameState.active_save_slot)
		refresh_state()
	)
	new_row.add_child(_delete_slot_btn)

	# Inline audio & camera sensitivity panel
	var opt_panel: PanelContainer = PanelContainer.new()
	var opt_sb: StyleBoxFlat = StyleBoxFlat.new()
	opt_sb.bg_color = Color(0.90, 0.86, 0.78, 0.90)
	opt_sb.border_color = Color(0.72, 0.62, 0.42, 0.65)
	opt_sb.set_border_width_all(1)
	opt_sb.set_corner_radius_all(8)
	opt_sb.content_margin_left = 14
	opt_sb.content_margin_right = 14
	opt_sb.content_margin_top = 8
	opt_sb.content_margin_bottom = 8
	opt_panel.add_theme_stylebox_override("panel", opt_sb)
	v.add_child(opt_panel)

	var opt_v: VBoxContainer = VBoxContainer.new()
	opt_v.add_theme_constant_override("separation", 6)
	opt_panel.add_child(opt_v)

	var audio_row: HBoxContainer = HBoxContainer.new()
	audio_row.alignment = BoxContainer.ALIGNMENT_CENTER
	audio_row.add_theme_constant_override("separation", 10)
	opt_v.add_child(audio_row)

	_bgm_btn = Button.new()
	_bgm_btn.custom_minimum_size = Vector2(180, 32)
	_bgm_btn.pressed.connect(func() -> void:
		var m: bool = not XianxiaAudio.is_bgm_muted()
		XianxiaAudio.set_bgm_muted(m)
		GameState.bgm_muted = m
		refresh_state()
		settings_changed.emit()
	)
	audio_row.add_child(_bgm_btn)

	_sfx_btn = Button.new()
	_sfx_btn.custom_minimum_size = Vector2(180, 32)
	_sfx_btn.pressed.connect(func() -> void:
		var m: bool = not XianxiaAudio.is_sfx_muted()
		XianxiaAudio.set_sfx_muted(m)
		GameState.sfx_muted = m
		refresh_state()
		settings_changed.emit()
	)
	audio_row.add_child(_sfx_btn)

	var sens_row: HBoxContainer = HBoxContainer.new()
	sens_row.add_theme_constant_override("separation", 10)
	opt_v.add_child(sens_row)

	_sens_lbl = Label.new()
	_sens_lbl.custom_minimum_size = Vector2(150, 0)
	_sens_lbl.add_theme_font_size_override("font_size", 13)
	_sens_lbl.add_theme_color_override("font_color", Color("#2d2720"))
	sens_row.add_child(_sens_lbl)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.4
	_sens_slider.max_value = 2.0
	_sens_slider.step = 0.05
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.value_changed.connect(func(val: float) -> void:
		GameState.camera_sensitivity = clampf(val, 0.4, 2.0)
		_sens_lbl.text = "视角灵敏度：%.2fx" % GameState.camera_sensitivity
		settings_changed.emit()
	)
	sens_row.add_child(_sens_slider)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "WASD 移动 · Shift 闪避 · Z/中键 锁定 · J/左键 三段斩 · K 重斩 · X/L 弹反 · 1-3 仙术 · 4/G 法宝 · 5/6/7 丹药 · C 御剑"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color("#4e463a"))
	v.add_child(hint_lbl)

	refresh_state()

func refresh_state() -> void:
	var cn_nums: Array[String] = ["一", "二", "三"]
	var active_s: int = GameState.active_save_slot
	for i: int in range(_slot_btns.size()):
		var s_num: int = i + 1
		var info: Dictionary = GameState.get_save_slot_summary(s_num)
		var is_sel: bool = (s_num == active_s)
		var line1: String = "档位%s" % cn_nums[i]
		var line2: String = ("%s Lv.%d" % [str(info["realm_name"]), int(info["level"])]) if bool(info["exists"]) else "空档"
		_slot_btns[i].text = "%s\n%s" % [line1, line2]
		_style_btn(
			_slot_btns[i],
			Color("#1e625e") if is_sel else (Color("#5e574b") if bool(info["exists"]) else Color("#8a8274")),
			Color("#ffe290") if is_sel else Color("#c9a85a"),
			12
		)

	var cur_info: Dictionary = GameState.get_save_slot_summary(active_s)
	var has_save: bool = bool(cur_info.get("exists", false))
	if _slot_summary_lbl != null:
		if has_save:
			_slot_summary_lbl.text = "当前：档位 %d · %s Lv.%d · 已通 %d 章 · 战力 %d" % [
				active_s,
				str(cur_info["realm_name"]),
				int(cur_info["level"]),
				int(cur_info["cleared_count"]),
				int(cur_info["combat_power"]),
			]
		else:
			_slot_summary_lbl.text = "当前：档位 %d（尚未创建存档）" % active_s
	if _continue_btn != null:
		_continue_btn.visible = has_save
		_continue_btn.text = "继续修行（档位 %d）" % active_s
	if _delete_slot_btn != null:
		_delete_slot_btn.visible = has_save
	if _new_btn != null:
		_new_btn.text = ("新开一世（覆盖档位 %d）" if has_save else "踏入仙途（档位 %d）") % active_s
	if _bgm_btn != null:
		var bgm_on: bool = not XianxiaAudio.is_bgm_muted()
		_bgm_btn.text = "雅乐配乐：开" if bgm_on else "雅乐配乐：关"
		_style_btn(_bgm_btn, Color("#246b67") if bgm_on else Color("#6e5d4c"), Color("#c9a85a"), 13)
	if _sfx_btn != null:
		var sfx_on: bool = not XianxiaAudio.is_sfx_muted()
		_sfx_btn.text = "刀剑音效：开" if sfx_on else "刀剑音效：关"
		_style_btn(_sfx_btn, Color("#246b67") if sfx_on else Color("#6e5d4c"), Color("#c9a85a"), 13)
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(GameState.camera_sensitivity)
	if _sens_lbl != null:
		_sens_lbl.text = "视角灵敏度：%.2fx" % GameState.camera_sensitivity

func _style_btn(btn: Button, bg: Color, border: Color, font_sz: int) -> void:
	var n_sb: StyleBoxFlat = StyleBoxFlat.new()
	n_sb.bg_color = bg
	n_sb.border_color = border
	n_sb.set_border_width_all(1)
	n_sb.set_corner_radius_all(8)
	n_sb.content_margin_left = 10
	n_sb.content_margin_right = 10
	n_sb.content_margin_top = 5
	n_sb.content_margin_bottom = 5
	var h_sb: StyleBoxFlat = n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_color_override("font_color", Color("#fff8ea"))
	btn.add_theme_font_size_override("font_size", font_sz)
