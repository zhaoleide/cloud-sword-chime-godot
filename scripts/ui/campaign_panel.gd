class_name CampaignPanel
extends PanelContainer

signal close_requested
signal chapter_enter_requested(chapter_num: int)
signal secret_realm_enter_requested(realm_id: String, tier: int)
signal return_to_town_requested
signal breakthrough_requested
signal boss_summon_requested
signal consumable_use_requested(cid: String)

const TAB_COUNT: int = 7

var _tabs: TabContainer = null
var _font: Font = null
var _return_btn: Button = null
var _secret_tier: int = 1
var _tier_lbl: Label = null

var _campaign_vbox: VBoxContainer = null
var _secret_vbox: VBoxContainer = null
var _forge_vbox: VBoxContainer = null
var _arts_vbox: VBoxContainer = null
var _treasure_vbox: VBoxContainer = null
var _alchemy_vbox: VBoxContainer = null
var _realm_info_lbl: RichTextLabel = null
var _slots_info_lbl: RichTextLabel = null
var _save_slot_btns: Array[Button] = []

var _dirty_tabs: Array[bool] = [true, true, true, true, true, true, true]
var _tab_rebuild_counts: Array[int] = [0, 0, 0, 0, 0, 0, 0]
var _style_cache: Dictionary = {}

func setup(font: Font) -> void:
	_font = font
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -460
	offset_right = 460
	offset_top = -300
	offset_bottom = 300
	add_theme_stylebox_override("panel", _make_style(Color(0.96, 0.93, 0.87, 0.98), Color(0.72, 0.56, 0.22, 0.96), 12))

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	add_child(root_v)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	var title: Label = Label.new()
	title.text = "云剑鸣 · 十二章征途与洞府系统"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#19403e"))
	hdr.add_child(title)

	_return_btn = Button.new()
	_return_btn.text = "返回云深仙镇"
	_style_btn(_return_btn, Color("#246b67"))
	_return_btn.pressed.connect(func() -> void: return_to_town_requested.emit())
	hdr.add_child(_return_btn)

	var cls: Button = Button.new()
	cls.text = "× 关闭 (Tab/M)"
	_style_btn(cls, Color("#5f4b36"))
	cls.pressed.connect(func() -> void: close_requested.emit())
	hdr.add_child(cls)

	# Tabs styled as warm Xuan-paper parchment + jade/gold active tab
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_stylebox_override("panel", _make_style(Color(0.94, 0.90, 0.82, 0.98), Color(0.76, 0.60, 0.28, 0.85), 8, 10))
	_tabs.add_theme_stylebox_override("tab_selected", _make_style(Color("#1e625e"), Color("#e0b84c"), 6, 8))
	_tabs.add_theme_stylebox_override("tab_unselected", _make_style(Color("#e4dccb"), Color("#b8ab92"), 6, 8))
	_tabs.add_theme_stylebox_override("tab_hovered", _make_style(Color("#d6cbb4"), Color("#c99d4a"), 6, 8))
	_tabs.add_theme_color_override("font_selected_color", Color("#fff9ea"))
	_tabs.add_theme_color_override("font_unselected_color", Color("#2a241b"))
	_tabs.add_theme_color_override("font_hovered_color", Color("#2a241b"))
	root_v.add_child(_tabs)

	_campaign_vbox = _add_scroll_tab("十二章出征")
	_secret_vbox = _add_scroll_tab("五大秘境")
	_forge_vbox = _add_scroll_tab("炼器与背包")
	_arts_vbox = _add_scroll_tab("藏经神通")
	_treasure_vbox = _add_scroll_tab("本命法宝")
	_alchemy_vbox = _add_scroll_tab("青莲丹房")
	_build_realm_and_slots_tab()

	_tabs.tab_changed.connect(_on_tab_changed)
	GameState.consumables_changed.connect(func() -> void:
		if visible:
			refresh()
	)
	refresh()

