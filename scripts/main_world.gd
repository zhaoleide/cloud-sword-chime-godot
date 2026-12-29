extends Node3D

var world_builder: WorldBuilder = null
var player: PlayerController = null
var orbit_camera: OrbitCamera = null
var combat_system: CombatSystem = null
var hud: GameHUD = null
var sun_light: DirectionalLight3D = null

var _capture_dir: String = ""
var _capture_active: bool = false

func _ready() -> void:
	_setup_environment()
	_setup_world()
	_parse_capture_args()
	if _capture_active:
		_run_capture_sequence()

func _setup_environment() -> void:
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	# Bright turquoise-jade & warm golden Xianxia morning sky (Genshin Liyue mood)
	sky_mat.sky_top_color = Color("#2e7391")
	sky_mat.sky_horizon_color = Color("#b8dad6")
	sky_mat.ground_bottom_color = Color("#345d63")
	sky_mat.ground_horizon_color = Color("#b3d4ce")
	sky_mat.sun_angle_max = 26.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#4d6272")
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86
	env.glow_enabled = true
	env.glow_intensity = 0.16
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.65
	env.fog_enabled = true
	env.fog_light_color = Color("#7ea6ad")
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.20

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color("#ffebd0")
	sun_light.light_energy = 0.96
	sun_light.shadow_enabled = true
	sun_light.shadow_opacity = 0.52
	sun_light.directional_shadow_max_distance = 140.0
	sun_light.rotation_degrees = Vector3(-38.0, -34.0, 0.0)
	add_child(sun_light)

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
	player.flight_changed.connect(func(_f: bool) -> void: hud.refresh_hud())

	GameState.apply_quality_preset(GameState.quality_preset)
	GameState.notice_requested.emit("欢迎降临「云深仙镇」· WASD 行云 · 右键转视角 · C 御剑 · Tab 槽位面板")

func _sync_input_block(_state: bool = false) -> void:
	var blocked: bool = hud.is_modal_open() if hud != null else false
	player.input_blocked = blocked
	orbit_camera.input_blocked = blocked

func _on_summon_boss() -> void:
	if player.global_position.z < 50.0:
		player.global_position = Vector3(0.0, 0.25, 62.0)
	combat_system.summon_boss()

func _unhandled_input(event: InputEvent) -> void:
	if _capture_active:
		return
	if event.is_action_pressed("toggle_panel"):
		hud.toggle_main_panel()
	elif event.is_action_pressed("camera_preset") and not hud.is_modal_open():
		orbit_camera.cycle_preset()
	elif event.is_action_pressed("cycle_quality"):
		GameState.cycle_quality_preset()
	elif event.is_action_pressed("summon_boss") and not hud.is_modal_open():
		_on_summon_boss()
	elif event.is_action_pressed("breakthrough") and not hud.is_modal_open():
		GameState.attempt_breakthrough()
	elif event.is_action_pressed("interact"):
		if hud.is_modal_open():
			hud.close_dialogue()
		else:
			var npc: Dictionary = world_builder.find_nearest_npc(player.global_position, 6.2)
			if not npc.is_empty():
				hud.open_npc_dialogue(npc)
			else:
				GameState.notice_requested.emit("靠近仙镇 NPC 按 F 交谈（玄机长老/欧冶大师/青莲丹仙）")
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		hud.close_dialogue()

func _parse_capture_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
			_capture_active = true
			return

func _wait_frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().process_frame

func _save_shot(filename: String, wait_count: int = 8) -> void:
	await _wait_frames(wait_count)
	var img: Image = get_viewport().get_texture().get_image()
	var full_path: String = _capture_dir.path_join(filename)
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
	await _save_shot("godot_01_town_palace_hero.png", 8)

	# 2. NPC Dialogue & Quest Tracker in Plaza
	player.global_position = Vector3(-1.8, 0.15, -2.5)
	player._visual_root.rotation.y = 0.45
	orbit_camera.set_view_instant(0.32, -0.24, 7.6)
	var elder: Dictionary = world_builder.find_nearest_npc(Vector3(-3.8, 0.0, -5.8), 6.0)
	if not elder.is_empty():
		hud.open_npc_dialogue(elder)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot("godot_02_npc_dialogue_plaza.png", 8)
	hud.close_dialogue()

	# 3. Sword Flight above Coastal Wooden Pier, Pavilion & Ocean Bay
	player.set_sword_flight(true)
	player.global_position = Vector3(36.0, 4.6, -4.0)
	player._visual_root.rotation.y = -PI * 0.5
	orbit_camera.set_view_instant(-1.50, -0.30, 12.2)
	hud._notice_panel.visible = false
	hud.refresh_hud()
	await _save_shot("godot_03_sword_flight_ocean_pier.png", 8)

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
	await _save_shot("godot_04_combat_skills_boss.png", 2)

	get_tree().quit(0)
