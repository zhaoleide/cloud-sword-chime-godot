class_name WorldBuilder
extends Node3D

const WATER_SHADER: Shader = preload("res://shaders/xianxia_water.gdshader")

var npc_nodes: Dictionary = {}
var npc_metas: Array[Dictionary] = []
var radar_landmarks: Array[Dictionary] = []
var town_palace_node: Node3D = null
var paifang_node: Node3D = null
var spirit_array_ring: Node3D = null
var boss_altar_ring: Node3D = null

const NPC_PLAZA_LAYOUT: Dictionary = {
	"elder_xuanji": Vector3(-3.8, 0.0, -5.8),
	"smith_ouye": Vector3(-12.5, 0.0, -4.2),
	"master_ouye": Vector3(-12.5, 0.0, -4.2),
	"alchemist_qinglian": Vector3(-9.5, 0.0, 5.2),
	"keeper_qingwei": Vector3(11.8, 0.0, -4.2),
	"librarian_zangjing": Vector3(11.8, 0.0, -4.2),
	"envoy_tianshu": Vector3(4.0, 0.0, -14.8),
}

var _time: float = 0.0
var _npc_streamers: Array[Node3D] = []
var ambient_particles: GPUParticles3D = null

func _ready() -> void:
	build_world()

func _process(delta: float) -> void:
	_time += delta
	if spirit_array_ring != null:
		spirit_array_ring.rotation.y += delta * 0.42
	if boss_altar_ring != null:
		boss_altar_ring.rotation.y -= delta * 0.30
	# Gentle NPC breathing bob & silk streamer sway
	var idx: int = 0
	for n_id: Variant in npc_nodes.keys():
		var node: Node3D = npc_nodes[n_id] as Node3D
		if node != null:
			node.position.y = sin(_time * 1.9 + float(idx) * 1.3) * 0.04
		idx += 1
	for si: int in range(_npc_streamers.size()):
		var st: Node3D = _npc_streamers[si]
		if st != null and is_instance_valid(st):
			st.rotation.z = sin(_time * 1.6 + float(si) * 0.9) * 0.06
			st.rotation.x = cos(_time * 1.2 + float(si) * 1.3) * 0.05

func build_world() -> void:
	_build_ground_and_ocean()
	_build_town_architecture()
	_build_coastal_pier()
	_build_trial_grounds()
	_build_scenic_karst_ring()
	_spawn_npcs()
	ambient_particles = NprRigFactory.build_ambient_weather_particles("town_mist", Vector3(58.0, 16.0, 62.0))
	ambient_particles.position = Vector3(0.0, 8.0, 8.0)
	add_child(ambient_particles)

func _build_ground_and_ocean() -> void:
	# West/central landmass (x from -130 to +28, z from -130 to +130)
	var jade_ground_mat: ShaderMaterial = NprRigFactory.make_toon_mat(
		Color("#707a75"), 1, 1.0, false, Color(0.55, 0.72, 0.68), 0.06, Color.BLACK, 0.0, 0.0, 0.90
	)
	var grass_mat: ShaderMaterial = NprRigFactory.make_toon_mat(
		Color("#2e5840"), 0, 1.0, false, Color(0.45, 0.70, 0.56), 0.08, Color.BLACK, 0.0, 0.0, 0.92
	)
	var trial_mat: ShaderMaterial = NprRigFactory.make_toon_mat(
		Color("#505a58"), 1, 0.65, false, Color(0.48, 0.66, 0.64), 0.08, Color.BLACK, 0.0, 0.0, 0.92
	)

	# Main grass base plane under island
	NprRigFactory.add_box(self, Vector3(172.0, 2.0, 260.0), Vector3(-56.0, -1.06, 0.0), grass_mat)
	NprRigFactory.add_collider_box(self, Vector3(172.0, 2.0, 260.0), Vector3(-56.0, -1.02, 0.0))

	# Central 云深仙镇 white-jade courtyard
	NprRigFactory.add_box(self, Vector3(54.0, 0.16, 74.0), Vector3(0.0, -0.06, -16.0), jade_ground_mat)
	# Courtyard golden border trims (proud non-coplanar)
	var gold_trim: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#c9a248"), 0, 1.0, true, Color(1.0, 0.94, 0.72), 0.4)
	NprRigFactory.add_box(self, Vector3(54.4, 0.22, 0.45), Vector3(0.0, 0.02, 21.0), gold_trim)
	NprRigFactory.add_box(self, Vector3(0.45, 0.22, 74.4), Vector3(-27.0, 0.02, -16.0), gold_trim)

	# Processional jade road to Trial Grounds
	NprRigFactory.add_box(self, Vector3(12.0, 0.18, 56.0), Vector3(0.0, -0.04, 48.0), trial_mat)

	# Trial Grounds broad stone plaza (z = +50..+108)
	NprRigFactory.add_box(self, Vector3(84.0, 0.20, 62.0), Vector3(0.0, -0.05, 78.0), trial_mat)

	# Sandy shoreline strip along x = +26
	var sand_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#d9cda8"), 0, 1.0, false, Color(0.95, 0.92, 0.80), 0.12)
	NprRigFactory.add_box(self, Vector3(7.0, 0.45, 220.0), Vector3(28.5, -0.22, 0.0), sand_mat)

	# Animated turquoise-jade Xianxia ocean bay (east side x > 26 + horizon)
	var water_mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(560.0, 620.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56
	water_mi.mesh = plane
	water_mi.position = Vector3(280.0, -0.68, 0.0)
	var w_mat: ShaderMaterial = ShaderMaterial.new()
	w_mat.shader = WATER_SHADER
	w_mat.set_shader_parameter("shore_edge_x", 26.0)
	water_mi.material_override = w_mat
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mi)