func _add_scroll_tab(tab_name: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_name
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	return v

func _build_realm_and_slots_tab() -> void:
	var page: VBoxContainer = VBoxContainer.new()
	page.name = "境界与槽位"
	page.add_theme_constant_override("separation", 8)
	_tabs.add_child(page)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	page.add_child(cols)

	_realm_info_lbl = RichTextLabel.new()
	_realm_info_lbl.bbcode_enabled = true
	_realm_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_realm_info_lbl.add_theme_color_override("default_color", Color("#25211a"))
	cols.add_child(_realm_info_lbl)

	_slots_info_lbl = RichTextLabel.new()
	_slots_info_lbl.bbcode_enabled = true
	_slots_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_info_lbl.add_theme_color_override("default_color", Color("#25211a"))
	cols.add_child(_slots_info_lbl)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	page.add_child(foot)

	var slot_lbl: Label = Label.new()
	slot_lbl.text = "存档槽："
	slot_lbl.add_theme_font_size_override("font_size", 13)
	slot_lbl.add_theme_color_override("font_color", Color("#25211a"))
	foot.add_child(slot_lbl)

	for s_idx: int in range(1, GameState.MAX_SAVE_SLOTS + 1):
		var sp_b: Button = Button.new()
		sp_b.text = "档%d" % s_idx
		sp_b.custom_minimum_size = Vector2(46, 32)
		var cap_s: int = s_idx
		_style_btn(sp_b, Color("#1e625e") if s_idx == GameState.active_save_slot else Color("#70685b"))
		sp_b.pressed.connect(func() -> void:
			GameState.select_save_slot(cap_s)
			refresh()
		)
		foot.add_child(sp_b)
		_save_slot_btns.append(sp_b)

	var save_b: Button = Button.new()
	save_b.text = "手动存档"
	_style_btn(save_b, Color("#246b67"))
	save_b.pressed.connect(func() -> void:
		if GameState.save_game():
			GameState.notice_requested.emit("仙途存档已写入档位 %d" % GameState.active_save_slot)
			refresh()
	)
	foot.add_child(save_b)

	var load_b: Button = Button.new()
	load_b.text = "读取存档"
	_style_btn(load_b, Color("#3b6e8c"))
	load_b.pressed.connect(func() -> void:
		if GameState.load_game():
			GameState.notice_requested.emit("已读取档位 %d 存档进度" % GameState.active_save_slot)
			refresh()
	)
	foot.add_child(load_b)

	var bt_b: Button = Button.new()
	bt_b.text = "渡劫破境 (R)"
	_style_btn(bt_b, Color("#a87b1e"))
	bt_b.pressed.connect(func() -> void:
		breakthrough_requested.emit()
		refresh()
	)
	foot.add_child(bt_b)

	var boss_b: Button = Button.new()
	boss_b.text = "敲钟唤首领 (B)"
	_style_btn(boss_b, Color("#9e3528"))
	boss_b.pressed.connect(func() -> void:
		close_requested.emit()
		boss_summon_requested.emit()
	)
	foot.add_child(boss_b)

func get_tab_rebuild_count(idx: int) -> int:
	if idx < 0 or idx >= TAB_COUNT:
		return 0
	return _tab_rebuild_counts[idx]

func is_tab_dirty(idx: int) -> bool:
	if idx < 0 or idx >= TAB_COUNT:
		return false
	return _dirty_tabs[idx]

func _on_tab_changed(idx: int) -> void:
	_ensure_tab_built(idx)

func _ensure_tab_built(tab_idx: int) -> void:
	var idx: int = clampi(tab_idx, 0, TAB_COUNT - 1)
	if not _dirty_tabs[idx]:
		return
	_dirty_tabs[idx] = false
	_tab_rebuild_counts[idx] += 1
	match idx:
		0:
			_rebuild_campaign_tab()
		1:
			_rebuild_secret_tab()
		2:
			_rebuild_forge_tab()
		3:
			_rebuild_arts_tab()
		4:
			_rebuild_treasure_tab()
		5:
			_rebuild_alchemy_tab()
		6:
			_refresh_realm_tab()

func open_tab(tab_idx: int) -> void:
	if _tabs != null:
		var clamped: int = clampi(tab_idx, 0, _tabs.get_tab_count() - 1)
		_tabs.current_tab = clamped
		_ensure_tab_built(clamped)
	else:
		refresh()

func refresh() -> void:
	if _tabs == null:
		return
	if _return_btn != null:
		_return_btn.visible = GameState.current_mode != "town"
	for i: int in range(TAB_COUNT):
		_dirty_tabs[i] = true
	_ensure_tab_built(_tabs.current_tab)

func _clear_children(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _make_style(bg: Color, border: Color, radius: int = 8, margin: int = 8) -> StyleBoxFlat:
	var key: String = "%s|%s|%d|%d" % [bg.to_html(true), border.to_html(true), radius, margin]
	if _style_cache.has(key):
		return _style_cache[key] as StyleBoxFlat
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	_style_cache[key] = sb
	return sb

func _style_btn(b: Button, accent: Color = Color("#246b67")) -> void:
	b.add_theme_stylebox_override("normal", _make_style(accent, Color("#e0b84c"), 6, 8))
	b.add_theme_stylebox_override("hover", _make_style(accent.lightened(0.14), Color("#ffe082"), 6, 8))
	b.add_theme_stylebox_override("pressed", _make_style(accent.darkened(0.15), Color("#ffd54f"), 6, 8))
	b.add_theme_stylebox_override("disabled", _make_style(Color("#c9c2b4"), Color("#a69e8e"), 6, 8))
	b.add_theme_color_override("font_color", Color("#fff9ea"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("#fff3cc"))
	b.add_theme_color_override("font_disabled_color", Color("#635c50"))

func _make_card(border_col: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _make_style(Color(0.99, 0.97, 0.93, 0.96), border_col, 8, 9))
	return p

func _rebuild_campaign_tab() -> void:
	_clear_children(_campaign_vbox)

	# Difficulty bar
	var d_card: PanelContainer = _make_card(Color("#3a6e6a"))
	_campaign_vbox.add_child(d_card)
	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 5)
	d_card.add_child(dv)

	var d_row: HBoxContainer = HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 6)
	dv.add_child(d_row)
	var d_lbl: Label = Label.new()
	d_lbl.text = "天道难度："
	d_lbl.add_theme_color_override("font_color", Color("#19403e"))
	d_row.add_child(d_lbl)
	for did: String in GameState.DIFFICULTY_ORDER:
		var dm: Dictionary = GameState.difficulties.get(did, {}) as Dictionary
		var b: Button = Button.new()
		b.text = str(dm.get("name", did))
		var is_cur: bool = (GameState.difficulty_id == did)
		if is_cur:
			_style_btn(b, Color(str(dm.get("color", "#2B7A78"))))
		else:
			b.add_theme_stylebox_override("normal", _make_style(Color("#ebe3d3"), Color("#b8ab92"), 6, 7))
			b.add_theme_stylebox_override("hover", _make_style(Color("#dcd2bc"), Color("#c99d4a"), 6, 7))
			b.add_theme_color_override("font_color", Color("#2a241b"))
			b.add_theme_color_override("font_hover_color", Color("#19403e"))
		var captured_did: String = did
		b.pressed.connect(func() -> void:
			GameState.set_difficulty(captured_did)
			refresh()
		)
		d_row.add_child(b)

	var cur_d: Dictionary = GameState.get_difficulty()
	var d_desc: Label = Label.new()
	d_desc.text = "%s（敌血 ×%.2f · 经验 ×%.2f · 爆率 ×%.2f · 已通关 %d/%d 章）" % [
		str(cur_d.get("desc", "")),
		float(cur_d.get("enemyHpMult", 1.0)),
		float(cur_d.get("xpMult", 1.0)),
		float(cur_d.get("dropRateMult", 1.0)),
		GameState.cleared_chapters.size(),
		GameState.chapters.size(),
	]
	d_desc.add_theme_font_size_override("font_size", 13)
	d_desc.add_theme_color_override("font_color", Color("#3b3428"))
	dv.add_child(d_desc)

	# 4 Worlds -> 12 Chapters
	for wid: String in ChapterData.WORLD_ORDER:
		var wmeta: Dictionary = ChapterData.get_world_meta(wid)
		var w_col: Color = Color(str(wmeta.get("badge_color", "#2B7A78")))
		var banner: PanelContainer = PanelContainer.new()
		banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		banner.add_theme_stylebox_override("panel", _make_style(w_col, w_col.lightened(0.28), 6, 7))
		var wh: Label = Label.new()
		wh.text = "▍ %s — %s" % [str(wmeta.get("name", "")), str(wmeta.get("subtitle", ""))]
		wh.add_theme_font_size_override("font_size", 15)
		wh.add_theme_color_override("font_color", Color.WHITE)
		banner.add_child(wh)
		_campaign_vbox.add_child(banner)

		for ch: Dictionary in GameState.chapters:
			if str(ch.get("world", "")) != wid:
				continue
			var ch_num: int = int(ch.get("chapterNum", 1))
			var stage_id: String = str(ch.get("stageId", "terrace"))
			var cfg: Dictionary = ChapterData.get_stage_config(stage_id)
			var unlocked: bool = GameState.is_chapter_unlocked(ch_num)
			var cleared: bool = GameState.is_chapter_cleared(stage_id)

			var card: PanelContainer = _make_card(w_col if unlocked else Color("#b5aea0"))
			_campaign_vbox.add_child(card)
			var h: HBoxContainer = HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			card.add_child(h)

			var iv: VBoxContainer = VBoxContainer.new()
			iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iv.add_theme_constant_override("separation", 2)
			h.add_child(iv)

			var badge: String = "【已通关】" if cleared else ("【可出征】" if unlocked else "【未解锁】")
			var t_lbl: Label = Label.new()
			t_lbl.text = "%s %s · %s（推荐 Lv.%d）" % [badge, str(ch.get("title", "")), str(ch.get("stageName", "")), int(ch.get("recLevel", 1))]
			t_lbl.add_theme_font_size_override("font_size", 15)
			t_lbl.add_theme_color_override("font_color", Color("#1b3f3d") if unlocked else Color("#6e695f"))
			iv.add_child(t_lbl)

			var t_id: String = str(cfg.get("first_clear_treasure", ""))
			var t_hint: String = ""
			if not t_id.is_empty() and GameState.treasures.has(t_id):
				t_hint = " · 首通法宝：%s" % str((GameState.treasures[t_id] as Dictionary).get("name", t_id))
			var sub_lbl: Label = Label.new()
			sub_lbl.text = "首领：%s  |  机制：%s  |  首通：%d灵石/%d丹%s" % [
				str(ch.get("bossName", "")),
				str(cfg.get("mechanic_name", "")),
				int(ch.get("firstClearStones", 160)),
				int(ch.get("firstClearPills", 1)),
				t_hint,
			]
			sub_lbl.add_theme_font_size_override("font_size", 12)
			sub_lbl.add_theme_color_override("font_color", Color("#403a30"))
			iv.add_child(sub_lbl)

			var lore_lbl: Label = Label.new()
			lore_lbl.text = str(ch.get("storyIntro", ""))
			lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lore_lbl.add_theme_font_size_override("font_size", 12)
			lore_lbl.add_theme_color_override("font_color", Color("#5e564a"))
			iv.add_child(lore_lbl)

			var go_btn: Button = Button.new()
			go_btn.custom_minimum_size = Vector2(110, 42)
			go_btn.text = "再战此章" if cleared else ("出征此章" if unlocked else "待前章破")
			go_btn.disabled = not unlocked
			_style_btn(go_btn, w_col if not cleared else Color("#2d7a4c"))
			var c_num: int = ch_num
			go_btn.pressed.connect(func() -> void:
				chapter_enter_requested.emit(c_num)
			)
			h.add_child(go_btn)

func _rebuild_secret_tab() -> void:
	_clear_children(_secret_vbox)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_secret_vbox.add_child(top)
	var l1: Label = Label.new()
	l1.text = "秘境层级（1–10 层，层级越高掉落越丰）："
	l1.add_theme_color_override("font_color", Color("#19403e"))
	top.add_child(l1)
	var minus_b: Button = Button.new()
	minus_b.text = " - "
	_style_btn(minus_b, Color("#4e5c5a"))
	minus_b.pressed.connect(func() -> void:
		_secret_tier = maxi(1, _secret_tier - 1)
		_rebuild_secret_tab()
	)
	top.add_child(minus_b)
	_tier_lbl = Label.new()
	_tier_lbl.text = "第 %d 层（推荐 Lv.%d）" % [_secret_tier, _secret_tier * 8]
	_tier_lbl.add_theme_color_override("font_color", Color("#8a5a18"))
	top.add_child(_tier_lbl)
	var plus_b: Button = Button.new()
	plus_b.text = " + "
	_style_btn(plus_b, Color("#4e5c5a"))
	plus_b.pressed.connect(func() -> void:
		_secret_tier = mini(10, _secret_tier + 1)
		_rebuild_secret_tab()
	)
	top.add_child(plus_b)

	for sr: Dictionary in ChapterData.SECRET_REALMS:
		var sr_col: Color = Color(str(sr.get("accent_color", "#2B7A78")))
		var card: PanelContainer = _make_card(sr_col)
		_secret_vbox.add_child(card)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var tl: Label = Label.new()
		tl.text = "%s [%s]" % [str(sr.get("name", "")), str(sr.get("tag", ""))]
		tl.add_theme_font_size_override("font_size", 16)
		tl.add_theme_color_override("font_color", Color("#1b3f3d"))
		v.add_child(tl)
		var dl: Label = Label.new()
		dl.text = "%s（经验×%.1f · 爆率×%.1f · 灵石玄铁×%.1f）" % [
			str(sr.get("desc", "")),
			float(sr.get("xp_mult", 1.0)),
			float(sr.get("drop_mult", 1.0)),
			float(sr.get("stone_mult", 1.0)),
		]
		dl.add_theme_font_size_override("font_size", 13)
		dl.add_theme_color_override("font_color", Color("#3b3428"))
		v.add_child(dl)
		var enter_b: Button = Button.new()
		enter_b.custom_minimum_size = Vector2(110, 40)
		enter_b.text = "进入秘境"
		_style_btn(enter_b, sr_col)
		var sr_id: String = str(sr.get("id", ""))
		enter_b.pressed.connect(func() -> void:
			secret_realm_enter_requested.emit(sr_id, _secret_tier)
		)
		h.add_child(enter_b)

func _rebuild_forge_tab() -> void:
	_clear_children(_forge_vbox)
	_forge_vbox.add_theme_constant_override("separation", 5)
	var hdr: Label = Label.new()
	hdr.text = "灵石：%d   |   玄铁：%d   |   累计强化：%d 次（槽位强化永久继承！）" % [GameState.spirit_stones, GameState.iron, GameState.total_enhancements]
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color("#19403e"))
	_forge_vbox.add_child(hdr)

	for slot_key: String in GameState.SLOT_KEYS:
		var s_lbl: String = str(GameState.SLOT_LABELS.get(slot_key, slot_key))
		var cost: Dictionary = GameState.get_enhance_cost(slot_key)
		var enh_lv: int = int(cost["level"])
		var card: PanelContainer = _make_card(Color("#c88e38"))
		var card_sb: StyleBoxFlat = card.get_theme_stylebox("panel") as StyleBoxFlat
		if card_sb != null:
			card_sb.content_margin_top = 4
			card_sb.content_margin_bottom = 4
		_forge_vbox.add_child(card)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)

		var eq_name: String = "未穿戴"
		var eq_stats: String = ""
		if GameState.equipped.has(slot_key) and typeof(GameState.equipped[slot_key]) == TYPE_DICTIONARY:
			var it: Dictionary = GameState.equipped[slot_key] as Dictionary
			var r_lbl: String = str(GameState.RARITY_LABELS.get(str(it.get("rarity", "common")), "凡品"))
			eq_name = "[%s] %s" % [r_lbl, str(it.get("name", ""))]
			eq_stats = "攻+%d 血+%d 防+%d" % [int(it.get("atk", 0)), int(it.get("hp", 0)), int(it.get("def", 0))]
		var l_top: Label = Label.new()
		l_top.text = "%s槽位  +%d   —   %s" % [s_lbl, enh_lv, eq_name]
		l_top.add_theme_font_size_override("font_size", 14)
		l_top.add_theme_color_override("font_color", Color("#1b3f3d"))
		v.add_child(l_top)
		var l_sub: Label = Label.new()
		var cost_txt: String = "下一级消耗：%d 灵石 + %d 玄铁" % [int(cost["stones"]), int(cost["iron"])]
		l_sub.text = ("%s   |   %s" % [eq_stats, cost_txt]) if not eq_stats.is_empty() else cost_txt
		l_sub.add_theme_font_size_override("font_size", 12)
		l_sub.add_theme_color_override("font_color", Color("#403a30"))
		v.add_child(l_sub)

		var eb: Button = Button.new()
		eb.custom_minimum_size = Vector2(96, 30)
		eb.text = "强化槽位"
		_style_btn(eb, Color("#b56c24"))
		var cap_slot: String = slot_key
		eb.pressed.connect(func() -> void:
			GameState.enhance_slot(cap_slot)
			refresh()
		)
		h.add_child(eb)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_forge_vbox.add_child(foot)
	var eq_btn: Button = Button.new()
	eq_btn.text = "一键换装最强法器"
	_style_btn(eq_btn, Color("#246b67"))
	eq_btn.pressed.connect(func() -> void:
		GameState.equip_best_gear()
		refresh()
	)
	foot.add_child(eq_btn)
	var salv_btn: Button = Button.new()
	salv_btn.text = "一键熔炼未锁装备（当前背包 %d 件）" % GameState.inventory.size()
	_style_btn(salv_btn, Color("#8f4328"))
	salv_btn.pressed.connect(func() -> void:
		GameState.salvage_unused_gear()
		refresh()
	)
	foot.add_child(salv_btn)

	# Equipment Bag list sorted by score descending
	var bag_hdr: Label = Label.new()
	bag_hdr.text = "法器背包明细（按战力评分降序 · 已锁法器不会被一键熔炼）"
	bag_hdr.add_theme_font_size_override("font_size", 14)
	bag_hdr.add_theme_color_override("font_color", Color("#19403e"))
	_forge_vbox.add_child(bag_hdr)

	if GameState.inventory.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "背包空空如也，前往章节或秘境斩妖开箱可获取高品法器。"
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", Color("#6e6558"))
		_forge_vbox.add_child(empty_lbl)
		return

	var sorted_inv: Array[Dictionary] = []
	for raw_it: Dictionary in GameState.inventory:
		sorted_inv.append(raw_it)
	sorted_inv.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return GameState.get_item_score(a) > GameState.get_item_score(b)
	)

	for it: Dictionary in sorted_inv:
		var uid: String = str(it.get("uid", ""))
		var slot_k: String = str(it.get("slot", "weapon"))
		var slot_lbl: String = str(GameState.SLOT_LABELS.get(slot_k, slot_k))
		var rarity: String = str(it.get("rarity", "common"))
		var r_lbl: String = str(GameState.RARITY_LABELS.get(rarity, "凡品"))
		var r_col: Color = GameState.RARITY_COLORS.get(rarity, Color("#7e8a8d")) as Color
		var is_locked: bool = bool(it.get("locked", false))
		var it_score: int = GameState.get_item_score(it)

		var eq_it: Dictionary = GameState.equipped.get(slot_k, {}) as Dictionary
		var eq_uid: String = str(eq_it.get("uid", ""))
		var eq_score: int = GameState.get_item_score(eq_it) if not eq_it.is_empty() else 0
		var is_equipped: bool = (not uid.is_empty() and uid == eq_uid)
		var delta_score: int = it_score - eq_score

		var card: PanelContainer = _make_card(r_col)
		_forge_vbox.add_child(card)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)

		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)

		var lock_tag: String = " [已锁]" if is_locked else ""
		var top_lbl: Label = Label.new()
		top_lbl.text = "[%s] %s · %s%s" % [r_lbl, str(it.get("name", "未名法器")), slot_lbl, lock_tag]
		top_lbl.add_theme_font_size_override("font_size", 14)
		top_lbl.add_theme_color_override("font_color", r_col.darkened(0.32))
		v.add_child(top_lbl)

		var cmp_txt: String = ""
		if is_equipped:
			cmp_txt = "已穿戴 · 评分 %d" % it_score
		elif delta_score > 0:
			cmp_txt = "评分 %d (+%d ▲)" % [it_score, delta_score]
		elif delta_score < 0:
			cmp_txt = "评分 %d (%d ▼)" % [it_score, delta_score]
		else:
			cmp_txt = "评分 %d (持平)" % it_score

		var sub_lbl: Label = Label.new()
		sub_lbl.text = "攻+%d 血+%d 防+%d   |   %s" % [int(it.get("atk", 0)), int(it.get("hp", 0)), int(it.get("def", 0)), cmp_txt]
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color("#1d6e56") if (not is_equipped and delta_score > 0) else (Color("#9b3b2e") if (not is_equipped and delta_score < 0) else Color("#3c362c")))
		v.add_child(sub_lbl)

		var eq_b: Button = Button.new()
		eq_b.custom_minimum_size = Vector2(78, 36)
		eq_b.text = "已穿戴" if is_equipped else "穿戴"
		eq_b.disabled = is_equipped or uid.is_empty()
		_style_btn(eq_b, Color("#246b67") if not is_equipped else Color("#6e736e"))
		var cap_uid: String = uid
		eq_b.pressed.connect(func() -> void:
			GameState.equip_item_by_uid(cap_uid)
			refresh()
		)
		h.add_child(eq_b)

		var lock_b: Button = Button.new()
		lock_b.custom_minimum_size = Vector2(70, 36)
		lock_b.text = "已锁" if is_locked else "锁定"
		lock_b.disabled = uid.is_empty()
		_style_btn(lock_b, Color("#a87b1e") if is_locked else Color("#5e564a"))
		lock_b.pressed.connect(func() -> void:
			GameState.toggle_item_lock(cap_uid)
			refresh()
		)
		h.add_child(lock_b)

