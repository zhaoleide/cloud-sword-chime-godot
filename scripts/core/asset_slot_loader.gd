extends Node

const USER_MODELS_DIR: String = "user://custom_models"

const SLOTS: Dictionary = {
	"player/hero": {"label": "主角模型（VRoid / GLB）", "height": 1.78},
	"player/sword": {"label": "本命飞剑", "height": 1.25},
	"npcs/elder_xuanji": {"label": "玄机长老", "height": 1.82},
	"npcs/master_ouye": {"label": "欧冶大师", "height": 1.84},
	"npcs/alchemist_qinglian": {"label": "青莲丹仙", "height": 1.74},
	"npcs/librarian_zangjing": {"label": "藏经执事", "height": 1.78},
	"npcs/envoy_tianshu": {"label": "天枢接引使", "height": 1.80},
	"enemies/ink_wraith": {"label": "浊墨幽魂", "height": 2.00},
	"enemies/spirit_wolf": {"label": "青影灵狼", "height": 1.40},
	"enemies/thunder_guardian": {"label": "雷纹镇守", "height": 2.50},
	"enemies/boss_primordial_dragon": {"label": "太古青龙影（Boss）", "height": 5.80},
	"architecture/main_palace": {"label": "云深主殿", "height": 11.50},
	"architecture/paifang": {"label": "云深山门牌坊", "height": 7.20},
}

var _loaded_sources: Dictionary = {}

func _ready() -> void:
	for cat: String in ["player", "npcs", "enemies", "architecture"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_MODELS_DIR + "/" + cat))

func get_user_models_display_path() -> String:
	return ProjectSettings.globalize_path(USER_MODELS_DIR)

const SLOT_ALIASES: Dictionary = {
	"npcs/smith_ouye": ["npcs/master_ouye"],
	"npcs/master_ouye": ["npcs/smith_ouye"],
	"npcs/keeper_qingwei": ["npcs/librarian_zangjing"],
	"npcs/librarian_zangjing": ["npcs/keeper_qingwei"],
}

func _get_candidate_ids(slot_id: String) -> Array[String]:
	var candidates: Array[String] = [slot_id]
	if SLOT_ALIASES.has(slot_id):
		for alt: Variant in (SLOT_ALIASES[slot_id] as Array):
			var s: String = str(alt)
			if not candidates.has(s):
				candidates.append(s)
	if slot_id.begins_with("enemies/"):
		var tail: String = slot_id.substr(8)
		if tail.begins_with("boss_"):
			var stripped: String = "enemies/" + tail.substr(5)
			if not candidates.has(stripped):
				candidates.append(stripped)
		else:
			var prefixed: String = "enemies/boss_" + tail
			if not candidates.has(prefixed):
				candidates.append(prefixed)
	return candidates

func try_load_slot(slot_id: String, target_height: float = -1.0) -> Node3D:
	var meta: Dictionary = SLOTS.get(slot_id, {})
	var final_h: float = target_height if target_height > 0.0 else float(meta.get("height", 1.8))
	var candidates: Array[String] = _get_candidate_ids(slot_id)

	# 1. Runtime user override in user://custom_models/<slot>.(glb|gltf|vrm)
	for cid: String in candidates:
		for ext: String in ["glb", "gltf", "vrm"]:
			var user_path: String = "%s/%s.%s" % [USER_MODELS_DIR, cid, ext]
			if FileAccess.file_exists(user_path):
				var node: Node3D = _load_gltf_runtime(user_path)
				if node != null:
					_normalize_model(node, final_h)
					_loaded_sources[slot_id] = "外部热替换: " + user_path
					return node

	# 2. Bundled project resource in res://assets/models/<slot>.(tscn|glb|gltf|vrm)
	for cid: String in candidates:
		for ext: String in ["tscn", "glb", "gltf", "vrm"]:
			var res_path: String = "res://assets/models/%s.%s" % [cid, ext]
			if ResourceLoader.exists(res_path):
				var packed: Resource = ResourceLoader.load(res_path)
				if packed is PackedScene:
					var inst: Node = (packed as PackedScene).instantiate()
					if inst is Node3D:
						var n3: Node3D = inst as Node3D
						_normalize_model(n3, final_h)
						_loaded_sources[slot_id] = "工程内置: " + res_path
						return n3

	_loaded_sources[slot_id] = "内置程序化三渲二模型"
	return null

func _load_gltf_runtime(virtual_path: String) -> Node3D:
	var abs_path: String = ProjectSettings.globalize_path(virtual_path)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(abs_path, state)
	if err != OK:
		push_warning("AssetSlots failed to load %s (err=%d)" % [abs_path, err])
		return null
	var root: Node = doc.generate_scene(state)
	if root is Node3D:
		return root as Node3D
	return null

func _normalize_model(model: Node3D, target_height: float) -> void:
	var aabb: AABB = _compute_combined_aabb(model, Transform3D.IDENTITY)
	if aabb.size.y > 0.001:
		var scale_factor: float = target_height / aabb.size.y
		model.scale = Vector3.ONE * scale_factor
		model.position.y -= aabb.position.y * scale_factor

func _compute_combined_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var cur_xform: Transform3D = parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	var result: AABB = AABB()
	var has_box: bool = false
	if node is VisualInstance3D:
		var local_box: AABB = (node as VisualInstance3D).get_aabb()
		var world_box: AABB = cur_xform * local_box
		result = world_box
		has_box = true
	for child: Node in node.get_children():
		var child_box: AABB = _compute_combined_aabb(child, cur_xform)
		if child_box.size.length_squared() > 0.00001:
			if has_box:
				result = result.merge(child_box)
			else:
				result = child_box
				has_box = true
	return result

func get_slot_status_report() -> Array[Dictionary]:
	var report: Array[Dictionary] = []
	for slot_id: Variant in SLOTS.keys():
		var sid: String = str(slot_id)
		var meta: Dictionary = SLOTS[sid] as Dictionary
		var status: String = str(_loaded_sources.get(sid, "内置程序化三渲二模型"))
		report.append({
			"id": sid,
			"label": str(meta.get("label", sid)),
			"height": float(meta.get("height", 1.8)),
			"status": status,
			"is_custom": status != "内置程序化三渲二模型",
		})
	return report