func _build_town_architecture() -> void:
	# Main Grand Palace 云深仙殿 (checks AssetSlots first!)
	var custom_palace: Node3D = AssetSlots.try_load_slot("architecture/main_palace", 11.5)
	if custom_palace != null:
		town_palace_node = custom_palace
		NprRigFactory.add_collider_box(town_palace_node, Vector3(23.0, 9.5, 12.5), Vector3(0.0, 4.75, 0.0))
	else:
		town_palace_node = NprRigFactory.build_palace_structure(
			22.0, 11.5, 6.2, Color("#186a6b"), Color("#ece7d9"), Color("#aa3529"), "云深仙殿", true
		)
	town_palace_node.position = Vector3(0.0, 0.0, -39.0)
	add_child(town_palace_node)
	radar_landmarks.append({"pos": Vector2(0.0, -39.0), "color": Color("#e5b84b"), "label": "仙殿"})

	# Twin flanking side halls (custom GLB slots with solid colliders)
	var forge_hall: Node3D = AssetSlots.try_load_slot("architecture/side_hall_forge", 8.2)
	if forge_hall != null:
		NprRigFactory.add_collider_box(forge_hall, Vector3(12.2, 7.5, 9.0), Vector3(0.0, 3.75, 0.0))
	else:
		forge_hall = NprRigFactory.build_palace_structure(
			11.0, 8.2, 4.4, Color("#783a28"), Color("#e8dfd1"), Color("#8e3425"), "百炼阁", false
		)
	forge_hall.position = Vector3(-20.0, 0.0, -18.0)
	forge_hall.rotation_degrees = Vector3(0.0, 68.0, 0.0)
	add_child(forge_hall)

	var library_hall: Node3D = AssetSlots.try_load_slot("architecture/side_hall_library", 8.2)
	if library_hall != null:
		NprRigFactory.add_collider_box(library_hall, Vector3(12.2, 7.5, 9.0), Vector3(0.0, 3.75, 0.0))
	else:
		library_hall = NprRigFactory.build_palace_structure(
			11.0, 8.2, 4.4, Color("#24587e"), Color("#e8ecf0"), Color("#8e3425"), "藏经阁", false
		)
	library_hall.position = Vector3(19.5, 0.0, -24.0)
	library_hall.rotation_degrees = Vector3(0.0, -68.0, 0.0)
	add_child(library_hall)

	# Paifang Gate facing +Z toward spawn
	var custom_gate: Node3D = AssetSlots.try_load_slot("architecture/paifang", 7.2)
	if custom_gate != null:
		paifang_node = custom_gate
		for px: float in [-4.8, -2.5, 2.5, 4.8]:
			NprRigFactory.add_collider_box(paifang_node, Vector3(0.95, 5.6, 0.95), Vector3(px, 2.8, 0.0))
	else:
		paifang_node = NprRigFactory.build_paifang_gate("云深山门")
	paifang_node.position = Vector3(0.0, 0.0, -11.5)
	add_child(paifang_node)

	# Glowing Jade Teleport Spirit Array between Paifang and Palace
	spirit_array_ring = Node3D.new()
	spirit_array_ring.position = Vector3(0.0, 0.14, -18.8)
	var ring_mat: ShaderMaterial = NprRigFactory.make_toon_mat(
		Color("#5ef2e1"), 0, 1.0, false, Color("#c7fffa"), 1.0, Color("#33dfd0"), 1.75
	)
	var t_mesh: MeshInstance3D = MeshInstance3D.new()
	t_mesh.mesh = NprRigFactory.get_torus_mesh(2.65, 3.05, 28, 12)
	t_mesh.material_override = ring_mat
	t_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spirit_array_ring.add_child(t_mesh)
	var inner_disc: MeshInstance3D = NprRigFactory.add_cyl(spirit_array_ring, 2.2, 2.2, 0.06, Vector3.ZERO, NprRigFactory.make_toon_mat(Color("#258988"), 0, 1.0, false, Color("#73fff2"), 0.8, Color("#1da19c"), 0.85), 24)
	inner_disc.position.y = -0.04
	inner_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spirit_array_ring)

	# Flanking courtyard lanterns
	var stone_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#ded9cb"), 0, 1.0, true)
	var glow_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#ff9b60"), 0, 1.0, false, Color("#ffdfa8"), 1.0, Color("#ff7b3b"), 1.8)
	for lx: float in [-7.5, 7.5]:
		for lz: float in [-4.5, -24.5, 9.0]:
			NprRigFactory.add_cyl(self, 0.24, 0.30, 2.2, Vector3(lx, 1.1, lz), stone_mat, 8)
			NprRigFactory.add_box(self, Vector3(0.56, 0.62, 0.56), Vector3(lx, 2.48, lz), glow_mat)
			NprRigFactory.add_cyl(self, 0.06, 0.68, 0.42, Vector3(lx, 2.98, lz), NprRigFactory.make_toon_mat(Color("#1d6664"), 0, 1.0, true), 4)