func _rebuild_arts_tab() -> void:
	_clear_children(_arts_vbox)
	var hdr: Label = Label.new()
	hdr.text = "可用悟道点：%d   |   剑系+%.0f%% · 阵系+%.0f%% · 雷系+%.0f%% · 火系+%.0f%%" % [
		GameState.dao_points,
		GameState.get_school_bonus("sword") * 100.0,
		GameState.get_school_bonus("array") * 100.0,
		GameState.get_school_bonus("thunder") * 100.0,
		GameState.get_school_bonus("fire") * 100.0,
	]
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color("#19403e"))
	_arts_vbox.add_child(hdr)

	for a_id_v: Variant in GameState.arts.keys():
		var a_id: String = str(a_id_v)
		var am: Dictionary = GameState.arts[a_id] as Dictionary
		var cur_lv: int = int(GameState.art_levels.get(a_id, 0))
		var a_col: Color = Color(str(am.get("color", "#2B7A78")))
		var card: PanelContainer = _make_card(a_col)
		_arts_vbox.add_child(card)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var tl: Label = Label.new()
		tl.text = "%s  Lv.%d/5" % [str(am.get("name", a_id)), cur_lv]
		tl.add_theme_font_size_override("font_size", 15)
		tl.add_theme_color_override("font_color", Color("#1b3f3d"))
		v.add_child(tl)
		var sl: Label = Label.new()
		sl.text = str(am.get("summary", ""))
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", Color("#403a30"))
		v.add_child(sl)
		var ub: Button = Button.new()
		ub.custom_minimum_size = Vector2(98, 38)
		ub.text = "已圆满" if cur_lv >= 5 else "参悟 (+1)"
		ub.disabled = cur_lv >= 5 or GameState.dao_points < 1
		_style_btn(ub, a_col)
		var cap_aid: String = a_id
		ub.pressed.connect(func() -> void:
			GameState.upgrade_art(cap_aid)
			refresh()
		)
		h.add_child(ub)

