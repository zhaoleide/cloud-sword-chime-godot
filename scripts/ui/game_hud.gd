class_name GameHUD
extends CanvasLayer

signal panel_toggled(is_open: bool)
signal dialogue_toggled(is_open: bool)
signal quality_clicked
signal camera_clicked
signal flight_clicked
signal boss_summon_clicked
signal breakthrough_clicked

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
var _panel_btn: Button = null

var _boss_box: PanelContainer = null
var _boss_name_lbl: Label = null
var _boss_bar: ProgressBar = null

var _notice_panel: PanelContainer = null
var _notice_lbl: Label = null
var _notice_timer: float = 0.0

var _dialogue_panel: PanelContainer = null
var _dlg_name_lbl: Label = null
var _dlg_body_lbl: Label = null
var _dlg_action_btn: Button = null
var _active_npc: Dictionary = {}

var _main_panel: PanelContainer = null
var _panel_info_lbl: RichTextLabel = null
var _panel_slots_lbl: RichTextLabel = null

var _skill_cd_lbls: Array[Label] = []
var _dmg_layer: Control = null
var _dmg_popups: Array[Dictionary] = []

var _radar_ctrl: _MiniRadar = null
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

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		# Full ink radar background (ZERO Fog of War!)
		draw_circle(c, r, Color(0.08, 0.14, 0.16, 0.88))
		draw_arc(c, r, 0.0, TAU, 48, Color(0.85, 0.70, 0.34, 0.90), 2.0)
		draw_arc(c, r * 0.5, 0.0, TAU, 36, Color(0.45, 0.75, 0.72, 0.25), 1.0)
		# East ocean zone hint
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
			var mp2: Vector2 = c + (ep - player_pos) * scale_m
			if mp2.distance_to(c) < r - 3.0:
				draw_circle(mp2, 5.0 if is_b else 2.6, Color("#ff4936") if is_b else Color("#ff9860"))
		# Hero arrow at center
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
	_build_boss_and_notice(root)
	_build_bottom_skill_bar(root)
	_build_dialogue_popup(root)
	_build_main_panel(root)

	GameState.stats_changed.connect(refresh_hud)
	GameState.quest_updated.connect(refresh_hud)
	GameState.notice_requested.connect(show_notice)
	refresh_hud()

func bind_refs(p: PlayerController, w: WorldBuilder, cs: CombatSystem, cam: OrbitCamera) -> void:
	_player_ref = p
	_world_ref = w
	_combat_ref = cs
	_cam_ref = cam
	cs.damage_dealt.connect(spawn_damage_popup)
	cs.boss_state_changed.connect(_on_boss_state_changed)
	if _radar_ctrl != null:
		_radar_ctrl.landmarks = w.radar_landmarks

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
	box.custom_minimum_size = Vector2(290, 0)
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
	_sp_bar.custom_minimum_size = Vector2(240, 8)
	_sp_bar.show_percentage = false
	var sp_fill: StyleBoxFlat = StyleBoxFlat.new()
	sp_fill.bg_color = Color("#45d9ca")
	sp_fill.set_corner_radius_all(3)
	_sp_bar.add_theme_stylebox_override("fill", sp_fill)
	v.add_child(_sp_bar)

	_power_lbl = Label.new()
	_power_lbl.add_theme_font_size_override("font_size", 13)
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
	_quest_prog_lbl.add_theme_font_size_override("font_size", 13)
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
	wrap.offset_left = -460
	wrap.offset_top = 18
	wrap.offset_right = -20
	wrap.offset_bottom = 260
	wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	wrap.add_theme_constant_override("separation", 8)
	root.add_child(wrap)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 6)
	wrap.add_child(row)

	_quality_btn = _make_pill_btn("画质 · 均衡 · 60 FPS")
	_quality_btn.pressed.connect(func() -> void: quality_clicked.emit())
	row.add_child(_quality_btn)

	_cam_btn = _make_pill_btn("视角 (V)")
	_cam_btn.pressed.connect(func() -> void: camera_clicked.emit())
	row.add_child(_cam_btn)

	_flight_btn = _make_pill_btn("御剑 (C)")
	_flight_btn.pressed.connect(func() -> void: flight_clicked.emit())
	row.add_child(_flight_btn)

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
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color("#f6efe2"))
	b.add_theme_stylebox_override("normal", _make_panel_style(Color(0.10, 0.16, 0.18, 0.90), Color(0.84, 0.69, 0.34, 0.68), 6))
	b.add_theme_stylebox_override("hover", _make_panel_style(Color(0.17, 0.34, 0.34, 0.96), Color(1.0, 0.86, 0.45, 0.95), 6))
	return b

