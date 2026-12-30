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

	var chapter_data: Script = load("res://scripts/core/chapter_data.gd") as Script
	_assert_true(chapter_data != null, "ChapterData script failed to load")
	if chapter_data == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return

	var stage_configs: Dictionary = chapter_data.get("STAGE_CONFIGS") as Dictionary
	var boss_specs: Dictionary = chapter_data.get("BOSS_SPECS") as Dictionary
	var secret_realms: Array = chapter_data.get("SECRET_REALMS") as Array

	gs.call("reset_progress")
	_assert_true(bool(gs.call("is_chapter_unlocked", 1)) == true, "Chapter 1 should be unlocked")
	_assert_true(bool(gs.call("is_chapter_unlocked", 2)) == false, "Chapter 2 should start locked")
	_assert_true(stage_configs.size() == 12, "Expected 12 STAGE_CONFIGS, got %d" % stage_configs.size())
	_assert_true(boss_specs.size() == 12, "Expected 12 BOSS_SPECS, got %d" % boss_specs.size())
	_assert_true(secret_realms.size() == 5, "Expected 5 SECRET_REALMS, got %d" % secret_realms.size())

	var packed: PackedScene = load("res://scenes/MainWorld.tscn") as PackedScene
	_assert_true(packed != null, "MainWorld.tscn failed to load")
	if packed == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return

	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	await physics_frame
	await physics_frame

	var cs: Node3D = world.get("combat_system") as Node3D
	var player: Node3D = world.get("player") as Node3D
	_assert_true(cs != null and player != null, "Missing player or combat_system")
	if cs == null or player == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		world.queue_free()
		quit(1)
		return

	# 1. Sequential playthrough of all 12 chapters
	var chapters_tested: int = 0
	var boss_names_cleared: Array[String] = []
	for ch_num: int in range(1, 13):
		var ch: Dictionary = gs.call("get_chapter", ch_num) as Dictionary
		var stage_id: String = str(ch.get("stageId", ""))
		var cfg: Dictionary = stage_configs.get(stage_id, {}) as Dictionary
		var entered: bool = bool(world.call("enter_chapter", ch_num))
		_assert_true(entered, "Failed to enter chapter %d (%s)" % [ch_num, stage_id])
		await process_frame

		var sb: Node3D = world.get("active_stage_builder") as Node3D
		_assert_true(sb != null, "Chapter %d active_stage_builder is null" % ch_num)
		if sb == null:
			continue
		var statics: int = _count_nodes_of_type(sb, "StaticBody3D")
		var b_props: Array = sb.get("breakable_props") as Array
		var chests: Array = sb.get("chests") as Array
		var mech_zones: Array = sb.get("mechanic_zones") as Array
		_assert_true(statics >= 1, "Chapter %d missing StaticBody3D collider" % ch_num)
		_assert_true(b_props.size() >= 6, "Chapter %d expected >= 6 breakable props" % ch_num)
		_assert_true(chests.size() >= 3, "Chapter %d expected >= 3 chests" % ch_num)
		_assert_true(mech_zones.size() >= 2, "Chapter %d expected >= 2 mechanic zones" % ch_num)

		# Verify spawned enemies belong to enemy_pool
		var pool: Array = cfg.get("enemy_pool", []) as Array
		var enemies_arr: Array = cs.get("enemies") as Array
		_assert_true(enemies_arr.size() >= 1, "Chapter %d expected initial enemies" % ch_num)
		for en_v: Variant in enemies_arr:
			var en: Node3D = en_v as Node3D
			if en != null and not bool(en.get("is_boss")):
				var e_kind: String = str(en.get("kind"))
				_assert_true(pool.has(e_kind), "Chapter %d enemy %s not in pool" % [ch_num, e_kind])

		# Break 3 props & open 1 chest on Ch.1 and Ch.4
		if ch_num == 1 or ch_num == 4:
			var pb_before: int = int(gs.get("props_broken"))
			var co_before: int = int(gs.get("chests_opened"))
			for pi: int in range(3):
				if bool(sb.call("break_prop", pi)):
					gs.call("record_prop_broken")
			if bool(sb.call("open_chest", 0)):
				gs.call("record_chest_opened", int(ch.get("recLevel", 1)))
			_assert_true(int(gs.get("props_broken")) == pb_before + 3, "Ch.%d props_broken did not increment by 3" % ch_num)
			_assert_true(int(gs.get("chests_opened")) == co_before + 1, "Ch.%d chests_opened did not increment by 1" % ch_num)

		# Summon chapter boss and verify kind & name
		var boss: Node3D = cs.call("summon_boss") as Node3D
		_assert_true(boss != null, "Chapter %d failed to summon boss" % ch_num)
		if boss == null:
			continue
		var expected_kind: String = str(cfg.get("boss_kind", ""))
		var expected_name: String = str(ch.get("bossName", ""))
		_assert_true(str(boss.get("kind")) == expected_kind, "Ch.%d boss kind mismatch: got %s expected %s" % [ch_num, str(boss.get("kind")), expected_kind])
		_assert_true(str(boss.get("display_name")) == expected_name, "Ch.%d boss name mismatch: got %s expected %s" % [ch_num, str(boss.get("display_name")), expected_name])

		# Attack boss with combo, skills 1-3, and treasure skill
		player.global_position = boss.global_position + Vector3(0.0, 0.2, 3.0)
		var fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
		if int(boss.get("hp")) < 2000:
			boss.set("max_hp", 2000)
			boss.set("hp", 2000)
		var origin: Vector3 = player.global_position + Vector3(0.0, 1.0, 0.0)
		var c_dmg: int = int(cs.call("handle_combo_attack", 0, origin, fwd))
		var s1_dmg: int = int(cs.call("handle_skill", 1, origin, fwd))
		var s2_dmg: int = int(cs.call("handle_skill", 2, origin, fwd))
		var s3_dmg: int = int(cs.call("handle_skill", 3, origin, fwd))
		var t_dmg: int = int(cs.call("handle_treasure_skill", origin, fwd))
		_assert_true(c_dmg > 0 and s1_dmg > 0 and s2_dmg > 0 and s3_dmg > 0 and t_dmg > 0, "Ch.%d combat dealt 0 dmg (%d/%d/%d/%d/%d)" % [ch_num, c_dmg, s1_dmg, s2_dmg, s3_dmg, t_dmg])

		# Ensure Phase 2 triggers cleanly before defeat
		if is_instance_valid(boss) and bool(boss.get("alive")):
			if int(boss.get("boss_phase")) == 1:
				boss.call("take_damage", int(int(boss.get("max_hp")) * 0.6), player.global_position)
			_assert_true(int(boss.get("boss_phase")) == 2, "Ch.%d boss failed to enter Phase 2" % ch_num)
			boss.call("take_damage", int(boss.get("hp")) + 99999, player.global_position)
		await process_frame

		_assert_true(bool(gs.call("is_chapter_cleared", stage_id)), "Ch.%d (%s) not marked cleared" % [ch_num, stage_id])
		if ch_num < 12:
			_assert_true(bool(gs.call("is_chapter_unlocked", ch_num + 1)), "Ch.%d did not unlock after Ch.%d clear" % [ch_num + 1, ch_num])
		var first_t: String = str(cfg.get("first_clear_treasure", ""))
		if not first_t.is_empty():
			var ut_dict: Dictionary = gs.get("unlocked_treasures") as Dictionary
			_assert_true(ut_dict.has(first_t), "Ch.%d did not unlock treasure %s" % [ch_num, first_t])
		chapters_tested += 1
		boss_names_cleared.append(expected_name)

	# 2. All 10 Treasures unlocked, usable & upgradeable
	var all_ut: Dictionary = gs.get("unlocked_treasures") as Dictionary
	_assert_true(all_ut.size() == 10, "Expected 10 unlocked treasures after Ch.12, got %d" % all_ut.size())
	var t_keys: Array = (gs.get("treasures") as Dictionary).keys()
	for tk_v: Variant in t_keys:
		var tk: String = str(tk_v)
		_assert_true(bool(gs.call("equip_treasure", tk)), "Failed to equip treasure %s" % tk)
		var td: int = int(cs.call("handle_treasure_skill", player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0)))
		_assert_true(td >= 0, "Treasure skill errored for %s" % tk)
	var up_t: Dictionary = gs.call("upgrade_treasure", "sword_box") as Dictionary
	_assert_true(bool(up_t.get("ok", false)), "Failed to upgrade sword_box star level")

	# 3. Forge enhancement, salvage, arts, difficulties, realm breakthroughs
	var cp_before: int = int(gs.call("get_combat_power"))
	var e1: Dictionary = gs.call("enhance_slot", "weapon") as Dictionary
	var e2: Dictionary = gs.call("enhance_slot", "robe") as Dictionary
	_assert_true(bool(e1.get("ok", false)) and bool(e2.get("ok", false)), "Forge enhance failed")
	_assert_true(int(gs.get("total_enhancements")) >= 2, "Expected total_enhancements >= 2")
	_assert_true(int(gs.call("get_combat_power")) > cp_before, "Combat power did not rise after enhancement")
	var salv: Dictionary = gs.call("salvage_unused_gear") as Dictionary
	_assert_true(typeof(salv) == TYPE_DICTIONARY, "Salvage failed")

	var art_res: Dictionary = gs.call("upgrade_art", "taibai_sword") as Dictionary
	_assert_true(bool(art_res.get("ok", false)), "Failed to upgrade taibai_sword art")
	_assert_true(float(gs.call("get_school_bonus", "sword")) > 0.0, "Sword school bonus should be > 0")

	for did: String in ["story", "normal", "hard", "nightmare", "divine_hell"]:
		var d_out: Dictionary = gs.call("set_difficulty", did) as Dictionary
		_assert_true(str(d_out.get("id", "")) == did, "Difficulty switch failed for %s" % did)

	for _r: int in range(5):
		var bt: Dictionary = gs.call("attempt_breakthrough") as Dictionary
		_assert_true(bool(bt.get("ok", false)), "Breakthrough failed at realm %d" % int(gs.get("realm_index")))
	_assert_true(int(gs.get("realm_index")) >= 5, "Expected realm_index >= 5")

	# 4. All 5 Secret Realms
	for sr_v: Variant in secret_realms:
		var sr: Dictionary = sr_v as Dictionary
		var rid: String = str(sr.get("id", ""))
		var ok_sr: bool = bool(world.call("enter_secret_realm", rid, 2))
		_assert_true(ok_sr, "Failed to enter secret realm %s" % rid)
		_assert_true(world.get("active_stage_builder") != null, "Secret realm %s builder is null" % rid)
		await process_frame
	world.call("enter_secret_realm", "beast_blood_pool", 1)
	world.call("settle_secret_realm")
	_assert_true(int(gs.get("secret_realms_completed")) >= 1, "secret_realms_completed should be >= 1")

	# 5. Claim all 12 Main Quests sequentially
	var claimed_count: int = 0
	for _q: int in range(12):
		var q_ok: bool = bool(gs.call("claim_quest_reward"))
		_assert_true(q_ok, "Failed to claim quest #%d (%s)" % [claimed_count + 1, str((gs.call("get_active_quest_summary") as Dictionary).get("progress", ""))])
		if q_ok:
			claimed_count += 1
	_assert_true(claimed_count == 12, "Expected 12 claimed quests, got %d" % claimed_count)
	_assert_true(bool(gs.get("all_quests_completed")), "all_quests_completed should be true")

	# 6. Town return & 5 canonical NPCs
	world.call("enter_town")
	await process_frame
	var wb: Node3D = world.get("world_builder") as Node3D
	_assert_true(wb != null and wb.is_inside_tree(), "WorldBuilder not re-attached in town")
	var npcs_dict: Dictionary = wb.get("npc_nodes") as Dictionary
	for req_npc: String in ["elder_xuanji", "smith_ouye", "keeper_qingwei", "alchemist_qinglian", "envoy_tianshu"]:
		_assert_true(npcs_dict.has(req_npc), "Missing canonical NPC in town: %s" % req_npc)

	# 7. Save/Load v2 roundtrip
	var tmp_save: String = "user://verify_chapters_save_tmp.json"
	var saved: bool = bool(gs.call("save_game", tmp_save))
	gs.call("reset_progress")
	var loaded: bool = bool(gs.call("load_game", tmp_save))
	_assert_true(saved and loaded, "Save/Load v2 roundtrip failed")
	_assert_true((gs.get("cleared_chapters") as Array).size() == 12, "Loaded cleared_chapters mismatch")
	_assert_true(int(gs.get("unlocked_chapter")) == 12, "Loaded unlocked_chapter mismatch")
	_assert_true((gs.get("unlocked_treasures") as Dictionary).size() == 10, "Loaded unlocked_treasures mismatch")
	_assert_true(bool(gs.get("all_quests_completed")) == true, "Loaded all_quests_completed mismatch")
	_assert_true(int(gs.get("total_enhancements")) >= 2, "Loaded total_enhancements mismatch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"chaptersTested": chapters_tested,
		"bossesCleared": boss_names_cleared,
		"treasuresUnlocked": all_ut.size(),
		"questsClaimed": claimed_count,
		"realmIndex": int(gs.get("realm_index")),
		"secretRealmsCompleted": int(gs.get("secret_realms_completed")),
		"totalEnhancements": int(gs.get("total_enhancements")),
		"details": _errors,
	}
	print(JSON.stringify(result, "  "))
	world.queue_free()
	quit(0 if _errors.is_empty() else 1)

func _count_nodes_of_type(node: Node, type_name: String) -> int:
	var count: int = 1 if node.is_class(type_name) else 0
	for c: Node in node.get_children():
		count += _count_nodes_of_type(c, type_name)
	return count
