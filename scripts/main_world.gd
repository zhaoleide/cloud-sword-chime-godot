extends Node3D

var world_builder: WorldBuilder = null
var active_stage_builder: ChapterStageBuilder = null
var player: PlayerController = null
var orbit_camera: OrbitCamera = null
var combat_system: CombatSystem = null
var hud: GameHUD = null
var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env_res: Environment = null
var sky_mat: ProceduralSkyMaterial = null

var _capture_dir: String = ""
var _capture_active: bool = false
var _capture_chapters_dir: String = ""
var _capture_chapters_active: bool = false
var _capture_showcase_dir: String = ""
var _capture_showcase_active: bool = false
var _capture_combat_ux_dir: String = ""
var _capture_combat_ux_active: bool = false
var _capture_v5_dir: String = ""
var _capture_v5_active: bool = false
var _capture_v6_dir: String = ""
var _capture_v6_active: bool = false
var _base_bgm_mood: String = "town"

func _is_any_capture_active() -> bool:
	return _capture_active or _capture_chapters_active or _capture_showcase_active or _capture_combat_ux_active or _capture_v5_active or _capture_v6_active

func _ready() -> void:
	_setup_environment()
	_setup_world()
	_parse_capture_args()
	if _is_any_capture_active():
		combat_system.capture_mode = true
	else:
		if DisplayServer.get_name() != "headless":
			if not GameState.has_save_file(GameState.get_slot_path(GameState.active_save_slot)):
				for s: int in range(1, GameState.MAX_SAVE_SLOTS + 1):
					if GameState.has_save_file(GameState.get_slot_path(s)):
						GameState.select_save_slot(s)
						break
			if GameState.has_save_file():
				GameState.load_game()
			orbit_camera.sensitivity_mult = GameState.camera_sensitivity
			XianxiaAudio.set_bgm_muted(GameState.bgm_muted)
			XianxiaAudio.set_sfx_muted(GameState.sfx_muted)
			_base_bgm_mood = "town"
			XianxiaAudio.set_bgm_mood("town")
			hud.show_title_overlay()
	if _capture_active:
		_run_capture_sequence()
	elif _capture_chapters_active:
		_run_capture_chapters_sequence()
	elif _capture_showcase_active:
		_run_capture_showcase_sequence()
	elif _capture_combat_ux_active:
		_run_capture_combat_ux_sequence()
	elif _capture_v5_active:
		_run_capture_v5_sequence()
	elif _capture_v6_active:
		_run_capture_v6_sequence()

func _exit_tree() -> void:
	if world_builder != null and not world_builder.is_inside_tree():
		world_builder.queue_free()

func _setup_environment() -> void:
	env_res = Environment.new()
	var sky: Sky = Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env_res.sky = sky
	env_res.background_mode = Environment.BG_SKY
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.glow_enabled = true
	env_res.glow_intensity = 0.16
	env_res.glow_bloom = 0.02
	env_res.glow_hdr_threshold = 1.65
	env_res.fog_enabled = true
	env_res.fog_sky_affect = 0.20

	world_env = WorldEnvironment.new()
	world_env.environment = env_res
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.shadow_opacity = 0.52
	sun_light.directional_shadow_max_distance = 140.0
	sun_light.rotation_degrees = Vector3(-38.0, -34.0, 0.0)
	add_child(sun_light)

	_apply_town_environment()

func _apply_town_environment() -> void:
	if sky_mat != null:
		sky_mat.sky_top_color = Color("#2e7391")
		sky_mat.sky_horizon_color = Color("#b8dad6")
		sky_mat.ground_bottom_color = Color("#345d63")
		sky_mat.ground_horizon_color = Color("#b3d4ce")
		sky_mat.sun_angle_max = 26.0
	if env_res != null:
		env_res.ambient_light_color = Color("#4d6272")
		env_res.ambient_light_energy = 0.28
		env_res.tonemap_exposure = 0.86
		env_res.fog_light_color = Color("#7ea6ad")
		env_res.fog_density = 0.0022
	if sun_light != null:
		sun_light.light_color = Color("#ffebd0")
		sun_light.light_energy = 0.96

func _apply_stage_environment(cfg: Dictionary) -> void:
	var sky_col: Color = Color(str(cfg.get("tint_sky", "#2e7391")))
	var hor_col: Color = Color(str(cfg.get("tint_horizon", "#b8dad6")))
	var fog_col: Color = Color(str(cfg.get("tint_fog", "#7ea6ad")))
	if sky_mat != null:
		sky_mat.sky_top_color = sky_col
		sky_mat.sky_horizon_color = hor_col
		sky_mat.ground_bottom_color = sky_col.darkened(0.25)
		sky_mat.ground_horizon_color = hor_col
	if env_res != null:
		env_res.ambient_light_color = Color(str(cfg.get("ambient_color", "#5a7080")))
		env_res.ambient_light_energy = float(cfg.get("ambient_energy", 0.36))
		env_res.tonemap_exposure = float(cfg.get("exposure", 0.90))
		env_res.fog_light_color = fog_col
		env_res.fog_density = float(cfg.get("fog_density", 0.0022))
	if sun_light != null:
		sun_light.light_color = Color(str(cfg.get("sun_color", "#ffebd0")))
		sun_light.light_energy = float(cfg.get("sun_energy", 0.96))

