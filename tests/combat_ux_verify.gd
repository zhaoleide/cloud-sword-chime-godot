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
	var xa: Node = root.get_node_or_null("XianxiaAudio")
	_assert_true(gs != null, "GameState autoload missing")
	_assert_true(xa != null, "XianxiaAudio autoload missing")
	if gs == null or xa == null:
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
	var cam: Node3D = world.get("orbit_camera") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	var hud: CanvasLayer = world.get("hud") as CanvasLayer
	_assert_true(player != null and cam != null and cs != null and hud != null, "Core world nodes missing")

	# 1. Verify all 4 distinct boss attack patterns
	cs.call("configure_for_town")
	await process_frame
	var boss: Node3D = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	_assert_true(boss != null, "Boss failed to summon")
	boss.global_position = Vector3(0.0, 0.0, 76.0)
	player.global_position = Vector3(25.0, 0.15, 76.0)

	# 1a. sky_pillars (3 staggered circles in phase 1)
	cs.set("_telegraphs", [])
	cs.call("_spawn_boss_telegraph", boss, "sky_pillars", Vector3(0.0, 0.0, 62.0), 5.0, 20, Color("#ff6644"))
	var tgs_sky: Array = cs.get("_telegraphs") as Array
	_assert_true(tgs_sky.size() == 3, "sky_pillars phase 1 should spawn 3 telegraphs, got %d" % tgs_sky.size())

	# 1b. nova_ring (dual ring telegraph + 8 radial projectiles on detonation)
	cs.call("clear_combat_entities")
	boss = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	boss.global_position = Vector3(0.0, 0.0, 76.0)
	player.global_position = Vector3(30.0, 0.15, 76.0)
	cs.call("_spawn_boss_telegraph", boss, "nova_ring", boss.global_position, 7.5, 20, Color("#ff5533"))
	var tgs_nova: Array = cs.get("_telegraphs") as Array
	_assert_true(tgs_nova.size() == 1, "nova_ring should spawn 1 composite telegraph")
	cs.call("_process", 0.95)
	var projs_nova: Array = cs.get("_boss_projectiles") as Array
	_assert_true(projs_nova.size() == 8, "nova_ring phase 1 detonation should spawn 8 projectiles, got %d" % projs_nova.size())

	# 1c. line_barrage (lane telegraph + 3 fan projectiles on detonation)
	cs.call("clear_combat_entities")
	boss = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	boss.global_position = Vector3(0.0, 0.0, 76.0)
	player.global_position = Vector3(30.0, 0.15, 76.0)
	cs.call("_spawn_boss_telegraph", boss, "line_barrage", Vector3(0.0, 0.0, 62.0), 3.0, 22, Color("#66ccff"))
	cs.call("_process", 0.75)
	var projs_line: Array = cs.get("_boss_projectiles") as Array
	_assert_true(projs_line.size() == 3, "line_barrage phase 1 detonation should spawn 3 fan projectiles, got %d" % projs_line.size())

	# 1d. charge_cleave (boss dashes forward toward target)
	cs.call("clear_combat_entities")
	boss = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	boss.global_position = Vector3(0.0, 0.0, 76.0)
	player.global_position = Vector3(0.0, 0.15, 62.0)
	var z_before: float = boss.position.z
	cs.call("_spawn_boss_telegraph", boss, "charge_cleave", Vector3(0.0, 0.0, 62.0), 5.0, 25, Color("#ffaa33"))
	boss.call("tick_ai", 0.20, player.global_position, false)
	_assert_true(boss.position.z < z_before - 2.0, "charge_cleave should dash boss toward player (before=%.2f after=%.2f)" % [z_before, boss.position.z])

	# 2. Boss poise break + +35% stagger damage + poise recovery
	cs.call("clear_combat_entities")
	boss = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	boss.global_position = Vector3(0.0, 0.0, 76.0)
	var m_poise: int = int(boss.get("max_poise"))
	_assert_true(m_poise >= 120, "Boss max_poise should be >= 120, got %d" % m_poise)
	var normal_dmg: int = int(boss.call("take_damage", 100, Vector3(0.0, 0.0, 62.0), 0))
	_assert_true(normal_dmg == 100, "Unstaggered damage should be 100, got %d" % normal_dmg)
	boss.call("take_damage", 10, Vector3(0.0, 0.0, 62.0), m_poise + 20)
	_assert_true(bool(boss.call("is_staggered")) == true, "Boss should be staggered after poise hits 0")
	var stag_dmg: int = int(boss.call("take_damage", 100, Vector3(0.0, 0.0, 62.0), 0))
	_assert_true(stag_dmg == 135, "Staggered boss should take +35%% damage (135), got %d" % stag_dmg)
	boss.call("tick_ai", 3.6, Vector3(0.0, 0.0, 62.0), false)
	_assert_true(bool(boss.call("is_staggered")) == false and int(boss.get("poise")) == m_poise, "Boss should recover poise after stagger duration")

	# 3. Dodge i-frames + Perfect Dodge on boss projectile (+18 spirit, 0 HP loss)
	gs.call("heal_full")
	var max_hp_v: int = int(gs.get("max_hp"))
	var max_sp_v: float = float(gs.get("max_spirit"))
	gs.set("spirit", maxf(0.0, max_sp_v - 40.0))
	var sp_before: float = float(gs.get("spirit"))
	player.global_position = Vector3(0.0, 0.15, 62.0)
	player.call("reset_dodge_cd")
	var dodged_ok: bool = bool(player.call("trigger_dodge", Vector3(1.0, 0.0, 0.0)))
	_assert_true(dodged_ok and bool(player.call("is_dodge_invuln")), "trigger_dodge should grant i-frames")
	cs.call("_spawn_boss_projectile", Vector3(0.0, 0.0, 62.5), Vector3(0.0, 0.0, -1.0), 10.0, 40, Color("#ff4433"), 2.0)
	cs.call("_process", 0.05)
	_assert_true(int(gs.get("hp")) == max_hp_v, "Perfect dodge should take 0 HP damage")
	_assert_true(float(gs.get("spirit")) >= sp_before + 17.5, "Perfect dodge should grant +18 spirit (before=%.1f after=%.1f)" % [sp_before, float(gs.get("spirit"))])

	# 4. Target Lock-On & Combo Counter
	cs.call("clear_combat_entities")
	boss = cs.call("summon_boss", "boss_primordial_dragon") as Node3D
	boss.global_position = Vector3(0.0, 0.0, 72.0)
	player.global_position = Vector3(0.0, 0.15, 62.0)
	var locked: Node3D = cs.call("toggle_lock_on") as Node3D
	_assert_true(locked == boss, "toggle_lock_on should prioritize active boss")
	_assert_true(player.get("lock_target") == boss and cam.get("lock_target") == boss, "Lock target should sync to player and camera")
	cs.call("handle_combo_attack", 0, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
	cs.call("handle_combo_attack", 1, player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
	# Check combo hit on boss near range
	cs.call("handle_skill", 3, boss.global_position, Vector3(0.0, 0.0, 1.0))
	_assert_true(int(cs.get("hit_combo")) >= 1, "hit_combo should increment on landing hits")
	cs.call("toggle_lock_on")
	_assert_true(cs.get("locked_enemy") == null and player.get("lock_target") == null, "Second toggle_lock_on should clear lock target")

	# 5. Equipment Bag manual equip, lock protection during salvage, & save/load settings + backfill
	var inv: Array = gs.get("inventory") as Array
	inv.clear()
	var item_a: Dictionary = gs.call("roll_scaled_equipment", 10) as Dictionary
	var item_b: Dictionary = gs.call("roll_scaled_equipment", 25) as Dictionary
	item_a["name"] = "测试锁灵剑"
	item_a["slot"] = "weapon"
	item_b["name"] = "测试散修剑"
	item_b["slot"] = "weapon"
	var uid_a: String = str(item_a.get("uid", ""))
	var uid_b: String = str(item_b.get("uid", ""))
	_assert_true(not uid_a.is_empty() and not uid_b.is_empty() and uid_a != uid_b, "Rolled items must have unique uids")
	inv.append(item_a)
	inv.append(item_b)
	_assert_true(bool(gs.call("toggle_item_lock", uid_a)) == true, "toggle_item_lock should lock item_a")
	gs.call("salvage_unused_gear")
	var inv_after_salvage: Array = gs.get("inventory") as Array
	_assert_true(inv_after_salvage.size() == 1 and str(inv_after_salvage[0].get("uid", "")) == uid_a, "salvage_unused_gear must keep locked item and remove unlocked item")
	_assert_true(bool(gs.call("equip_item_by_uid", uid_a)) == true, "equip_item_by_uid should equip item_a")
	var eq_map: Dictionary = gs.get("equipped") as Dictionary
	_assert_true(str((eq_map["weapon"] as Dictionary).get("uid", "")) == uid_a, "Equipped weapon uid should match item_a")

	# Save/load settings & legacy backfill
	var tmp_save: String = "/tmp/csc_combat_ux_test_save.json"
	gs.set("bgm_muted", true)
	gs.set("sfx_muted", true)
	gs.set("camera_sensitivity", 1.45)
	_assert_true(bool(gs.call("save_game", tmp_save)), "save_game should succeed")
	gs.set("bgm_muted", false)
	gs.set("sfx_muted", false)
	gs.set("camera_sensitivity", 1.0)
	_assert_true(bool(gs.call("load_game", tmp_save)), "load_game should succeed")
	_assert_true(bool(gs.get("bgm_muted")) == true and bool(gs.get("sfx_muted")) == true, "load_game should restore mute flags")
	_assert_true(absf(float(gs.get("camera_sensitivity")) - 1.45) < 0.01, "load_game should restore camera_sensitivity")
	# Legacy save missing uid/locked
	var legacy_save: String = "/tmp/csc_legacy_test_save.json"
	var legacy_dict: Dictionary = gs.call("get_save_dict") as Dictionary
	legacy_dict["inventory"] = [{"name": "古旧青锋", "slot": "weapon", "rarity": "common", "atk": 12, "hp": 0, "def": 0}]
	legacy_dict["equipped"] = {"weapon": {"name": "旧剑", "slot": "weapon", "rarity": "common", "atk": 8, "hp": 0, "def": 0}}
	var lf: FileAccess = FileAccess.open(legacy_save, FileAccess.WRITE)
	lf.store_string(JSON.stringify(legacy_dict))
	lf.close()
	_assert_true(bool(gs.call("load_game", legacy_save)), "legacy load_game should succeed")
	var backfilled_inv: Array = gs.get("inventory") as Array
	_assert_true(not str((backfilled_inv[0] as Dictionary).get("uid", "")).is_empty(), "Legacy inventory item should receive backfilled uid")
	_assert_true((backfilled_inv[0] as Dictionary).has("locked"), "Legacy inventory item should receive backfilled locked flag")
	DirAccess.remove_absolute(tmp_save)
	DirAccess.remove_absolute(legacy_save)

	# 6. XianxiaAudio mood & mute APIs (headless-safe)
	for mood: String in ["town", "mortal", "demon", "immortal", "divine", "boss"]:
		xa.call("set_bgm_mood", mood)
		_assert_true(str(xa.call("get_current_mood")) == mood, "XianxiaAudio mood should update to %s" % mood)
	xa.call("set_bgm_muted", false)
	xa.call("set_sfx_muted", false)
	_assert_true(bool(xa.call("toggle_mute")) == true, "toggle_mute should mute when unmuted")
	_assert_true(bool(xa.call("is_bgm_muted")) and bool(xa.call("is_sfx_muted")), "Both BGM and SFX should be muted")
	_assert_true(bool(xa.call("toggle_mute")) == false, "toggle_mute should unmute when both muted")

	# 7. Title overlay & Settings modal open/close & input block
	hud.call("show_title_overlay")
	_assert_true(bool(hud.call("is_title_open")) and bool(hud.call("is_modal_open")), "Title overlay should mark modal open")
	_assert_true(bool(player.get("input_blocked")) == true, "Player input should be blocked while title overlay open")
	hud.call("hide_title_overlay")
	_assert_true(not bool(hud.call("is_title_open")) and not bool(hud.call("is_modal_open")), "Hiding title overlay should unblock modal state")
	hud.call("toggle_settings_modal")
	_assert_true(bool(hud.call("is_settings_open")) and bool(hud.call("is_modal_open")), "Settings modal should open and mark modal open")
	_assert_true(bool(player.get("input_blocked")) == true, "Player input should be blocked while settings modal open")
	hud.call("close_settings_modal")
	_assert_true(not bool(hud.call("is_settings_open")) and bool(player.get("input_blocked")) == false, "Closing settings modal should unblock input")

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"boss_poise_tested": m_poise,
		"stagger_dmg": stag_dmg,
		"hit_combo": int(cs.get("hit_combo")),
		"details": _errors,
	}
	print(JSON.stringify(result))
	world.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