func _build_boss_and_notice(root: Control) -> void:
	_boss_box = PanelContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_box.offset_left = 480
	_boss_box.offset_right = -480
	_boss_box.offset_top = 18
	_boss_box.offset_bottom = 86
	_boss_box.visible = false
	_boss_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.09, 0.09, 0.90), Color(0.90, 0.65, 0.25, 0.90)))
	root.add_child(_boss_box)

	var bv: VBoxContainer = VBoxContainer.new()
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

	_notice_panel = PanelContainer.new()
	_notice_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_notice_panel.offset_left = 540
	_notice_panel.offset_right = -540
	_notice_panel.offset_top = 98
	_notice_panel.offset_bottom = 140
	_notice_panel.visible = false
	_notice_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.96, 0.93, 0.85, 0.94), Color(0.18, 0.48, 0.46, 0.82), 5))
	root.add_child(_notice_panel)
	_notice_lbl = Label.new()
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.add_theme_color_override("font_color", Color("#172628"))
	_notice_panel.add_child(_notice_lbl)

func _build_bottom_skill_bar(root: Control) -> void:
	var bar_wrap: HBoxContainer = HBoxContainer.new()
	bar_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_wrap.offset_top = -98
	bar_wrap.offset_bottom = -20
	bar_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_wrap.add_theme_constant_override("separation", 10)
	root.add_child(bar_wrap)

	var defs: Array[Array] = [
		["J / 左键", "三段剑斩", Color("#5ee8d8"), -1],
		["1", "万剑归宗", Color("#64f2e2"), 0],
		["2", "业火红莲", Color("#ff7048"), 1],
		["3", "九天引雷", Color("#a988ff"), 2],
		["C", "御剑飞行", Color("#58c6ff"), -2],
		["B", "敲钟唤龙", Color("#ffba4a"), -3],
		["R", "渡劫破境", Color("#ffe066"), -4],
	]
	_skill_cd_lbls.clear()
	for d: Array in defs:
		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(92, 66)
		slot.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.16, 0.90), d[2] as Color, 8))
		var sv: VBoxContainer = VBoxContainer.new()
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_child(sv)
		var k_lbl: Label = Label.new()
		k_lbl.text = str(d[0])
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.add_theme_font_size_override("font_size", 11)
		k_lbl.add_theme_color_override("font_color", d[2] as Color)
		sv.add_child(k_lbl)
		var n_lbl: Label = Label.new()
		n_lbl.text = str(d[1])
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.add_theme_font_size_override("font_size", 13)
		n_lbl.add_theme_color_override("font_color", Color("#f6efe2"))
		sv.add_child(n_lbl)
		var cd_lbl: Label = Label.new()
		cd_lbl.text = ""
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.add_theme_font_size_override("font_size", 11)
		cd_lbl.add_theme_color_override("font_color", Color("#ffcf6e"))
		sv.add_child(cd_lbl)
		if int(d[3]) >= 0:
			_skill_cd_lbls.append(cd_lbl)
		bar_wrap.add_child(slot)

