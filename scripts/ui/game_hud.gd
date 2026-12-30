class_name GameHUD
extends CanvasLayer

signal panel_toggled(is_open: bool)
signal dialogue_toggled(is_open: bool)
signal quality_clicked
signal camera_clicked
signal flight_clicked
signal boss_summon_clicked
signal breakthrough_clicked
signal chapter_enter_requested(chapter_num: int)
signal secret_realm_enter_requested(realm_id: String, tier: int)
signal return_to_town_requested
signal secret_realm_settle_requested
signal treasure_clicked
signal lock_on_clicked
signal consumable_clicked(cid: String)
signal settings_changed
signal return_to_title_requested

var _theme: Theme = null
var _font: Font = null

var _realm_lbl: Label = null
var _hp_bar: ProgressBar = null
var _hp_txt: Label = null
var _sp_bar: ProgressBar = null
var _power_lbl: Label = null
var _quest_title_lbl: Label = null
var _quest_prog_lbl: Label = null
var _quest_btn: Button = null

var _quality_btn: Button = null
var _cam_btn: Button = null
var _flight_btn: Button = null
var _mute_btn: Button = null
var _settings_btn: Button = null
var _chapters_btn: Button = null
var _panel_btn: Button = null

var _stage_bar: PanelContainer = null
var _stage_lbl: Label = null
var _stage_exit_btn: Button = null

var _boss_box: PanelContainer = null
var _boss_name_lbl: Label = null
var _boss_bar: ProgressBar = null
var _boss_poise_bar: ProgressBar = null
var _boss_poise_lbl: Label = null
var _boss_poise_fill: StyleBoxFlat = null

var _boss_intro_panel: PanelContainer = null
var _boss_intro_title: Label = null
var _boss_intro_sub: Label = null
var _boss_intro_timer: float = 0.0
var _boss_intro_max: float = 3.2

var _combo_panel: PanelContainer = null
var _combo_lbl: Label = null
var _combo_sub_lbl: Label = null

var _notice_panel: PanelContainer = null
var _notice_lbl: Label = null
var _notice_timer: float = 0.0

var _hint_panel: PanelContainer = null
var _hint_lbl: Label = null

var _heavy_charge_panel: PanelContainer = null
var _heavy_charge_bar: ProgressBar = null
var _pill_dock_cards: Dictionary = {}

var _dialogue_panel: PanelContainer = null
var _dlg_name_lbl: Label = null
var _dlg_body_lbl: Label = null
var _dlg_action_btn: Button = null
var _active_npc: Dictionary = {}

var _main_panel: CampaignPanel = null
var _victory_modal: VictoryModal = null
var _title_overlay: TitleOverlay = null

var _settings_modal: PanelContainer = null
var _set_bgm_btn: Button = null
var _set_sfx_btn: Button = null
var _set_sens_lbl: Label = null
var _set_sens_slider: HSlider = null
var _set_slot_btns: Array[Button] = []
var _set_quick_save_btn: Button = null

var _skill_cd_lbls: Array[Label] = []
var _heavy_cd_lbl: Label = null
var _parry_cd_lbl: Label = null
var _dodge_cd_lbl: Label = null
var _lock_lbl: Label = null
var _treasure_name_lbl: Label = null
var _treasure_cd_lbl: Label = null
var _dmg_layer: Control = null
var _dmg_popups: Array[Dictionary] = []

var _radar_ctrl: _MiniRadar = null
var _radar_accum: float = 0.05
var _fps_accum: float = 0.0
var _fps_frames: int = 0
var _fps_val: int = 60

var _player_ref: PlayerController = null
var _world_ref: WorldBuilder = null
var _combat_ref: CombatSystem = null
var _cam_ref: OrbitCamera = null

class _MiniRadar extends Control:
	var player_pos: Vector2 = Vector2.ZERO
	var landmarks: Array[Dictionary] = []
	var enemies: Array[Dictionary] = []
	var show_ocean_east: bool = true

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		draw_circle(c, r, Color(0.08, 0.14, 0.16, 0.88))
		draw_arc(c, r, 0.0, TAU, 48, Color(0.85, 0.70, 0.34, 0.90), 2.0)
		draw_arc(c, r * 0.5, 0.0, TAU, 36, Color(0.45, 0.75, 0.72, 0.25), 1.0)
		if show_ocean_east:
			draw_rect(Rect2(c.x + r * 0.28, c.y - r * 0.65, r * 0.50, r * 1.3), Color(0.18, 0.56, 0.60, 0.32))
		var scale_m: float = r / 92.0
		for lm: Dictionary in landmarks:
			var p: Vector2 = lm.get("pos", Vector2.ZERO) as Vector2
			var col: Color = lm.get("color", Color.GOLD) as Color
			var mp: Vector2 = c + (p - player_pos) * scale_m
			if mp.distance_to(c) < r - 4.0:
				draw_circle(mp, 4.0, col)
		for en: Dictionary in enemies:
			var ep: Vector2 = en.get("pos", Vector2.ZERO) as Vector2
			var is_b: bool = bool(en.get("is_boss", false))
			var is_el: bool = bool(en.get("is_elite", false))
			var mp2: Vector2 = c + (ep - player_pos) * scale_m
			if mp2.distance_to(c) < r - 3.0:
				if is_b:
					draw_circle(mp2, 5.2, Color("#ff4936"))
				elif is_el:
					draw_circle(mp2, 4.6, Color("#1a140d"))
					draw_circle(mp2, 3.8, Color("#ffd859"))
				else:
					draw_circle(mp2, 2.6, Color("#ff9860"))
		draw_circle(c, 4.5, Color("#7efcf0"))

func _ready() -> void:
	_font = NprRigFactory.get_cjk_font()
	_theme = Theme.new()
	_theme.default_font = _font
	_theme.default_font_size = 15

	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme
	add_child(root)

	_dmg_layer = Control.new()
	_dmg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_dmg_layer)

	_build_top_left(root)
	_build_top_right(root)
	_build_stage_boss_and_notice(root)
	_build_boss_intro_banner(root)
	_build_combo_badge(root)
	_build_bottom_skill_bar(root)
	_build_pill_dock(root)
	_build_heavy_charge_bar(root)
	_build_interact_hint(root)
	_build_dialogue_popup(root)
	_build_main_panel(root)
	_build_victory_modal(root)
	_build_settings_modal(root)
	_build_title_overlay(root)

	GameState.stats_changed.connect(refresh_hud)
	GameState.quest_updated.connect(refresh_hud)
	GameState.treasure_changed.connect(func(_id: String) -> void: refresh_hud())
	GameState.consumables_changed.connect(refresh_hud)
	GameState.notice_requested.connect(show_notice)
	refresh_hud()

func bind_refs(p: PlayerController, w: WorldBuilder, cs: CombatSystem, cam: OrbitCamera) -> void:
	_player_ref = p
	_world_ref = w
	_combat_ref = cs
	_cam_ref = cam
	cs.damage_dealt.connect(spawn_damage_popup)
	cs.callout_triggered.connect(spawn_callout_popup)
	cs.boss_state_changed.connect(_on_boss_state_changed)
	cs.boss_poise_changed.connect(_on_boss_poise_changed)
	cs.boss_intro_triggered.connect(show_boss_intro_banner)
	cs.combo_changed.connect(_on_combo_changed)
	cs.lock_target_changed.connect(_on_lock_target_changed)
	cs.chapter_progress_changed.connect(_on_chapter_progress_changed)
	set_radar_landmarks(w.radar_landmarks, true)

