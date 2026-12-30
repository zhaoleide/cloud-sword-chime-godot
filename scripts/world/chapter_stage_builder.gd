class_name ChapterStageBuilder
extends Node3D

const WATER_SHADER: Shader = preload("res://shaders/xianxia_water.gdshader")

var stage_id: String = "terrace"
var stage_cfg: Dictionary = {}
var spawn_pos: Vector3 = Vector3(0.0, 0.15, 34.0)
var boss_altar_pos: Vector3 = Vector3(0.0, 0.0, -44.0)
var return_portal_pos: Vector3 = Vector3(0.0, 0.0, 42.0)

var breakable_props: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var mechanic_zones: Array[Dictionary] = []
var radar_landmarks: Array[Dictionary] = []

var _spin_nodes: Array[Node3D] = []
var _boss_bell_label: Label3D = null
var _time: float = 0.0
var ambient_particles: GPUParticles3D = null
var weather_kind: String = "mortal_motes"

func _resolve_weather_kind(scenery_key: String, world_id: String) -> String:
	match scenery_key:
		"bamboo":
			return "bamboo_leaves"
		"frost":
			return "immortal_snow"
		"lotus_pavilion", "jade_palace":
			return "immortal_petals"
	if world_id == "demon":
		return "demon_embers"
	if world_id == "divine":
		return "divine_stars"
	return "mortal_motes"

func set_boss_active(active: bool) -> void:
	if _boss_bell_label != null and is_instance_valid(_boss_bell_label):
		_boss_bell_label.visible = not active

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_spin_nodes.size()):
		var n: Node3D = _spin_nodes[i]
		if is_instance_valid(n):
			n.rotation.y += delta * (0.45 if i % 2 == 0 else -0.38)

func build_stage(target_stage_id: String, title_override: String = "") -> void:
	stage_id = target_stage_id
	stage_cfg = ChapterData.get_stage_config(stage_id)
	breakable_props.clear()
	chests.clear()
	mechanic_zones.clear()
	radar_landmarks.clear()
	_spin_nodes.clear()

	var ground_col: Color = Color(str(stage_cfg.get("tint_ground", "#C9C4B4")))
	var sec_col: Color = Color(str(stage_cfg.get("tint_secondary", "#8DA198")))
	var accent_col: Color = Color(str(stage_cfg.get("tint_accent", "#2B7A78")))
	var rim_style: int = int(stage_cfg.get("rim_style", 0))
	var scenery_key: String = str(stage_cfg.get("scenery_key", "pine"))
	var world_id: String = str(stage_cfg.get("world", "mortal"))

	_build_sea_plane(stage_cfg)
	_build_arena_deck(ground_col, sec_col, accent_col, rim_style)
	_build_biome_scenery(scenery_key, sec_col, accent_col, world_id)
	_build_landmarks(accent_col, title_override)
	_build_interactive_props(accent_col)
	_build_mechanic_zones(accent_col)
	_refresh_radar_landmarks()
	weather_kind = _resolve_weather_kind(scenery_key, world_id)
	ambient_particles = NprRigFactory.build_ambient_weather_particles(weather_kind, Vector3(68.0, 18.0, 68.0))
	ambient_particles.position = Vector3(0.0, 9.0, 0.0)
	add_child(ambient_particles)

func _build_sea_plane(cfg: Dictionary) -> void:
	var sea_mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(520.0, 520.0)
	plane.subdivide_width = 36
	plane.subdivide_depth = 36
	sea_mi.mesh = plane
	sea_mi.position = Vector3(0.0, -1.65, 0.0)
	var w_mat: ShaderMaterial = ShaderMaterial.new()
	w_mat.shader = WATER_SHADER
	w_mat.set_shader_parameter("shallow_color", Color(str(cfg.get("water_shallow", "#1A7078"))))
	w_mat.set_shader_parameter("deep_color", Color(str(cfg.get("water_deep", "#0A2A40"))))
	w_mat.set_shader_parameter("foam_color", Color(str(cfg.get("tint_cloud", "#D8ECEC"))))
	w_mat.set_shader_parameter("shore_edge_x", 56.0)
	sea_mi.material_override = w_mat
	sea_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea_mi)

