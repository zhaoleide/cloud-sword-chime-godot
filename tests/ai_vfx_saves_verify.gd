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
	_assert_true(gs != null, "GameState autoload missing")
	if gs == null:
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
	var hud: CanvasLayer = world.get("hud") as CanvasLayer
	_assert_true(player != null and cs != null and hud != null, "Core world nodes missing")

	# 1. Enemy AI archetypes: ranged, dasher, heavy
	cs.call("clear_combat_entities")
	player.global_position = Vector3(0.0, 0.15, 62.0)

	# 1a. Ranged (ink_wraith) emits projectile_requested and spawns dodgeable projectile
	var ranged_e: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(0.0, 0.0, 72.0)) as Node3D
	_assert_true(str(ranged_e.get("archetype")) == "ranged", "ink_wraith archetype should be ranged")
	ranged_e.set("_ranged_cd", 0.01)
	ranged_e.call("tick_ai", 0.05, player.global_position, false)
	var projs_after_ranged: Array = cs.get("_boss_projectiles") as Array
	_assert_true(projs_after_ranged.size() >= 1, "Ranged enemy should emit projectile into _boss_projectiles")

	# 1b. Dasher (spirit_wolf) enters lunge windup and dashes forward
	cs.call("clear_combat_entities")
	var dash_e: Node3D = cs.call("spawn_enemy", "spirit_wolf", Vector3(0.0, 0.0, 70.0)) as Node3D
	_assert_true(str(dash_e.get("archetype")) == "dasher", "spirit_wolf archetype should be dasher")
	dash_e.set("special_cd", 0.0)
	dash_e.call("tick_ai", 0.05, player.global_position, false)
	_assert_true(float(dash_e.get("_lunge_windup")) > 0.0, "Dasher should enter lunge windup within 5.2-13.5m")
	var z_pre_dash: float = dash_e.position.z
	dash_e.call("tick_ai", 0.45, player.global_position, false)
	dash_e.call("tick_ai", 0.20, player.global_position, false)
	_assert_true(dash_e.position.z < z_pre_dash - 1.5, "Dasher should lunge forward after windup")

	# 1c. Heavy (thunder_guardian) emits ground_slam telegraph and resists knockback
	cs.call("clear_combat_entities")
	var heavy_e: Node3D = cs.call("spawn_enemy", "thunder_guardian", Vector3(0.0, 0.0, 65.5)) as Node3D
	_assert_true(str(heavy_e.get("archetype")) == "heavy", "thunder_guardian archetype should be heavy")
	_assert_true(float(heavy_e.get("knockback_resist")) < 0.5, "Heavy enemy should have knockback_resist < 0.5")
	heavy_e.set("special_cd", 0.0)
	heavy_e.call("tick_ai", 0.05, player.global_position, false)
	var tgs_heavy: Array = cs.get("_telegraphs") as Array
	_assert_true(tgs_heavy.size() >= 1 and str((tgs_heavy[0] as Dictionary).get("pattern", "")) == "ground_slam", "Heavy enemy should emit ground_slam telegraph")

	# 2. All 4 Elite Affixes + ironclad mitigation + vampiric heal + elite kill rewards
	cs.call("clear_combat_entities")
	var base_e: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(0.0, 0.0, 72.0), 1.0, "") as Node3D
	var base_hp: int = int(base_e.get("max_hp"))
	for af_id: String in ["frenzied", "ironclad", "swift", "vampiric"]:
		var el: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(4.0, 0.0, 72.0), 1.0, af_id) as Node3D
		_assert_true(bool(el.get("is_elite")) == true, "Elite %s should have is_elite == true" % af_id)
		_assert_true(int(el.get("max_hp")) > base_hp, "Elite %s should have higher max_hp than normal (%d <= %d)" % [af_id, int(el.get("max_hp")), base_hp])
		_assert_true(str(el.get("display_name")).begins_with("["), "Elite %s name should have [词缀] prefix" % af_id)

	# Ironclad mitigation vs bypass
	var iron_e: Node3D = cs.call("spawn_enemy", "spirit_wolf", Vector3(2.0, 0.0, 72.0), 1.0, "ironclad") as Node3D
	var dmg_norm: int = int(iron_e.call("take_damage", 100, Vector3.ZERO, 0, false))
	var dmg_bypass: int = int(iron_e.call("take_damage", 100, Vector3.ZERO, 0, true))
	_assert_true(dmg_norm == 75, "Ironclad should mitigate normal hit to 75, got %d" % dmg_norm)
	_assert_true(dmg_bypass == 100, "Ironclad bypass should deal full 100 damage, got %d" % dmg_bypass)

	# Vampiric heal
	var vamp_e: Node3D = cs.call("spawn_enemy", "spirit_wolf", Vector3(2.0, 0.0, 72.0), 1.0, "vampiric") as Node3D
	vamp_e.set("hp", 50)
	var healed: int = int(vamp_e.call("heal_vampiric"))
	_assert_true(healed > 0 and int(vamp_e.get("hp")) == 50 + healed, "Vampiric heal_vampiric should restore HP")

	# Elite kill rewards (+8 iron & guaranteed spirit+ gear drop)
	var iron_before: int = int(gs.get("iron"))
	var inv_before: int = (gs.get("inventory") as Array).size()
	gs.call("record_kill", false, "[狂暴] 浊墨幽魂", 8, true)
	_assert_true(int(gs.get("iron")) == iron_before + 8, "Elite kill should grant +8 iron")
	_assert_true((gs.get("inventory") as Array).size() == inv_before + 1, "Elite kill should guarantee 1 gear drop")

	# 3. Shader hit-flash on enemy & player
	var flash_e: Node3D = cs.call("spawn_enemy", "thunder_guardian", Vector3(0.0, 0.0, 74.0)) as Node3D
	flash_e.call("take_damage", 10, Vector3.ZERO)
	var e_mats: Array = flash_e.get("_shader_mats") as Array
	_assert_true(not e_mats.is_empty(), "Enemy should collect npr_toon ShaderMaterials")
	var e_flash_on: float = float((e_mats[0] as ShaderMaterial).get_shader_parameter("hit_flash"))
	_assert_true(e_flash_on > 0.5, "Enemy hit_flash should be > 0.5 immediately on hit, got %.2f" % e_flash_on)
	flash_e.call("tick_ai", 0.30, Vector3(0.0, 0.0, 90.0), false)
	var e_flash_off: float = float((e_mats[0] as ShaderMaterial).get_shader_parameter("hit_flash"))
	_assert_true(e_flash_off < 0.05, "Enemy hit_flash should decay to ~0 after 0.30s, got %.2f" % e_flash_off)

	player.call("trigger_hit_flash")
	var p_mats: Array = player.get("_shader_mats") as Array
	_assert_true(not p_mats.is_empty(), "Player should collect npr_toon ShaderMaterials")
	var p_flash_on: float = float((p_mats[0] as ShaderMaterial).get_shader_parameter("hit_flash"))
	_assert_true(p_flash_on > 0.5, "Player hit_flash should be > 0.5 on trigger_hit_flash, got %.2f" % p_flash_on)
	player.call("_physics_process", 0.30)
	var p_flash_off: float = float((p_mats[0] as ShaderMaterial).get_shader_parameter("hit_flash"))
	_assert_true(p_flash_off < 0.05, "Player hit_flash should decay after 0.30s, got %.2f" % p_flash_off)

	# 4. Sword-flight wake trail spawns VFX
	cs.call("clear_combat_entities")
	var vfx_before: int = (cs.get("_vfx_list") as Array).size()
	player.call("set_sword_flight", true)
	player.set("velocity", Vector3(14.0, 0.0, 0.0))
	player.set("_flight_trail_cd", 0.0)
	player.call("_physics_process", 0.08)
	var vfx_after: int = (cs.get("_vfx_list") as Array).size()
	_assert_true(vfx_after > vfx_before, "Flying fast should emit flight_wake_requested and spawn ribbon VFX (%d -> %d)" % [vfx_before, vfx_after])
	player.call("set_sword_flight", false)

	# 5. Radar includes is_elite flag
	cs.call("spawn_enemy", "spirit_wolf", Vector3(3.0, 0.0, 68.0), 1.0, "swift")
	var radar_list: Array = cs.call("get_radar_enemies") as Array
	var found_elite_radar: bool = false
	for r_item: Variant in radar_list:
		if bool((r_item as Dictionary).get("is_elite", false)):
			found_elite_radar = true
	_assert_true(found_elite_radar, "get_radar_enemies() should flag elite enemies with is_elite=true")

	# 6. Multi-slot save system (slots 1, 2, 3)
	for s: int in [1, 2, 3]:
		gs.call("delete_save_slot", s)
	gs.call("select_save_slot", 1)
	gs.call("reset_progress")
	gs.set("level", 7)
	gs.set("realm_index", 1)
	_assert_true(bool(gs.call("save_game")), "Save slot 1 failed")

	gs.call("select_save_slot", 2)
	gs.call("reset_progress")
	gs.set("level", 24)
	gs.set("realm_index", 4)
	gs.set("unlocked_chapter", 6)
	_assert_true(bool(gs.call("save_game")), "Save slot 2 failed")

	gs.call("select_save_slot", 3)
	gs.call("reset_progress")
	gs.set("level", 45)
	gs.set("realm_index", 6)
	_assert_true(bool(gs.call("save_game")), "Save slot 3 failed")

	var sum1: Dictionary = gs.call("get_save_slot_summary", 1) as Dictionary
	var sum2: Dictionary = gs.call("get_save_slot_summary", 2) as Dictionary
	var sum3: Dictionary = gs.call("get_save_slot_summary", 3) as Dictionary
	_assert_true(bool(sum1["exists"]) and int(sum1["level"]) == 7, "Slot 1 summary mismatch")
	_assert_true(bool(sum2["exists"]) and int(sum2["level"]) == 24 and int(sum2["unlocked_chapter"]) == 6, "Slot 2 summary mismatch")
	_assert_true(bool(sum3["exists"]) and int(sum3["level"]) == 45, "Slot 3 summary mismatch")

	gs.call("select_save_slot", 2)
	gs.set("level", 1)
	_assert_true(bool(gs.call("load_game")), "Load slot 2 failed")
	_assert_true(int(gs.get("level")) == 24 and int(gs.get("realm_index")) == 4, "Loaded slot 2 stats mismatch")

	_assert_true(bool(gs.call("delete_save_slot", 2)), "delete_save_slot(2) should return true")
	var sum2_del: Dictionary = gs.call("get_save_slot_summary", 2) as Dictionary
	_assert_true(bool(sum2_del["exists"]) == false, "Deleted slot 2 should report exists == false")

	# Clean up test save slots
	for s: int in [1, 2, 3]:
		gs.call("delete_save_slot", s)
	gs.call("select_save_slot", 1)

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"eliteAffixesTested": 4,
		"archetypesTested": 3,
		"enemyFlashOn": e_flash_on,
		"playerFlashOn": p_flash_on,
		"flightWakeSpawned": vfx_after - vfx_before,
		"details": _errors,
	}
	print(JSON.stringify(result))
	world.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