func set_radar_landmarks(lms: Array[Dictionary], show_ocean_east: bool = false) -> void:
	if _radar_ctrl != null:
		_radar_ctrl.landmarks = lms
		_radar_ctrl.show_ocean_east = show_ocean_east
		_radar_ctrl.queue_redraw()

func _make_panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _build_top_left(root: Control) -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.position = Vector2(20, 18)
	box.custom_minimum_size = Vector2(300, 0)
	box.add_theme_constant_override("separation", 8)
	root.add_child(box)

	var stat_panel: PanelContainer = PanelContainer.new()
	stat_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.13, 0.15, 0.88), Color(0.84, 0.69, 0.34, 0.72)))
	box.add_child(stat_panel)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	stat_panel.add_child(v)

	_realm_lbl = Label.new()
	_realm_lbl.add_theme_font_size_override("font_size", 18)
	_realm_lbl.add_theme_color_override("font_color", Color("#ffebb2"))
	v.add_child(_realm_lbl)

	var hp_row: HBoxContainer = HBoxContainer.new()
	v.add_child(hp_row)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(180, 14)
	_hp_bar.show_percentage = false
	var hp_fill: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill.bg_color = Color("#d94c3d")
	hp_fill.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	hp_row.add_child(_hp_bar)
	_hp_txt = Label.new()
	_hp_txt.add_theme_font_size_override("font_size", 13)
	_hp_txt.add_theme_color_override("font_color", Color("#f3ece0"))
	hp_row.add_child(_hp_txt)

	_sp_bar = ProgressBar.new()
	_sp_bar.custom_minimum_size = Vector2(248, 8)
	_sp_bar.show_percentage = false
	var sp_fill: StyleBoxFlat = StyleBoxFlat.new()
	sp_fill.bg_color = Color("#45d9ca")
	sp_fill.set_corner_radius_all(3)
	_sp_bar.add_theme_stylebox_override("fill", sp_fill)
	v.add_child(_sp_bar)

	_power_lbl = Label.new()
	_power_lbl.add_theme_font_size_override("font_size", 12)
	_power_lbl.add_theme_color_override("font_color", Color("#cde5e0"))
	v.add_child(_power_lbl)

	# Main Quest Card
	var q_panel: PanelContainer = PanelContainer.new()
	q_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.95, 0.92, 0.85, 0.92), Color(0.24, 0.48, 0.46, 0.72)))
	box.add_child(q_panel)
	var qv: VBoxContainer = VBoxContainer.new()
	qv.add_theme_constant_override("separation", 3)
	q_panel.add_child(qv)
	_quest_title_lbl = Label.new()
	_quest_title_lbl.add_theme_font_size_override("font_size", 14)
	_quest_title_lbl.add_theme_color_override("font_color", Color("#1b3f3d"))
	qv.add_child(_quest_title_lbl)
	_quest_prog_lbl = Label.new()
	_quest_prog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_prog_lbl.add_theme_font_size_override("font_size", 12)
	_quest_prog_lbl.add_theme_color_override("font_color", Color("#3b352c"))
	qv.add_child(_quest_prog_lbl)
	_quest_btn = Button.new()
	_quest_btn.text = "领取主线奖励"
	_quest_btn.visible = false
	_quest_btn.pressed.connect(func() -> void: GameState.claim_quest_reward())
	qv.add_child(_quest_btn)

func _build_top_right(root: Control) -> void:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	wrap.offset_left = -700
	wrap.offset_top = 18
	wrap.offset_right = -20
	wrap.offset_bottom = 260
	wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	wrap.add_theme_constant_override("separation", 8)
	root.add_child(wrap)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 5)
	wrap.add_child(row)

	_quality_btn = _make_pill_btn("均衡 · 60FPS")
	_quality_btn.pressed.connect(func() -> void: quality_clicked.emit())
	row.add_child(_quality_btn)

	_cam_btn = _make_pill_btn("视角 (V)")
	_cam_btn.pressed.connect(func() -> void: camera_clicked.emit())
	row.add_child(_cam_btn)

	_flight_btn = _make_pill_btn("御剑 (C)")
	_flight_btn.pressed.connect(func() -> void: flight_clicked.emit())
	row.add_child(_flight_btn)

	_mute_btn = _make_pill_btn("声乐")
	_mute_btn.pressed.connect(func() -> void:
		var muted: bool = XianxiaAudio.toggle_mute()
		GameState.bgm_muted = muted
		GameState.sfx_muted = muted
		refresh_hud()
		refresh_settings_ui()
		settings_changed.emit()
	)
	row.add_child(_mute_btn)

	_settings_btn = _make_pill_btn("设置 (Esc)")
	_settings_btn.pressed.connect(func() -> void: toggle_settings_modal())
	row.add_child(_settings_btn)

	_chapters_btn = _make_pill_btn("章节 (M)")
	_chapters_btn.pressed.connect(func() -> void: open_panel_tab(0))
	row.add_child(_chapters_btn)

	_panel_btn = _make_pill_btn("道途 (Tab)")
	_panel_btn.pressed.connect(func() -> void: toggle_main_panel())
	row.add_child(_panel_btn)

	var radar_holder: HBoxContainer = HBoxContainer.new()
	radar_holder.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_child(radar_holder)
	_radar_ctrl = _MiniRadar.new()
	_radar_ctrl.custom_minimum_size = Vector2(118, 118)
	radar_holder.add_child(_radar_ctrl)

func _make_pill_btn(label_txt: String) -> Button:
	var b: Button = Button.new()
	b.text = label_txt
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color("#f6efe2"))
	var n_sb: StyleBoxFlat = _make_panel_style(Color(0.10, 0.16, 0.18, 0.90), Color(0.84, 0.69, 0.34, 0.68), 6)
	n_sb.content_margin_left = 9
	n_sb.content_margin_right = 9
	n_sb.content_margin_top = 6
	n_sb.content_margin_bottom = 6
	var h_sb: StyleBoxFlat = _make_panel_style(Color(0.17, 0.34, 0.34, 0.96), Color(1.0, 0.86, 0.45, 0.95), 6)
	h_sb.content_margin_left = 9
	h_sb.content_margin_right = 9
	h_sb.content_margin_top = 6
	h_sb.content_margin_bottom = 6
	b.add_theme_stylebox_override("normal", n_sb)
	b.add_theme_stylebox_override("hover", h_sb)
	return b