func _build_arena_deck(ground_col: Color, sec_col: Color, accent_col: Color, rim_style: int) -> void:
	var ground_mat: ShaderMaterial = NprRigFactory.make_toon_mat(ground_col, 1, 0.85, false, sec_col.lightened(0.25), 0.14, Color.BLACK, 0.0, 0.0, 0.88)
	var trim_mat: ShaderMaterial = NprRigFactory.make_toon_mat(accent_col, 0, 1.0, true, accent_col.lightened(0.35), 0.45, accent_col, 0.25)
	var path_mat: ShaderMaterial = NprRigFactory.make_toon_mat(sec_col.darkened(0.10), 1, 0.72, false, sec_col.lightened(0.3), 0.16)

	# Main arena solid deck matching rim_style silhouette
	match rim_style:
		2:
			# Octagonal palace deck
			NprRigFactory.add_cyl(self, 58.0, 62.0, 2.2, Vector3(0.0, -1.1, 0.0), ground_mat, 8)
			NprRigFactory.add_collider_box(self, Vector3(114.0, 2.2, 114.0), Vector3(0.0, -1.1, 0.0))
		3:
			# 4-wing star mandala cross deck
			NprRigFactory.add_cyl(self, 50.0, 54.0, 2.2, Vector3(0.0, -1.1, 0.0), ground_mat, 12)
			NprRigFactory.add_box(self, Vector3(122.0, 2.2, 34.0), Vector3(0.0, -1.1, 0.0), ground_mat)
			NprRigFactory.add_box(self, Vector3(34.0, 2.2, 122.0), Vector3(0.0, -1.1, 0.0), ground_mat)
			NprRigFactory.add_collider_box(self, Vector3(122.0, 2.2, 122.0), Vector3(0.0, -1.1, 0.0))
		1:
			# Rift continent deck with flanking ridges
			NprRigFactory.add_box(self, Vector3(106.0, 2.2, 110.0), Vector3(0.0, -1.1, 0.0), ground_mat)
			NprRigFactory.add_box(self, Vector3(124.0, 2.0, 48.0), Vector3(0.0, -1.2, -16.0), ground_mat)
			NprRigFactory.add_collider_box(self, Vector3(120.0, 2.2, 112.0), Vector3(0.0, -1.1, 0.0))
		_:
			# Classic round / broad courtyard
			NprRigFactory.add_cyl(self, 56.0, 60.0, 2.2, Vector3(0.0, -1.1, 0.0), ground_mat, 24)
			NprRigFactory.add_collider_box(self, Vector3(114.0, 2.2, 114.0), Vector3(0.0, -1.1, 0.0))

	# Central processional path from spawn (+Z) to boss altar (-Z)
	NprRigFactory.add_box(self, Vector3(11.0, 0.14, 92.0), Vector3(0.0, 0.02, -2.0), path_mat)
	# Flank side paths for chests & mechanics
	NprRigFactory.add_box(self, Vector3(68.0, 0.12, 8.5), Vector3(0.0, 0.02, 0.0), path_mat)

	# Glowing accent rim rails on left/right edges
	for sx: float in [-1.0, 1.0]:
		NprRigFactory.add_box(self, Vector3(0.65, 0.24, 92.0), Vector3(sx * 5.8, 0.12, -2.0), trim_mat)
		# Elevated flank scenic pads
		var plat_pos: Vector3 = Vector3(sx * 32.0, 0.0, -6.0)
		NprRigFactory.add_box(self, Vector3(14.0, 0.36, 14.0), Vector3(plat_pos.x, 0.18, plat_pos.z), path_mat)
		NprRigFactory.add_box(self, Vector3(14.4, 0.12, 14.4), Vector3(plat_pos.x, 0.38, plat_pos.z), trim_mat)

	# Glowing ring around central plaza
	var center_ring: MeshInstance3D = MeshInstance3D.new()
	center_ring.mesh = NprRigFactory.get_torus_mesh(9.2, 9.8, 32, 12)
	center_ring.position = Vector3(0.0, 0.14, 0.0)
	center_ring.material_override = NprRigFactory.make_toon_mat(accent_col, 0, 1.0, false, accent_col.lightened(0.4), 1.0, accent_col, 1.2)
	center_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(center_ring)
	_spin_nodes.append(center_ring)