func _setup_world() -> void:
	world_builder = WorldBuilder.new()
	world_builder.name = "WorldBuilder"
	add_child(world_builder)

	player = PlayerController.new()
	player.name = "Player"
	player.position = Vector3(0.0, 0.15, 2.5)
	add_child(player)

	orbit_camera = OrbitCamera.new()
	orbit_camera.name = "OrbitCamera"
	add_child(orbit_camera)
	orbit_camera.set_target(player)
	player.orbit_camera = orbit_camera

	combat_system = CombatSystem.new()
	combat_system.name = "CombatSystem"
	add_child(combat_system)
	combat_system.bind_player(player, orbit_camera)

	var hud_scene: PackedScene = preload("res://scenes/ui/GameHUD.tscn")
	hud = hud_scene.instantiate() as GameHUD
	add_child(hud)
	hud.bind_refs(player, world_builder, combat_system, orbit_camera)

	hud.panel_toggled.connect(_sync_input_block)
	hud.dialogue_toggled.connect(_sync_input_block)
	hud.quality_clicked.connect(func() -> void: GameState.cycle_quality_preset())
	hud.camera_clicked.connect(func() -> void: orbit_camera.cycle_preset())
	hud.flight_clicked.connect(func() -> void: player.toggle_sword_flight(); hud.refresh_hud())
	hud.boss_summon_clicked.connect(_on_summon_boss)
	hud.breakthrough_clicked.connect(func() -> void: GameState.attempt_breakthrough())
	hud.chapter_enter_requested.connect(func(ch_num: int) -> void: enter_chapter(ch_num))
	hud.secret_realm_enter_requested.connect(func(rid: String, tier: int) -> void: enter_secret_realm(rid, tier))
	hud.return_to_town_requested.connect(func() -> void: enter_town())
	hud.secret_realm_settle_requested.connect(func() -> void: settle_secret_realm())
	hud.treasure_clicked.connect(func() -> void: player.trigger_treasure_skill())
	hud.lock_on_clicked.connect(func() -> void: combat_system.toggle_lock_on())
	hud.consumable_clicked.connect(func(cid: String) -> void: combat_system.use_consumable(cid))
	hud.settings_changed.connect(_on_settings_changed)
	player.heavy_charge_changed.connect(hud.set_heavy_charge)
	hud.return_to_title_requested.connect(func() -> void:
		if not _is_any_capture_active() and DisplayServer.get_name() != "headless":
			GameState.save_game()
		hud.show_title_overlay()
		_sync_input_block()
	)
	var title_ov: TitleOverlay = hud.get_title_overlay()
	if title_ov != null:
		title_ov.continue_requested.connect(_on_title_continue)
		title_ov.new_game_requested.connect(_on_title_new_game)

	orbit_camera.lock_on_requested.connect(func() -> void: combat_system.toggle_lock_on())
	player.flight_changed.connect(func(_f: bool) -> void: hud.refresh_hud())

	GameState.chapter_cleared.connect(_on_chapter_cleared)
	combat_system.boss_state_changed.connect(_on_boss_state_changed)
	combat_system.boss_bgm_changed.connect(_on_boss_bgm_changed)

	GameState.quality_changed.connect(_apply_quality_to_world)
	GameState.apply_quality_preset(GameState.quality_preset)
	GameState.notice_requested.emit("欢迎降临「云深仙镇」· M 十二章出征 · Z/中键 锁定 · Shift 闪避")

func _apply_quality_to_world(preset: String) -> void:
	var particle_ratio: float = 0.75
	match preset:
		"performance":
			particle_ratio = 0.35
			if sun_light != null:
				sun_light.shadow_enabled = false
			if env_res != null:
				env_res.glow_enabled = false
		"ultra":
			particle_ratio = 1.0
			if sun_light != null:
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_max_distance = 165.0
			if env_res != null:
				env_res.glow_enabled = true
		_:
			particle_ratio = 0.75
			if sun_light != null:
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_max_distance = 125.0
			if env_res != null:
				env_res.glow_enabled = true
	if world_builder != null and world_builder.ambient_particles != null and is_instance_valid(world_builder.ambient_particles):
		world_builder.ambient_particles.amount_ratio = particle_ratio
	if active_stage_builder != null and active_stage_builder.ambient_particles != null and is_instance_valid(active_stage_builder.ambient_particles):
		active_stage_builder.ambient_particles.amount_ratio = particle_ratio

func _on_settings_changed() -> void:
	if orbit_camera != null:
		orbit_camera.sensitivity_mult = GameState.camera_sensitivity
	if not _is_any_capture_active() and DisplayServer.get_name() != "headless":
		GameState.save_game()

func _on_title_continue() -> void:
	if GameState.has_save_file():
		GameState.load_game()
		if orbit_camera != null:
			orbit_camera.sensitivity_mult = GameState.camera_sensitivity
	hud.hide_title_overlay()
	hud.refresh_hud()
	_sync_input_block()
	XianxiaAudio.set_bgm_mood(_base_bgm_mood)

func _on_title_new_game() -> void:
	GameState.reset_progress()
	if orbit_camera != null:
		orbit_camera.sensitivity_mult = GameState.camera_sensitivity
	enter_town()
	hud.hide_title_overlay()
	hud.refresh_hud()
	_sync_input_block()

func _on_boss_bgm_changed(active: bool) -> void:
	XianxiaAudio.set_bgm_mood("boss" if active else _base_bgm_mood)