func _build_stage_boss_and_notice(root: Control) -> void:
	# Top-center Stage Header Bar (chapters & secret realms)
	_stage_bar = PanelContainer.new()
	_stage_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_stage_bar.offset_left = 330
	_stage_bar.offset_right = -710
	_stage_bar.offset_top = 14
	_stage_bar.offset_bottom = 52
	_stage_bar.visible = false
	_stage_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.14, 0.16, 0.88), Color(0.36, 0.78, 0.74, 0.85), 7))
	root.add_child(_stage_bar)

	var sh: HBoxContainer = HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	_stage_bar.add_child(sh)
	_stage_lbl = Label.new()
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.add_theme_font_size_override("font_size", 13)
	_stage_lbl.add_theme_color_override("font_color", Color("#eafaf6"))
	sh.add_child(_stage_lbl)
	_stage_exit_btn = Button.new()
	_stage_exit_btn.text = "返回仙镇"
	_stage_exit_btn.add_theme_font_size_override("font_size", 12)
	_stage_exit_btn.pressed.connect(func() -> void:
		if GameState.current_mode == "secret_realm":
			secret_realm_settle_requested.emit()
		else:
			return_to_town_requested.emit()
	)
	sh.add_child(_stage_exit_btn)

	# Boss HP + Poise Bar
	_boss_box = PanelContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_box.offset_left = 440
	_boss_box.offset_right = -440
	_boss_box.offset_top = 60
	_boss_box.offset_bottom = 148
	_boss_box.visible = false
	_boss_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.09, 0.09, 0.90), Color(0.90, 0.65, 0.25, 0.90)))
	root.add_child(_boss_box)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_boss_box.add_child(bv)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 17)
	_boss_name_lbl.add_theme_color_override("font_color", Color("#ffe4b3"))
	bv.add_child(_boss_name_lbl)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(360, 14)
	_boss_bar.show_percentage = false
	var bf: StyleBoxFlat = StyleBoxFlat.new()
	bf.bg_color = Color("#c8382b")
	bf.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("fill", bf)
	bv.add_child(_boss_bar)

	var poise_row: HBoxContainer = HBoxContainer.new()
	poise_row.add_theme_constant_override("separation", 8)
	bv.add_child(poise_row)
	_boss_poise_bar = ProgressBar.new()
	_boss_poise_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_poise_bar.custom_minimum_size = Vector2(200, 8)
	_boss_poise_bar.show_percentage = false
	_boss_poise_fill = StyleBoxFlat.new()
	_boss_poise_fill.bg_color = Color("#e5b84b")
	_boss_poise_fill.set_corner_radius_all(3)
	_boss_poise_bar.add_theme_stylebox_override("fill", _boss_poise_fill)
	poise_row.add_child(_boss_poise_bar)
	_boss_poise_lbl = Label.new()
	_boss_poise_lbl.text = "架势"
	_boss_poise_lbl.add_theme_font_size_override("font_size", 11)
	_boss_poise_lbl.add_theme_color_override("font_color", Color("#f2d488"))
	poise_row.add_child(_boss_poise_lbl)

	# Notice Banner
	_notice_panel = PanelContainer.new()
	_notice_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_notice_panel.offset_left = 480
	_notice_panel.offset_right = -480
	_notice_panel.offset_top = 158
	_notice_panel.offset_bottom = 198
	_notice_panel.visible = false
	_notice_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.96, 0.93, 0.85, 0.94), Color(0.18, 0.48, 0.46, 0.82), 5))
	root.add_child(_notice_panel)
	_notice_lbl = Label.new()
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.add_theme_color_override("font_color", Color("#172628"))
	_notice_panel.add_child(_notice_lbl)

func _build_boss_intro_banner(root: Control) -> void:
	_boss_intro_panel = PanelContainer.new()
	_boss_intro_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_intro_panel.offset_left = 410
	_boss_intro_panel.offset_right = -410
	_boss_intro_panel.offset_top = 162
	_boss_intro_panel.offset_bottom = 274
	_boss_intro_panel.visible = false
	_boss_intro_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = _make_panel_style(Color(0.06, 0.08, 0.10, 0.90), Color("#e5b84b"), 10)
	sb.border_width_top = 3
	sb.border_width_bottom = 3
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_boss_intro_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_boss_intro_panel)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", 4)
	_boss_intro_panel.add_child(bv)

	var seal_lbl: Label = Label.new()
	seal_lbl.text = "「 首 领 降 临 」"
	seal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal_lbl.add_theme_font_size_override("font_size", 14)
	seal_lbl.add_theme_color_override("font_color", Color("#ff6b52"))
	bv.add_child(seal_lbl)

	_boss_intro_title = Label.new()
	_boss_intro_title.text = "太古浊龙"
	_boss_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_intro_title.add_theme_font_size_override("font_size", 36)
	_boss_intro_title.add_theme_color_override("font_color", Color("#ffe07a"))
	_boss_intro_title.add_theme_color_override("font_outline_color", Color("#120d08"))
	_boss_intro_title.add_theme_constant_override("outline_size", 6)
	bv.add_child(_boss_intro_title)

	_boss_intro_sub = Label.new()
	_boss_intro_sub.text = ""
	_boss_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_intro_sub.add_theme_font_size_override("font_size", 14)
	_boss_intro_sub.add_theme_color_override("font_color", Color("#98f5eb"))
	bv.add_child(_boss_intro_sub)

func show_boss_intro_banner(boss_name: String, subtitle: String, accent_color: Color = Color("#e5b84b")) -> void:
	if _boss_intro_panel == null:
		return
	_boss_intro_title.text = boss_name
	_boss_intro_sub.text = subtitle
	_boss_intro_sub.add_theme_color_override("font_color", accent_color.lightened(0.32))
	_boss_intro_panel.modulate.a = 1.0
	_boss_intro_panel.visible = true
	_boss_intro_timer = _boss_intro_max

func hide_boss_intro_banner() -> void:
	_boss_intro_timer = 0.0
	if _boss_intro_panel != null:
		_boss_intro_panel.visible = false

func _build_combo_badge(root: Control) -> void:
	_combo_panel = PanelContainer.new()
	_combo_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_combo_panel.offset_left = -206
	_combo_panel.offset_right = -24
	_combo_panel.offset_top = -54
	_combo_panel.offset_bottom = 34
	_combo_panel.visible = false
	_combo_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.14, 0.16, 0.88), Color("#f2c85c"), 10))
	root.add_child(_combo_panel)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 2)
	_combo_panel.add_child(cv)
	_combo_lbl = Label.new()
	_combo_lbl.text = "连击 ×0"
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.add_theme_font_size_override("font_size", 28)
	_combo_lbl.add_theme_color_override("font_color", Color("#ffe066"))
	_combo_lbl.add_theme_color_override("font_outline_color", Color("#1a140d"))
	_combo_lbl.add_theme_constant_override("outline_size", 4)
	cv.add_child(_combo_lbl)
	_combo_sub_lbl = Label.new()
	_combo_sub_lbl.text = "剑意如虹"
	_combo_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_sub_lbl.add_theme_font_size_override("font_size", 12)
	_combo_sub_lbl.add_theme_color_override("font_color", Color("#7efcf0"))
	cv.add_child(_combo_sub_lbl)

