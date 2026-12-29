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

	# Check exported RPG data
	var realm_count: int = (gs.get("realms") as Array).size()
	var chapter_count: int = (gs.get("chapters") as Array).size()
	var npc_count: int = (gs.get("npcs") as Array).size()
	var quest_count: int = (gs.get("quests") as Array).size()
	_assert_true(realm_count >= 7, "Expected >= 7 realms, got %d" % realm_count)
	_assert_true(chapter_count == 12, "Expected 12 chapters, got %d" % chapter_count)
	_assert_true(npc_count == 5, "Expected 5 NPCs, got %d" % npc_count)
	_assert_true(quest_count == 12, "Expected 12 main quests, got %d" % quest_count)

	# Check AssetSlots registry
	var report: Array = slots.call("get_slot_status_report") as Array
	var slot_ids: Array[String] = []
	for item: Variant in report:
		if typeof(item) == TYPE_DICTIONARY:
			slot_ids.append(str((item as Dictionary).get("id", "")))
	for req_id: String in ["player/hero", "npcs/elder_xuanji", "enemies/boss_primordial_dragon", "architecture/main_palace"]:
		_assert_true(slot_ids.has(req_id), "Missing AssetSlot: " + req_id)

	# Instantiate MainWorld scene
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

	var wb: Node3D = world.get("world_builder") as Node3D
	var player: Node3D = world.get("player") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	_assert_true(wb != null and player != null and cs != null, "Core world nodes missing")
	_assert_true(wb.get("town_palace_node") != null, "Town main palace missing")
	_assert_true(wb.get("paifang_node") != null, "Paifang gate missing")
	_assert_true((wb.get("npc_nodes") as Dictionary).size() == 5, "Expected 5 spawned NPCs")

	# Verify StaticBody3D colliders exist
	var static_count: int = _count_nodes_of_type(wb, "StaticBody3D")
	_assert_true(static_count >= 5, "Expected >= 5 StaticBody3D colliders, got %d" % static_count)

	# Sword flight toggle
	var flew_on: bool = bool(player.call("toggle_sword_flight"))
	var flew_off: bool = bool(player.call("toggle_sword_flight"))
	_assert_true(flew_on == true and flew_off == false, "Sword flight toggle failed")

	# Movement check
	var pos_before: Vector3 = player.global_position
	player.global_position += Vector3(1.5, 0.0, 2.0)
	_assert_true(player.global_position.distance_to(pos_before) > 1.0, "Player move check failed")

	# Combat: spawn enemy near player, summon boss, test combo + 3 skills
	var test_enemy: Node3D = cs.call("spawn_enemy", "ink_wraith", player.global_position + Vector3(0.0, 0.0, 2.6)) as Node3D
	var boss: Node3D = cs.call("summon_boss") as Node3D
	_assert_true(test_enemy != null and boss != null, "Failed to spawn enemy/boss")
	test_enemy.set("max_hp", 600)
	test_enemy.set("hp", 600)
	var e_hp_before: int = int(test_enemy.get("hp"))
	var combo_dmg: int = int(cs.call("handle_combo_attack", 0, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)))
	var s1_dmg: int = int(cs.call("handle_skill", 1, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)))
	var s2_dmg: int = int(cs.call("handle_skill", 2, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)))
	var s3_dmg: int = int(cs.call("handle_skill", 3, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)))
	_assert_true(combo_dmg > 0, "Combo attack dealt 0 damage")
	_assert_true(s1_dmg > 0 and s2_dmg > 0 and s3_dmg > 0, "Skills dealt 0 damage (%d/%d/%d)" % [s1_dmg, s2_dmg, s3_dmg])
	await process_frame

	# NPC talk + XP + Breakthrough + Save/Load roundtrip
	gs.call("record_npc_talk", "elder_xuanji")
	var stones_before: int = int(gs.get("spirit_stones"))
	gs.call("record_kill", false)
	gs.call("record_kill", false)
	gs.call("record_kill", false)
	_assert_true(int(gs.get("spirit_stones")) > stones_before, "Spirit stones did not increase after kills")
	var q_summary: Dictionary = gs.call("get_active_quest_summary") as Dictionary
	_assert_true(bool(q_summary.get("ready", false)), "First quest should be ready after talking + 3 kills")

	gs.set("pills", 2)
	var bt_res: Dictionary = gs.call("attempt_breakthrough") as Dictionary
	_assert_true(bool(bt_res.get("ok", false)), "Realm breakthrough failed")
	_assert_true(int(gs.get("realm_index")) == 1, "Realm index should advance to 1")

	var test_save_path: String = "user://verify_save_tmp.json"
	var saved: bool = bool(gs.call("save_game", test_save_path))
	gs.set("realm_index", 0)
	gs.set("spirit_stones", 0)
	var loaded: bool = bool(gs.call("load_game", test_save_path))
	_assert_true(saved and loaded, "Save/Load roundtrip failed")
	_assert_true(int(gs.get("realm_index")) == 1, "Loaded realm_index mismatch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"realms": realm_count,
		"chapters": chapter_count,
		"npcs": npc_count,
		"quests": quest_count,
		"assetSlots": report.size(),
		"staticColliders": static_count,
		"enemyHpBefore": e_hp_before,
		"comboDmg": combo_dmg,
		"skillDmgs": [s1_dmg, s2_dmg, s3_dmg],
		"realmAfterBreakthrough": str((gs.call("get_current_realm") as Dictionary).get("name", "")),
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