func _rebuild_treasure_tab() -> void:
	_clear_children(_treasure_vbox)
	var eq_t: Dictionary = GameState.get_equipped_treasure()
	var hdr: Label = Label.new()
	hdr.text = "器灵精华：%d   |   已解锁：%d/%d   |   当前主战：%s（局内按 4 / G 祭出）" % [
		GameState.essence,
		GameState.unlocked_treasures.size(),
		GameState.treasures.size(),
		str(eq_t.get("name", "")),
	]
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color("#19403e"))
	_treasure_vbox.add_child(hdr)

	for t_id_v: Variant in GameState.treasures.keys():
		var t_id: String = str(t_id_v)
		var tm: Dictionary = GameState.treasures[t_id] as Dictionary
		var unlocked: bool = GameState.unlocked_treasures.has(t_id)
		var stars: int = int(GameState.unlocked_treasures.get(t_id, 0))
		var is_eq: bool = (GameState.equipped_treasure_id == t_id)
		var t_col: Color = Color(str(tm.get("color", "#d9a93c")))
		var card: PanelContainer = _make_card(t_col if unlocked else Color("#b5aea0"))
		_treasure_vbox.add_child(card)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)

		var badge: String = ("★".repeat(stars) + " ") if unlocked else "【未解锁】"
		var eq_tag: String = " [主战中]" if is_eq else ""
		var tl: Label = Label.new()
		tl.text = "%s%s（%s）%s" % [badge, str(tm.get("name", t_id)), str(tm.get("tag", "")), eq_tag]
		tl.add_theme_font_size_override("font_size", 15)
		tl.add_theme_color_override("font_color", Color("#1b3f3d") if unlocked else Color("#6e695f"))
		v.add_child(tl)
		var sl: Label = Label.new()
		sl.text = "被动：%s  |  主动(CD %ds)：%s  |  获取：%s" % [
			str(tm.get("passiveDesc", "")),
			int(tm.get("cd", 16)),
			str(tm.get("activeDesc", "")),
			str(tm.get("sourceHint", "")),
		]
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", Color("#403a30"))
		v.add_child(sl)

		var btns: VBoxContainer = VBoxContainer.new()
		btns.add_theme_constant_override("separation", 4)
		h.add_child(btns)
		var eq_b: Button = Button.new()
		eq_b.custom_minimum_size = Vector2(92, 30)
		eq_b.text = "主战中" if is_eq else "设为主战"
		eq_b.disabled = not unlocked or is_eq
		_style_btn(eq_b, Color("#246b67"))
		var cap_tid: String = t_id
		eq_b.pressed.connect(func() -> void:
			GameState.equip_treasure(cap_tid)
			refresh()
		)
		btns.add_child(eq_b)
		var up_b: Button = Button.new()
		up_b.custom_minimum_size = Vector2(92, 30)
		up_b.text = "满星" if stars >= 5 else "升星"
		up_b.disabled = not unlocked or stars >= 5
		_style_btn(up_b, Color("#a87b1e"))
		up_b.pressed.connect(func() -> void:
			GameState.upgrade_treasure(cap_tid)
			refresh()
		)
		btns.add_child(up_b)