func _build_bottom_skill_bar(root: Control) -> void:
	var bar_wrap: HBoxContainer = HBoxContainer.new()
	bar_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_wrap.offset_top = -90
	bar_wrap.offset_bottom = -18
	bar_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_wrap.add_theme_constant_override("separation", 5)
	root.add_child(bar_wrap)

	var defs: Array[Array] = [
		["J / 左键", "三段剑斩", Color("#5ee8d8"), -1],
		["K 蓄力", "蓄力重斩", Color("#ffcf66"), -7],
		["X / L", "剑意弹反", Color("#ffe07a"), -8],
		["1", "万剑归宗", Color("#64f2e2"), 0],
		["2", "业火红莲", Color("#ff7048"), 1],
		["3", "九天引雷", Color("#a988ff"), 2],
		["4 / G", "青竹剑匣", Color("#f2c85c"), 99],
		["Shift", "极限闪避", Color("#66f2dd"), -5],
		["Z / 中键", "锁定目标", Color("#8fd8ff"), -6],
		["C", "御剑飞行", Color("#58c6ff"), -2],
		["B", "唤出首领", Color("#ffba4a"), -3],
		["R", "渡劫破境", Color("#ffe066"), -4],
	]
	_skill_cd_lbls.clear()
	for d: Array in defs:
		var tag_idx: int = int(d[3])
		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(76, 62)
		var slot_sb: StyleBoxFlat = _make_panel_style(Color(0.09, 0.14, 0.16, 0.90), d[2] as Color, 8)
		slot_sb.content_margin_left = 4
		slot_sb.content_margin_right = 4
		slot_sb.content_margin_top = 4
		slot_sb.content_margin_bottom = 4
		slot.add_theme_stylebox_override("panel", slot_sb)
		var sv: VBoxContainer = VBoxContainer.new()
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override("separation", 1)
		slot.add_child(sv)
		var k_lbl: Label = Label.new()
		k_lbl.text = str(d[0])
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.add_theme_font_size_override("font_size", 10)
		k_lbl.add_theme_color_override("font_color", d[2] as Color)
		sv.add_child(k_lbl)
		var n_lbl: Label = Label.new()
		n_lbl.text = str(d[1])
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.add_theme_font_size_override("font_size", 12)
		n_lbl.add_theme_color_override("font_color", Color("#f6efe2"))
		sv.add_child(n_lbl)
		var cd_lbl: Label = Label.new()
		cd_lbl.text = ""
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.add_theme_font_size_override("font_size", 10)
		cd_lbl.add_theme_color_override("font_color", Color("#ffcf6e"))
		sv.add_child(cd_lbl)
		if tag_idx >= 0 and tag_idx < 3:
			_skill_cd_lbls.append(cd_lbl)
		elif tag_idx == 99:
			_treasure_name_lbl = n_lbl
			_treasure_cd_lbl = cd_lbl
		elif tag_idx == -5:
			_dodge_cd_lbl = cd_lbl
		elif tag_idx == -7:
			_heavy_cd_lbl = cd_lbl
		elif tag_idx == -8:
			_parry_cd_lbl = cd_lbl
		elif tag_idx == -6:
			_lock_lbl = cd_lbl
			slot.mouse_filter = Control.MOUSE_FILTER_STOP
			slot.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					lock_on_clicked.emit()
			)
		bar_wrap.add_child(slot)

func _build_pill_dock(root: Control) -> void:
	var dock: HBoxContainer = HBoxContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dock.offset_left = 18
	dock.offset_right = 276
	dock.offset_top = -90
	dock.offset_bottom = -18
	dock.add_theme_constant_override("separation", 6)
	root.add_child(dock)

	_pill_dock_cards.clear()
	for cid: String in ["heal_pill", "spirit_pill", "ward_talisman"]:
		var spec: Dictionary = GameState.CONSUMABLE_SPECS[cid] as Dictionary
		var pcol: Color = Color(str(spec.get("color", "#4ce8a8")))
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(78, 62)
		var csb: StyleBoxFlat = _make_panel_style(Color(0.08, 0.14, 0.15, 0.90), pcol, 8)
		csb.content_margin_left = 5
		csb.content_margin_right = 5
		csb.content_margin_top = 4
		csb.content_margin_bottom = 4
		card.add_theme_stylebox_override("panel", csb)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var cap_cid: String = cid
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				consumable_clicked.emit(cap_cid)
		)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 1)
		card.add_child(cv)

		var hk_lbl: Label = Label.new()
		hk_lbl.text = str(spec.get("hotkey", ""))
		hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hk_lbl.add_theme_font_size_override("font_size", 10)
		hk_lbl.add_theme_color_override("font_color", pcol)
		cv.add_child(hk_lbl)

		var nm_lbl: Label = Label.new()
		nm_lbl.text = str(spec.get("short_name", ""))
		nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm_lbl.add_theme_font_size_override("font_size", 12)
		nm_lbl.add_theme_color_override("font_color", Color("#f6efe2"))
		cv.add_child(nm_lbl)

		var st_lbl: Label = Label.new()
		st_lbl.text = "×0"
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.add_theme_font_size_override("font_size", 10)
		st_lbl.add_theme_color_override("font_color", Color("#ffe07a"))
		cv.add_child(st_lbl)

		_pill_dock_cards[cid] = {"card": card, "status": st_lbl}
		dock.add_child(card)

func _build_heavy_charge_bar(root: Control) -> void:
	_heavy_charge_panel = PanelContainer.new()
	_heavy_charge_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_heavy_charge_panel.offset_left = 780
	_heavy_charge_panel.offset_right = -780
	_heavy_charge_panel.offset_top = -126
	_heavy_charge_panel.offset_bottom = -98
	_heavy_charge_panel.visible = false
	_heavy_charge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb: StyleBoxFlat = _make_panel_style(Color(0.08, 0.12, 0.14, 0.88), Color("#ffd464"), 6)
	hsb.content_margin_left = 8
	hsb.content_margin_right = 8
	hsb.content_margin_top = 4
	hsb.content_margin_bottom = 4
	_heavy_charge_panel.add_theme_stylebox_override("panel", hsb)
	root.add_child(_heavy_charge_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	_heavy_charge_panel.add_child(hbox)

	var lbl: Label = Label.new()
	lbl.text = "蓄力重斩"
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#ffe07a"))
	hbox.add_child(lbl)

	_heavy_charge_bar = ProgressBar.new()
	_heavy_charge_bar.max_value = 100.0
	_heavy_charge_bar.value = 0.0
	_heavy_charge_bar.show_percentage = false
	_heavy_charge_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heavy_charge_bar.custom_minimum_size = Vector2(0, 12)
	var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.18, 0.18, 0.20, 0.9)
	bg_sb.set_corner_radius_all(4)
	var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
	fill_sb.bg_color = Color("#ffcf4d")
	fill_sb.set_corner_radius_all(4)
	_heavy_charge_bar.add_theme_stylebox_override("background", bg_sb)
	_heavy_charge_bar.add_theme_stylebox_override("fill", fill_sb)
	hbox.add_child(_heavy_charge_bar)

func set_heavy_charge(ratio: float, active: bool) -> void:
	if _heavy_charge_panel == null or _heavy_charge_bar == null:
		return
	_heavy_charge_panel.visible = active
	_heavy_charge_bar.value = clampf(ratio, 0.0, 1.0) * 100.0

func _build_interact_hint(root: Control) -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_panel.offset_left = 540
	_hint_panel.offset_right = -540
	_hint_panel.offset_top = -138
	_hint_panel.offset_bottom = -102
	_hint_panel.visible = false
	_hint_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.22, 0.22, 0.90), Color("#7efcf0"), 6))
	root.add_child(_hint_panel)
	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("#eafffb"))
	_hint_panel.add_child(_hint_lbl)

