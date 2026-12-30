extends SceneTree

var _errors: Array[String] = []

func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		printerr("ASSERT FAIL: ", msg)

func _initialize() -> void:
	call_deferred("_run_tests")

func _compute_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var cur_xform: Transform3D = parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	var result: AABB = AABB()
	var has_box: bool = false
	if node is VisualInstance3D:
		var world_box: AABB = cur_xform * (node as VisualInstance3D).get_aabb()
		result = world_box
		has_box = true
	for child: Node in node.get_children():
		var child_box: AABB = _compute_aabb(child, cur_xform)
		if child_box.size.length_squared() > 0.00001:
			if has_box:
				result = result.merge(child_box)
			else:
				result = child_box
				has_box = true
	return result

func _has_toon_shader_mesh(node: Node) -> bool:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_surface_override_material(i)
				if mat is ShaderMaterial:
					var sm: ShaderMaterial = mat as ShaderMaterial
					if sm.shader != null and (sm.shader.resource_path.ends_with("npr_toon_textured.gdshader") or sm.shader.resource_path.ends_with("npr_toon_textured_cull.gdshader")):
						return true
	for child: Node in node.get_children():
		if _has_toon_shader_mesh(child):
			return true
	return false

func _run_tests() -> void:
	await process_frame
	var slots: Node = root.get_node_or_null("AssetSlots")
	_assert_true(slots != null, "AssetSlots autoload missing")
	if slots == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return

	var slots_dict: Dictionary = slots.get("SLOTS") as Dictionary
	_assert_true(slots_dict.size() >= 31, "Expected >= 31 registered slots, got %d" % slots_dict.size())

	var loaded_custom: int = 0
	var slot_checks: Array[Dictionary] = []
	for slot_key: Variant in slots_dict.keys():
		var sid: String = str(slot_key)
		var meta: Dictionary = slots_dict[sid] as Dictionary
		var expected_h: float = float(meta.get("height", 1.8))
		var node: Node3D = slots.call("try_load_slot", sid, expected_h) as Node3D
		_assert_true(node != null, "Slot failed to load custom GLB: " + sid)
		if node == null:
			continue
		var aabb: AABB = _compute_aabb(node, Transform3D.IDENTITY)
		var h: float = aabb.size.y
		var ratio: float = h / maxf(expected_h, 0.01)
		_assert_true(ratio >= 0.85 and ratio <= 1.15, "Slot %s height %.2f outside +-15%% of %.2f" % [sid, h, expected_h])
		var has_toon: bool = _has_toon_shader_mesh(node)
		_assert_true(has_toon, "Slot %s missing npr_toon_textured.gdshader material" % sid)
		loaded_custom += 1
		slot_checks.append({"id": sid, "height": snappedf(h, 0.01), "expected": expected_h, "toon": has_toon})
		node.queue_free()

	# Verify report flags all 31 slots as custom
	var report: Array = slots.call("get_slot_status_report") as Array
	var custom_in_report: int = 0
	for item_v: Variant in report:
		var item: Dictionary = item_v as Dictionary
		if bool(item.get("is_custom", false)):
			custom_in_report += 1
		else:
			_assert_true(false, "Slot report marks non-custom: " + str(item.get("id", "")))

	# Instantiate MainWorld and verify Hero custom GLB + sword + fly_sword + aura_ring
	var packed: PackedScene = load("res://scenes/MainWorld.tscn") as PackedScene
	_assert_true(packed != null, "MainWorld.tscn failed to load")
	if packed != null:
		var world: Node3D = packed.instantiate() as Node3D
		root.add_child(world)
		await physics_frame
		await physics_frame
		var player: Node3D = world.get("player") as Node3D
		_assert_true(player != null, "Player missing")
		if player != null:
			_assert_true(bool(player.get("_is_custom_model")) == true, "Hero did not load custom GLB")
			var rig: Dictionary = player.get("_rig") as Dictionary
			_assert_true(rig.has("body"), "Hero rig missing Body pivot")
			_assert_true(rig.has("fly_sword"), "Hero rig missing fly_sword")
			_assert_true(rig.has("aura_ring"), "Hero rig missing aura_ring")
			var ws: Node = (player.get("_visual_root") as Node).find_child("WeaponSocket", true, false)
			_assert_true(ws != null and ws.get_child_count() > 0, "Hero WeaponSocket missing mounted sword")
		var wb: Node3D = world.get("world_builder") as Node3D
		_assert_true(wb != null, "WorldBuilder missing")
		if wb != null:
			var palace: Node3D = wb.get("town_palace_node") as Node3D
			var gate: Node3D = wb.get("paifang_node") as Node3D
			_assert_true(palace != null and _has_toon_shader_mesh(palace), "Main palace missing custom GLB toon shader")
			_assert_true(gate != null and _has_toon_shader_mesh(gate), "Paifang gate missing custom GLB toon shader")
		world.queue_free()

	var result: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"registeredSlots": slots_dict.size(),
		"customSlotsLoaded": loaded_custom,
		"customInReport": custom_in_report,
		"details": _errors,
	}
	print(JSON.stringify(result, "  "))
	quit(0 if _errors.is_empty() else 1)