func _on_boss_state_changed(active: bool, _b_name: String, _hp: int, _max_hp: int) -> void:
	if active_stage_builder != null and is_instance_valid(active_stage_builder):
		active_stage_builder.set_boss_active(active)

func enter_town() -> void:
	if hud != null:
		hud.close_victory_modal()
		hud.close_dialogue()
		hud.close_settings_modal()
		hud.hide_boss_intro_banner()
	if active_stage_builder != null and is_instance_valid(active_stage_builder):
		active_stage_builder.queue_free()
		active_stage_builder = null
	if world_builder != null and not world_builder.is_inside_tree():
		world_builder.process_mode = Node.PROCESS_MODE_INHERIT
		add_child(world_builder)
		move_child(world_builder, 0)
	_apply_town_environment()
	GameState.current_mode = "town"
	GameState.active_secret_realm_id = ""
	player.bounds_provider = null
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 2.5)
	player.velocity = Vector3.ZERO
	_base_bgm_mood = "town"
	combat_system.configure_for_town()
	_apply_quality_to_world(GameState.quality_preset)
	XianxiaAudio.set_bgm_mood("town")
	if hud != null:
		hud.set_radar_landmarks(world_builder.radar_landmarks, true)
		hud.refresh_hud()
	GameState.chapter_changed.emit("town", GameState.active_chapter_num, GameState.active_stage_id)
	GameState.notice_requested.emit("已返回「云深仙镇」")

func enter_chapter(chapter_num: int, force_unlock: bool = false) -> bool:
	if chapter_num < 1 or chapter_num > maxi(12, GameState.chapters.size()):
		return false
	if not force_unlock and not GameState.is_chapter_unlocked(chapter_num):
		GameState.notice_requested.emit("需先通关第 %d 章方可出征第 %d 章" % [chapter_num - 1, chapter_num])
		return false
	if hud != null:
		hud.close_victory_modal()
		hud.close_dialogue()
		hud.close_settings_modal()
		hud.hide_boss_intro_banner()
	var ch: Dictionary = GameState.get_chapter(chapter_num)
	var target_stage: String = str(ch.get("stageId", ChapterData.get_stage_id_for_chapter(chapter_num)))
	var cfg: Dictionary = ChapterData.get_stage_config(target_stage)
	_swap_to_stage_builder(target_stage, "")
	_apply_stage_environment(cfg)
	_apply_quality_to_world(GameState.quality_preset)

	GameState.current_mode = "chapter"
	GameState.active_chapter_num = chapter_num
	GameState.active_stage_id = target_stage
	GameState.selected_chapter = chapter_num
	GameState.active_secret_realm_id = ""
	GameState.heal_full()

	player.bounds_provider = active_stage_builder
	player.set_sword_flight(false)
	player.global_position = active_stage_builder.spawn_pos
	player.velocity = Vector3.ZERO
	_base_bgm_mood = str(cfg.get("world", "mortal"))
	combat_system.configure_for_chapter(chapter_num, target_stage, active_stage_builder)
	XianxiaAudio.set_bgm_mood(_base_bgm_mood)
	if hud != null:
		hud.set_radar_landmarks(active_stage_builder.radar_landmarks, false)
		hud.refresh_hud()
	GameState.chapter_changed.emit("chapter", chapter_num, target_stage)
	GameState.notice_requested.emit("%s · %s" % [str(ch.get("title", "")), str(ch.get("storyIntro", ""))])
	return true

func enter_secret_realm(realm_id: String, tier: int = 1) -> bool:
	var sr: Dictionary = ChapterData.get_secret_realm(realm_id)
	if sr.is_empty():
		return false
	if hud != null:
		hud.close_victory_modal()
		hud.close_dialogue()
		hud.close_settings_modal()
		hud.hide_boss_intro_banner()
	var eff_tier: int = clampi(tier, 1, 10)
	var tpl_stage: String = str(sr.get("template_stage", "blood_sea"))
	var cfg: Dictionary = ChapterData.get_stage_config(tpl_stage)
	_swap_to_stage_builder(tpl_stage, str(sr.get("name", "秘境")))
	_apply_stage_environment(cfg)
	_apply_quality_to_world(GameState.quality_preset)

	GameState.current_mode = "secret_realm"
	GameState.active_secret_realm_id = str(sr.get("id", realm_id))
	GameState.active_secret_tier = eff_tier
	GameState.active_stage_id = tpl_stage
	GameState.heal_full()

	player.bounds_provider = active_stage_builder
	player.set_sword_flight(false)
	player.global_position = active_stage_builder.spawn_pos
	player.velocity = Vector3.ZERO
	_base_bgm_mood = "demon" if bool(sr.get("boss_gauntlet", false)) else str(cfg.get("world", "mortal"))
	combat_system.configure_for_secret_realm(GameState.active_secret_realm_id, eff_tier, active_stage_builder)
	XianxiaAudio.set_bgm_mood("boss" if combat_system.active_boss != null else _base_bgm_mood)
	if hud != null:
		hud.set_radar_landmarks(active_stage_builder.radar_landmarks, false)
		hud.refresh_hud()
	GameState.chapter_changed.emit("secret_realm", eff_tier, tpl_stage)
	GameState.notice_requested.emit("踏入秘境「%s · 第 %d 层」· 随时点击右上「满载归山」结算" % [str(sr.get("name", "")), eff_tier])
	return true