func set_interact_hint(text: String) -> void:
	if _hint_panel == null:
		return
	if text.is_empty():
		_hint_panel.visible = false
	else:
		_hint_lbl.text = text
		_hint_panel.visible = true

func _build_dialogue_popup(root: Control) -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 360
	_dialogue_panel.offset_right = -360
	_dialogue_panel.offset_top = -290
	_dialogue_panel.offset_bottom = -112
	_dialogue_panel.visible = false
	_dialogue_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.96, 0.93, 0.86, 0.96), Color(0.76, 0.59, 0.22, 0.92), 10))
	root.add_child(_dialogue_panel)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	_dialogue_panel.add_child(dv)

	_dlg_name_lbl = Label.new()
	_dlg_name_lbl.add_theme_font_size_override("font_size", 18)
	_dlg_name_lbl.add_theme_color_override("font_color", Color("#1b4f4d"))
	dv.add_child(_dlg_name_lbl)

	_dlg_body_lbl = Label.new()
	_dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body_lbl.add_theme_font_size_override("font_size", 15)
	_dlg_body_lbl.add_theme_color_override("font_color", Color("#2a2620"))
	dv.add_child(_dlg_body_lbl)

	var btns: HBoxContainer = HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 10)
	dv.add_child(btns)

	_dlg_action_btn = Button.new()
	_dlg_action_btn.text = "领受指点"
	_dlg_action_btn.pressed.connect(_on_dialogue_action)
	btns.add_child(_dlg_action_btn)

	var close_b: Button = Button.new()
	close_b.text = "暂别 (Esc/F)"
	close_b.pressed.connect(close_dialogue)
	btns.add_child(close_b)

func _build_main_panel(root: Control) -> void:
	_main_panel = CampaignPanel.new()
	_main_panel.visible = false
	root.add_child(_main_panel)
	_main_panel.setup(_font)
	_main_panel.close_requested.connect(func() -> void:
		if _main_panel.visible:
			toggle_main_panel()
	)
	_main_panel.chapter_enter_requested.connect(func(ch_num: int) -> void:
		if _main_panel.visible:
			toggle_main_panel()
		chapter_enter_requested.emit(ch_num)
	)
	_main_panel.secret_realm_enter_requested.connect(func(rid: String, tier: int) -> void:
		if _main_panel.visible:
			toggle_main_panel()
		secret_realm_enter_requested.emit(rid, tier)
	)
	_main_panel.return_to_town_requested.connect(func() -> void:
		if _main_panel.visible:
			toggle_main_panel()
		return_to_town_requested.emit()
	)
	_main_panel.breakthrough_requested.connect(func() -> void: breakthrough_clicked.emit())
	_main_panel.boss_summon_requested.connect(func() -> void: boss_summon_clicked.emit())
	_main_panel.consumable_use_requested.connect(func(cid: String) -> void: consumable_clicked.emit(cid))

func _build_victory_modal(root: Control) -> void:
	_victory_modal = VictoryModal.new()
	root.add_child(_victory_modal)
	_victory_modal.setup()
	_victory_modal.next_chapter_requested.connect(func(nc: int) -> void: chapter_enter_requested.emit(nc))
	_victory_modal.retry_requested.connect(func() -> void: chapter_enter_requested.emit(GameState.active_chapter_num))
	_victory_modal.return_town_requested.connect(func() -> void: return_to_town_requested.emit())
	_victory_modal.closed.connect(func() -> void: panel_toggled.emit(is_modal_open()))

func _style_modal_btn(btn: Button, bg: Color, border: Color = Color("#e0b84c")) -> void:
	var n_sb: StyleBoxFlat = _make_panel_style(bg, border, 7)
	n_sb.content_margin_left = 12
	n_sb.content_margin_right = 12
	n_sb.content_margin_top = 6
	n_sb.content_margin_bottom = 6
	var h_sb: StyleBoxFlat = _make_panel_style(bg.lightened(0.14), Color("#ffe290"), 7)
	h_sb.content_margin_left = 12
	h_sb.content_margin_right = 12
	h_sb.content_margin_top = 6
	h_sb.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_color_override("font_color", Color("#fff8ea"))