func _build_biome_scenery(scenery_key: String, sec_col: Color, accent_col: Color, world_id: String) -> void:
	# 12 perimeter themed props encircling arena
	for i: int in range(12):
		var ang: float = float(i) * TAU / 12.0 + 0.18
		var r: float = 44.0 + float(i % 2) * 5.5
		var pos: Vector3 = Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		# Keep spawn & boss altar sightlines clear
		if absf(pos.x) < 12.0 and (pos.z > 28.0 or pos.z < -28.0):
			pos.x = 22.0 if pos.x >= 0.0 else -22.0
		var prop: Node3D = null
		match scenery_key:
			"bamboo":
				prop = NprRigFactory.build_bamboo_cluster(1.0 + float(i % 3) * 0.22)
			"swords":
				prop = NprRigFactory.build_giant_sword_monument(0.85 + float(i % 3) * 0.18, accent_col)
			"lava_spire":
				prop = NprRigFactory.build_lava_spire(10.0 + float(i % 3) * 3.5, 2.8)
			"bone_banner":
				prop = NprRigFactory.build_bone_arch(8.5, 6.2)
				prop.rotation_degrees = Vector3(0.0, rad_to_deg(-ang) + 90.0, 0.0)
			"demon_monolith":
				prop = NprRigFactory.build_demon_monolith(9.0 + float(i % 3) * 2.8)
			"frost":
				prop = NprRigFactory.build_frost_crystal(8.0 + float(i % 3) * 2.6, 2.2)
			"lotus_pavilion":
				prop = NprRigFactory.build_giant_lotus(1.4 + float(i % 2) * 0.35, Color("#f49cb8"))
			"jade_palace":
				prop = NprRigFactory.build_celestial_pillar(11.0, accent_col)
			"star_pillar":
				prop = NprRigFactory.build_celestial_pillar(13.0, Color("#ecc45e"))
			"thunder_halberd":
				prop = NprRigFactory.build_demon_monolith(11.5)
			"chaos_sword":
				prop = NprRigFactory.build_giant_sword_monument(1.05, Color("#f0c850"))
			_:
				prop = NprRigFactory.build_pine_tree(1.1 + float(i % 3) * 0.25)
		prop.position = pos
		add_child(prop)

	# Signature central/backdrop landmark behind boss altar
	var back_landmark: Node3D = null
	match scenery_key:
		"pine":
			back_landmark = NprRigFactory.build_octagonal_pavilion()
		"bamboo":
			back_landmark = NprRigFactory.build_paifang_gate("听雨竹海")
		"swords":
			back_landmark = NprRigFactory.build_giant_sword_monument(1.85, Color("#ff7b3b"))
		"lava_spire":
			back_landmark = NprRigFactory.build_lava_spire(20.0, 5.5)
		"bone_banner":
			back_landmark = NprRigFactory.build_bone_arch(18.0, 11.0)
		"demon_monolith":
			back_landmark = NprRigFactory.build_demon_monolith(18.0)
		"frost":
			back_landmark = NprRigFactory.build_frost_crystal(17.0, 4.8)
		"lotus_pavilion":
			back_landmark = NprRigFactory.build_palace_structure(14.0, 8.0, 4.6, Color("#2c9688"), Color("#eef5f2"), Color("#c99e44"), "瑶池仙境", false)
		"jade_palace":
			back_landmark = NprRigFactory.build_palace_structure(18.0, 9.5, 5.6, Color("#c8725a"), Color("#f2ebe0"), Color("#d9a93c"), "流霞仙阙", true)
		"star_pillar":
			back_landmark = NprRigFactory.build_celestial_pillar(19.0, Color("#ecc45e"))
		"thunder_halberd":
			back_landmark = NprRigFactory.build_palace_structure(16.0, 8.5, 5.2, Color("#563e91"), Color("#d8cff0"), Color("#d4a948"), "雷罚神庭", true)
		"chaos_sword":
			back_landmark = NprRigFactory.build_giant_sword_monument(2.1, Color("#f2c850"))
	if back_landmark != null:
		back_landmark.position = Vector3(0.0, 0.0, -60.0)
		add_child(back_landmark)

	# Horizon distant karst peaks tinted to chapter palette
	var peak_tint: Color = sec_col.darkened(0.15) if world_id != "mortal" else Color("#4d7572")
	for k: int in range(8):
		var a: float = float(k) * TAU / 8.0 + 0.35
		var dist: float = 112.0 + float(k % 2) * 26.0
		var pk: Node3D = NprRigFactory.build_karst_peak(64.0 + float(k % 3) * 18.0, 22.0 + float(k % 2) * 6.0, peak_tint)
		pk.position = Vector3(cos(a) * dist, 0.0, sin(a) * dist)
		add_child(pk)

	# Chapter-colored sky clouds
	var cloud_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color(str(stage_cfg.get("tint_cloud", "#F0F4F0"))), 0, 1.0, false, Color.WHITE, 0.45)
	for c: int in range(6):
		var ca: float = float(c) * TAU / 6.0
		var c_mi: MeshInstance3D = NprRigFactory.add_sphere(self, 9.0, Vector3(cos(ca) * 96.0, 44.0 + float(c % 2) * 8.0, sin(ca) * 96.0), cloud_mat, Vector3(2.3, 0.42, 1.25))
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_landmarks(accent_col: Color, title_override: String) -> void:
	var boss_name: String = str(stage_cfg.get("boss_name", "守关首领"))
	var altar: Node3D = NprRigFactory.build_boss_bell_altar(boss_name, accent_col)
	altar.position = boss_altar_pos
	add_child(altar)
	_boss_bell_label = altar.get_node_or_null("BellLabel") as Label3D
	var b_ring: MeshInstance3D = MeshInstance3D.new()
	b_ring.mesh = NprRigFactory.get_torus_mesh(8.4, 9.0, 32, 12)
	b_ring.position = Vector3(boss_altar_pos.x, 0.16, boss_altar_pos.z)
	b_ring.material_override = NprRigFactory.make_toon_mat(accent_col, 0, 1.0, false, accent_col.lightened(0.4), 1.0, accent_col, 1.45)
	b_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b_ring)
	_spin_nodes.append(b_ring)

	var portal_lbl: String = "归镇阵 · 返回云深仙镇 [F]" if title_override.is_empty() else "归山阵 · 结算%s [F]" % title_override
	var portal: Node3D = NprRigFactory.build_return_portal(portal_lbl, Color("#5ef2e1"))
	portal.position = return_portal_pos
	add_child(portal)