func _build_coastal_pier() -> void:
	var wood_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#9e6b3f"), 3, 1.0, true, Color(1.0, 0.90, 0.72), 0.22)
	var rail_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#c99d4a"), 0, 1.0, true)
	var dark_wood: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#5d3e26"), 0, 1.0, true)
	# Pier walkway x = +22..+56, z = -4
	NprRigFactory.add_box(self, Vector3(34.0, 0.48, 8.2), Vector3(39.0, 0.16, -4.0), wood_mat)
	NprRigFactory.add_collider_box(self, Vector3(34.0, 0.48, 8.2), Vector3(39.0, 0.16, -4.0))
	# Pier outer octagonal pavilion deck x = +58..+72
	NprRigFactory.add_box(self, Vector3(14.5, 0.52, 14.5), Vector3(60.0, 0.18, -4.0), wood_mat)
	NprRigFactory.add_collider_box(self, Vector3(14.5, 0.52, 14.5), Vector3(60.0, 0.18, -4.0))

	# Support pilings into ocean
	for px: float in [30.0, 38.0, 46.0, 54.0, 65.0]:
		for pz: float in [-7.6, -0.4]:
			NprRigFactory.add_cyl(self, 0.34, 0.38, 3.6, Vector3(px, -1.6, pz), dark_wood, 10)
	# Proud pier handrails
	for pz: float in [-7.8, -0.2]:
		NprRigFactory.add_box(self, Vector3(30.0, 0.18, 0.22), Vector3(38.0, 1.15, pz), rail_mat)
	# Sea-Viewing Octagonal Pavilion
	var pav: Node3D = NprRigFactory.build_octagonal_pavilion()
	pav.position = Vector3(60.0, 0.44, -4.0)
	add_child(pav)
	var pav_lbl: Label3D = NprRigFactory.make_label_3d("观海听涛亭", Vector3(60.0, 8.2, -4.0), 0.012, Color("#fff2bd"), 42)
	add_child(pav_lbl)
	radar_landmarks.append({"pos": Vector2(60.0, -4.0), "color": Color("#4dd6cf"), "label": "观海亭"})