func _build_settings_modal(root: Control) -> void:
	_settings_modal = PanelContainer.new()
	_settings_modal.set_anchors_preset(Control.PRESET_CENTER)
	_settings_modal.offset_left = -250
	_settings_modal.offset_right = 250
	_settings_modal.offset_top = -268
	_settings_modal.offset_bottom = 268
	_settings_modal.visible = false
	_settings_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.96, 0.93, 0.86, 0.97), Color(0.76, 0.58, 0.22, 0.95), 12))
	root.add_child(_settings_modal)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	_settings_modal.add_child(v)

	var title: Label = Label.new()
	title.text = "云剑鸣 · 暂停与设置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#173b3a"))
	v.add_child(title)

	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)

	var audio_row: HBoxContainer = HBoxContainer.new()
	audio_row.alignment = BoxContainer.ALIGNMENT_CENTER
	audio_row.add_theme_constant_override("separation", 10)
	v.add_child(audio_row)

	_set_bgm_btn = Button.new()
	_set_bgm_btn.custom_minimum_size = Vector2(180, 36)
	_set_bgm_btn.pressed.connect(func() -> void:
		var m: bool = not XianxiaAudio.is_bgm_muted()
		XianxiaAudio.set_bgm_muted(m)
		GameState.bgm_muted = m
		refresh_settings_ui()
		refresh_hud()
		settings_changed.emit()
	)
	audio_row.add_child(_set_bgm_btn)

	_set_sfx_btn = Button.new()
	_set_sfx_btn.custom_minimum_size = Vector2(180, 36)
	_set_sfx_btn.pressed.connect(func() -> void:
		var m: bool = not XianxiaAudio.is_sfx_muted()
		XianxiaAudio.set_sfx_muted(m)
		GameState.sfx_muted = m
		refresh_settings_ui()
		refresh_hud()
		settings_changed.emit()
	)
	audio_row.add_child(_set_sfx_btn)

	var sens_row: HBoxContainer = HBoxContainer.new()
	sens_row.add_theme_constant_override("separation", 10)
	v.add_child(sens_row)

	_set_sens_lbl = Label.new()
	_set_sens_lbl.custom_minimum_size = Vector2(148, 0)
	_set_sens_lbl.add_theme_font_size_override("font_size", 13)
	_set_sens_lbl.add_theme_color_override("font_color", Color("#2a241d"))
	sens_row.add_child(_set_sens_lbl)

	_set_sens_slider = HSlider.new()
	_set_sens_slider.min_value = 0.4
	_set_sens_slider.max_value = 2.0
	_set_sens_slider.step = 0.05
	_set_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_sens_slider.value_changed.connect(func(val: float) -> void:
		GameState.camera_sensitivity = clampf(val, 0.4, 2.0)
		_set_sens_lbl.text = "视角灵敏度：%.2fx" % GameState.camera_sensitivity
		settings_changed.emit()
	)
	sens_row.add_child(_set_sens_slider)

	var slot_row: HBoxContainer = HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 8)
	v.add_child(slot_row)
	var slot_names: Array[String] = ["档一", "档二", "档三"]
	_set_slot_btns.clear()
	for s_i: int in range(1, GameState.MAX_SAVE_SLOTS + 1):
		var sp_b: Button = Button.new()
		sp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_b.custom_minimum_size = Vector2(0, 34)
		sp_b.text = slot_names[s_i - 1]
		var cap_s: int = s_i
		sp_b.pressed.connect(func() -> void:
			GameState.select_save_slot(cap_s)
			refresh_settings_ui()
		)
		slot_row.add_child(sp_b)
		_set_slot_btns.append(sp_b)

	_set_quick_save_btn = Button.new()
	_set_quick_save_btn.text = "立即存档（档位 1）"
	_set_quick_save_btn.custom_minimum_size = Vector2(0, 38)
	_style_modal_btn(_set_quick_save_btn, Color("#9e5a22"))
	_set_quick_save_btn.pressed.connect(func() -> void:
		if GameState.save_game():
			GameState.notice_requested.emit("仙途存档已保存至档位 %d" % GameState.active_save_slot)
			refresh_settings_ui()
	)
	v.add_child(_set_quick_save_btn)

	var keys_panel: PanelContainer = PanelContainer.new()
	keys_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.90, 0.86, 0.78, 0.92), Color(0.70, 0.60, 0.42, 0.65), 7))
	v.add_child(keys_panel)
	var keys_lbl: Label = Label.new()
	keys_lbl.text = "快捷键速查\n• WASD 移动 · Space 跳跃/上升 · Shift 极限闪避\n• J/左键 三段剑斩 · K 蓄力重斩 · X/L 剑意弹反\n• 1/2/3 仙术 · 4/G 本命法宝 · 5/H/6/7 丹药与灵符\n• Z/中键 锁定 · 右键拖拽/Q/E 环绕视角 · V 视角预设\n• C 御剑飞行 · F 交互 · B 唤首领 · R 破境 · M 章节 · Tab 洞府"
	keys_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys_lbl.add_theme_font_size_override("font_size", 12)
	keys_lbl.add_theme_color_override("font_color", Color("#332c24"))
	keys_panel.add_child(keys_lbl)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var title_b: Button = Button.new()
	title_b.text = "返回标题界面"
	title_b.custom_minimum_size = Vector2(160, 40)
	_style_modal_btn(title_b, Color("#5f4b36"))
	title_b.pressed.connect(func() -> void:
		close_settings_modal()
		return_to_title_requested.emit()
	)
	foot.add_child(title_b)

	var resume_b: Button = Button.new()
	resume_b.text = "继续游戏 (Esc)"
	resume_b.custom_minimum_size = Vector2(160, 40)
	_style_modal_btn(resume_b, Color("#1e625e"))
	resume_b.pressed.connect(func() -> void: close_settings_modal())
	foot.add_child(resume_b)

	refresh_settings_ui()

func _build_title_overlay(root: Control) -> void:
	_title_overlay = TitleOverlay.new()
	root.add_child(_title_overlay)
	_title_overlay.setup(_font)
	_title_overlay.settings_changed.connect(func() -> void:
		refresh_settings_ui()
		refresh_hud()
		settings_changed.emit()
	)

func get_title_overlay() -> TitleOverlay:
	return _title_overlay

func show_title_overlay() -> void:
	if _title_overlay != null:
		_title_overlay.refresh_state()
		_title_overlay.visible = true
		if _notice_panel != null:
			_notice_panel.visible = false
		if _hint_panel != null:
			_hint_panel.visible = false
		hide_boss_intro_banner()
		set_heavy_charge(0.0, false)
		panel_toggled.emit(is_modal_open())

func hide_title_overlay() -> void:
	if _title_overlay != null and _title_overlay.visible:
		_title_overlay.visible = false
		panel_toggled.emit(is_modal_open())

func is_title_open() -> bool:
	return _title_overlay != null and _title_overlay.visible

func refresh_settings_ui() -> void:
	if _set_bgm_btn != null:
		var bgm_on: bool = not XianxiaAudio.is_bgm_muted()
		_set_bgm_btn.text = "雅乐配乐：开" if bgm_on else "雅乐配乐：关"
		_style_modal_btn(_set_bgm_btn, Color("#246b67") if bgm_on else Color("#6e5d4c"))
	if _set_sfx_btn != null:
		var sfx_on: bool = not XianxiaAudio.is_sfx_muted()
		_set_sfx_btn.text = "刀剑音效：开" if sfx_on else "刀剑音效：关"
		_style_modal_btn(_set_sfx_btn, Color("#246b67") if sfx_on else Color("#6e5d4c"))
	if _set_sens_slider != null:
		_set_sens_slider.set_value_no_signal(GameState.camera_sensitivity)
	if _set_sens_lbl != null:
		_set_sens_lbl.text = "视角灵敏度：%.2fx" % GameState.camera_sensitivity
	var slot_names: Array[String] = ["档一", "档二", "档三"]
	for i: int in range(_set_slot_btns.size()):
		var s_num: int = i + 1
		var info: Dictionary = GameState.get_save_slot_summary(s_num)
		var is_sel: bool = (s_num == GameState.active_save_slot)
		_set_slot_btns[i].text = "%s · %s" % [slot_names[i], ("Lv.%d" % int(info["level"])) if bool(info["exists"]) else "空"]
		_style_modal_btn(
			_set_slot_btns[i],
			Color("#1e625e") if is_sel else (Color("#5e574b") if bool(info["exists"]) else Color("#8a8274")),
			Color("#ffe290") if is_sel else Color("#c9a85a")
		)
	if _set_quick_save_btn != null:
		_set_quick_save_btn.text = "立即存档（档位 %d）" % GameState.active_save_slot

func toggle_settings_modal() -> void:
	if _settings_modal == null:
		return
	if is_title_open():
		return
	_settings_modal.visible = not _settings_modal.visible
	if _settings_modal.visible:
		refresh_settings_ui()
	panel_toggled.emit(is_modal_open())

func close_settings_modal() -> void:
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.visible = false
		panel_toggled.emit(is_modal_open())

func is_settings_open() -> bool:
	return _settings_modal != null and _settings_modal.visible

func show_victory_modal(title: String, body_bbcode: String, next_chapter_num: int = 0, show_retry: bool = true) -> void:
	if _victory_modal != null:
		_victory_modal.show_victory(title, body_bbcode, next_chapter_num, show_retry)
		panel_toggled.emit(true)

func close_victory_modal() -> void:
	if _victory_modal != null and _victory_modal.visible:
		_victory_modal.close_modal()

func open_npc_dialogue(npc: Dictionary) -> void:
	_active_npc = npc
	GameState.record_npc_talk(str(npc.get("id", "")))
	_dlg_name_lbl.text = "%s · %s" % [str(npc.get("name", "")), str(npc.get("title", ""))]
	var greet_arr: Variant = npc.get("greeting", [])
	var body_txt: String = "道友安好。"
	if typeof(greet_arr) == TYPE_ARRAY and not (greet_arr as Array).is_empty():
		body_txt = "\n".join(greet_arr as Array)
	_dlg_body_lbl.text = body_txt
	_dlg_action_btn.text = str(npc.get("actionLabel", "领受指点 · 查看章节"))
	_dialogue_panel.visible = true
	dialogue_toggled.emit(true)

