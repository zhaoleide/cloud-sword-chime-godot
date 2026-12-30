extends Node

const USER_MODELS_DIR: String = "user://custom_models"
const TOON_TEX_SHADER: Shader = preload("res://shaders/npr_toon_textured.gdshader")
const TOON_TEX_CULL_SHADER: Shader = preload("res://shaders/npr_toon_textured_cull.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/toon_outline.gdshader")

const SLOTS: Dictionary = {
	# Original 13 core slots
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
	# Additional 18 built-in GLB slots (31 total)
	"architecture/side_hall_forge": {"label": "百炼阁配殿", "height": 8.20},
	"architecture/side_hall_library": {"label": "藏经阁配殿", "height": 8.20},
	"enemies/bamboo_mantis": {"label": "翠竹刀螂", "height": 1.80},
	"enemies/sword_puppet": {"label": "断剑尸傀", "height": 2.10},
	"enemies/magma_imp": {"label": "地火魔傀", "height": 1.90},
	"enemies/blood_fiend": {"label": "嗜血怨鬼", "height": 2.00},
	"enemies/frost_wraith": {"label": "寒渊冰灵", "height": 2.00},
	"enemies/boss_bamboo_spirit": {"label": "青竹剑灵（Boss）", "height": 5.20},
	"enemies/boss_sword_colossus": {"label": "万古剑魔（Boss）", "height": 6.00},
	"enemies/boss_flame_dragon": {"label": "焚天魔龙（Boss）", "height": 6.20},
	"enemies/boss_blood_asura": {"label": "血海修罗王（Boss）", "height": 5.80},
	"enemies/boss_abyss_lord": {"label": "执念魔尊（Boss）", "height": 6.00},
	"enemies/boss_frost_serpent": {"label": "玄冥冰蛟（Boss）", "height": 6.20},
	"enemies/boss_lotus_immortal": {"label": "瑶台青莲仙灵（Boss）", "height": 5.60},
	"enemies/boss_celestial_general": {"label": "凌霄金甲神将（Boss）", "height": 6.00},
	"enemies/boss_astral_dragon": {"label": "太虚星辰龙神（Boss）", "height": 6.60},
	"enemies/boss_thunder_deity": {"label": "九天雷罚神君（Boss）", "height": 6.20},
	"enemies/boss_chaos_progenitor": {"label": "鸿蒙太古神尊（Boss）", "height": 6.80},
}

var _loaded_sources: Dictionary = {}
var _outline_cache: Dictionary = {}
var _prototype_cache: Dictionary = {}
var _prototype_sources: Dictionary = {}

func _ready() -> void:
	for cat: String in ["player", "npcs", "enemies", "architecture"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_MODELS_DIR + "/" + cat))

func _exit_tree() -> void:
	for proto: Variant in _prototype_cache.values():
		if proto is Node and is_instance_valid(proto):
			(proto as Node).free()
	_prototype_cache.clear()
	_prototype_sources.clear()

func get_prototype_cache_size() -> int:
	return _prototype_cache.size()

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

func _record_source(slot_id: String, msg: String) -> void:
	_loaded_sources[slot_id] = msg
	if SLOT_ALIASES.has(slot_id):
		for alt: Variant in (SLOT_ALIASES[slot_id] as Array):
			var a: String = str(alt)
			if SLOTS.has(a):
				_loaded_sources[a] = msg
	if slot_id.begins_with("enemies/") and not slot_id.begins_with("enemies/boss_"):
		var pref: String = "enemies/boss_" + slot_id.substr(8)
		if SLOTS.has(pref):
			_loaded_sources[pref] = msg

func try_load_slot(slot_id: String, target_height: float = -1.0) -> Node3D:
	var meta: Dictionary = SLOTS.get(slot_id, {})
	if meta.is_empty() and slot_id.begins_with("enemies/") and not slot_id.begins_with("enemies/boss_"):
		meta = SLOTS.get("enemies/boss_" + slot_id.substr(8), {})
	var final_h: float = target_height if target_height > 0.0 else float(meta.get("height", 1.8))
	var candidates: Array[String] = _get_candidate_ids(slot_id)

	# 1. Runtime user override in user://custom_models/<slot>.(glb|gltf|vrm)
	for cid: String in candidates:
		for ext: String in ["glb", "gltf", "vrm"]:
			var user_path: String = "%s/%s.%s" % [USER_MODELS_DIR, cid, ext]
			if FileAccess.file_exists(user_path):
				var node: Node3D = _load_gltf_runtime(user_path)
				if node != null:
					var wrapped: Node3D = _normalize_model(node, final_h, slot_id)
					_record_source(slot_id, "外部热替换: " + user_path)
					return wrapped

	# 2. Bundled project resource in res://assets/models/<slot>.(tscn|glb|gltf|vrm) (prototype cached)
	var cache_key: String = "%s|%.3f" % [slot_id, final_h]
	if _prototype_cache.has(cache_key) and is_instance_valid(_prototype_cache[cache_key]):
		_record_source(slot_id, str(_prototype_sources.get(cache_key, "")))
		return (_prototype_cache[cache_key] as Node3D).duplicate() as Node3D
	for cid: String in candidates:
		for ext: String in ["tscn", "glb", "gltf", "vrm"]:
			var res_path: String = "res://assets/models/%s.%s" % [cid, ext]
			if ResourceLoader.exists(res_path):
				var packed: Resource = ResourceLoader.load(res_path)
				if packed is PackedScene:
					var inst: Node = (packed as PackedScene).instantiate()
					if inst is Node3D:
						var proto_wrapped: Node3D = _normalize_model(inst as Node3D, final_h, slot_id)
						var src_msg: String = "工程内置: " + res_path
						_prototype_cache[cache_key] = proto_wrapped
						_prototype_sources[cache_key] = src_msg
						_record_source(slot_id, src_msg)
						return proto_wrapped.duplicate() as Node3D

	_record_source(slot_id, "内置程序化三渲二模型")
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