func _build_dialogue_popup(root: Control) -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 360
	_dialogue_panel.offset_right = -360
	_dialogue_panel.offset_top = -280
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
	_main_panel = PanelContainer.new()
	_main_panel.set_anchors_preset(Control.PRESET_CENTER)
	_main_panel.offset_left = -430
	_main_panel.offset_right = 430
	_main_panel.offset_top = -255
	_main_panel.offset_bottom = 255
	_main_panel.visible = false
	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.96, 0.93, 0.87, 0.97), Color(0.72, 0.56, 0.22, 0.95), 12))
	root.add_child(_main_panel)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_main_panel.add_child(mv)

	var hdr: HBoxContainer = HBoxContainer.new()
	mv.add_child(hdr)
	var title: Label = Label.new()
	title.text = "云剑鸣 · 道途境界与 VRoid/GLB 热替换槽位"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#19403e"))
	hdr.add_child(title)
	var cls: Button = Button.new()
	cls.text = "× 关闭 (Tab)"
	cls.pressed.connect(toggle_main_panel)
	hdr.add_child(cls)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	mv.add_child(cols)

	_panel_info_lbl = RichTextLabel.new()
	_panel_info_lbl.bbcode_enabled = true
	_panel_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_info_lbl.add_theme_color_override("default_color", Color("#25211a"))
	cols.add_child(_panel_info_lbl)

	_panel_slots_lbl = RichTextLabel.new()
	_panel_slots_lbl.bbcode_enabled = true
	_panel_slots_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_slots_lbl.add_theme_color_override("default_color", Color("#25211a"))
	cols.add_child(_panel_slots_lbl)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 10)
	mv.add_child(foot)
	var gear_btn: Button = Button.new()
	gear_btn.text = "一键换装最强法器"
	gear_btn.pressed.connect(func() -> void: GameState.equip_best_gear(); _refresh_panel_text())
	foot.add_child(gear_btn)
	var bt_btn: Button = Button.new()
	bt_btn.text = "渡劫破境 (R)"
	bt_btn.pressed.connect(func() -> void: breakthrough_clicked.emit(); _refresh_panel_text())
	foot.add_child(bt_btn)
	var boss_btn: Button = Button.new()
	boss_btn.text = "敲钟讨伐太古青龙影 (B)"
	boss_btn.pressed.connect(func() -> void: toggle_main_panel(); boss_summon_clicked.emit())
	foot.add_child(boss_btn)

func open_npc_dialogue(npc: Dictionary) -> void:
	_active_npc = npc
	GameState.record_npc_talk(str(npc.get("id", "")))
	_dlg_name_lbl.text = "%s · %s" % [str(npc.get("name", "")), str(npc.get("title", ""))]
	var greet_arr: Variant = npc.get("greeting", [])
	var body_txt: String = "道友安好。"
	if typeof(greet_arr) == TYPE_ARRAY and not (greet_arr as Array).is_empty():
		body_txt = "\n".join(greet_arr as Array)
	_dlg_body_lbl.text = body_txt
	_dlg_action_btn.text = str(npc.get("actionLabel", "领受指点"))
	_dialogue_panel.visible = true
	dialogue_toggled.emit(true)

func close_dialogue() -> void:
	if not _dialogue_panel.visible:
		return
	_dialogue_panel.visible = false
	dialogue_toggled.emit(false)

func _on_dialogue_action() -> void:
	var n_id: String = str(_active_npc.get("id", ""))
	if n_id == "master_ouye":
		GameState.equip_best_gear()
	elif n_id == "alchemist_qinglian":
		GameState.heal_full()
		GameState.pills += 1
		GameState.notice_requested.emit("青莲丹仙赐回春灵丹 · 破境丹 +1")
	elif n_id == "envoy_tianshu":
		boss_summon_clicked.emit()
	else:
		if not GameState.claim_quest_reward():
			GameState.notice_requested.emit("已领受长老指点，可前往南侧终南试炼场斩妖试锋！")
	close_dialogue()

func toggle_main_panel() -> void:
	_main_panel.visible = not _main_panel.visible
	if _main_panel.visible:
		_refresh_panel_text()
	panel_toggled.emit(_main_panel.visible)

func is_modal_open() -> bool:
	return _main_panel.visible or _dialogue_panel.visible

func _refresh_panel_text() -> void:
	var r: Dictionary = GameState.get_current_realm()
	var nxt: Dictionary = GameState.get_next_realm()
	var info: String = "[b]当前境界：[/b]%s（%s）\n" % [str(r.get("name", "")), str(r.get("formName", ""))]
	info += "[b]等级 / 战力：[/b]Lv.%d  /  %d\n" % [GameState.level, GameState.get_combat_power()]
	info += "[b]灵石 / 破境丹：[/b]%d  /  %d 枚\n" % [GameState.spirit_stones, GameState.pills]
	info += "[b]攻击 / 防御 / 暴击：[/b]%d / %d / %d%%\n" % [GameState.attack_power, GameState.defense, int(GameState.crit_rate * 100.0)]
	if not nxt.is_empty():
		info += "[b]下一境界：[/b]%s（需 1 枚破境丹或 %d 灵石）\n\n" % [str(nxt.get("name", "")), GameState.get_breakthrough_cost()]
	info += "[b]已穿戴法器：[/b]\n"
	for slot_k: Variant in GameState.equipped.keys():
		var it: Dictionary = GameState.equipped[slot_k] as Dictionary
		info += " • %s（攻+%d 血+%d 防+%d）\n" % [str(it.get("name", "")), int(it.get("atk", 0)), int(it.get("hp", 0)), int(it.get("def", 0))]
	info += "\n[b]十二章主线章节：[/b]\n"
	for ch: Dictionary in GameState.chapters.slice(0, 6):
		info += " %s（推荐 Lv.%d）\n" % [str(ch.get("title", "")), int(ch.get("recLevel", 1))]
	_panel_info_lbl.text = info

	var stxt: String = "[b]VRoid / Blender .glb 热替换槽位：[/b]\n"
	stxt += "[color=#1b5955]放入即自动生效（无需重打包）：[/color]\n"
	stxt += "%s\n\n" % AssetSlots.get_user_models_display_path()
	for entry: Dictionary in AssetSlots.get_slot_status_report().slice(0, 9):
		stxt += " • [b]%s[/b]：%s\n" % [str(entry.get("id", "")), str(entry.get("status", ""))]
	_panel_slots_lbl.text = stxt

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