func close_dialogue() -> void:
	if not _dialogue_panel.visible:
		return
	_dialogue_panel.visible = false
	dialogue_toggled.emit(false)

func _on_dialogue_action() -> void:
	var n_id: String = str(_active_npc.get("id", ""))
	close_dialogue()
	match n_id:
		"smith_ouye", "master_ouye":
			open_panel_tab(2)
		"keeper_qingwei", "librarian_zangjing":
			open_panel_tab(3)
		"alchemist_qinglian":
			GameState.heal_full()
			GameState.pills += 1
			GameState.consumables["heal_pill"] = maxi(0, int(GameState.consumables.get("heal_pill", 0))) + 1
			GameState.consumables_changed.emit()
			GameState.notice_requested.emit("青莲丹仙赐回春丹 +1 · 破境丹 +1")
			open_panel_tab(5)
		"envoy_tianshu":
			open_panel_tab(1)
		_:
			if not GameState.claim_quest_reward():
				open_panel_tab(0)

func toggle_main_panel() -> void:
	if is_title_open():
		return
	_main_panel.visible = not _main_panel.visible
	if _main_panel.visible:
		_main_panel.refresh()
	panel_toggled.emit(is_modal_open())

func open_panel_tab(tab_idx: int) -> void:
	if is_title_open():
		return
	if _dialogue_panel.visible:
		close_dialogue()
	close_settings_modal()
	_main_panel.visible = true
	_main_panel.open_tab(tab_idx)
	panel_toggled.emit(true)

func is_modal_open() -> bool:
	var v_open: bool = _victory_modal != null and _victory_modal.visible
	var s_open: bool = _settings_modal != null and _settings_modal.visible
	var t_open: bool = _title_overlay != null and _title_overlay.visible
	return _main_panel.visible or _dialogue_panel.visible or v_open or s_open or t_open

func show_notice(text: String) -> void:
	_notice_lbl.text = text
	_notice_panel.visible = true
	_notice_timer = 3.2

func _on_boss_state_changed(active: bool, b_name: String, cur_hp: int, m_hp: int) -> void:
	_boss_box.visible = active
	if active:
		_boss_name_lbl.text = "首领 · %s" % b_name
		_boss_bar.max_value = maxi(1, m_hp)
		_boss_bar.value = cur_hp

func _on_boss_poise_changed(cur_poise: int, m_poise: int, staggered: bool) -> void:
	if _boss_poise_bar == null or _boss_poise_lbl == null:
		return
	_boss_poise_bar.max_value = maxi(1, m_poise)
	_boss_poise_bar.value = m_poise if staggered else cur_poise
	if _boss_poise_fill != null:
		_boss_poise_fill.bg_color = Color("#5ef2e1") if staggered else Color("#e5b84b")
	if staggered:
		_boss_poise_lbl.text = "破防僵直！全伤 +35%"
		_boss_poise_lbl.add_theme_color_override("font_color", Color("#7efcf0"))
	else:
		_boss_poise_lbl.text = "架势 %d/%d" % [cur_poise, m_poise]
		_boss_poise_lbl.add_theme_color_override("font_color", Color("#f2d488"))

func _on_combo_changed(combo: int) -> void:
	if _combo_panel == null or _combo_lbl == null:
		return
	if combo < 2:
		_combo_panel.visible = false
		return
	_combo_panel.visible = true
	_combo_lbl.text = "连击 ×%d" % combo
	if _combo_sub_lbl != null:
		_combo_sub_lbl.text = "剑神附体!" if combo >= 15 else ("破势如虹" if combo >= 8 else "剑意渐起")

func _on_lock_target_changed(target: Node3D) -> void:
	if _lock_lbl == null:
		return
	_lock_lbl.text = "已锁定" if (target != null and is_instance_valid(target)) else ""

func _on_chapter_progress_changed(cur_kills: int, required: int, boss_active: bool) -> void:
	_refresh_stage_banner(cur_kills, required, boss_active)

func _refresh_stage_banner(cur_kills: int = 0, required: int = 0, boss_active: bool = false) -> void:
	if _stage_bar == null:
		return
	if GameState.current_mode == "town":
		_stage_bar.visible = false
		return
	_stage_bar.visible = true
	if GameState.current_mode == "secret_realm":
		var sr: Dictionary = ChapterData.get_secret_realm(GameState.active_secret_realm_id)
		_stage_lbl.text = "【秘境】%s · 第 %d 层 · 斩妖 %d" % [str(sr.get("name", "")), GameState.active_secret_tier, cur_kills]
		_stage_exit_btn.text = "满载归山"
	else:
		var ch: Dictionary = GameState.get_chapter(GameState.active_chapter_num)
		var cfg: Dictionary = ChapterData.get_stage_config(GameState.active_stage_id)
		var wm: Dictionary = ChapterData.get_world_meta(str(cfg.get("world", "mortal")))
		var req_v: int = required if required > 0 else int(cfg.get("kills_for_boss_3d", 10))
		var prog_str: String = "首领战进行中！" if boss_active else ("妖潮进度 %d/%d（满额唤首领或敲钟）" % [cur_kills, req_v])
		_stage_lbl.text = "【%s】%s · %s · %s" % [str(wm.get("name", "")), str(ch.get("title", "")), str(cfg.get("mechanic_name", "")), prog_str]
		_stage_exit_btn.text = "返回仙镇"

func spawn_damage_popup(world_pos: Vector3, amount: int, is_crit: bool) -> void:
	var lbl: Label = Label.new()
	lbl.text = ("暴击 %d!" if is_crit else "%d") % amount
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 24 if is_crit else 18)
	lbl.add_theme_color_override("font_color", Color("#ffd859") if is_crit else Color("#fff4e0"))
	lbl.add_theme_color_override("font_outline_color", Color("#1b130e"))
	lbl.add_theme_constant_override("outline_size", 5)
	_dmg_layer.add_child(lbl)
	_dmg_popups.append({"label": lbl, "world_pos": world_pos, "life": 0.9, "max_life": 0.9, "rise": 1.8})

func spawn_callout_popup(world_pos: Vector3, text: String, color: Color) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color("#0c1416"))
	lbl.add_theme_constant_override("outline_size", 7)
	_dmg_layer.add_child(lbl)
	_dmg_popups.append({"label": lbl, "world_pos": world_pos, "life": 1.25, "max_life": 1.25, "rise": 2.2})

