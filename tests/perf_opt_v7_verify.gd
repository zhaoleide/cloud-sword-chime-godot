extends SceneTree

var _errors: Array[String] = []

func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		printerr("ASSERT FAIL: ", msg)

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var slots: Node = root.get_node_or_null("AssetSlots")
	_assert_true(gs != null, "GameState autoload missing")
	_assert_true(slots != null, "AssetSlots autoload missing")
	if gs == null or slots == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return

	gs.call("reset_progress")
	var packed: PackedScene = load("res://scenes/MainWorld.tscn") as PackedScene
	_assert_true(packed != null, "MainWorld.tscn failed to load")
	if packed == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return

	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	await process_frame
	await process_frame

	var player: Node3D = world.get("player") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	var wb: Node3D = world.get("world_builder") as Node3D
	var hud: Node = world.get("hud") as Node
	var sun: DirectionalLight3D = world.get("sun_light") as DirectionalLight3D
	var env_res: Environment = world.get("env_res") as Environment
	_assert_true(player != null and cs != null and wb != null and hud != null, "Core world nodes missing")

	# 1. NprRigFactory primitive mesh cache returns identical Mesh references
	var b1: BoxMesh = NprRigFactory.get_box_mesh(Vector3(1.2, 2.3, 3.4))
	var b2: BoxMesh = NprRigFactory.get_box_mesh(Vector3(1.2, 2.3, 3.4))
	var c1: CylinderMesh = NprRigFactory.get_cyl_mesh(0.5, 0.8, 2.0, 12)
	var c2: CylinderMesh = NprRigFactory.get_cyl_mesh(0.5, 0.8, 2.0, 12)
	var s1: SphereMesh = NprRigFactory.get_sphere_mesh(0.75)
	var s2: SphereMesh = NprRigFactory.get_sphere_mesh(0.75)
	var t1: TorusMesh = NprRigFactory.get_torus_mesh(1.1, 1.5, 24, 12)
	var t2: TorusMesh = NprRigFactory.get_torus_mesh(1.1, 1.5, 24, 12)
	_assert_true(b1 == b2 and c1 == c2 and s1 == s2 and t1 == t2, "NprRigFactory primitive mesh cache must return identical instances")
	var mesh_cache_sz: int = NprRigFactory.get_mesh_cache_size()
	_assert_true(mesh_cache_sz > 10, "NprRigFactory mesh cache should contain > 10 entries after world load (got %d)" % mesh_cache_sz)

	# 2. AssetSlots prototype cache hits & per-enemy ShaderMaterial isolation (no flash bleed)
	var proto_sz: int = int(slots.call("get_prototype_cache_size"))
	_assert_true(proto_sz > 0, "AssetSlots prototype cache should be populated (got %d)" % proto_sz)
	var t0: int = Time.get_ticks_usec()
	var w_dup: Node3D = slots.call("try_load_slot", "enemies/ink_wraith", 2.0) as Node3D
	var hit_us: int = Time.get_ticks_usec() - t0
	_assert_true(w_dup != null, "Cached try_load_slot(enemies/ink_wraith) should return instance")
	if w_dup != null:
		w_dup.free()

	cs.call("clear_combat_entities")
	var e1: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(-3.0, 0.0, 62.0)) as Node3D
	var e2: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(3.0, 0.0, 62.0)) as Node3D
	var m1: Array = e1.get("_shader_mats") as Array
	var m2: Array = e2.get("_shader_mats") as Array
	_assert_true(not m1.is_empty() and not m2.is_empty(), "Both ink_wraiths should have _shader_mats populated")
	if not m1.is_empty() and not m2.is_empty():
		e1.call("take_damage", 5, Vector3(0.0, 0.0, 60.0), 0, true)
		var raw_f1: Variant = (m1[0] as ShaderMaterial).get_shader_parameter("hit_flash")
		var raw_f2: Variant = (m2[0] as ShaderMaterial).get_shader_parameter("hit_flash")
		var f1: float = 0.0 if raw_f1 == null else float(raw_f1)
		var f2: float = 0.0 if raw_f2 == null else float(raw_f2)
		_assert_true(f1 > 0.5, "Hit enemy hit_flash should spike > 0.5 (got %.3f)" % f1)
		_assert_true(f2 < 0.05, "Unhit same-species enemy hit_flash must stay < 0.05 without bleed (got %.3f)" % f2)

	# 3. CampaignPanel lazy tab refresh
	var panel: Control = hud.get("_main_panel") as Control
	_assert_true(panel != null, "CampaignPanel missing on HUD")
	if panel != null:
		panel.call("open_tab", 0)
		panel.call("refresh")
		var c0_after_refresh: int = int(panel.call("get_tab_rebuild_count", 0))
		_assert_true(not bool(panel.call("is_tab_dirty", 0)), "Active tab 0 should be clean after refresh")
		_assert_true(bool(panel.call("is_tab_dirty", 5)), "Inactive tab 5 should remain dirty after refresh")
		var c5_before: int = int(panel.call("get_tab_rebuild_count", 5))
		var tabs_ctrl: TabContainer = panel.get("_tabs") as TabContainer
		tabs_ctrl.current_tab = 5
		await process_frame
		_assert_true(not bool(panel.call("is_tab_dirty", 5)), "Tab 5 should become clean after switching to it")
		_assert_true(int(panel.call("get_tab_rebuild_count", 5)) == c5_before + 1, "Tab 5 should rebuild once on first visit")
		tabs_ctrl.current_tab = 0
		await process_frame
		_assert_true(int(panel.call("get_tab_rebuild_count", 0)) == c0_after_refresh, "Returning to clean tab 0 should not trigger rebuild")

	# 4. CombatSystem crescent slash mesh cache stays constant across repeated swings
	var origin: Vector3 = player.global_position + Vector3(0.0, 1.1, 0.0)
	cs.call("handle_combo_attack", 0, origin, Vector3(0.0, 0.0, -1.0))
	cs.call("handle_combo_attack", 1, origin, Vector3(0.0, 0.0, -1.0))
	cs.call("handle_combo_attack", 2, origin, Vector3(0.0, 0.0, -1.0))
	cs.call("handle_heavy_slash", 1.0, origin, Vector3(0.0, 0.0, -1.0))
	var slash_sz_1: int = int(cs.call("get_crescent_cache_size"))
	cs.call("handle_combo_attack", 0, origin, Vector3(0.0, 0.0, -1.0))
	cs.call("handle_combo_attack", 1, origin, Vector3(0.0, 0.0, -1.0))
	cs.call("handle_combo_attack", 2, origin, Vector3(0.0, 0.0, -1.0))
	cs.call("handle_heavy_slash", 1.0, origin, Vector3(0.0, 0.0, -1.0))
	var slash_sz_2: int = int(cs.call("get_crescent_cache_size"))
	_assert_true(slash_sz_1 > 0 and slash_sz_1 == slash_sz_2, "Crescent slash cache should reuse meshes (%d -> %d)" % [slash_sz_1, slash_sz_2])

	# 5. Radar array pooling returns the same backing array reference
	var r1: Array = cs.call("get_radar_enemies") as Array
	var r2: Array = cs.call("get_radar_enemies") as Array
	_assert_true(is_same(r1, r2), "get_radar_enemies should reuse pooled backing array")

	# 6. Quality presets scale shadows, glow, and weather amount_ratio
	var town_gp: GPUParticles3D = wb.get("ambient_particles") as GPUParticles3D
	_assert_true(town_gp != null, "Town ambient_particles missing")
	gs.call("apply_quality_preset", "performance")
	_assert_true(sun != null and not sun.shadow_enabled, "performance preset should disable sun shadows")
	_assert_true(env_res != null and not env_res.glow_enabled, "performance preset should disable glow")
	_assert_true(town_gp != null and absf(town_gp.amount_ratio - 0.35) < 0.02, "performance preset should set amount_ratio to 0.35 (got %.2f)" % (town_gp.amount_ratio if town_gp != null else -1.0))

	gs.call("apply_quality_preset", "ultra")
	_assert_true(sun != null and sun.shadow_enabled and absf(sun.directional_shadow_max_distance - 165.0) < 0.5, "ultra preset should enable shadows at 165m")
	_assert_true(env_res != null and env_res.glow_enabled, "ultra preset should enable glow")
	_assert_true(town_gp != null and absf(town_gp.amount_ratio - 1.0) < 0.02, "ultra preset should set amount_ratio to 1.0")

	gs.call("apply_quality_preset", "balanced")
	_assert_true(sun != null and sun.shadow_enabled and absf(sun.directional_shadow_max_distance - 125.0) < 0.5, "balanced preset should set shadows at 125m")
	_assert_true(town_gp != null and absf(town_gp.amount_ratio - 0.75) < 0.02, "balanced preset should set amount_ratio to 0.75")

	# 7. Verify opaque water shader has no ALPHA assignment
	var water_src: String = FileAccess.get_file_as_string("res://shaders/xianxia_water.gdshader")
	_assert_true(not water_src.contains("ALPHA ="), "xianxia_water.gdshader should be opaque without ALPHA assignment")

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"details": _errors,
		"meshCacheSize": mesh_cache_sz,
		"protoCacheSize": proto_sz,
		"cachedSpawnUsec": hit_us,
		"crescentCacheSize": slash_sz_2,
	}
	print(JSON.stringify(result))
	quit(0 if _errors.is_empty() else 1)