func settle_secret_realm() -> void:
	if GameState.current_mode != "secret_realm":
		enter_town()
		return
	var res: Dictionary = GameState.record_secret_realm_complete(
		GameState.active_secret_realm_id,
		GameState.active_secret_tier,
		combat_system.secret_kills
	)
	if not _is_any_capture_active() and DisplayServer.get_name() != "headless":
		GameState.save_game()
	enter_town()
	if hud != null and not _is_any_capture_active():
		var g_list: Array = res.get("gear_names", []) as Array
		var g_txt: String = "、".join(g_list) if not g_list.is_empty() else "无"
		var body: String = "[b]秘境结算完成：[/b]%s（第 %d 层）\n[b]斩妖：[/b]%d 只\n[b]修为经验：[/b]+%d\n[b]灵石 / 玄铁：[/b]+%d / +%d\n[b]破境丹 / 悟道点 / 精华：[/b]+%d / +%d / +%d\n[b]获得法器：[/b]%s" % [
			str(res.get("realm_name", "")),
			int(res.get("tier", 1)),
			int(res.get("kills", 0)),
			int(res.get("xp", 0)),
			int(res.get("stones", 0)),
			int(res.get("iron", 0)),
			int(res.get("pills", 0)),
			int(res.get("dao", 0)),
			int(res.get("essence", 0)),
			g_txt,
		]
		hud.show_victory_modal("秘境满载归山", body, 0, false)

func _swap_to_stage_builder(target_stage: String, title_override: String) -> void:
	if world_builder != null and world_builder.is_inside_tree():
		world_builder.process_mode = Node.PROCESS_MODE_DISABLED
		remove_child(world_builder)
	if active_stage_builder != null and is_instance_valid(active_stage_builder):
		active_stage_builder.queue_free()
		active_stage_builder = null
	active_stage_builder = ChapterStageBuilder.new()
	active_stage_builder.name = "ChapterStageBuilder"
	add_child(active_stage_builder)
	move_child(active_stage_builder, 0)
	active_stage_builder.build_stage(target_stage, title_override)

func _on_chapter_cleared(ch_info: Dictionary, reward_summary: Dictionary) -> void:
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_victory()
	if not _is_any_capture_active() and DisplayServer.get_name() != "headless":
		GameState.save_game()
	if hud == null or _is_any_capture_active():
		return
	var ch_num: int = int(reward_summary.get("chapter_num", 1))
	var next_ch: int = int(reward_summary.get("next_chapter", 0))
	var t_name: String = str(reward_summary.get("unlocked_treasure_name", ""))
	var banner: String = "【十二章全通 · 太初封神！】\n\n" if ch_num == 12 else ""
	var t_line: String = ("\n[b][color=#b86e10]解锁本命法宝：[/color][/b]%s" % t_name) if not t_name.is_empty() else ""
	var body: String = "%s[b]讨伐首领：[/b]%s\n[b]%s[/b]\n[b]灵石 / 玄铁：[/b]+%d / +%d\n[b]破境丹 / 精华 / 悟道点：[/b]+%d / +%d / +%d%s" % [
		banner,
		str(ch_info.get("bossName", "")),
		"首通嘉奖" if bool(reward_summary.get("first_clear", true)) else "再战嘉奖",
		int(reward_summary.get("stones", 0)),
		int(reward_summary.get("iron", 0)),
		int(reward_summary.get("pills", 0)),
		int(reward_summary.get("essence", 0)),
		int(reward_summary.get("dao", 0)),
		t_line,
	]
	hud.show_victory_modal("通关 · %s" % str(ch_info.get("title", "")), body, next_ch, true)

func _sync_input_block(_state: bool = false) -> void:
	var blocked: bool = hud.is_modal_open() if hud != null else false
	player.input_blocked = blocked
	orbit_camera.input_blocked = blocked

func _on_summon_boss() -> void:
	if GameState.current_mode == "town":
		if player.global_position.z < 50.0:
			player.global_position = Vector3(0.0, 0.25, 62.0)
	elif active_stage_builder != null:
		player.global_position = active_stage_builder.boss_altar_pos + Vector3(0.0, 0.25, 16.0)
	combat_system.summon_boss()

func _process(_delta: float) -> void:
	if hud == null or player == null or hud.is_modal_open():
		if hud != null:
			hud.set_interact_hint("")
		return
	var p_pos: Vector3 = player.global_position
	if GameState.current_mode == "town":
		var npc: Dictionary = world_builder.find_nearest_npc(p_pos, 6.2)
		if not npc.is_empty():
			hud.set_interact_hint("[F] 与「%s · %s」交谈" % [str(npc.get("name", "")), str(npc.get("title", ""))])
		elif world_builder.spirit_array_ring != null and p_pos.distance_to(world_builder.spirit_array_ring.global_position) < 5.5:
			hud.set_interact_hint("[F] 开启山门传送阵 · 十二章出征")
		else:
			hud.set_interact_hint("")
	elif active_stage_builder != null:
		var chest_i: int = active_stage_builder.find_nearest_chest(p_pos, 4.5)
		if chest_i >= 0:
			hud.set_interact_hint("[F] 开启古宝箱")
		elif p_pos.distance_to(active_stage_builder.boss_altar_pos) < 8.5:
			hud.set_interact_hint("[F/B] 敲响古钟 · 唤出守关首领")
		elif p_pos.distance_to(active_stage_builder.return_portal_pos) < 6.0:
			hud.set_interact_hint("[F] 归山结算" if GameState.current_mode == "secret_realm" else "[F] 返回云深仙镇")
		else:
			hud.set_interact_hint("")