func refresh_hud() -> void:
	var r: Dictionary = GameState.get_current_realm()
	_realm_lbl.text = "【%s】 Lv.%d" % [str(r.get("name", "凡胎境")), GameState.level]
	_hp_bar.max_value = maxi(1, GameState.max_hp)
	_hp_bar.value = GameState.hp
	_hp_txt.text = " %d/%d" % [GameState.hp, GameState.max_hp]
	_sp_bar.max_value = maxf(1.0, GameState.max_spirit)
	_sp_bar.value = GameState.spirit
	_power_lbl.text = "战力 %d · 灵石 %d · 玄铁 %d · 丹 %d" % [GameState.get_combat_power(), GameState.spirit_stones, GameState.iron, GameState.pills]

	var qs: Dictionary = GameState.get_active_quest_summary()
	_quest_title_lbl.text = "主线 %d/%d · %s" % [int(qs.get("index", 1)), int(qs.get("total", 12)), str(qs.get("title", ""))]
	_quest_prog_lbl.text = str(qs.get("progress", ""))
	_quest_btn.visible = bool(qs.get("ready", false))

	var cp: Dictionary = GameState.CAMERA_PRESETS[clampi(GameState.camera_preset_index, 0, GameState.CAMERA_PRESETS.size() - 1)]
	_cam_btn.text = "%s (V)" % str(cp.get("name", "原神越肩"))
	_quality_btn.text = "%s · %dFPS" % [GameState.get_quality_label(), _fps_val]
	if _mute_btn != null:
		var all_muted: bool = XianxiaAudio.is_bgm_muted() and XianxiaAudio.is_sfx_muted()
		_mute_btn.text = "静音中" if all_muted else "声乐"
	if _player_ref != null:
		_flight_btn.text = "御剑中 (C)" if _player_ref.is_flying else "御剑 (C)"
	if _treasure_name_lbl != null:
		var eq_t: Dictionary = GameState.get_equipped_treasure()
		var t_nm: String = str(eq_t.get("name", "青竹剑匣"))
		if t_nm.length() > 4:
			t_nm = t_nm.substr(0, 4)
		_treasure_name_lbl.text = t_nm
	if _combat_ref != null:
		_refresh_stage_banner(
			_combat_ref.secret_kills if GameState.current_mode == "secret_realm" else _combat_ref.chapter_kills,
			_combat_ref.kills_required_for_boss,
			_combat_ref.active_boss != null
		)

func _set_label_text_if_changed(lbl: Label, txt: String) -> void:
	if lbl != null and lbl.text != txt:
		lbl.text = txt

func _process(delta: float) -> void:
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.45:
		_fps_val = maxi(1, int(round(float(_fps_frames) / _fps_accum)))
		_fps_accum = 0.0
		_fps_frames = 0
		_quality_btn.text = "%s · %dFPS" % [GameState.get_quality_label(), _fps_val]

	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0:
			_notice_panel.visible = false

	if _boss_intro_timer > 0.0 and _boss_intro_panel != null:
		_boss_intro_timer = maxf(0.0, _boss_intro_timer - delta)
		if _boss_intro_timer <= 0.0:
			_boss_intro_panel.visible = false
		elif _boss_intro_timer < 0.6:
			_boss_intro_panel.modulate.a = clampf(_boss_intro_timer / 0.6, 0.0, 1.0)
		else:
			_boss_intro_panel.modulate.a = 1.0

	if _player_ref != null:
		for i: int in range(_skill_cd_lbls.size()):
			var cd: float = _player_ref.get_skill_cooldown(i)
			_set_label_text_if_changed(_skill_cd_lbls[i], ("%.1fs" % cd) if cd > 0.05 else "")
		if _heavy_cd_lbl != null:
			var hcd: float = _player_ref.get_heavy_cooldown()
			_set_label_text_if_changed(_heavy_cd_lbl, ("%.1fs" % hcd) if hcd > 0.05 else "")
		if _parry_cd_lbl != null:
			var pcd: float = _player_ref.get_parry_cooldown()
			_set_label_text_if_changed(_parry_cd_lbl, ("%.1fs" % pcd) if pcd > 0.05 else "")
		if _treasure_cd_lbl != null:
			var tcd: float = _player_ref.get_treasure_cooldown()
			_set_label_text_if_changed(_treasure_cd_lbl, ("%.1fs" % tcd) if tcd > 0.05 else "")
		if _dodge_cd_lbl != null:
			var dcd: float = _player_ref.get_dodge_cooldown()
			_set_label_text_if_changed(_dodge_cd_lbl, ("%.1fs" % dcd) if dcd > 0.05 else "")
		if _radar_ctrl != null:
			_radar_accum += delta
			if _radar_accum >= 0.05:
				_radar_accum = 0.0
				_radar_ctrl.player_pos = Vector2(_player_ref.global_position.x, _player_ref.global_position.z)
				if _combat_ref != null:
					_radar_ctrl.enemies = _combat_ref.get_radar_enemies()
				_radar_ctrl.queue_redraw()

	for cid_v: Variant in _pill_dock_cards.keys():
		var cid: String = str(cid_v)
		var entry: Dictionary = _pill_dock_cards[cid] as Dictionary
		var st_lbl: Label = entry.get("status") as Label
		var card_n: PanelContainer = entry.get("card") as PanelContainer
		var cnt: int = GameState.get_consumable_count(cid)
		var ccd: float = _combat_ref.get_consumable_cooldown(cid) if _combat_ref != null else 0.0
		var ward_rem: float = _combat_ref.get_ward_remaining() if (_combat_ref != null and cid == "ward_talisman") else 0.0
		var new_txt: String = ""
		var new_mode: String = ""
		var new_col: Color = Color("#ffe07a")
		var new_alpha: float = 1.0 if (cnt > 0 or ward_rem > 0.05) else 0.55
		if ward_rem > 0.05:
			new_txt = "护体 %.1fs" % ward_rem
			new_mode = "ward"
			new_col = Color("#ffe066")
		elif ccd > 0.05:
			new_txt = "×%d %.1fs" % [cnt, ccd]
			new_mode = "cd"
			new_col = Color("#9ab0ad")
		elif cnt > 0:
			new_txt = "×%d" % cnt
			new_mode = "ready"
			new_col = Color("#ffe07a")
		else:
			new_txt = "×%d" % cnt
			new_mode = "empty"
			new_col = Color("#ff8a7a")
		if st_lbl != null and str(entry.get("last_txt", "")) != new_txt:
			st_lbl.text = new_txt
			entry["last_txt"] = new_txt
		if str(entry.get("last_mode", "")) != new_mode:
			entry["last_mode"] = new_mode
			if st_lbl != null:
				st_lbl.add_theme_color_override("font_color", new_col)
			if card_n != null:
				card_n.modulate.a = new_alpha

	var cam: Camera3D = _cam_ref.get_camera() if _cam_ref != null else null
	for i: int in range(_dmg_popups.size() - 1, -1, -1):
		var pop: Dictionary = _dmg_popups[i]
		var life: float = float(pop["life"]) - delta
		var max_life: float = maxf(0.1, float(pop.get("max_life", 0.9)))
		pop["life"] = life
		var lbl: Label = pop["label"] as Label
		if life <= 0.0 or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			_dmg_popups.remove_at(i)
			continue
		var wp: Vector3 = (pop["world_pos"] as Vector3) + Vector3(0.0, float(pop["rise"]) * delta, 0.0)
		pop["world_pos"] = wp
		if cam != null and not cam.is_position_behind(wp):
			lbl.visible = true
			lbl.position = cam.unproject_position(wp) - Vector2(28.0, 12.0)
			lbl.modulate.a = clampf(life / max_life, 0.0, 1.0)
		else:
			lbl.visible = false