func _build_interactive_props(accent_col: Color) -> void:
	# 6 Breakable jars along paths
	var jar_spots: Array[Vector3] = [
		Vector3(-9.0, 0.0, 24.0), Vector3(9.0, 0.0, 24.0),
		Vector3(-12.5, 0.0, 6.0), Vector3(12.5, 0.0, 6.0),
		Vector3(-11.0, 0.0, -18.0), Vector3(11.0, 0.0, -18.0),
	]
	for i: int in range(jar_spots.size()):
		var jar: Node3D = NprRigFactory.build_breakable_jar(accent_col)
		jar.position = jar_spots[i]
		add_child(jar)
		breakable_props.append({
			"id": "%s_jar_%d" % [stage_id, i],
			"node": jar,
			"pos": jar_spots[i],
			"broken": false,
		})

	# 3 Ancient Treasure Chests on flank platforms
	var chest_spots: Array[Vector3] = [
		Vector3(-32.0, 0.36, -6.0),
		Vector3(32.0, 0.36, -6.0),
		Vector3(-24.0, 0.0, -32.0),
	]
	for j: int in range(chest_spots.size()):
		var chest: Node3D = NprRigFactory.build_treasure_chest(Color("#f0c44d"))
		chest.position = chest_spots[j]
		add_child(chest)
		chests.append({
			"id": "%s_chest_%d" % [stage_id, j],
			"node": chest,
			"pos": chest_spots[j],
			"opened": false,
		})