func _build_trial_grounds() -> void:
	# Arched jade bridge connecting Town Plaza (z=+21) to Trial Grounds (z=+32)
	var bridge: Node3D = NprRigFactory.build_arched_bridge(13.0, 9.2)
	bridge.position = Vector3(0.0, 0.0, 26.5)
	add_child(bridge)

	# Trial entrance archway sign
	var trial_gate: Node3D = NprRigFactory.build_paifang_gate("终南试炼场")
	trial_gate.position = Vector3(0.0, 0.0, 35.5)
	trial_gate.scale = Vector3.ONE * 0.92
	add_child(trial_gate)

	# Ancient glowing stone obelisks framing the arena
	var ob_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#47585e"), 0, 1.0, true, Color("#68e8da"), 0.48)
	var rune_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#54f0de"), 0, 1.0, false, Color("#c7fffa"), 1.0, Color("#24d4c2"), 1.9)
	for i: int in range(6):
		var ang: float = float(i) * TAU / 6.0
		var ox: float = cos(ang) * 28.0
		var oz: float = 76.0 + sin(ang) * 24.0
		NprRigFactory.add_box(self, Vector3(1.5, 6.8, 1.5), Vector3(ox, 3.4, oz), ob_mat)
		NprRigFactory.add_box(self, Vector3(0.32, 3.6, 1.66), Vector3(ox, 3.6, oz), rune_mat)
		NprRigFactory.add_collider_box(self, Vector3(1.6, 6.8, 1.6), Vector3(ox, 3.4, oz))

	# Boss Altar Ring at (0, 0, 76)
	boss_altar_ring = Node3D.new()
	boss_altar_ring.position = Vector3(0.0, 0.14, 76.0)
	var b_torus: MeshInstance3D = MeshInstance3D.new()
	b_torus.mesh = NprRigFactory.get_torus_mesh(9.5, 10.2, 40, 12)
	b_torus.material_override = NprRigFactory.make_toon_mat(Color("#e8b648"), 0, 1.0, false, Color("#fff3bd"), 1.0, Color("#d49926"), 1.45)
	b_torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boss_altar_ring.add_child(b_torus)
	add_child(boss_altar_ring)
	radar_landmarks.append({"pos": Vector2(0.0, 76.0), "color": Color("#ff5b47"), "label": "首领祭坛"})