func _rebuild_alchemy_tab() -> void:
	if _alchemy_vbox == null:
		return
	_clear_children(_alchemy_vbox)
	var hdr: Label = Label.new()
	hdr.text = "灵石：%d   |   玄铁：%d   |   破境丹：%d   |   回春丹 ×%d · 聚灵丹 ×%d · 金刚符 ×%d" % [
		GameState.spirit_stones,
		GameState.iron,
		GameState.pills,
		GameState.get_consumable_count("heal_pill"),
		GameState.get_consumable_count("spirit_pill"),
		GameState.get_consumable_count("ward_talisman"),
	]
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color("#19403e"))
	_alchemy_vbox.add_child(hdr)

	for cid: String in GameState.CONSUMABLE_ORDER:
		if not GameState.CONSUMABLE_SPECS.has(cid):
			continue
		var spec: Dictionary = GameState.CONSUMABLE_SPECS[cid] as Dictionary
		var c_col: Color = Color(str(spec.get("color", "#4ce8a8")))
		var own_cnt: int = GameState.get_consumable_count(cid)
		var st_cost: int = int(spec.get("stones", 0))
		var ir_cost: int = int(spec.get("iron", 0))
		var is_combat: bool = bool(spec.get("is_combat", false))
		var card: PanelContainer = _make_card(c_col)
		_alchemy_vbox.add_child(card)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)

		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		h.add_child(v)

		var tl: Label = Label.new()
		tl.text = "「%s」  [%s]   持有 ×%d" % [str(spec.get("name", cid)), str(spec.get("hotkey", "")), own_cnt]
		tl.add_theme_font_size_override("font_size", 15)
		tl.add_theme_color_override("font_color", Color("#1b3f3d"))
		v.add_child(tl)

		var sl: Label = Label.new()
		sl.text = "%s\n炼制消耗：灵石 %d · 玄铁 %d" % [str(spec.get("desc", "")), st_cost, ir_cost]
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", Color("#403a30"))
		v.add_child(sl)

		var btns: VBoxContainer = VBoxContainer.new()
		btns.add_theme_constant_override("separation", 5)
		h.add_child(btns)

		var craft_b: Button = Button.new()
		craft_b.custom_minimum_size = Vector2(106, 32)
		craft_b.text = "开炉炼制"
		craft_b.disabled = GameState.spirit_stones < st_cost or GameState.iron < ir_cost
		_style_btn(craft_b, c_col.darkened(0.28))
		var cap_cid: String = cid
		craft_b.pressed.connect(func() -> void:
			GameState.craft_consumable(cap_cid)
			refresh()
		)
		btns.add_child(craft_b)

		if is_combat:
			var use_b: Button = Button.new()
			use_b.custom_minimum_size = Vector2(106, 30)
			use_b.text = "立即服用"
			use_b.disabled = own_cnt <= 0
			_style_btn(use_b, Color("#246b67"))
			use_b.pressed.connect(func() -> void:
				consumable_use_requested.emit(cap_cid)
				refresh()
			)
			btns.add_child(use_b)