func _get_outline_mat(width: float) -> ShaderMaterial:
	var key: String = "%.4f" % width
	if _outline_cache.has(key):
		return _outline_cache[key] as ShaderMaterial
	var om: ShaderMaterial = ShaderMaterial.new()
	om.shader = OUTLINE_SHADER
	om.set_shader_parameter("outline_color", Color(0.09, 0.12, 0.15, 1.0))
	om.set_shader_parameter("outline_width", width)
	_outline_cache[key] = om
	return om

func _normalize_model(model: Node3D, target_height: float, slot_id: String) -> Node3D:
	var aabb: AABB = _compute_combined_aabb(model, Transform3D.IDENTITY)
	var scale_factor: float = 1.0
	if aabb.size.y > 0.001:
		scale_factor = target_height / aabb.size.y
		model.scale = Vector3.ONE * scale_factor
		model.position.y -= aabb.position.y * scale_factor

	var use_outline: bool = not slot_id.begins_with("architecture/")
	var comp_outline_w: float = clampf(0.011 / maxf(scale_factor, 0.05), 0.002, 0.08)
	_apply_npr_toon_materials(model, use_outline, comp_outline_w)

	var wrapper: Node3D = Node3D.new()
	wrapper.name = "SlotModelRoot"
	wrapper.add_child(model)
	return wrapper

func _apply_npr_toon_materials(node: Node, use_outline: bool, outline_w: float) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var surf_cnt: int = mi.mesh.get_surface_count()
			for s_idx: int in range(surf_cnt):
				var cur_mat: Material = mi.get_surface_override_material(s_idx)
				if cur_mat == null:
					cur_mat = mi.mesh.surface_get_material(s_idx)
				if cur_mat is StandardMaterial3D:
					var converted: ShaderMaterial = _convert_std_to_toon(cur_mat as StandardMaterial3D, use_outline, outline_w)
					mi.set_surface_override_material(s_idx, converted)
	for child: Node in node.get_children():
		_apply_npr_toon_materials(child, use_outline, outline_w)

func _convert_std_to_toon(std: StandardMaterial3D, use_outline: bool, outline_w: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = TOON_TEX_SHADER if std.cull_mode == BaseMaterial3D.CULL_DISABLED else TOON_TEX_CULL_SHADER
	mat.set_shader_parameter("albedo_color", std.albedo_color)
	var has_alb_tex: bool = std.albedo_texture != null
	mat.set_shader_parameter("has_albedo_texture", has_alb_tex)
	if has_alb_tex:
		mat.set_shader_parameter("albedo_texture", std.albedo_texture)

	var has_emi: bool = std.emission_enabled and (std.emission_energy_multiplier > 0.001)
	mat.set_shader_parameter("emission_color", std.emission if has_emi else Color.BLACK)
	var has_emi_tex: bool = has_emi and std.emission_texture != null
	mat.set_shader_parameter("has_emission_texture", has_emi_tex)
	if has_emi_tex:
		mat.set_shader_parameter("emission_texture", std.emission_texture)
	mat.set_shader_parameter("emission_strength", std.emission_energy_multiplier if has_emi else 0.0)

	mat.set_shader_parameter("metallic_val", std.metallic)
	mat.set_shader_parameter("roughness_val", std.roughness)
	mat.set_shader_parameter("specular_strength", 0.30 if std.metallic > 0.25 else 0.20)
	mat.set_shader_parameter("rim_strength", 0.24 if use_outline else 0.14)
	if use_outline and not has_emi:
		mat.next_pass = _get_outline_mat(outline_w)
	elif use_outline and std.emission_energy_multiplier < 1.0:
		mat.next_pass = _get_outline_mat(outline_w)
	return mat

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