func _build_scenic_karst_ring() -> void:
	# Stylized twisted ink-pines around courtyard & trial grounds
	var pine_spots: Array[Vector3] = [
		Vector3(-19.5, 0.0, 8.5), Vector3(-24.0, 0.0, -34.0), Vector3(17.5, 0.0, -10.5),
		Vector3(21.0, 0.0, 12.0), Vector3(-16.0, 0.0, 32.0), Vector3(16.0, 0.0, 34.0),
		Vector3(-34.0, 0.0, 56.0), Vector3(34.0, 0.0, 54.0), Vector3(-36.0, 0.0, 92.0),
		Vector3(34.0, 0.0, 96.0), Vector3(-28.0, 0.0, -52.0), Vector3(24.0, 0.0, -52.0),
	]
	for i: int in range(pine_spots.size()):
		var p: Node3D = NprRigFactory.build_pine_tree(1.0 + float(i % 3) * 0.24)
		p.position = pine_spots[i]
		p.rotation_degrees = Vector3(0.0, float(i * 47), 0.0)
		add_child(p)

	# Horizon Liyue-style jade karst peaks
	var peak_data: Array[Array] = [
		[Vector3(-75.0, 0.0, -88.0), 76.0, 26.0, Color("#496e6d")],
		[Vector3(-28.0, 0.0, -102.0), 92.0, 30.0, Color("#3e6466")],
		[Vector3(24.0, 0.0, -96.0), 82.0, 28.0, Color("#4d7572")],
		[Vector3(82.0, 0.0, -110.0), 68.0, 24.0, Color("#577e7b")],
		[Vector3(-96.0, 0.0, -16.0), 74.0, 26.0, Color("#466967")],
		[Vector3(-92.0, 0.0, 58.0), 84.0, 28.0, Color("#3c5e61")],
		[Vector3(-64.0, 0.0, 126.0), 72.0, 25.0, Color("#496d6b")],
		[Vector3(12.0, 0.0, 138.0), 64.0, 24.0, Color("#537976")],
		[Vector3(115.0, 0.0, -68.0), 58.0, 20.0, Color("#588284")],
		[Vector3(138.0, 0.0, 42.0), 62.0, 22.0, Color("#4e787b")],
		[Vector3(165.0, 0.0, -14.0), 70.0, 24.0, Color("#5d878c")],
	]
	for entry: Array in peak_data:
		var pk: Node3D = NprRigFactory.build_karst_peak(float(entry[1]), float(entry[2]), entry[3] as Color)
		pk.position = entry[0] as Vector3
		add_child(pk)

	# Stylized floating sky clouds
	var cloud_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#f4f6f2"), 0, 1.0, false, Color.WHITE, 0.5, Color("#eaf5f3"), 0.25)
	for c: int in range(8):
		var ang: float = float(c) * TAU / 8.0
		var r: float = 110.0 + float(c % 2) * 38.0
		var cy: float = 42.0 + float(c % 3) * 10.0
		var c_mi: MeshInstance3D = NprRigFactory.add_sphere(self, 9.5, Vector3(cos(ang) * r, cy, sin(ang) * r), cloud_mat, Vector3(2.4, 0.42, 1.3))
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _spawn_npcs() -> void:
	npc_nodes.clear()
	npc_metas.clear()
	_npc_streamers.clear()
	for npc: Dictionary in GameState.npcs:
		var n_id: String = str(npc.get("id", "elder_xuanji"))
		var n_name: String = str(npc.get("name", "仙镇修士"))
		var n_title: String = str(npc.get("title", "NPC"))
		var robe_col: Color = Color(str(npc.get("robeTint", "#DCEEEB")))
		var trim_col: Color = Color(str(npc.get("color", "#2B7A78")))
		var pos: Vector3 = NPC_PLAZA_LAYOUT.get(n_id, Vector3(float(npc.get("x", 0.0)), 0.0, float(npc.get("z", -8.0)))) as Vector3

		var holder: Node3D = Node3D.new()
		holder.position = pos
		var custom_npc: Node3D = AssetSlots.try_load_slot("npcs/" + n_id, 1.80)
		if custom_npc != null:
			holder.add_child(custom_npc)
			var st_n: Node3D = custom_npc.find_child("Streamers", true, false) as Node3D
			if st_n != null:
				_npc_streamers.append(st_n)
		else:
			var rig: Dictionary = NprRigFactory.build_humanoid_rig(robe_col, trim_col, Color("#242930"), false, 0)
			holder.add_child(rig["root"] as Node3D)
		# Face courtyard center slightly
		holder.look_at_from_position(pos, Vector3(0.0, pos.y, 4.0), Vector3.UP)
		var lbl: Label3D = NprRigFactory.make_label_3d(
			"%s\n[%s] (F)" % [n_name, n_title],
			Vector3(0.0, 2.55, 0.0),
			0.009,
			Color("#fff6d4"),
			36
		)
		holder.add_child(lbl)
		# Subtle jade ground halo beneath NPC
		var halo: MeshInstance3D = MeshInstance3D.new()
		halo.mesh = NprRigFactory.get_torus_mesh(0.72, 0.84, 24, 12)
		halo.position = Vector3(0.0, 0.08, 0.0)
		halo.material_override = NprRigFactory.make_toon_mat(trim_col, 0, 1.0, false, trim_col, 0.8, trim_col, 0.85)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(halo)

		add_child(holder)
		npc_nodes[n_id] = holder
		var meta: Dictionary = npc.duplicate(true)
		meta["world_pos"] = pos
		npc_metas.append(meta)

func find_nearest_npc(from_pos: Vector3, max_dist: float = 5.2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	for m: Dictionary in npc_metas:
		var wp: Vector3 = m.get("world_pos", Vector3.ZERO) as Vector3
		var d: float = from_pos.distance_to(wp)
		if d < best_d:
			best_d = d
			best = m
	return best