func _handle_contextual_interact() -> void:
	var p_pos: Vector3 = player.global_position
	if GameState.current_mode == "town":
		var npc: Dictionary = world_builder.find_nearest_npc(p_pos, 6.2)
		if not npc.is_empty():
			hud.open_npc_dialogue(npc)
		elif world_builder.spirit_array_ring != null and p_pos.distance_to(world_builder.spirit_array_ring.global_position) < 5.5:
			hud.open_panel_tab(0)
		else:
			GameState.notice_requested.emit("靠近 NPC 或山门传送阵按 F 交互，或按 M 打开十二章出征")
	elif active_stage_builder != null:
		var chest_i: int = active_stage_builder.find_nearest_chest(p_pos, 4.5)
		if chest_i >= 0:
			if active_stage_builder.open_chest(chest_i):
				GameState.record_chest_opened(combat_system.current_enemy_level)
				hud.set_radar_landmarks(active_stage_builder.radar_landmarks, false)
		elif p_pos.distance_to(active_stage_builder.boss_altar_pos) < 8.5:
			combat_system.summon_boss()
		elif p_pos.distance_to(active_stage_builder.return_portal_pos) < 6.0:
			if GameState.current_mode == "secret_realm":
				settle_secret_realm()
			else:
				enter_town()

func _unhandled_input(event: InputEvent) -> void:
	if _is_any_capture_active():
		return
	if hud.is_title_open():
		return
	if event.is_action_pressed("toggle_panel"):
		hud.toggle_main_panel()
	elif event.is_action_pressed("toggle_chapters"):
		hud.open_panel_tab(0)
	elif event.is_action_pressed("camera_preset") and not hud.is_modal_open():
		orbit_camera.cycle_preset()
	elif event.is_action_pressed("cycle_quality"):
		GameState.cycle_quality_preset()
	elif event.is_action_pressed("summon_boss") and not hud.is_modal_open():
		_on_summon_boss()
	elif event.is_action_pressed("breakthrough") and not hud.is_modal_open():
		GameState.attempt_breakthrough()
	elif event.is_action_pressed("lock_on") and not hud.is_modal_open():
		combat_system.toggle_lock_on()
	elif event.is_action_pressed("use_heal_pill") and not hud.is_modal_open():
		combat_system.use_consumable("heal_pill")
	elif event.is_action_pressed("use_spirit_pill") and not hud.is_modal_open():
		combat_system.use_consumable("spirit_pill")
	elif event.is_action_pressed("use_ward_talisman") and not hud.is_modal_open():
		combat_system.use_consumable("ward_talisman")
	elif event.is_action_pressed("interact"):
		if hud.is_modal_open():
			hud.close_dialogue()
		else:
			_handle_contextual_interact()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		if hud._dialogue_panel != null and hud._dialogue_panel.visible:
			hud.close_dialogue()
		elif hud._victory_modal != null and hud._victory_modal.visible:
			hud.close_victory_modal()
		elif hud._main_panel != null and hud._main_panel.visible:
			hud.toggle_main_panel()
		else:
			hud.toggle_settings_modal()

func _parse_capture_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
			_capture_active = true
			return
		elif args[i] == "--capture-chapters" and i + 1 < args.size():
			_capture_chapters_dir = args[i + 1]
			_capture_chapters_active = true
			return
		elif args[i] == "--capture-showcase" and i + 1 < args.size():
			_capture_showcase_dir = args[i + 1]
			_capture_showcase_active = true
			return
		elif args[i] == "--capture-combat-ux" and i + 1 < args.size():
			_capture_combat_ux_dir = args[i + 1]
			_capture_combat_ux_active = true
			return
		elif args[i] == "--capture-v5" and i + 1 < args.size():
			_capture_v5_dir = args[i + 1]
			_capture_v5_active = true
			return
		elif args[i] == "--capture-v6" and i + 1 < args.size():
			_capture_v6_dir = args[i + 1]
			_capture_v6_active = true
			return

func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame

func _save_shot(dir_path: String, filename: String, wait_count: int = 8) -> void:
	await _wait_frames(wait_count)
	var img: Image = get_viewport().get_texture().get_image()
	var full_path: String = dir_path.path_join(filename)
	img.save_png(full_path)
	print("Captured: ", full_path, " size=", img.get_size())

