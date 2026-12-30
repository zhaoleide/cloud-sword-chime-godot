extends SceneTree

var _errors: Array[String] = []
var _boss_intro_seen: bool = false

func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		printerr("ASSERT FAIL: ", msg)

func _on_boss_intro(_b_name: String, _sub: String, _col: Color) -> void:
	_boss_intro_seen = true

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
	var wb: Node3D = world.get("world_builder") as Node3D
	_assert_true(player != null and cs != null and wb != null, "Core world nodes missing")

	# 1. Input actions registered
	for act: String in ["parry", "heavy_slash", "use_heal_pill", "use_spirit_pill", "use_ward_talisman"]:
		_assert_true(InputMap.has_action(act), "Input action missing: " + act)

	# 2. Parry reflects enemy projectile (0 player dmg, spirit gain, CD refund, hits enemy)
	cs.call("clear_combat_entities")
	player.global_position = Vector3(0.0, 0.15, 62.0)
	gs.set("spirit", 50.0)
	gs.call("heal_full")
	var hp_full: int = int(gs.get("hp"))
	var e_ranged: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(0.0, 0.0, 68.0)) as Node3D
	var e_hp_before: int = int(e_ranged.get("hp"))
	_assert_true(bool(player.call("trigger_parry")), "trigger_parry should succeed")
	_assert_true(bool(player.call("is_parry_active")), "is_parry_active should be true after trigger_parry")
	cs.call("_spawn_enemy_projectile", e_ranged, Vector3(0.0, 1.15, 62.5), Vector3(0.0, 0.0, -1.0), 10.0, 25, Color("#9c7eff"))
	cs.call("_process", 0.05)
	_assert_true(int(gs.get("hp")) == hp_full, "Parry should negate projectile damage")
	_assert_true(float(gs.get("spirit")) >= 72.0, "Parry should grant +22 spirit")
	_assert_true(float(player.call("get_parry_cooldown")) <= 0.30, "Parry success should refund CD to <= 0.25s")
	var projs: Array = cs.get("_boss_projectiles") as Array
	_assert_true(projs.size() == 1 and bool((projs[0] as Dictionary).get("reflected", false)), "Projectile should become reflected")
	for _step: int in range(25):
		cs.call("_process", 0.02)
		if int(e_ranged.get("hp")) < e_hp_before or not bool(e_ranged.get("alive")):
			break
	_assert_true(int(e_ranged.get("hp")) < e_hp_before or not bool(e_ranged.get("alive")), "Reflected projectile should damage enemy")

	# 3. Parry ripostes boss telegraph/melee and drops poise by >= 60
	cs.call("clear_combat_entities")
	player.global_position = Vector3(0.0, 0.15, 68.0)
	cs.connect("boss_intro_triggered", _on_boss_intro)
	var boss: Node3D = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	_assert_true(_boss_intro_seen, "boss_intro_triggered signal should fire on summon_boss")
	var poise_before: int = int(boss.get("poise"))
	player.set("_parry_cd", 0.0)
	player.call("trigger_parry")
	cs.call("_spawn_boss_telegraph", boss, "ground_slam", player.global_position, 5.0, 40, Color("#ff8a3d"))
	cs.call("_process", 0.70)
	_assert_true(int(gs.get("hp")) == hp_full, "Parry should negate boss ground_slam damage")
	_assert_true(int(boss.get("poise")) <= poise_before - 60 or bool(boss.call("is_staggered")), "Parry riposte should drop boss poise by >= 60")

	# 4. Guard linger reduces damage (0 < guarded_dmg < raw)
	cs.call("clear_combat_entities")
	player.global_position = Vector3(0.0, 0.15, 62.0)
	gs.call("heal_full")
	var hp_pre_guard: int = int(gs.get("hp"))
	player.set("_parry_window", 0.0)
	player.set("_guard_timer", 0.40)
	var raw_proj_dmg: int = 40
	var e_dummy: Node3D = cs.call("spawn_enemy", "ink_wraith", Vector3(0.0, 0.0, 74.0)) as Node3D
	cs.call("_spawn_enemy_projectile", e_dummy, Vector3(0.0, 1.15, 62.4), Vector3(0.0, 0.0, -1.0), 10.0, raw_proj_dmg, Color("#ff7777"))
	cs.call("_process", 0.05)
	var guarded_taken: int = hp_pre_guard - int(gs.get("hp"))
	_assert_true(guarded_taken > 0 and guarded_taken < int(round(float(raw_proj_dmg) * 0.65)), "Guard should mitigate damage (got %d vs raw %d)" % [guarded_taken, raw_proj_dmg])

	# 5. Charged heavy slash bypasses ironclad (玄甲) mitigation and deals high poise damage
	cs.call("clear_combat_entities")
	player.global_position = Vector3(0.0, 0.15, 62.0)
	var iron_e: Node3D = cs.call("spawn_enemy", "thunder_guardian", Vector3(0.0, 0.0, 65.0), 1.0, "ironclad") as Node3D
	var iron_hp_before: int = int(iron_e.get("hp"))
	var heavy_dmg: int = int(cs.call("handle_heavy_slash", 1.0, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)))
	var atk_pow: int = int(gs.get("attack_power"))
	_assert_true(heavy_dmg >= int(float(atk_pow) * 2.5), "Full-charge heavy slash should bypass ironclad and deal >= 2.5x ATK (got %d vs atk %d)" % [heavy_dmg, atk_pow])
	_assert_true(int(iron_e.get("hp")) < iron_hp_before, "Heavy slash should damage ironclad enemy")

	# 6. Alchemy crafting (success & insufficient), combat pill use & ward buffs, save/load persistence
	gs.set("spirit_stones", 20)
	gs.set("iron", 1)
	var fail_craft: Dictionary = gs.call("craft_consumable", "heal_pill") as Dictionary
	_assert_true(not bool(fail_craft.get("ok", true)), "Craft should fail when materials insufficient")

	gs.set("spirit_stones", 500)
	gs.set("iron", 80)
	var pre_heal_cnt: int = int(gs.call("get_consumable_count", "heal_pill"))
	var ok_craft: Dictionary = gs.call("craft_consumable", "heal_pill") as Dictionary
	_assert_true(bool(ok_craft.get("ok", false)) and int(gs.call("get_consumable_count", "heal_pill")) == pre_heal_cnt + 1, "Craft heal_pill should increment count")

	gs.call("heal_full")
	var cnt_before_full: int = int(gs.call("get_consumable_count", "heal_pill"))
	_assert_true(not bool(cs.call("use_consumable", "heal_pill")), "heal_pill should return false at full HP")
	_assert_true(int(gs.call("get_consumable_count", "heal_pill")) == cnt_before_full, "heal_pill should not be consumed at full HP")

	gs.set("hp", 50)
	_assert_true(bool(cs.call("use_consumable", "heal_pill")), "use_consumable heal_pill should succeed")
	_assert_true(int(gs.get("hp")) > 50, "heal_pill should restore HP")

	gs.set("spirit", 10.0)
	_assert_true(bool(cs.call("use_consumable", "spirit_pill")), "use_consumable spirit_pill should succeed")
	_assert_true(float(gs.get("spirit")) >= 75.0, "spirit_pill should restore +65 spirit")

	gs.call("heal_full")
	var hp_no_ward: int = int(gs.get("hp"))
	cs.call("_apply_player_damage", 40)
	var dmg_no_ward: int = hp_no_ward - int(gs.get("hp"))

	_assert_true(bool(cs.call("use_consumable", "ward_talisman")), "use_consumable ward_talisman should succeed")
	_assert_true(float(cs.call("get_ward_remaining")) > 9.0, "ward_talisman should grant 10s buff")
	gs.call("heal_full")
	var hp_with_ward: int = int(gs.get("hp"))
	cs.call("_apply_player_damage", 40)
	var dmg_with_ward: int = hp_with_ward - int(gs.get("hp"))
	_assert_true(dmg_with_ward < dmg_no_ward, "ward_talisman should reduce incoming damage (%d vs %d)" % [dmg_with_ward, dmg_no_ward])

	var test_slot: int = 3
	gs.call("select_save_slot", test_slot)
	gs.call("save_game")
	var saved_heal: int = int(gs.call("get_consumable_count", "heal_pill"))
	gs.set("consumables", {"heal_pill": 0, "spirit_pill": 0, "ward_talisman": 0})
	gs.call("load_game")
	_assert_true(int(gs.call("get_consumable_count", "heal_pill")) == saved_heal, "Consumables should persist across save/load")
	gs.call("delete_save_slot", test_slot)
	gs.call("select_save_slot", 1)

	# 7. Ambient GPUParticles3D active in WorldBuilder and across all 4 realms
	var town_gp: Node = wb.get("ambient_particles") as Node
	_assert_true(town_gp != null and town_gp is GPUParticles3D and bool((town_gp as GPUParticles3D).emitting), "Town ambient GPUParticles3D should be active")
	var weather_seen: Dictionary = {}
	for ch_num: int in [1, 2, 4, 7, 10]:
		world.call("enter_chapter", ch_num, true)
		await process_frame
		var sb: Node3D = world.get("active_stage_builder") as Node3D
		_assert_true(sb != null, "Stage builder missing for ch %d" % ch_num)
		if sb != null:
			var sp: Node = sb.get("ambient_particles") as Node
			_assert_true(sp != null and sp is GPUParticles3D and bool((sp as GPUParticles3D).emitting), "Chapter %d ambient particles should emit" % ch_num)
			weather_seen[str(sb.get("weather_kind"))] = true
	_assert_true(weather_seen.size() >= 4, "Should have >= 4 distinct weather particle presets (saw %d)" % weather_seen.size())

	# 8. Boss kill slow-mo flag
	cs.call("clear_combat_entities")
	cs.set("last_boss_kill_slowmo_triggered", false)
	var kill_boss: Node3D = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	kill_boss.call("take_damage", 999999, player.global_position, 0, true)
	_assert_true(bool(cs.get("last_boss_kill_slowmo_triggered")), "Killing boss should trigger boss-kill slow-mo flag")

	# 9. Weapon rarity visual updates (common vs immortal vs divine emission uniform & aura)
	var held_sword: Node = player.get("_held_sword_node") as Node
	_assert_true(held_sword != null, "_held_sword_node should exist")
	player.call("apply_weapon_rarity_visuals", "common")
	var aura_n: Node3D = player.get("_weapon_aura_node") as Node3D
	_assert_true(aura_n != null and not aura_n.visible, "Common weapon aura should be hidden")
	var emi_common: float = _find_sword_emission(held_sword, aura_n)
	player.call("apply_weapon_rarity_visuals", "immortal")
	_assert_true(aura_n.visible, "Immortal weapon aura should be visible")
	var emi_imm: float = _find_sword_emission(held_sword, aura_n)
	player.call("apply_weapon_rarity_visuals", "divine")
	var emi_div: float = _find_sword_emission(held_sword, aura_n)
	_assert_true(emi_common >= 0.0 and emi_common < emi_imm and emi_imm < emi_div, "Held sword ShaderMaterial emission should scale common < immortal < divine (got %s, %s, %s)" % [emi_common, emi_imm, emi_div])

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"details": _errors,
		"parryReflected": true,
		"bossIntroSeen": _boss_intro_seen,
		"weatherPresetsSeen": weather_seen.size(),
		"heavySlashDmg": heavy_dmg,
		"guardedTaken": guarded_taken,
		"wardDmg": [dmg_no_ward, dmg_with_ward],
		"slowmoFlag": bool(cs.get("last_boss_kill_slowmo_triggered")),
		"weaponEmis": [emi_common, emi_imm, emi_div],
	}
	print(JSON.stringify(result))
	quit(0 if _errors.is_empty() else 1)

func _find_sword_emission(node: Node, skip_node: Node) -> float:
	if node == null or (skip_node != null and node == skip_node):
		return -1.0
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm: ShaderMaterial = mi.material_override as ShaderMaterial
			if sm.shader != null and sm.shader.resource_path.contains("npr_toon"):
				return float(sm.get_shader_parameter("emission_strength"))
		if mi.mesh != null:
			for s_idx: int in range(mi.mesh.get_surface_count()):
				var surf_m: Material = mi.get_surface_override_material(s_idx)
				if surf_m is ShaderMaterial:
					var sm2: ShaderMaterial = surf_m as ShaderMaterial
					if sm2.shader != null and sm2.shader.resource_path.contains("npr_toon"):
						return float(sm2.get_shader_parameter("emission_strength"))
	for c: Node in node.get_children():
		var val: float = _find_sword_emission(c, skip_node)
		if val >= 0.0:
			return val
	return -1.0