func _refresh_realm_tab() -> void:
	for i: int in range(_save_slot_btns.size()):
		var s_num: int = i + 1
		var is_sel: bool = (s_num == GameState.active_save_slot)
		_style_btn(_save_slot_btns[i], Color("#1e625e") if is_sel else Color("#70685b"))
	var slot_sum: Dictionary = GameState.get_save_slot_summary(GameState.active_save_slot)
	var slot_txt: String = ("已存（%s Lv.%d · 战力 %d）" % [str(slot_sum["realm_name"]), int(slot_sum["level"]), int(slot_sum["combat_power"])]) if bool(slot_sum["exists"]) else "空档"
	var r: Dictionary = GameState.get_current_realm()
	var nxt: Dictionary = GameState.get_next_realm()
	var info: String = "[b]当前存档档位：[/b]档位 %d — %s\n" % [GameState.active_save_slot, slot_txt]
	info += "[b]当前境界：[/b]%s（%s）\n" % [str(r.get("name", "")), str(r.get("formName", ""))]
	info += "[b]等级 / 战力：[/b]Lv.%d  /  %d\n" % [GameState.level, GameState.get_combat_power()]
	info += "[b]灵石 / 玄铁 / 破境丹：[/b]%d / %d / %d 枚\n" % [GameState.spirit_stones, GameState.iron, GameState.pills]
	info += "[b]悟道点 / 器灵精华：[/b]%d / %d\n" % [GameState.dao_points, GameState.essence]
	info += "[b]攻击 / 防御 / 暴击：[/b]%d / %d / %d%%\n" % [GameState.attack_power, GameState.defense, int(GameState.crit_rate * 100.0)]
	info += "[b]主线进度：[/b]已通关 %d/%d 章 · 秘境 %d 次\n" % [GameState.cleared_chapters.size(), GameState.chapters.size(), GameState.secret_realms_completed]
	if not nxt.is_empty():
		info += "[b]下一境界：[/b]%s（需 1 枚破境丹或 %d 灵石）\n\n" % [str(nxt.get("name", "")), GameState.get_breakthrough_cost()]
	info += "[b]已穿戴法器：[/b]\n"
	for slot_k: Variant in GameState.equipped.keys():
		var it: Dictionary = GameState.equipped[slot_k] as Dictionary
		var enh: int = int(GameState.slot_enhancements.get(str(slot_k), 0))
		info += " • %s (+%d)（攻+%d 血+%d 防+%d）\n" % [str(it.get("name", "")), enh, int(it.get("atk", 0)), int(it.get("hp", 0)), int(it.get("def", 0))]
	_realm_info_lbl.text = info

	var stxt: String = "[b]VRoid / Blender .glb 热替换槽位（13 项）：[/b]\n"
	stxt += "[color=#1b5955]放入即自动生效（无需重打包）：[/color]\n"
	stxt += "%s\n\n" % AssetSlots.get_user_models_display_path()
	for entry: Dictionary in AssetSlots.get_slot_status_report():
		stxt += " • [b]%s[/b]：%s\n" % [str(entry.get("id", "")), str(entry.get("status", ""))]
	_slots_info_lbl.text = stxt