func _run_capture_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	await _wait_frames(10)

	# 1. Town Grand Palace & Hero over-shoulder shot
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 2.5)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.0, -0.22, 8.6)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_dir, "godot_01_town_palace_hero.png", 8)

	# 2. NPC Dialogue & Quest Tracker in Plaza
	player.global_position = Vector3(-1.8, 0.15, -2.5)
	player._visual_root.rotation.y = 0.45
	orbit_camera.set_view_instant(0.32, -0.24, 7.6)
	var elder: Dictionary = world_builder.find_nearest_npc(Vector3(-3.8, 0.0, -5.8), 6.0)
	if not elder.is_empty():
		hud.open_npc_dialogue(elder)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_dir, "godot_02_npc_dialogue_plaza.png", 8)
	hud.close_dialogue()

	# 3. Sword Flight above Coastal Wooden Pier, Pavilion & Ocean Bay
	player.set_sword_flight(true)
	player.global_position = Vector3(36.0, 4.6, -4.0)
	player._visual_root.rotation.y = -PI * 0.5
	orbit_camera.set_view_instant(-1.50, -0.30, 12.2)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_dir, "godot_03_sword_flight_ocean_pier.png", 8)

	# 4. Trial Arena Combat Skills + Boss + Damage Popups + Loot Beam
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 62.0)
	player._visual_root.rotation.y = PI
	orbit_camera.set_view_instant(PI - 0.22, -0.26, 12.2)
	var boss: EnemyActor = combat_system.summon_boss()
	boss.look_at(player.global_position, Vector3.UP)
	combat_system._spawn_loot_beam(Vector3(-6.5, 0.0, 70.0), "divine")
	combat_system._spawn_loot_beam(Vector3(6.5, 0.0, 72.0), "spirit")
	await _wait_frames(5)
	combat_system.handle_skill(1, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
	combat_system.handle_skill(3, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
	hud.refresh_hud()
	await _save_shot(_capture_dir, "godot_04_combat_skills_boss.png", 2)

	get_tree().quit(0)

func _run_capture_chapters_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_chapters_dir)
	await _wait_frames(6)

	for ch_num: int in range(1, 13):
		var stage_id: String = ChapterData.get_stage_id_for_chapter(ch_num)
		enter_chapter(ch_num, true)
		var boss: EnemyActor = combat_system.summon_boss()
		player.global_position = Vector3(0.0, 0.25, -24.0)
		player._visual_root.rotation.y = 0.0
		if boss != null:
			boss.look_at(player.global_position, Vector3.UP)
		orbit_camera.set_view_instant(0.18, -0.22, 13.5)
		hud._notice_panel.visible = false
		hud.refresh_hud()
		await _save_shot(_capture_chapters_dir, "ch_%02d_%s.png" % [ch_num, stage_id], 4)

	# Campaign 12-chapter UI panel shot
	hud.open_panel_tab(0)
	hud._notice_panel.visible = false
	await _save_shot(_capture_chapters_dir, "campaign_ui_panel.png", 4)
	get_tree().quit(0)

func _run_capture_showcase_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_showcase_dir)
	await _wait_frames(8)
	hud._notice_panel.visible = false
	hud.refresh_hud()

	# 1. Hero front 3/4 closeup (face, Hanfu robe, hair, held sword)
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 2.5)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(PI - 0.35, -0.05, 3.0)
	hud._notice_panel.visible = false
	await _save_shot(_capture_showcase_dir, "showcase_01_hero_closeup.png", 6)

	# 2. NPCs courtyard plaza lineup close-up
	player.global_position = Vector3(-1.5, 0.15, -3.5)
	player._visual_root.rotation.y = 0.35
	orbit_camera.set_view_instant(0.12, -0.14, 10.5)
	hud._notice_panel.visible = false
	await _save_shot(_capture_showcase_dir, "showcase_02_npcs_plaza.png", 6)

	# 3. Grand elevated 3/4 architecture view: Paifang + Main Palace + Forge & Library Side Halls
	player.global_position = Vector3(0.0, 0.15, 1.5)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.45, -0.28, 22.0)
	hud._notice_panel.visible = false
	await _save_shot(_capture_showcase_dir, "showcase_03_palace_paifang.png", 6)

	# 4. Boss Dragon & Regular Enemies closeup in Trial Arena
	combat_system.configure_for_town()
	player.global_position = Vector3(0.0, 0.15, 70.0)
	player._visual_root.rotation.y = PI
	var boss: EnemyActor = combat_system.summon_boss()
	if boss != null:
		boss.global_position = Vector3(0.0, 0.0, 82.0)
		boss.look_at(Vector3(0.0, 0.0, 62.0), Vector3.UP)
	var e1: EnemyActor = combat_system.spawn_enemy("ink_wraith", Vector3(-5.2, 0.0, 79.0))
	var e2: EnemyActor = combat_system.spawn_enemy("spirit_wolf", Vector3(-2.6, 0.0, 78.2))
	var e3: EnemyActor = combat_system.spawn_enemy("thunder_guardian", Vector3(4.8, 0.0, 78.8))
	for en: EnemyActor in [e1, e2, e3]:
		if en != null:
			en.look_at(Vector3(0.0, 0.0, 62.0), Vector3.UP)
	player.visible = false
	orbit_camera.set_view_instant(PI, -0.10, 10.5)
	hud._notice_panel.visible = false
	await _save_shot(_capture_showcase_dir, "showcase_04_dragon_and_enemies.png", 6)
	player.visible = true

	get_tree().quit(0)