func _build_mechanic_zones(accent_col: Color) -> void:
	var mech_id: String = str(stage_cfg.get("mechanic_id", "taiji_spring"))
	var mech_name: String = str(stage_cfg.get("mechanic_name", "聚灵阵"))
	var zone_spots: Array[Vector3] = [
		Vector3(0.0, 0.0, 12.0),
		Vector3(-20.0, 0.0, -12.0),
		Vector3(20.0, 0.0, -12.0),
	]
	for i: int in range(zone_spots.size()):
		var shrine: Node3D = NprRigFactory.build_mechanic_shrine(mech_name, accent_col)
		shrine.position = zone_spots[i]
		add_child(shrine)
		mechanic_zones.append({
			"id": "%s_mech_%d" % [stage_id, i],
			"mechanic_id": mech_id,
			"name": mech_name,
			"node": shrine,
			"pos": zone_spots[i],
			"radius": 4.2,
			"cooldown": 0.0,
			"accent": accent_col,
		})

func _refresh_radar_landmarks() -> void:
	radar_landmarks.clear()
	radar_landmarks.append({"pos": Vector2(boss_altar_pos.x, boss_altar_pos.z), "color": Color("#ff5b47"), "label": "首领"})
	radar_landmarks.append({"pos": Vector2(return_portal_pos.x, return_portal_pos.z), "color": Color("#5ef2e1"), "label": "归镇"})
	for c: Dictionary in chests:
		if not bool(c.get("opened", false)):
			var cp: Vector3 = c["pos"] as Vector3
			radar_landmarks.append({"pos": Vector2(cp.x, cp.z), "color": Color("#ffd859"), "label": "宝箱"})
	for mz: Dictionary in mechanic_zones:
		var mp: Vector3 = mz["pos"] as Vector3
		radar_landmarks.append({"pos": Vector2(mp.x, mp.z), "color": Color("#7efcf0"), "label": "灵阵"})

func break_prop(idx: int) -> bool:
	if idx < 0 or idx >= breakable_props.size():
		return false
	var entry: Dictionary = breakable_props[idx]
	if bool(entry.get("broken", false)):
		return false
	entry["broken"] = true
	var n: Node3D = entry.get("node") as Node3D
	if n != null and is_instance_valid(n):
		n.queue_free()
	entry["node"] = null
	return true

func open_chest(idx: int) -> bool:
	if idx < 0 or idx >= chests.size():
		return false
	var entry: Dictionary = chests[idx]
	if bool(entry.get("opened", false)):
		return false
	entry["opened"] = true
	var n: Node3D = entry.get("node") as Node3D
	if n != null and is_instance_valid(n):
		n.scale = Vector3(1.0, 0.45, 1.0)
	_refresh_radar_landmarks()
	return true

func find_nearest_chest(pos: Vector3, max_dist: float = 4.2) -> int:
	var best_idx: int = -1
	var best_d: float = max_dist
	for i: int in range(chests.size()):
		if bool(chests[i].get("opened", false)):
			continue
		var d: float = pos.distance_to(chests[i]["pos"] as Vector3)
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx

func get_enemy_spawn_points() -> Array[Vector3]:
	return [
		Vector3(-16.0, 0.0, 14.0),
		Vector3(16.0, 0.0, 14.0),
		Vector3(-22.0, 0.0, -4.0),
		Vector3(22.0, 0.0, -4.0),
		Vector3(-14.0, 0.0, -24.0),
		Vector3(14.0, 0.0, -24.0),
	]

func clamp_player_pos(pos: Vector3, is_flying: bool) -> Vector3:
	var lim: float = 68.0 if is_flying else 52.0
	var out: Vector3 = pos
	out.x = clampf(out.x, -lim, lim)
	out.z = clampf(out.z, -lim, lim)
	return out