func spawn_damage_popup(world_pos: Vector3, amount: int, is_crit: bool) -> void:
	var lbl: Label = Label.new()
	lbl.text = ("暴击 %d!" if is_crit else "%d") % amount
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 24 if is_crit else 18)
	lbl.add_theme_color_override("font_color", Color("#ffd859") if is_crit else Color("#fff4e0"))
	lbl.add_theme_color_override("font_outline_color", Color("#1b130e"))
	lbl.add_theme_constant_override("outline_size", 5)
	_dmg_layer.add_child(lbl)
	_dmg_popups.append({"label": lbl, "world_pos": world_pos, "life": 0.9, "rise": 1.8})

func refresh_hud() -> void:
	var r: Dictionary = GameState.get_current_realm()
	_realm_lbl.text = "【%s】 Lv.%d" % [str(r.get("name", "凡胎境")), GameState.level]
	_hp_bar.max_value = maxi(1, GameState.max_hp)
	_hp_bar.value = GameState.hp
	_hp_txt.text = " %d/%d" % [GameState.hp, GameState.max_hp]
	_sp_bar.max_value = maxf(1.0, GameState.max_spirit)
	_sp_bar.value = GameState.spirit
	_power_lbl.text = "战力 %d · 灵石 %d · 破境丹 %d" % [GameState.get_combat_power(), GameState.spirit_stones, GameState.pills]

	var qs: Dictionary = GameState.get_active_quest_summary()
	_quest_title_lbl.text = "主线 %d/%d · %s" % [int(qs.get("index", 1)), int(qs.get("total", 12)), str(qs.get("title", ""))]
	_quest_prog_lbl.text = str(qs.get("progress", ""))
	_quest_btn.visible = bool(qs.get("ready", false))

	var cp: Dictionary = GameState.CAMERA_PRESETS[clampi(GameState.camera_preset_index, 0, GameState.CAMERA_PRESETS.size() - 1)]
	_cam_btn.text = "视角 · %s (V)" % str(cp.get("name", "原神越肩"))
	_quality_btn.text = "画质 · %s · %d FPS" % [GameState.get_quality_label(), _fps_val]
	if _player_ref != null:
		_flight_btn.text = "御剑中 (C)" if _player_ref.is_flying else "御剑 (C)"

func _process(delta: float) -> void:
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.45:
		_fps_val = maxi(1, int(round(float(_fps_frames) / _fps_accum)))
		_fps_accum = 0.0
		_fps_frames = 0
		_quality_btn.text = "画质 · %s · %d FPS" % [GameState.get_quality_label(), _fps_val]

	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0:
			_notice_panel.visible = false

	if _player_ref != null:
		for i: int in range(_skill_cd_lbls.size()):
			var cd: float = _player_ref.get_skill_cooldown(i)
			_skill_cd_lbls[i].text = ("%.1fs" % cd) if cd > 0.05 else ""
		if _radar_ctrl != null:
			_radar_ctrl.player_pos = Vector2(_player_ref.global_position.x, _player_ref.global_position.z)
			if _combat_ref != null:
				_radar_ctrl.enemies = _combat_ref.get_radar_enemies()
			_radar_ctrl.queue_redraw()

	# Project 3D damage popups
	var cam: Camera3D = _cam_ref.get_camera() if _cam_ref != null else null
	for i: int in range(_dmg_popups.size() - 1, -1, -1):
		var pop: Dictionary = _dmg_popups[i]
		var life: float = float(pop["life"]) - delta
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
			lbl.modulate.a = clampf(life / 0.9, 0.0, 1.0)
		else:
			lbl.visible = false