func _run_capture_combat_ux_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_combat_ux_dir)
	await _wait_frames(8)
	hud._notice_panel.visible = false

	# 1. Title screen overlay over live 3D town vista
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 3.0)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.18, -0.20, 11.5)
	hud.show_title_overlay()
	hud._notice_panel.visible = false
	await _save_shot(_capture_combat_ux_dir, "ux_01_title_screen.png", 6)
	hud.hide_title_overlay()

	# 2. Boss combat juice: poise bar, lock-on reticle, combo badge, boss projectiles, callout
	combat_system.configure_for_town()
	player.global_position = Vector3(0.0, 0.15, 62.0)
	player._visual_root.rotation.y = PI
	orbit_camera.set_view_instant(PI - 0.28, -0.24, 13.0)
	var boss: EnemyActor = combat_system.summon_boss()
	if boss != null:
		boss.global_position = Vector3(0.0, 0.0, 76.0)
		boss.look_at(player.global_position, Vector3.UP)
		combat_system.toggle_lock_on()
		# Damage boss slightly and reduce poise for HUD bar clarity
		boss.take_damage(int(boss.max_hp * 0.22), player.global_position, int(boss.max_poise * 0.58))
		combat_system.boss_state_changed.emit(true, boss.display_name, boss.hp, boss.max_hp)
		combat_system._spawn_boss_telegraph(boss, "nova_ring", boss.global_position, 7.5, 22, boss.accent_color)
		for k: int in range(6):
			var ang: float = float(k) * TAU / 6.0 + 0.3
			combat_system._spawn_boss_projectile(boss.global_position, Vector3(cos(ang), 0.0, sin(ang)), 4.0, 16, Color("#ff6b45"), 4.0)
		combat_system.hit_combo = 12
		combat_system.combo_changed.emit(12)
		hud.spawn_callout_popup(player.global_position + Vector3(-2.1, 2.35, 0.0), "极限闪避!", Color("#7efcf0"))
		hud.spawn_damage_popup(boss.global_position + Vector3(3.2, 4.1, 0.0), 1280, true)
		combat_system._on_player_dodged(player.global_position + Vector3(-1.4, 0.9, 1.0), Vector3(1.0, 0.0, 0.0))
	await _wait_frames(3)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_combat_ux_dir, "ux_02_boss_combat_juice.png", 3)

	# 3. Forge & Equipment Bag comparison/lock UI
	combat_system.clear_combat_entities()
	GameState.inventory.clear()
	for lvl_info: Array in [[4, "common"], [12, "fine"], [24, "spirit"], [42, "immortal"], [60, "divine"]]:
		var rolled: Dictionary = GameState.roll_scaled_equipment(int(lvl_info[0]))
		rolled["rarity"] = str(lvl_info[1])
		GameState.inventory.append(rolled)
	if GameState.inventory.size() >= 2:
		GameState.toggle_item_lock(str(GameState.inventory[GameState.inventory.size() - 1].get("uid", "")))
	hud.open_panel_tab(2)
	hud._notice_panel.visible = false
	await _save_shot(_capture_combat_ux_dir, "ux_03_forge_inventory_bag.png", 6)
	hud.toggle_main_panel()

	# 4. In-Game Pause/Settings modal over town plaza
	player.global_position = Vector3(0.0, 0.15, 2.5)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.0, -0.22, 8.6)
	hud.toggle_settings_modal()
	hud._notice_panel.visible = false
	await _save_shot(_capture_combat_ux_dir, "ux_04_settings_overlay.png", 6)
	hud.close_settings_modal()

	get_tree().quit(0)

func _run_capture_v5_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_v5_dir)
	await _wait_frames(8)

	# Seed temporary saves in Slot 1 and Slot 2 (Slot 3 empty) for UI inspection
	GameState.delete_save_slot(1)
	GameState.delete_save_slot(2)
	GameState.delete_save_slot(3)

	GameState.select_save_slot(1)
	GameState.reset_progress()
	GameState.realm_index = 1
	GameState.level = 8
	GameState.unlocked_chapter = 3
	GameState.cleared_chapters = ["terrace", "bamboo"]
	GameState.recalculate_stats(true)
	GameState.save_game()

	GameState.select_save_slot(2)
	GameState.reset_progress()
	GameState.realm_index = 4
	GameState.level = 32
	GameState.unlocked_chapter = 7
	GameState.cleared_chapters = ["terrace", "bamboo", "sword_tomb", "lava_hell", "blood_sea", "demon_abyss"]
	GameState.recalculate_stats(true)
	GameState.save_game()

	GameState.select_save_slot(1)
	GameState.load_game()

	# 1. Title screen with 3 save slots
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 3.0)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.18, -0.20, 11.5)
	hud.show_title_overlay()
	hud._notice_panel.visible = false
	await _save_shot(_capture_v5_dir, "v5_01_title_3slots.png", 6)
	hud.hide_title_overlay()

	# 2. Chapter combat: elites + ranged projectile + ground_slam + hit-flash + crescent sword arc
	enter_chapter(1, true)
	combat_system.clear_combat_entities()
	player.global_position = Vector3(0.0, 0.15, 10.0)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.22, -0.24, 11.8)
	var e_vamp: EnemyActor = combat_system.spawn_enemy("ink_wraith", Vector3(-4.2, 0.0, 3.2), 1.0, "vampiric")
	var e_iron: EnemyActor = combat_system.spawn_enemy("thunder_guardian", Vector3(4.6, 0.0, 3.5), 1.0, "ironclad")
	var e_frenz: EnemyActor = combat_system.spawn_enemy("spirit_wolf", Vector3(0.2, 0.0, 6.2), 1.0, "frenzied")
	if e_vamp != null:
		combat_system._spawn_enemy_projectile(e_vamp, e_vamp.global_position + Vector3(0.0, 1.25, 0.0), (player.global_position - e_vamp.global_position).normalized(), 4.5, 14, Color("#9c7eff"))
	if e_iron != null:
		combat_system._spawn_boss_telegraph(e_iron, "ground_slam", Vector3(e_iron.global_position.x, 0.0, e_iron.global_position.z), 3.8, 22, Color("#ff8a3d"))
	if e_frenz != null:
		e_frenz.take_damage(20, player.global_position, 0, true)
	combat_system.handle_combo_attack(2, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0))
	if e_frenz != null and is_instance_valid(e_frenz) and e_frenz.alive:
		e_frenz.flash_timer = 0.24
		e_frenz._set_hit_flash(0.95, Color(1.0, 0.96, 0.85, 1.0))
	combat_system.hit_combo = 7
	combat_system.combo_changed.emit(7)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_v5_dir, "v5_02_elites_ranged_hitflash.png", 1)

	# 3. Sword flight wake ribbons over coastal pier/sea
	enter_town()
	player.set_sword_flight(true)
	player.global_position = Vector3(38.0, 4.4, -4.0)
	player._visual_root.rotation.y = -PI * 0.5
	orbit_camera.set_view_instant(-1.42, -0.26, 11.4)
	for step_i: int in range(6):
		var back_pos: Vector3 = player.global_position + Vector3(-1.6 * float(step_i), 0.25, 0.0)
		combat_system._on_flight_wake(back_pos, Vector3(1.0, 0.0, 0.0))
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_v5_dir, "v5_03_sword_flight_wake.png", 2)

	# 4. Settings modal with 3 save slots
	player.set_sword_flight(false)
	player.global_position = Vector3(0.0, 0.15, 2.5)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.0, -0.22, 8.6)
	hud.toggle_settings_modal()
	hud._notice_panel.visible = false
	await _save_shot(_capture_v5_dir, "v5_04_settings_3slots.png", 6)
	hud.close_settings_modal()

	# Clean up temporary capture saves
	GameState.delete_save_slot(1)
	GameState.delete_save_slot(2)
	GameState.delete_save_slot(3)
	GameState.select_save_slot(1)

	get_tree().quit(0)

func _run_capture_v6_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_v6_dir)
	await _wait_frames(8)

	# 1. lava_hell embers + divine weapon + parry shield + reflected orb + heavy slash + pill dock
	GameState.reset_progress()
	GameState.equipped["weapon"] = {"uid": "cap_div_w", "locked": true, "name": "鸿蒙诛仙剑", "slot": "weapon", "rarity": "divine", "level": 40, "atk": 180, "hp": 220, "def": 18}
	GameState.recalculate_stats(true)
	GameState.weapon_visual_changed.emit("divine")
	enter_chapter(4, true)
	combat_system.clear_combat_entities()
	player.global_position = Vector3(0.0, 0.15, 10.0)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.24, -0.22, 10.8)
	var e_imp: EnemyActor = combat_system.spawn_enemy("magma_imp", Vector3(-3.8, 0.0, 4.0), 1.0, "ironclad")
	var e_f: EnemyActor = combat_system.spawn_enemy("blood_fiend", Vector3(3.6, 0.0, 4.2), 1.0, "frenzied")
	if e_imp != null:
		combat_system._spawn_enemy_projectile(e_imp, Vector3(-1.2, 1.2, 7.6), Vector3(0.2, 0.0, 1.0), 2.5, 18, Color("#ff6b3d"))
		if not combat_system._boss_projectiles.is_empty():
			combat_system._trigger_perfect_parry(e_imp, combat_system._boss_projectiles[0])
	if e_f != null:
		e_f.take_damage(30, player.global_position, 0, true)
	player.trigger_parry()
	combat_system.handle_heavy_slash(1.0, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0))
	combat_system.hit_combo = 12
	combat_system.combo_changed.emit(12)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_v6_dir, "v6_01_parry_heavy_divine_weapon.png", 1)

	# 2. frost_abyss snow + Xuanming Frost Serpent + ink-wash Boss Entrance Banner
	enter_chapter(7, true)
	combat_system.clear_combat_entities()
	player.global_position = Vector3(0.0, 0.15, -24.0)
	player._visual_root.rotation.y = 0.0
	var boss: EnemyActor = combat_system.summon_boss()
	if boss != null:
		boss.look_at(player.global_position, Vector3.UP)
	orbit_camera.set_view_instant(0.16, -0.20, 12.8)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_v6_dir, "v6_02_boss_intro_snow.png", 4)

	# 3. Town + CampaignPanel open on 青莲丹房 (tab 5)
	enter_town()
	GameState.spirit_stones = 680
	GameState.iron = 96
	player.global_position = Vector3(-6.0, 0.15, 4.0)
	player._visual_root.rotation.y = 0.4
	orbit_camera.set_view_instant(0.28, -0.24, 10.2)
	hud.open_panel_tab(5)
	hud._notice_panel.visible = false
	await _save_shot(_capture_v6_dir, "v6_03_alchemy_panel.png", 5)
	hud.toggle_main_panel()

	# 4. bamboo leaves + immortal weapon + active ward talisman shield buff
	GameState.equipped["weapon"] = {"uid": "cap_imm_w", "locked": true, "name": "太初问心剑", "slot": "weapon", "rarity": "immortal", "level": 28, "atk": 110, "hp": 140, "def": 12}
	GameState.recalculate_stats(true)
	GameState.weapon_visual_changed.emit("immortal")
	enter_chapter(2, true)
	player.global_position = Vector3(0.0, 0.15, 14.0)
	player._visual_root.rotation.y = 0.0
	orbit_camera.set_view_instant(0.18, -0.20, 9.6)
	combat_system.use_consumable("ward_talisman")
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot(_capture_v6_dir, "v6_04_bamboo_leaves_ward.png", 2)

	get_tree().quit(0)
