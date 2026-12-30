class_name NprRigFactory
extends RefCounted

const TOON_SHADER: Shader = preload("res://shaders/npr_toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/toon_outline.gdshader")

static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _outline_mat: ShaderMaterial = null
static var _cjk_font: SystemFont = null

static func get_mesh_cache_size() -> int:
	return _mesh_cache.size()

static func get_box_mesh(size: Vector3) -> BoxMesh:
	var key: String = "box|%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as BoxMesh
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_mesh_cache[key] = box
	return box

static func get_cyl_mesh(top_r: float, bot_r: float, height: float, segments: int = 16) -> CylinderMesh:
	var key: String = "cyl|%.3f|%.3f|%.3f|%d" % [top_r, bot_r, height, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as CylinderMesh
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = height
	cyl.radial_segments = segments
	_mesh_cache[key] = cyl
	return cyl

static func get_sphere_mesh(radius: float) -> SphereMesh:
	var key: String = "sph|%.3f" % radius
	if _mesh_cache.has(key):
		return _mesh_cache[key] as SphereMesh
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 16
	sph.rings = 10
	_mesh_cache[key] = sph
	return sph

static func get_torus_mesh(inner_r: float, outer_r: float, rings: int = 24, ring_segments: int = 12) -> TorusMesh:
	var key: String = "tor|%.3f|%.3f|%d|%d" % [inner_r, outer_r, rings, ring_segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as TorusMesh
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = inner_r
	torus.outer_radius = outer_r
	torus.rings = rings
	torus.ring_segments = ring_segments
	_mesh_cache[key] = torus
	return torus

static func get_cjk_font() -> Font:
	if _cjk_font == null:
		_cjk_font = SystemFont.new()
		_cjk_font.font_names = PackedStringArray([
			"Songti SC",
			"STSong",
			"PingFang SC",
			"Noto Serif CJK SC",
			"Noto Sans CJK SC",
			"WenQuanYi Zen Hei",
		])
		_cjk_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _cjk_font

static func get_outline_material(width: float = 0.015) -> ShaderMaterial:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = OUTLINE_SHADER
		_outline_mat.set_shader_parameter("outline_color", Color(0.09, 0.12, 0.15, 1.0))
		_outline_mat.set_shader_parameter("outline_width", width)
	return _outline_mat

static func make_toon_mat(
	albedo: Color,
	detail_mode: int = 0,
	detail_scale: float = 1.0,
	use_outline: bool = true,
	rim_color: Color = Color(0.76, 0.96, 0.93, 1.0),
	rim_strength: float = 0.34,
	emission_color: Color = Color(0.0, 0.0, 0.0, 1.0),
	emission_strength: float = 0.0,
	metallic: float = 0.0,
	roughness: float = 0.72
) -> ShaderMaterial:
	var key: String = "%s|%d|%.2f|%s|%s|%.2f|%s|%.2f|%.2f|%.2f" % [
		albedo.to_html(true),
		detail_mode,
		detail_scale,
		str(use_outline),
		rim_color.to_html(true),
		rim_strength,
		emission_color.to_html(true),
		emission_strength,
		metallic,
		roughness,
	]
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("shadow_tint", Color(0.54, 0.64, 0.80, 1.0))
	mat.set_shader_parameter("rim_color", rim_color)
	mat.set_shader_parameter("rim_strength", rim_strength)
	mat.set_shader_parameter("rim_power", 3.2)
	mat.set_shader_parameter("specular_strength", 0.30 if metallic > 0.2 else 0.22)
	mat.set_shader_parameter("detail_mode", detail_mode)
	mat.set_shader_parameter("detail_scale", detail_scale)
	mat.set_shader_parameter("emission_color", emission_color)
	mat.set_shader_parameter("emission_strength", emission_strength)
	mat.set_shader_parameter("metallic_val", metallic)
	mat.set_shader_parameter("roughness_val", roughness)
	if use_outline:
		mat.next_pass = get_outline_material(0.015)
	_mat_cache[key] = mat
	return mat

static func add_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_box_mesh(size)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func add_cyl(
	parent: Node3D,
	top_r: float,
	bot_r: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segments: int = 16
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_cyl_mesh(top_r, bot_r, height, segments)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	scale_vec: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_sphere_mesh(radius)
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_vec
	parent.add_child(mi)
	return mi

static func add_collider_box(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	body.add_child(col)
	parent.add_child(body)
	return body

static func make_label_3d(
	text: String,
	pos: Vector3,
	pixel_size: float = 0.011,
	color: Color = Color(1.0, 0.96, 0.84, 1.0),
	font_size: int = 38
) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.pixel_size = pixel_size
	lbl.font = get_cjk_font()
	lbl.font_size = font_size
	lbl.modulate = color
	lbl.outline_modulate = Color(0.08, 0.11, 0.14, 0.95)
	lbl.outline_size = 10
	return lbl

static func build_sword_mesh(blade_color: Color, hilt_color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var blade_mat: ShaderMaterial = make_toon_mat(
		blade_color, 0, 1.0, true, Color(0.85, 1.0, 0.98), 0.72, blade_color, 0.45, 0.55, 0.25
	)
	var gold_mat: ShaderMaterial = make_toon_mat(hilt_color, 0, 1.0, true, Color(1.0, 0.93, 0.70), 0.5, hilt_color, 0.16, 0.75, 0.28)
	var grip_mat: ShaderMaterial = make_toon_mat(Color("#1e3438"), 0, 1.0, true)
	# Hilt & pommel
	add_cyl(root, 0.028, 0.032, 0.22, Vector3(0.0, 0.0, 0.0), grip_mat, 10)
	add_sphere(root, 0.042, Vector3(0.0, -0.13, 0.0), gold_mat)
	# Crossguard
	add_box(root, Vector3(0.24, 0.045, 0.065), Vector3(0.0, 0.12, 0.0), gold_mat)
	# Tapered blade
	add_box(root, Vector3(0.095, 0.88, 0.022), Vector3(0.0, 0.58, 0.0), blade_mat)
	add_cyl(root, 0.004, 0.062, 0.24, Vector3(0.0, 1.13, 0.0), blade_mat, 4)
	return root

static func build_humanoid_rig(
	robe_color: Color,
	trim_color: Color,
	hair_color: Color,
	is_hero: bool,
	realm_tier: int = 0
) -> Dictionary:
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	root.add_child(body)

	var robe_mat: ShaderMaterial = make_toon_mat(robe_color, 0, 1.0, true, Color(0.84, 0.97, 0.95), 0.42)
	var trim_mat: ShaderMaterial = make_toon_mat(trim_color, 0, 1.0, true, Color(0.95, 0.90, 0.72), 0.36)
	var skin_mat: ShaderMaterial = make_toon_mat(Color("#f4dcc8"), 0, 1.0, true, Color(1.0, 0.93, 0.86), 0.25)
	var hair_mat: ShaderMaterial = make_toon_mat(hair_color, 0, 1.0, true, Color(0.45, 0.58, 0.72), 0.35)
	var gold_mat: ShaderMaterial = make_toon_mat(Color("#d9a93c"), 0, 1.0, true, Color(1.0, 0.92, 0.65), 0.32, Color("#d9a93c"), 0.08, 0.72, 0.3)

	# Skirt / lower robe (tapered wide hem)
	add_cyl(body, 0.20, 0.36, 0.72, Vector3(0.0, 0.46, 0.0), robe_mat, 14)
	add_cyl(body, 0.22, 0.38, 0.10, Vector3(0.0, 0.16, 0.0), trim_mat, 14)
	# Sash belt + jade pendant
	add_cyl(body, 0.215, 0.22, 0.11, Vector3(0.0, 0.86, 0.0), trim_mat, 14)
	add_box(body, Vector3(0.09, 0.14, 0.04), Vector3(0.0, 0.79, -0.22), gold_mat)
	# Torso & layered Daoist collar
	add_cyl(body, 0.23, 0.20, 0.50, Vector3(0.0, 1.12, 0.0), robe_mat, 14)
	add_box(body, Vector3(0.32, 0.18, 0.24), Vector3(0.0, 1.24, -0.04), trim_mat)
	# Shoulder pauldrons
	add_sphere(body, 0.13, Vector3(-0.26, 1.30, 0.0), trim_mat, Vector3(1.15, 0.75, 1.0))
	add_sphere(body, 0.13, Vector3(0.26, 1.30, 0.0), trim_mat, Vector3(1.15, 0.75, 1.0))

	# Head, hair, topknot & hairpin
	add_sphere(body, 0.175, Vector3(0.0, 1.56, 0.0), skin_mat, Vector3(0.95, 1.06, 0.96))
	add_sphere(body, 0.195, Vector3(0.0, 1.62, 0.04), hair_mat, Vector3(0.98, 0.95, 1.04))
	# Flowing back hair drape
	add_box(body, Vector3(0.24, 0.56, 0.10), Vector3(0.0, 1.32, 0.19), hair_mat, Vector3(-12.0, 0.0, 0.0))
	# Topknot + crown + jade pin
	add_sphere(body, 0.085, Vector3(0.0, 1.80, 0.05), hair_mat)
	add_cyl(body, 0.068, 0.072, 0.065, Vector3(0.0, 1.76, 0.05), gold_mat, 10)
	add_cyl(body, 0.011, 0.011, 0.30, Vector3(0.0, 1.79, 0.05), gold_mat, 8).rotation_degrees = Vector3(0.0, 0.0, 82.0)

	# Stylized eyes facing -Z (forward)
	var eye_mat: ShaderMaterial = make_toon_mat(Color("#1b252c"), 0, 1.0, false)
	add_box(body, Vector3(0.042, 0.028, 0.02), Vector3(-0.062, 1.56, -0.162), eye_mat)
	add_box(body, Vector3(0.042, 0.028, 0.02), Vector3(0.062, 1.56, -0.162), eye_mat)

	# Flowing silk ribbons
	if is_hero:
		var rib_mat: ShaderMaterial = make_toon_mat(Color("#69e4d5"), 0, 1.0, false, Color(0.9, 1.0, 1.0), 0.7, Color("#49cbbd"), 0.25)
		add_box(body, Vector3(0.08, 0.85, 0.025), Vector3(-0.18, 0.94, 0.24), rib_mat, Vector3(14.0, 0.0, -8.0))
		add_box(body, Vector3(0.08, 0.85, 0.025), Vector3(0.18, 0.94, 0.24), rib_mat, Vector3(14.0, 0.0, 8.0))

	# Limbs
	var left_leg: Node3D = Node3D.new()
	left_leg.position = Vector3(-0.10, 0.56, 0.0)
	body.add_child(left_leg)
	add_cyl(left_leg, 0.075, 0.062, 0.54, Vector3(0.0, -0.27, 0.0), trim_mat, 10)

	var right_leg: Node3D = Node3D.new()
	right_leg.position = Vector3(0.10, 0.56, 0.0)
	body.add_child(right_leg)
	add_cyl(right_leg, 0.075, 0.062, 0.54, Vector3(0.0, -0.27, 0.0), trim_mat, 10)

	var left_arm: Node3D = Node3D.new()
	left_arm.position = Vector3(-0.30, 1.28, 0.0)
	body.add_child(left_arm)
	add_cyl(left_arm, 0.075, 0.115, 0.46, Vector3(0.0, -0.22, 0.0), robe_mat, 10)

	var right_arm: Node3D = Node3D.new()
	right_arm.position = Vector3(0.30, 1.28, 0.0)
	body.add_child(right_arm)
	add_cyl(right_arm, 0.075, 0.115, 0.46, Vector3(0.0, -0.22, 0.0), robe_mat, 10)

	var weapon_pivot: Node3D = Node3D.new()
	weapon_pivot.position = Vector3(0.04, -0.42, -0.06)
	weapon_pivot.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	right_arm.add_child(weapon_pivot)
	if is_hero:
		var sword: Node3D = build_sword_mesh(Color("#80f2e4"), Color("#e8bc54"))
		sword.name = "HeldSword"
		weapon_pivot.add_child(sword)

	# Floating immortal Realm Halo Ring behind back
	var aura_ring: Node3D = Node3D.new()
	aura_ring.position = Vector3(0.0, 1.38, 0.34)
	body.add_child(aura_ring)
	if is_hero:
		var halo_mi: MeshInstance3D = MeshInstance3D.new()
		halo_mi.mesh = get_torus_mesh(0.52, 0.58, 28, 12)
		halo_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var halo_col: Color = Color("#72f0e0") if realm_tier < 2 else Color("#ffd464")
		halo_mi.material_override = make_toon_mat(halo_col, 0, 1.0, false, halo_col, 0.8, halo_col, 0.95 + float(realm_tier) * 0.25)
		aura_ring.add_child(halo_mi)
		# Orbiting jade sword talismans
		for i: int in range(3):
			var ang: float = float(i) * TAU / 3.0
			var gem: MeshInstance3D = add_box(aura_ring, Vector3(0.06, 0.28, 0.02), Vector3(cos(ang) * 0.68, sin(ang) * 0.68, 0.0), halo_mi.material_override)
			gem.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(ang))
		aura_ring.scale = Vector3.ONE * (0.72 + float(realm_tier) * 0.12)

	# Summonable Flying Sword beneath feet
	var fly_sword: Node3D = Node3D.new()
	fly_sword.visible = false
	fly_sword.position = Vector3(0.0, 0.08, 0.0)
	if is_hero:
		var fs_mesh: Node3D = build_sword_mesh(Color("#73f5e8"), Color("#f2c85c"))
		fs_mesh.scale = Vector3(1.55, 1.65, 1.55)
		fs_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		fs_mesh.position = Vector3(0.0, 0.0, 0.82)
		fly_sword.add_child(fs_mesh)
	root.add_child(fly_sword)

	return {
		"root": root,
		"body": body,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
		"weapon_pivot": weapon_pivot,
		"aura_ring": aura_ring,
		"fly_sword": fly_sword,
	}

static func _build_dragon_variant(
	root: Node3D,
	body_col: Color,
	belly_col: Color,
	gold_col: Color,
	eye_col: Color,
	rim_col: Color,
	emissive_body: float = 0.14,
	add_star_orbs: bool = false
) -> void:
	var body_mat: ShaderMaterial = make_toon_mat(body_col, 0, 1.0, true, rim_col, 0.48, body_col.darkened(0.25), emissive_body)
	var belly_mat: ShaderMaterial = make_toon_mat(belly_col, 0, 1.0, true, belly_col.lightened(0.25), 0.34)
	var gold_mat: ShaderMaterial = make_toon_mat(gold_col, 0, 1.0, true, gold_col.lightened(0.35), 0.58, gold_col, 0.36, 0.68, 0.26)
	var eye_mat: ShaderMaterial = make_toon_mat(eye_col, 0, 1.0, false, eye_col.lightened(0.3), 0.9, eye_col, 1.8)
	for i: int in range(7):
		var t: float = float(i)
		var y: float = 0.65 + t * 0.66
		var rad: float = 1.18 - t * 0.10
		var seg_x: float = sin(t * 0.92) * 0.95
		var seg_z: float = cos(t * 0.72) * 0.55
		add_sphere(root, rad, Vector3(seg_x, y, seg_z), body_mat, Vector3(1.12, 0.78, 0.92))
		add_box(root, Vector3(rad * 1.18, 0.22, 0.36), Vector3(seg_x, y, seg_z - rad * 0.62), belly_mat)
		add_cyl(root, 0.03, 0.16, 0.62, Vector3(seg_x, y + rad * 0.76, seg_z + 0.42), gold_mat, 5).rotation_degrees = Vector3(36.0, 0.0, 0.0)
	var hx: float = sin(6.0 * 0.92) * 0.35
	add_box(root, Vector3(1.42, 0.88, 1.48), Vector3(hx, 4.95, -0.35), body_mat)
	add_box(root, Vector3(0.96, 0.54, 1.38), Vector3(hx, 4.82, -1.48), body_mat)
	add_box(root, Vector3(0.84, 0.26, 1.18), Vector3(hx, 4.38, -1.36), belly_mat, Vector3(14.0, 0.0, 0.0))
	add_box(root, Vector3(0.52, 0.16, 0.62), Vector3(hx - 0.46, 5.26, -1.05), gold_mat, Vector3(10.0, 12.0, -18.0))
	add_box(root, Vector3(0.52, 0.16, 0.62), Vector3(hx + 0.46, 5.26, -1.05), gold_mat, Vector3(10.0, -12.0, 18.0))
	add_sphere(root, 0.16, Vector3(hx - 0.48, 5.06, -1.48), eye_mat, Vector3(1.0, 0.72, 1.0))
	add_sphere(root, 0.16, Vector3(hx + 0.48, 5.06, -1.48), eye_mat, Vector3(1.0, 0.72, 1.0))
	add_cyl(root, 0.04, 0.16, 1.75, Vector3(hx - 0.68, 5.98, 0.22), gold_mat, 8).rotation_degrees = Vector3(28.0, 0.0, 22.0)
	add_cyl(root, 0.04, 0.16, 1.75, Vector3(hx + 0.68, 5.98, 0.22), gold_mat, 8).rotation_degrees = Vector3(28.0, 0.0, -22.0)
	add_box(root, Vector3(0.18, 0.85, 0.55), Vector3(hx - 0.85, 5.15, -0.05), gold_mat, Vector3(0.0, 24.0, 28.0))
	add_box(root, Vector3(0.18, 0.85, 0.55), Vector3(hx + 0.85, 5.15, -0.05), gold_mat, Vector3(0.0, -24.0, -28.0))
	add_cyl(root, 0.02, 0.045, 1.85, Vector3(hx - 0.72, 4.62, -1.85), gold_mat, 6).rotation_degrees = Vector3(18.0, 0.0, 72.0)
	add_cyl(root, 0.02, 0.045, 1.85, Vector3(hx + 0.72, 4.62, -1.85), gold_mat, 6).rotation_degrees = Vector3(18.0, 0.0, -72.0)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = get_torus_mesh(2.65, 2.86, 24, 12)
	ring.position = Vector3(0.0, 3.6, 1.15)
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.material_override = gold_mat
	root.add_child(ring)
	if add_star_orbs:
		for s: int in range(6):
			var ang: float = float(s) * TAU / 6.0
			add_sphere(root, 0.24, Vector3(cos(ang) * 3.1, 3.6 + sin(ang) * 3.1, 1.15), eye_mat)

static func _add_boss_halo(root: Node3D, y_pos: float, z_pos: float, inner_r: float, outer_r: float, col: Color) -> void:
	var halo_mat: ShaderMaterial = make_toon_mat(col, 0, 1.0, false, col.lightened(0.3), 0.9, col, 1.15, 0.55, 0.25)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = get_torus_mesh(inner_r, outer_r, 24, 12)
	ring.position = Vector3(0.0, y_pos, z_pos)
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.material_override = halo_mat
	root.add_child(ring)

static func build_monster_rig(kind: String, scale_mult: float = 1.0) -> Node3D:
	var root: Node3D = Node3D.new()
	match kind:
		"boss_primordial_dragon", "primordial_dragon":
			_build_dragon_variant(root, Color("#164a46"), Color("#c4a86e"), Color("#d9a232"), Color("#ff4733"), Color("#5cdbc5"), 0.14)
		"flame_dragon":
			_build_dragon_variant(root, Color("#4a1c14"), Color("#d97e2a"), Color("#ff7b24"), Color("#ffe066"), Color("#ff9848"), 0.32)
		"frost_serpent":
			_build_dragon_variant(root, Color("#245e8a"), Color("#d6f0ff"), Color("#7ad4ff"), Color("#a8f4ff"), Color("#bcecff"), 0.26)
		"astral_dragon":
			_build_dragon_variant(root, Color("#1e3163"), Color("#d4b45c"), Color("#f2cf68"), Color("#fff099"), Color("#8cb8ff"), 0.30, true)
		"bamboo_spirit":
			var robe_mat: ShaderMaterial = make_toon_mat(Color("#2a7a56"), 0, 1.0, true, Color("#9effcb"), 0.6, Color("#1d543a"), 0.24)
			var jade_mat: ShaderMaterial = make_toon_mat(Color("#7ef0b4"), 0, 1.0, false, Color("#d4ffea"), 1.0, Color("#42d992"), 1.35)
			var skin_mat: ShaderMaterial = make_toon_mat(Color("#e8f2ea"), 0, 1.0, true)
			add_cyl(root, 0.42, 1.05, 2.7, Vector3(0.0, 1.55, 0.0), robe_mat, 10)
			add_cyl(root, 0.62, 0.42, 1.25, Vector3(0.0, 3.25, 0.0), robe_mat, 10)
			# Shoulder leaf pauldrons & chest emerald spirit gem
			add_sphere(root, 0.34, Vector3(-0.68, 3.65, 0.0), jade_mat, Vector3(1.25, 0.55, 0.95))
			add_sphere(root, 0.34, Vector3(0.68, 3.65, 0.0), jade_mat, Vector3(1.25, 0.55, 0.95))
			add_sphere(root, 0.18, Vector3(0.0, 3.30, -0.56), jade_mat, Vector3(0.85, 1.25, 0.45))
			# Head, hat, emerald eyes & brow crest facing -Z
			add_sphere(root, 0.42, Vector3(0.0, 4.18, 0.0), skin_mat)
			add_sphere(root, 0.075, Vector3(-0.15, 4.20, -0.38), jade_mat)
			add_sphere(root, 0.075, Vector3(0.15, 4.20, -0.38), jade_mat)
			add_box(root, Vector3(0.12, 0.22, 0.08), Vector3(0.0, 4.38, -0.38), jade_mat)
			add_cyl(root, 0.12, 1.15, 0.42, Vector3(0.0, 4.58, 0.0), jade_mat, 8)
			for i: int in range(6):
				var ang: float = float(i) * TAU / 6.0
				var blade: Node3D = build_sword_mesh(Color("#72f0b2"), Color("#d9b44a"))
				blade.scale = Vector3.ONE * 1.45
				blade.position = Vector3(cos(ang) * 1.75, 2.5 + float(i % 2) * 0.7, sin(ang) * 0.6 + 0.65)
				blade.rotation_degrees = Vector3(12.0, 0.0, rad_to_deg(ang) - 90.0)
				root.add_child(blade)
			_add_boss_halo(root, 3.4, 0.95, 1.85, 2.08, Color("#6ef0a8"))
		"sword_colossus":
			var armor_mat: ShaderMaterial = make_toon_mat(Color("#3b2824"), 0, 1.0, true, Color("#ff8f4a"), 0.55, Color("#241410"), 0.18, 0.55, 0.35)
			var ember_mat: ShaderMaterial = make_toon_mat(Color("#ff6a2b"), 0, 1.0, false, Color("#ffd199"), 1.0, Color("#f0541e"), 1.75)
			add_cyl(root, 0.85, 1.15, 2.4, Vector3(0.0, 1.35, 0.0), armor_mat, 8)
			add_box(root, Vector3(2.2, 1.65, 1.25), Vector3(0.0, 3.15, 0.0), armor_mat)
			add_box(root, Vector3(0.9, 0.65, 0.85), Vector3(-1.45, 3.55, 0.0), armor_mat, Vector3(0.0, 0.0, 22.0))
			add_box(root, Vector3(0.9, 0.65, 0.85), Vector3(1.45, 3.55, 0.0), armor_mat, Vector3(0.0, 0.0, -22.0))
			add_sphere(root, 0.58, Vector3(0.0, 4.45, 0.0), armor_mat)
			add_box(root, Vector3(0.28, 0.10, 0.15), Vector3(0.0, 4.48, -0.56), ember_mat)
			var great: Node3D = build_sword_mesh(Color("#ff8438"), Color("#c49642"))
			great.scale = Vector3(2.8, 3.4, 2.8)
			great.position = Vector3(1.65, 2.1, -0.75)
			great.rotation_degrees = Vector3(-28.0, 0.0, -14.0)
			root.add_child(great)
			_add_boss_halo(root, 3.6, 1.05, 2.15, 2.40, Color("#e8682e"))
		"blood_asura":
			var asura_mat: ShaderMaterial = make_toon_mat(Color("#6e1a28"), 0, 1.0, true, Color("#ff6e80"), 0.55, Color("#3a0b14"), 0.25)
			var bone_mat: ShaderMaterial = make_toon_mat(Color("#e8ddd0"), 0, 1.0, true)
			var blood_glow: ShaderMaterial = make_toon_mat(Color("#ff2e48"), 0, 1.0, false, Color("#ffa3b0"), 1.0, Color("#e01f3a"), 1.85)
			var gold_eye: ShaderMaterial = make_toon_mat(Color("#ffd859"), 0, 1.0, false, Color.WHITE, 1.0, Color("#ffbe33"), 1.9)
			add_cyl(root, 0.72, 1.02, 2.1, Vector3(0.0, 1.15, 0.0), asura_mat, 8)
			add_box(root, Vector3(1.95, 1.55, 1.15), Vector3(0.0, 2.95, 0.0), asura_mat)
			# Armored shoulder pauldrons & glowing chest blood core
			add_box(root, Vector3(0.78, 0.58, 0.85), Vector3(-1.28, 3.55, 0.0), asura_mat, Vector3(0.0, 0.0, 20.0))
			add_box(root, Vector3(0.78, 0.58, 0.85), Vector3(1.28, 3.55, 0.0), asura_mat, Vector3(0.0, 0.0, -20.0))
			add_sphere(root, 0.30, Vector3(0.0, 3.12, -0.58), blood_glow, Vector3(1.0, 1.1, 0.45))
			# Head, crimson eyes & golden third eye facing -Z
			add_sphere(root, 0.52, Vector3(0.0, 4.25, 0.0), asura_mat)
			add_sphere(root, 0.09, Vector3(-0.18, 4.25, -0.47), blood_glow)
			add_sphere(root, 0.09, Vector3(0.18, 4.25, -0.47), blood_glow)
			add_sphere(root, 0.075, Vector3(0.0, 4.46, -0.46), gold_eye, Vector3(0.8, 1.35, 0.6))
			add_cyl(root, 0.05, 0.18, 1.35, Vector3(-0.48, 4.95, 0.0), bone_mat, 6).rotation_degrees = Vector3(12.0, 0.0, 26.0)
			add_cyl(root, 0.05, 0.18, 1.35, Vector3(0.48, 4.95, 0.0), bone_mat, 6).rotation_degrees = Vector3(12.0, 0.0, -26.0)
			for side: float in [-1.0, 1.0]:
				add_cyl(root, 0.14, 0.18, 2.2, Vector3(side * 1.45, 3.35, -0.15), asura_mat, 8).rotation_degrees = Vector3(0.0, 0.0, side * 48.0)
				add_cyl(root, 0.06, 0.06, 4.4, Vector3(side * 1.85, 2.8, -0.55), blood_glow, 6).rotation_degrees = Vector3(-18.0, 0.0, side * -12.0)
				add_box(root, Vector3(0.75, 0.35, 0.12), Vector3(side * 2.1, 4.3, -1.05), blood_glow)
			_add_boss_halo(root, 3.45, 1.05, 2.15, 2.38, Color("#e82c48"))
		"abyss_lord":
			var robe_mat: ShaderMaterial = make_toon_mat(Color("#241938"), 0, 1.0, true, Color("#b88cff"), 0.65, Color("#1b1130"), 0.28)
			var void_mat: ShaderMaterial = make_toon_mat(Color("#9a5cff"), 0, 1.0, false, Color("#e2d0ff"), 1.0, Color("#7c3aed"), 1.9)
			add_cyl(root, 0.45, 1.28, 3.0, Vector3(0.0, 1.65, 0.0), robe_mat, 8)
			add_box(root, Vector3(1.85, 1.35, 1.0), Vector3(0.0, 3.45, 0.0), robe_mat)
			add_sphere(root, 0.50, Vector3(0.0, 4.55, 0.0), robe_mat)
			add_sphere(root, 0.10, Vector3(-0.18, 4.58, -0.46), void_mat)
			add_sphere(root, 0.10, Vector3(0.18, 4.58, -0.46), void_mat)
			for s: float in [-1.0, 1.0]:
				add_cyl(root, 0.04, 0.20, 1.75, Vector3(s * 0.55, 5.25, 0.12), void_mat, 6).rotation_degrees = Vector3(20.0, 0.0, s * -26.0)
				add_box(root, Vector3(0.45, 2.3, 0.18), Vector3(s * 1.45, 2.95, 0.45), robe_mat, Vector3(14.0, 0.0, s * 22.0))
			_add_boss_halo(root, 3.6, 1.15, 2.3, 2.58, Color("#9b6bff"))
		"lotus_immortal":
			var lotus_node: Node3D = build_giant_lotus(1.35, Color("#f49cb8"))
			lotus_node.position = Vector3(0.0, 0.25, 0.0)
			root.add_child(lotus_node)
			var robe_mat: ShaderMaterial = make_toon_mat(Color("#e8f7f2"), 0, 1.0, true, Color("#7ef5dc"), 0.55)
			var jade_mat: ShaderMaterial = make_toon_mat(Color("#2ca898"), 0, 1.0, true, Color("#9effef"), 0.7, Color("#26a896"), 0.65)
			var gold_l: ShaderMaterial = make_toon_mat(Color("#f0c850"), 0, 1.0, false, Color("#fff8d6"), 1.0, Color("#e0b23a"), 1.35)
			var eye_j: ShaderMaterial = make_toon_mat(Color("#48f2dc"), 0, 1.0, false, Color.WHITE, 1.0, Color("#24d4c2"), 1.6)
			add_cyl(root, 0.42, 0.92, 2.5, Vector3(0.0, 2.05, 0.0), robe_mat, 12)
			add_cyl(root, 0.52, 0.42, 1.1, Vector3(0.0, 3.45, 0.0), jade_mat, 12)
			# Pearl collar & luminous chest lotus core
			var collar_mi: MeshInstance3D = MeshInstance3D.new()
			collar_mi.mesh = get_torus_mesh(0.42, 0.52, 24, 12)
			collar_mi.position = Vector3(0.0, 3.92, 0.0)
			collar_mi.material_override = gold_l
			root.add_child(collar_mi)
			add_sphere(root, 0.20, Vector3(0.0, 3.38, -0.46), eye_j, Vector3(1.0, 1.0, 0.45))
			# Serene eyes & golden forehead lotus crest
			add_sphere(root, 0.42, Vector3(0.0, 4.35, 0.0), make_toon_mat(Color("#f7dfd0"), 0, 1.0, true))
			add_sphere(root, 0.065, Vector3(-0.14, 4.38, -0.39), eye_j)
			add_sphere(root, 0.065, Vector3(0.14, 4.38, -0.39), eye_j)
			add_cyl(root, 0.04, 0.16, 0.42, Vector3(0.0, 4.78, -0.22), gold_l, 6)
			add_box(root, Vector3(0.22, 2.6, 0.08), Vector3(-1.15, 2.9, 0.55), jade_mat, Vector3(12.0, 0.0, -18.0))
			add_box(root, Vector3(0.22, 2.6, 0.08), Vector3(1.15, 2.9, 0.55), jade_mat, Vector3(12.0, 0.0, 18.0))
			_add_boss_halo(root, 3.9, 0.95, 1.95, 2.18, Color("#4ef2de"))
		"celestial_general":
			var gold_arm: ShaderMaterial = make_toon_mat(Color("#d9a838"), 0, 1.0, true, Color("#fff2b0"), 0.68, Color("#b8801e"), 0.32, 0.78, 0.25)
			var red_cloak: ShaderMaterial = make_toon_mat(Color("#b83328"), 0, 1.0, true, Color("#ffae8a"), 0.4)
			var sun_glow: ShaderMaterial = make_toon_mat(Color("#ffe985"), 0, 1.0, false, Color.WHITE, 1.0, Color("#ffd147"), 1.9)
			add_cyl(root, 0.72, 0.96, 2.25, Vector3(0.0, 1.25, 0.0), gold_arm, 10)
			add_box(root, Vector3(2.05, 1.65, 1.2), Vector3(0.0, 3.05, 0.0), gold_arm)
			# Broad golden pauldrons & chest sun-disk emblem
			add_sphere(root, 0.52, Vector3(-1.32, 3.62, 0.0), gold_arm, Vector3(1.18, 0.80, 1.0))
			add_sphere(root, 0.52, Vector3(1.32, 3.62, 0.0), gold_arm, Vector3(1.18, 0.80, 1.0))
			add_cyl(root, 0.38, 0.38, 0.14, Vector3(0.0, 3.22, -0.62), sun_glow, 14).rotation_degrees = Vector3(90.0, 0.0, 0.0)
			add_box(root, Vector3(1.9, 3.4, 0.24), Vector3(0.0, 2.35, 0.76), red_cloak, Vector3(10.0, 0.0, 0.0))
			# Helmet, winged crest & blazing gold eyes facing -Z
			add_sphere(root, 0.50, Vector3(0.0, 4.35, 0.0), gold_arm)
			add_sphere(root, 0.085, Vector3(-0.17, 4.36, -0.46), sun_glow)
			add_sphere(root, 0.085, Vector3(0.17, 4.36, -0.46), sun_glow)
			add_box(root, Vector3(0.12, 0.55, 0.32), Vector3(-0.56, 4.72, 0.0), sun_glow, Vector3(15.0, 0.0, 28.0))
			add_box(root, Vector3(0.12, 0.55, 0.32), Vector3(0.56, 4.72, 0.0), sun_glow, Vector3(15.0, 0.0, -28.0))
			add_cyl(root, 0.04, 0.22, 1.4, Vector3(0.0, 5.2, 0.0), red_cloak, 8)
			add_cyl(root, 0.07, 0.07, 5.2, Vector3(1.55, 2.8, -0.5), gold_arm, 8).rotation_degrees = Vector3(-16.0, 0.0, -8.0)
			add_box(root, Vector3(0.85, 0.42, 0.14), Vector3(1.82, 4.85, -1.1), sun_glow)
			_add_boss_halo(root, 3.8, 1.05, 2.25, 2.52, Color("#ffd458"))
		"thunder_deity":
			var armor_mat: ShaderMaterial = make_toon_mat(Color("#3b2e66"), 0, 1.0, true, Color("#c7a8ff"), 0.65, Color("#241b45"), 0.28, 0.55, 0.3)
			var gold_mat: ShaderMaterial = make_toon_mat(Color("#d9af48"), 0, 1.0, true, Color("#fff2b0"), 0.6, Color("#b88824"), 0.25, 0.72, 0.28)
			var volt_mat: ShaderMaterial = make_toon_mat(Color("#c496ff"), 0, 1.0, false, Color.WHITE, 1.0, Color("#9654ff"), 2.0)
			add_cyl(root, 0.72, 0.98, 2.35, Vector3(0.0, 1.25, 0.0), armor_mat, 10)
			add_box(root, Vector3(2.15, 1.65, 1.25), Vector3(0.0, 3.15, 0.0), armor_mat)
			# Broad pauldrons & chest lightning emblem
			add_box(root, Vector3(0.82, 0.56, 0.90), Vector3(-1.38, 3.66, 0.0), gold_mat, Vector3(0.0, 0.0, 18.0))
			add_box(root, Vector3(0.82, 0.56, 0.90), Vector3(1.38, 3.66, 0.0), gold_mat, Vector3(0.0, 0.0, -18.0))
			add_box(root, Vector3(0.24, 0.82, 0.16), Vector3(0.0, 3.22, -0.66), volt_mat, Vector3(0.0, 0.0, 22.0))
			# Electric violet eyes & golden thunder crown
			add_sphere(root, 0.52, Vector3(0.0, 4.45, 0.0), gold_mat)
			add_sphere(root, 0.09, Vector3(-0.18, 4.46, -0.48), volt_mat)
			add_sphere(root, 0.09, Vector3(0.18, 4.46, -0.48), volt_mat)
			for cx: float in [-0.28, 0.0, 0.28]:
				add_cyl(root, 0.03, 0.10, 0.55 if cx == 0.0 else 0.38, Vector3(cx, 5.05, -0.05), gold_mat, 6)
			add_cyl(root, 0.07, 0.07, 5.2, Vector3(1.65, 2.9, -0.45), volt_mat, 8)
			_add_boss_halo(root, 3.8, 1.15, 2.35, 2.60, Color("#b488ff"))
			for i: int in range(6):
				var a: float = float(i) * TAU / 6.0
				add_sphere(root, 0.30, Vector3(cos(a) * 2.5, 3.8 + sin(a) * 2.5, 1.15), volt_mat)
		"chaos_progenitor":
			var dark_mat: ShaderMaterial = make_toon_mat(Color("#1f1d2b"), 0, 1.0, true, Color("#f2cf70"), 0.75, Color("#181624"), 0.32, 0.62, 0.28)
			var gold_mat: ShaderMaterial = make_toon_mat(Color("#f0c850"), 0, 1.0, false, Color("#fff8cc"), 1.0, Color("#e0ae38"), 1.45, 0.78, 0.22)
			var white_mat: ShaderMaterial = make_toon_mat(Color("#f5f2e6"), 0, 1.0, false, Color.WHITE, 1.0, Color("#e8e0cc"), 1.1)
			add_cyl(root, 0.78, 1.35, 2.9, Vector3(0.0, 1.55, 0.0), dark_mat, 12)
			add_box(root, Vector3(2.45, 1.85, 1.35), Vector3(0.0, 3.55, 0.0), dark_mat)
			# Floating gold shoulder pauldrons & glowing chest Taiji emblem
			add_sphere(root, 0.56, Vector3(-1.62, 4.18, 0.0), gold_mat, Vector3(1.2, 0.75, 1.0))
			add_sphere(root, 0.56, Vector3(1.62, 4.18, 0.0), gold_mat, Vector3(1.2, 0.75, 1.0))
			add_cyl(root, 0.48, 0.48, 0.14, Vector3(0.0, 3.60, -0.70), white_mat, 16).rotation_degrees = Vector3(90.0, 0.0, 0.0)
			add_sphere(root, 0.20, Vector3(-0.18, 3.60, -0.76), gold_mat)
			add_sphere(root, 0.20, Vector3(0.18, 3.60, -0.76), dark_mat)
			# Radiant eyes & triple-peak golden deity crown
			add_sphere(root, 0.58, Vector3(0.0, 4.95, 0.0), gold_mat)
			add_sphere(root, 0.10, Vector3(-0.20, 4.98, -0.54), white_mat)
			add_sphere(root, 0.10, Vector3(0.20, 4.98, -0.54), white_mat)
			for cx: float in [-0.36, 0.0, 0.36]:
				add_cyl(root, 0.03, 0.12, 0.85 if cx == 0.0 else 0.58, Vector3(cx, 5.72, -0.05), gold_mat, 6)
			_add_boss_halo(root, 3.9, 1.25, 2.75, 3.15, Color("#f0c850"))
			_add_boss_halo(root, 3.9, 1.25, 1.85, 2.15, Color("#f5f2e6"))
			for i: int in range(4):
				var ang: float = float(i) * TAU / 4.0 + 0.4
				var sw: Node3D = build_sword_mesh(Color("#ffdf70"), Color("#fff6d4"))
				sw.scale = Vector3.ONE * 1.9
				sw.position = Vector3(cos(ang) * 2.95, 3.9 + sin(ang) * 2.25, 1.1)
				sw.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(ang) - 90.0)
				root.add_child(sw)
			add_sphere(root, 0.38, Vector3(-1.35, 3.9, 1.25), white_mat)
			add_sphere(root, 0.38, Vector3(1.35, 3.9, 1.25), dark_mat)
		"spirit_wolf":
			var fur_mat: ShaderMaterial = make_toon_mat(Color("#2d4756"), 0, 1.0, true, Color("#60e4d8"), 0.52)
			var mane_mat: ShaderMaterial = make_toon_mat(Color("#4ed6cc"), 0, 1.0, false, Color("#9efffa"), 0.9, Color("#24ada3"), 0.55)
			add_box(root, Vector3(0.68, 0.56, 1.45), Vector3(0.0, 0.78, 0.0), fur_mat)
			add_sphere(root, 0.36, Vector3(0.0, 1.02, -0.78), mane_mat, Vector3(1.15, 1.0, 1.05))
			add_box(root, Vector3(0.38, 0.32, 0.58), Vector3(0.0, 1.04, -1.18), fur_mat)
			add_cyl(root, 0.02, 0.09, 0.28, Vector3(-0.14, 1.32, -0.92), mane_mat, 6)
			add_cyl(root, 0.02, 0.09, 0.28, Vector3(0.14, 1.32, -0.92), mane_mat, 6)
			for lx: float in [-0.24, 0.24]:
				for lz: float in [-0.52, 0.52]:
					add_cyl(root, 0.08, 0.06, 0.58, Vector3(lx, 0.30, lz), fur_mat, 8)
			add_box(root, Vector3(0.18, 0.18, 0.72), Vector3(0.0, 0.95, 0.95), mane_mat, Vector3(25.0, 0.0, 0.0))
		"bamboo_mantis":
			var b_mat: ShaderMaterial = make_toon_mat(Color("#2e8050"), 0, 1.0, true, Color("#96ffc2"), 0.52)
			var blade_mat: ShaderMaterial = make_toon_mat(Color("#7cf29e"), 0, 1.0, true, Color("#d4ffde"), 0.7, Color("#3ad472"), 0.45)
			add_box(root, Vector3(0.55, 0.52, 1.15), Vector3(0.0, 0.72, 0.1), b_mat)
			add_cyl(root, 0.16, 0.22, 0.85, Vector3(0.0, 1.25, -0.35), b_mat, 8).rotation_degrees = Vector3(-22.0, 0.0, 0.0)
			add_sphere(root, 0.22, Vector3(0.0, 1.68, -0.58), b_mat)
			add_box(root, Vector3(0.12, 0.82, 0.30), Vector3(-0.46, 1.18, -0.78), blade_mat, Vector3(-42.0, 0.0, -14.0))
			add_box(root, Vector3(0.12, 0.82, 0.30), Vector3(0.46, 1.18, -0.78), blade_mat, Vector3(-42.0, 0.0, 14.0))
		"sword_puppet":
			var rust_mat: ShaderMaterial = make_toon_mat(Color("#6b4c38"), 0, 1.0, true, Color("#ffa868"), 0.45, Color.BLACK, 0.0, 0.45, 0.55)
			var glow_mat: ShaderMaterial = make_toon_mat(Color("#ff8438"), 0, 1.0, false, Color("#ffd199"), 1.0, Color("#e85b24"), 1.4)
			add_cyl(root, 0.34, 0.44, 1.35, Vector3(0.0, 0.95, 0.0), rust_mat, 8)
			add_sphere(root, 0.26, Vector3(0.0, 1.85, 0.0), rust_mat)
			add_box(root, Vector3(0.28, 0.08, 0.1), Vector3(0.0, 1.86, -0.24), glow_mat)
			var sw: Node3D = build_sword_mesh(Color("#d98b54"), Color("#8c6238"))
			sw.scale = Vector3.ONE * 1.15
			sw.position = Vector3(0.55, 1.1, -0.25)
			sw.rotation_degrees = Vector3(-30.0, 0.0, -12.0)
			root.add_child(sw)
		"magma_imp":
			var obs_mat: ShaderMaterial = make_toon_mat(Color("#362624"), 0, 1.0, true, Color("#ff8842"), 0.58)
			var lava_mat: ShaderMaterial = make_toon_mat(Color("#ff6224"), 0, 1.0, false, Color("#ffd685"), 1.0, Color("#ff4c14"), 1.9)
			add_sphere(root, 0.52, Vector3(0.0, 1.05, 0.0), obs_mat, Vector3(1.0, 1.15, 0.9))
			add_sphere(root, 0.32, Vector3(0.0, 1.72, -0.1), obs_mat)
			add_sphere(root, 0.16, Vector3(0.0, 1.12, -0.44), lava_mat)
			add_cyl(root, 0.02, 0.10, 0.48, Vector3(-0.22, 2.02, 0.0), lava_mat, 6).rotation_degrees = Vector3(10.0, 0.0, 22.0)
			add_cyl(root, 0.02, 0.10, 0.48, Vector3(0.22, 2.02, 0.0), lava_mat, 6).rotation_degrees = Vector3(10.0, 0.0, -22.0)
		"blood_fiend":
			var b_mat: ShaderMaterial = make_toon_mat(Color("#6b1e2e"), 0, 1.0, true, Color("#ff6b80"), 0.6)
			var claw_mat: ShaderMaterial = make_toon_mat(Color("#ff4258"), 0, 1.0, false, Color("#ffb0bc"), 1.0, Color("#e0243b"), 1.65)
			add_cyl(root, 0.28, 0.56, 1.5, Vector3(0.0, 1.02, 0.0), b_mat, 9)
			add_sphere(root, 0.30, Vector3(0.0, 1.92, -0.12), b_mat)
			add_box(root, Vector3(0.14, 0.78, 0.28), Vector3(-0.56, 1.28, -0.35), claw_mat, Vector3(-35.0, 0.0, -18.0))
			add_box(root, Vector3(0.14, 0.78, 0.28), Vector3(0.56, 1.28, -0.35), claw_mat, Vector3(-35.0, 0.0, 18.0))
		"frost_wraith":
			var ice_mat: ShaderMaterial = make_toon_mat(Color("#5fa8d8"), 0, 1.0, true, Color("#d6f2ff"), 0.75, Color("#3a7ea8"), 0.45)
			var core_mat: ShaderMaterial = make_toon_mat(Color("#bdf0ff"), 0, 1.0, false, Color.WHITE, 1.0, Color("#73d8ff"), 1.5)
			add_cyl(root, 0.24, 0.62, 1.55, Vector3(0.0, 1.12, 0.0), ice_mat, 6)
			add_sphere(root, 0.28, Vector3(0.0, 2.02, 0.0), ice_mat)
			add_cyl(root, 0.02, 0.14, 0.65, Vector3(-0.42, 1.55, 0.0), core_mat, 5).rotation_degrees = Vector3(0.0, 0.0, 28.0)
			add_cyl(root, 0.02, 0.14, 0.65, Vector3(0.42, 1.55, 0.0), core_mat, 5).rotation_degrees = Vector3(0.0, 0.0, -28.0)
		"thunder_guardian":
			var bronze_mat: ShaderMaterial = make_toon_mat(Color("#6b5231"), 0, 1.0, true, Color("#ffda75"), 0.48, Color.BLACK, 0.0, 0.6, 0.35)
			var core_mat: ShaderMaterial = make_toon_mat(Color("#a886ff"), 0, 1.0, false, Color("#d4c2ff"), 1.0, Color("#7c4eff"), 1.8)
			add_cyl(root, 0.46, 0.58, 1.35, Vector3(0.0, 1.15, 0.0), bronze_mat, 8)
			add_sphere(root, 0.34, Vector3(0.0, 2.08, 0.0), bronze_mat)
			add_sphere(root, 0.22, Vector3(0.0, 1.35, -0.44), core_mat)
			add_box(root, Vector3(0.55, 0.28, 0.42), Vector3(-0.68, 1.65, 0.0), bronze_mat)
			add_box(root, Vector3(0.55, 0.28, 0.42), Vector3(0.68, 1.65, 0.0), bronze_mat)
			add_cyl(root, 0.04, 0.04, 2.65, Vector3(0.88, 1.35, -0.22), core_mat, 8)
		_:
			# ink_wraith
			var ink_mat: ShaderMaterial = make_toon_mat(Color("#252d36"), 0, 1.0, true, Color("#8b6ee6"), 0.58)
			var glow_mat: ShaderMaterial = make_toon_mat(Color("#ff5247"), 0, 1.0, false, Color("#ff9885"), 1.0, Color("#ff3b30"), 1.9)
			add_cyl(root, 0.22, 0.58, 1.55, Vector3(0.0, 1.05, 0.0), ink_mat, 10)
			add_sphere(root, 0.28, Vector3(0.0, 1.88, 0.0), ink_mat)
			add_sphere(root, 0.06, Vector3(-0.09, 1.88, -0.25), glow_mat)
			add_sphere(root, 0.06, Vector3(0.09, 1.88, -0.25), glow_mat)
			add_box(root, Vector3(0.10, 1.05, 0.22), Vector3(-0.56, 1.22, -0.15), ink_mat, Vector3(-18.0, 0.0, -24.0))
			add_box(root, Vector3(0.10, 1.05, 0.22), Vector3(0.56, 1.22, -0.15), ink_mat, Vector3(-18.0, 0.0, 24.0))

	root.scale = Vector3.ONE * scale_mult
	return root

static func build_hip_gable_roof(width: float, depth: float, height: float, roof_color: Color, gold_color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var roof_mat: ShaderMaterial = make_toon_mat(roof_color, 2, 1.15, true, Color(0.68, 0.94, 0.92), 0.35, Color.BLACK, 0.0, 0.15, 0.45)
	var ridge_mat: ShaderMaterial = make_toon_mat(gold_color, 0, 1.0, true, Color(1.0, 0.93, 0.65), 0.5, gold_color, 0.18, 0.72, 0.28)
	# Layered stepped curved eaves
	var layers: int = 5
	for i: int in range(layers):
		var t: float = float(i) / float(layers - 1)
		var lw: float = lerpf(width, width * 0.46, t)
		var ld: float = lerpf(depth, 1.35, t * t * 0.92 + t * 0.08)
		var lh: float = height / float(layers) + 0.12
		var ly: float = float(i) * (height / float(layers)) + lh * 0.4
		add_box(root, Vector3(lw, lh, ld), Vector3(0.0, ly, 0.0), roof_mat)
	# Main ridge + upturned golden chiwen finials
	add_box(root, Vector3(width * 0.52, 0.38, 0.42), Vector3(0.0, height + 0.15, 0.0), ridge_mat)
	add_box(root, Vector3(0.42, 0.95, 0.42), Vector3(-width * 0.27, height + 0.48, 0.0), ridge_mat, Vector3(0.0, 0.0, 16.0))
	add_box(root, Vector3(0.42, 0.95, 0.42), Vector3(width * 0.27, height + 0.48, 0.0), ridge_mat, Vector3(0.0, 0.0, -16.0))
	# Upturned corner eave tips
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			add_box(
				root,
				Vector3(1.15, 0.22, 0.36),
				Vector3(sx * (width * 0.5 + 0.35), 0.26, sz * (depth * 0.5 + 0.15)),
				ridge_mat,
				Vector3(0.0, sx * sz * -24.0, sx * 22.0)
			)
	return root

static func build_palace_structure(
	width: float,
	depth: float,
	height: float,
	roof_color: Color,
	wall_color: Color,
	pillar_color: Color,
	plaque_text: String,
	two_tier: bool = true
) -> Node3D:
	var root: Node3D = Node3D.new()
	var stone_mat: ShaderMaterial = make_toon_mat(Color("#e4dfd1"), 1, 0.75, true)
	var trim_mat: ShaderMaterial = make_toon_mat(Color("#c9a042"), 0, 1.0, true, Color(1.0, 0.94, 0.68), 0.45, Color("#c9a042"), 0.12, 0.65, 0.3)
	var wall_mat: ShaderMaterial = make_toon_mat(wall_color, 0, 1.0, true)
	var pillar_mat: ShaderMaterial = make_toon_mat(pillar_color, 0, 1.0, true, Color(1.0, 0.72, 0.62), 0.3)
	var lattice_mat: ShaderMaterial = make_toon_mat(Color("#ffdf94"), 0, 1.0, true, Color(1.0, 0.90, 0.65), 0.4, Color("#f2b44b"), 0.72)
	var lantern_mat: ShaderMaterial = make_toon_mat(Color("#ff7b52"), 0, 1.0, false, Color("#ffd199"), 0.9, Color("#ff6136"), 1.6)

	# Stepped plinth base (proud non-coplanar molding prevents Z-fighting!)
	var plinth_h: float = 1.6
	add_box(root, Vector3(width + 5.8, plinth_h, depth + 5.4), Vector3(0.0, plinth_h * 0.5, 0.0), stone_mat)
	add_box(root, Vector3(width + 6.1, 0.24, depth + 5.7), Vector3(0.0, plinth_h + 0.08, 0.0), trim_mat)
	# Front grand stairs facing +Z
	for s: int in range(4):
		var sh: float = plinth_h * float(4 - s) / 4.0
		var sz_pos: float = (depth + 5.4) * 0.5 + 0.9 + float(s) * 1.15
		add_box(root, Vector3(7.6, sh, 1.25), Vector3(0.0, sh * 0.5, sz_pos), stone_mat)

	# Main hall walls
	add_box(root, Vector3(width, height, depth), Vector3(0.0, plinth_h + height * 0.5, 0.0), wall_mat)

	# Glowing lattice doors & windows on front (+Z) face, proud of wall
	var front_z: float = depth * 0.5 + 0.14
	add_box(root, Vector3(4.2, height * 0.68, 0.24), Vector3(0.0, plinth_h + height * 0.34, front_z), lattice_mat)
	for wx: float in [-width * 0.30, width * 0.30]:
		add_box(root, Vector3(2.8, height * 0.42, 0.20), Vector3(wx, plinth_h + height * 0.50, front_z), lattice_mat)

	# Vermilion cylindrical entasis columns with drum stone bases
	var cols: int = 6 if width > 16.0 else 4
	for c: int in range(cols):
		var cx: float = lerpf(-width * 0.46, width * 0.46, float(c) / float(cols - 1))
		var cz: float = depth * 0.5 + 1.45
		add_cyl(root, 0.48, 0.54, 0.44, Vector3(cx, plinth_h + 0.22, cz), stone_mat, 12)
		add_cyl(root, 0.30, 0.36, height, Vector3(cx, plinth_h + height * 0.5, cz), pillar_mat, 12)
		if c == 0 or c == cols - 1:
			add_sphere(root, 0.34, Vector3(cx, plinth_h + height - 1.25, cz + 0.52), lantern_mat, Vector3(0.85, 1.15, 0.85))

	# Lower hip-and-gable roof
	var r1: Node3D = build_hip_gable_roof(width + 6.4, depth + 5.8, 3.2, roof_color, Color("#d9a93c"))
	r1.position = Vector3(0.0, plinth_h + height - 0.15, 0.0)
	root.add_child(r1)

	if two_tier:
		var upper_h: float = 3.2
		add_box(root, Vector3(width * 0.66, upper_h, depth * 0.62), Vector3(0.0, plinth_h + height + 3.0 + upper_h * 0.35, 0.0), wall_mat)
		var r2: Node3D = build_hip_gable_roof(width * 0.82, depth * 0.78, 3.1, roof_color, Color("#e2b446"))
		r2.position = Vector3(0.0, plinth_h + height + 2.9 + upper_h * 0.75, 0.0)
		root.add_child(r2)

	# Gilded plaque facing +Z
	if not plaque_text.is_empty():
		var plaque_z: float = depth * 0.5 + 1.88
		add_box(root, Vector3(4.6, 1.35, 0.22), Vector3(0.0, plinth_h + height - 0.65, plaque_z), make_toon_mat(Color("#253036"), 0, 1.0, true))
		add_box(root, Vector3(4.85, 1.52, 0.14), Vector3(0.0, plinth_h + height - 0.65, plaque_z - 0.08), trim_mat)
		var p_lbl: Label3D = Label3D.new()
		p_lbl.text = plaque_text
		p_lbl.position = Vector3(0.0, plinth_h + height - 0.65, plaque_z + 0.18)
		p_lbl.font = get_cjk_font()
		p_lbl.font_size = 54
		p_lbl.pixel_size = 0.014
		p_lbl.modulate = Color("#ffde7a")
		p_lbl.outline_modulate = Color("#20140a")
		p_lbl.outline_size = 10
		root.add_child(p_lbl)

	# Solid collider for main body
	add_collider_box(root, Vector3(width + 1.2, plinth_h + height + 2.0, depth + 1.2), Vector3(0.0, (plinth_h + height) * 0.5, 0.0))
	return root

static func build_paifang_gate(title: String) -> Node3D:
	var root: Node3D = Node3D.new()
	var pillar_mat: ShaderMaterial = make_toon_mat(Color("#a83328"), 0, 1.0, true)
	var stone_mat: ShaderMaterial = make_toon_mat(Color("#e2ddd0"), 1, 0.8, true)
	var roof_color: Color = Color("#1e6f6e")
	var gold_mat: ShaderMaterial = make_toon_mat(Color("#d9aa3e"), 0, 1.0, true, Color(1.0, 0.92, 0.64), 0.45, Color("#d9aa3e"), 0.15, 0.65, 0.3)

	for px: float in [-4.8, -2.5, 2.5, 4.8]:
		add_box(root, Vector3(0.95, 0.72, 1.15), Vector3(px, 0.36, 0.0), stone_mat)
		var h: float = 5.6 if absf(px) < 3.0 else 4.6
		add_cyl(root, 0.28, 0.32, h, Vector3(px, 0.72 + h * 0.5, 0.0), pillar_mat, 12)
		add_collider_box(root, Vector3(0.95, h, 0.95), Vector3(px, h * 0.5, 0.0))
	add_box(root, Vector3(5.6, 0.68, 0.55), Vector3(0.0, 5.1, 0.0), pillar_mat)
	var main_roof: Node3D = build_hip_gable_roof(7.6, 2.4, 1.45, roof_color, Color("#e2b446"))
	main_roof.position = Vector3(0.0, 5.85, 0.0)
	root.add_child(main_roof)
	for side: float in [-1.0, 1.0]:
		var sr: Node3D = build_hip_gable_roof(3.4, 2.0, 1.05, roof_color, Color("#e2b446"))
		sr.position = Vector3(side * 3.65, 4.85, 0.0)
		root.add_child(sr)
	# Plaque facing +Z and -Z
	add_box(root, Vector3(3.1, 0.95, 0.72), Vector3(0.0, 5.25, 0.0), gold_mat)
	for zsign: float in [-1.0, 1.0]:
		var lbl: Label3D = Label3D.new()
		lbl.text = title
		lbl.position = Vector3(0.0, 5.25, zsign * 0.44)
		if zsign < 0.0:
			lbl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		lbl.font = get_cjk_font()
		lbl.font_size = 48
		lbl.pixel_size = 0.012
		lbl.modulate = Color("#201a14")
		lbl.outline_modulate = Color("#ffeaad")
		lbl.outline_size = 8
		root.add_child(lbl)
	return root

static func build_octagonal_pavilion() -> Node3D:
	var root: Node3D = Node3D.new()
	var stone_mat: ShaderMaterial = make_toon_mat(Color("#e4dfd1"), 1, 0.9, true)
	var pillar_mat: ShaderMaterial = make_toon_mat(Color("#a83328"), 0, 1.0, true)
	var roof_mat: ShaderMaterial = make_toon_mat(Color("#1f7a76"), 2, 1.2, true, Color(0.66, 0.95, 0.92), 0.35)
	var gold_mat: ShaderMaterial = make_toon_mat(Color("#e6b84c"), 0, 1.0, true, Color(1.0, 0.92, 0.65), 0.6, Color("#e6b84c"), 0.25, 0.75, 0.25)

	add_cyl(root, 3.6, 3.85, 0.55, Vector3(0.0, 0.275, 0.0), stone_mat, 8)
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0
		var px: float = cos(a) * 2.85
		var pz: float = sin(a) * 2.85
		add_cyl(root, 0.16, 0.19, 3.55, Vector3(px, 0.55 + 1.775, pz), pillar_mat, 10)
	add_cyl(root, 0.25, 4.75, 2.75, Vector3(0.0, 0.55 + 3.55 + 1.25, 0.0), roof_mat, 8)
	add_sphere(root, 0.36, Vector3(0.0, 6.95, 0.0), gold_mat)
	return root

static func build_pine_tree(scale_mult: float = 1.0) -> Node3D:
	var root: Node3D = Node3D.new()
	var bark_mat: ShaderMaterial = make_toon_mat(Color("#544034"), 0, 1.0, true)
	var leaf_mat: ShaderMaterial = make_toon_mat(Color("#2a6856"), 0, 1.0, true, Color("#73dfc2"), 0.38)
	var leaf_hi_mat: ShaderMaterial = make_toon_mat(Color("#3a836b"), 0, 1.0, true, Color("#96f2d8"), 0.42)
	add_cyl(root, 0.18, 0.34, 3.8, Vector3(0.0, 1.9, 0.0), bark_mat, 8).rotation_degrees = Vector3(5.0, 0.0, -7.0)
	add_sphere(root, 1.45, Vector3(0.25, 4.2, 0.0), leaf_mat, Vector3(1.55, 0.42, 1.35))
	add_sphere(root, 1.15, Vector3(-0.95, 3.65, 0.45), leaf_hi_mat, Vector3(1.35, 0.38, 1.2))
	add_sphere(root, 1.05, Vector3(0.85, 4.95, -0.35), leaf_hi_mat, Vector3(1.25, 0.38, 1.15))
	add_sphere(root, 0.85, Vector3(-0.1, 5.55, 0.1), leaf_mat, Vector3(1.15, 0.40, 1.05))
	root.scale = Vector3.ONE * scale_mult
	return root

static func build_karst_peak(height: float, radius: float, tint: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var rock_mat: ShaderMaterial = make_toon_mat(tint, 0, 1.0, false, Color(0.75, 0.90, 0.89), 0.25, Color.BLACK, 0.0, 0.0, 0.88)
	var cap_mat: ShaderMaterial = make_toon_mat(Color("#3d7567"), 0, 1.0, false, Color(0.72, 0.94, 0.86), 0.32)
	var p1: MeshInstance3D = add_cyl(root, radius * 0.28, radius, height, Vector3(0.0, height * 0.5, 0.0), rock_mat, 7)
	p1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p2: MeshInstance3D = add_cyl(root, radius * 0.08, radius * 0.48, height * 0.22, Vector3(0.0, height * 0.92, 0.0), cap_mat, 7)
	p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func build_arched_bridge(length: float, width: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var stone_mat: ShaderMaterial = make_toon_mat(Color("#dcd7c8"), 1, 0.9, true)
	var rail_mat: ShaderMaterial = make_toon_mat(Color("#c49d46"), 0, 1.0, true)
	var segs: int = 7
	for i: int in range(segs):
		var t: float = float(i) / float(segs - 1) - 0.5
		var z: float = t * length
		var arch_y: float = (1.0 - (t * 2.0) * (t * 2.0)) * 0.55
		add_box(root, Vector3(width, 0.36, length / float(segs) + 0.55), Vector3(0.0, arch_y - 0.14, z), stone_mat)
		for sx: float in [-1.0, 1.0]:
			add_box(root, Vector3(0.24, 0.78, 0.24), Vector3(sx * (width * 0.48), arch_y + 0.42, z), rail_mat)
	# Keep central ground passable cleanly (CharacterBody3D steps up easily onto gentle arch or flat deck)
	add_collider_box(root, Vector3(width, 0.28, length), Vector3(0.0, 0.02, 0.0))
	return root

static func build_bamboo_cluster(scale_mult: float = 1.0) -> Node3D:
	var root: Node3D = Node3D.new()
	var stalk_mat: ShaderMaterial = make_toon_mat(Color("#2d7a4c"), 0, 1.0, true, Color("#96f2b4"), 0.42)
	var node_mat: ShaderMaterial = make_toon_mat(Color("#1d5434"), 0, 1.0, false)
	var leaf_mat: ShaderMaterial = make_toon_mat(Color("#4ca86c"), 0, 1.0, false, Color("#aef5c2"), 0.45)
	var offsets: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.75, 0.0, 0.45), Vector3(-0.68, 0.0, -0.35), Vector3(0.35, 0.0, -0.82)]
	for i: int in range(offsets.size()):
		var h: float = 8.5 + float(i % 3) * 2.2
		var p: Vector3 = offsets[i]
		add_cyl(root, 0.14, 0.20, h, Vector3(p.x, h * 0.5, p.z), stalk_mat, 8)
		for ny: float in [2.2, 4.4, 6.6]:
			if ny < h:
				add_cyl(root, 0.22, 0.22, 0.14, Vector3(p.x, ny, p.z), node_mat, 8)
		add_sphere(root, 1.15, Vector3(p.x + 0.35, h - 0.5, p.z), leaf_mat, Vector3(1.5, 0.34, 1.15))
	root.scale = Vector3.ONE * scale_mult
	return root

static func build_giant_sword_monument(scale_mult: float = 1.0, glow_color: Color = Color("#e06d32")) -> Node3D:
	var root: Node3D = Node3D.new()
	var rock_mat: ShaderMaterial = make_toon_mat(Color("#544038"), 0, 1.0, true, glow_color.lightened(0.25), 0.35)
	var sw: Node3D = build_sword_mesh(glow_color, Color("#c99d4a"))
	sw.scale = Vector3(3.2, 6.8, 3.2)
	sw.position = Vector3(0.0, 8.6, 0.0)
	sw.rotation_degrees = Vector3(175.0, 18.0, 5.0)
	root.add_child(sw)
	add_cyl(root, 1.8, 2.8, 1.8, Vector3(0.0, 0.9, 0.0), rock_mat, 7)
	root.scale = Vector3.ONE * scale_mult
	return root

static func build_lava_spire(height: float = 12.0, radius: float = 3.2) -> Node3D:
	var root: Node3D = Node3D.new()
	var obs_mat: ShaderMaterial = make_toon_mat(Color("#382420"), 0, 1.0, true, Color("#ff8842"), 0.5)
	var lava_mat: ShaderMaterial = make_toon_mat(Color("#ff6224"), 0, 1.0, false, Color("#ffd478"), 1.0, Color("#f04d18"), 1.8)
	add_cyl(root, radius * 0.18, radius, height, Vector3(0.0, height * 0.5, 0.0), obs_mat, 7)
	add_cyl(root, radius * 0.24, radius * 0.52, height * 0.36, Vector3(0.0, height * 0.28, 0.0), lava_mat, 7)
	return root

static func build_bone_arch(width: float = 9.0, height: float = 6.5) -> Node3D:
	var root: Node3D = Node3D.new()
	var bone_mat: ShaderMaterial = make_toon_mat(Color("#dcd2c8"), 0, 1.0, true, Color("#ffb0bc"), 0.3)
	var flag_mat: ShaderMaterial = make_toon_mat(Color("#a82034"), 0, 1.0, true, Color("#ff6b80"), 0.5, Color("#781424"), 0.4)
	for sx: float in [-1.0, 1.0]:
		add_cyl(root, 0.22, 0.52, height, Vector3(sx * width * 0.48, height * 0.5, 0.0), bone_mat, 8).rotation_degrees = Vector3(0.0, 0.0, sx * 14.0)
		add_box(root, Vector3(1.1, 2.8, 0.12), Vector3(sx * width * 0.62, height * 0.62, 0.0), flag_mat)
	add_box(root, Vector3(width * 0.92, 0.55, 0.55), Vector3(0.0, height - 0.3, 0.0), bone_mat)
	return root

static func build_demon_monolith(height: float = 10.0) -> Node3D:
	var root: Node3D = Node3D.new()
	var stone_mat: ShaderMaterial = make_toon_mat(Color("#362852"), 0, 1.0, true, Color("#b892ff"), 0.55)
	var rune_mat: ShaderMaterial = make_toon_mat(Color("#9e66ff"), 0, 1.0, false, Color("#e4d4ff"), 1.0, Color("#7e3af2"), 1.9)
	add_box(root, Vector3(1.9, height, 1.3), Vector3(0.0, height * 0.5, 0.0), stone_mat, Vector3(0.0, 0.0, 4.0))
	add_box(root, Vector3(0.42, height * 0.68, 1.48), Vector3(0.0, height * 0.52, 0.0), rune_mat, Vector3(0.0, 0.0, 4.0))
	return root

static func build_frost_crystal(height: float = 9.0, radius: float = 2.4) -> Node3D:
	var root: Node3D = Node3D.new()
	var ice_mat: ShaderMaterial = make_toon_mat(Color("#7ec8f2"), 0, 1.0, true, Color("#e8f8ff"), 0.85, Color("#49a0d6"), 0.55, 0.18, 0.22)
	var core_mat: ShaderMaterial = make_toon_mat(Color("#d4f4ff"), 0, 1.0, false, Color.WHITE, 1.0, Color("#8ce0ff"), 1.2)
	add_cyl(root, 0.08, radius * 0.68, height, Vector3(0.0, height * 0.5, 0.0), ice_mat, 6)
	add_cyl(root, 0.06, radius * 0.42, height * 0.62, Vector3(radius * 0.48, height * 0.3, 0.2), core_mat, 5).rotation_degrees = Vector3(12.0, 0.0, -24.0)
	add_cyl(root, 0.06, radius * 0.36, height * 0.54, Vector3(-radius * 0.42, height * 0.26, -0.2), core_mat, 5).rotation_degrees = Vector3(-10.0, 0.0, 22.0)
	return root

static func build_giant_lotus(scale_mult: float = 1.0, petal_color: Color = Color("#f49cb8")) -> Node3D:
	var root: Node3D = Node3D.new()
	var pad_mat: ShaderMaterial = make_toon_mat(Color("#2d8a78"), 0, 1.0, true, Color("#8cf2dc"), 0.45)
	var petal_mat: ShaderMaterial = make_toon_mat(petal_color, 0, 1.0, true, Color("#ffe8f0"), 0.65, petal_color, 0.45)
	var core_mat: ShaderMaterial = make_toon_mat(Color("#ffe066"), 0, 1.0, false, Color.WHITE, 1.0, Color("#f2be38"), 1.25)
	add_cyl(root, 2.2, 2.35, 0.22, Vector3(0.0, 0.11, 0.0), pad_mat, 14)
	for i: int in range(8):
		var a: float = float(i) * TAU / 8.0
		var p: MeshInstance3D = add_sphere(root, 0.72, Vector3(cos(a) * 1.15, 0.48, sin(a) * 1.15), petal_mat, Vector3(1.1, 0.58, 0.58))
		p.rotation_degrees = Vector3(0.0, -rad_to_deg(a), 24.0)
	add_sphere(root, 0.58, Vector3(0.0, 0.56, 0.0), core_mat, Vector3(1.0, 0.58, 1.0))
	root.scale = Vector3.ONE * scale_mult
	return root

static func build_celestial_pillar(height: float = 12.0, accent: Color = Color("#e0b244")) -> Node3D:
	var root: Node3D = Node3D.new()
	var marble_mat: ShaderMaterial = make_toon_mat(Color("#e8e0cf"), 1, 0.8, true, accent.lightened(0.3), 0.35)
	var gold_mat: ShaderMaterial = make_toon_mat(accent, 0, 1.0, false, Color("#fff6cc"), 0.9, accent, 0.85, 0.65, 0.25)
	add_cyl(root, 0.62, 0.78, height, Vector3(0.0, height * 0.5, 0.0), marble_mat, 10)
	add_box(root, Vector3(2.1, 0.75, 2.1), Vector3(0.0, 0.38, 0.0), gold_mat)
	add_box(root, Vector3(2.0, 0.62, 2.0), Vector3(0.0, height, 0.0), gold_mat)
	add_sphere(root, 0.58, Vector3(0.0, height + 1.0, 0.0), gold_mat)
	return root

static func build_breakable_jar(accent: Color = Color("#2b7a78")) -> Node3D:
	var root: Node3D = Node3D.new()
	var body_mat: ShaderMaterial = make_toon_mat(accent, 0, 1.0, true, Color("#fff3d1"), 0.5, accent, 0.25)
	var rim_mat: ShaderMaterial = make_toon_mat(Color("#e0b84c"), 0, 1.0, true, Color.WHITE, 0.6, Color("#d4a238"), 0.35)
	add_sphere(root, 0.52, Vector3(0.0, 0.54, 0.0), body_mat, Vector3(1.0, 1.18, 1.0))
	add_cyl(root, 0.34, 0.26, 0.22, Vector3(0.0, 1.08, 0.0), rim_mat, 10)
	add_sphere(root, 0.18, Vector3(0.0, 1.24, 0.0), rim_mat)
	return root

static func build_treasure_chest(accent: Color = Color("#e5b84b")) -> Node3D:
	var root: Node3D = Node3D.new()
	var wood_mat: ShaderMaterial = make_toon_mat(Color("#6b3f24"), 3, 1.2, true, Color("#ffd878"), 0.45)
	var gold_mat: ShaderMaterial = make_toon_mat(accent, 0, 1.0, true, Color("#fff8d6"), 0.85, accent, 0.65, 0.72, 0.24)
	add_box(root, Vector3(1.42, 0.82, 0.96), Vector3(0.0, 0.41, 0.0), wood_mat)
	add_box(root, Vector3(1.48, 0.26, 1.02), Vector3(0.0, 0.88, 0.0), gold_mat)
	add_box(root, Vector3(0.28, 0.34, 0.16), Vector3(0.0, 0.62, 0.52), gold_mat)
	var lbl: Label3D = make_label_3d("古宝箱 (F)", Vector3(0.0, 1.85, 0.0), 0.0085, Color("#fff2b0"), 34)
	root.add_child(lbl)
	return root

static func build_boss_bell_altar(boss_name: String, accent: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var stone_mat: ShaderMaterial = make_toon_mat(Color("#3f484e"), 1, 0.85, true)
	var bell_mat: ShaderMaterial = make_toon_mat(accent, 0, 1.0, true, Color("#fff0b5"), 0.78, accent, 0.55, 0.72, 0.28)
	add_cyl(root, 4.6, 5.2, 0.55, Vector3(0.0, 0.275, 0.0), stone_mat, 16)
	for sx: float in [-2.0, 2.0]:
		add_cyl(root, 0.22, 0.26, 4.2, Vector3(sx, 2.45, 0.0), stone_mat, 10)
	add_box(root, Vector3(4.8, 0.42, 0.55), Vector3(0.0, 4.55, 0.0), bell_mat)
	add_cyl(root, 0.58, 0.96, 1.75, Vector3(0.0, 3.05, 0.0), bell_mat, 14)
	var lbl: Label3D = make_label_3d("敲钟唤首领 · %s [F/B]" % boss_name, Vector3(0.0, 6.4, 0.0), 0.011, Color("#ffe9a6"), 40)
	lbl.name = "BellLabel"
	root.add_child(lbl)
	return root

static func build_mechanic_shrine(label_text: String, accent: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var glow_mat: ShaderMaterial = make_toon_mat(accent, 0, 1.0, false, accent.lightened(0.35), 1.0, accent, 1.35)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_torus_mesh(2.6, 3.05, 24, 12)
	mi.position = Vector3(0.0, 0.16, 0.0)
	mi.material_override = glow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var disc: MeshInstance3D = add_cyl(root, 2.35, 2.35, 0.08, Vector3(0.0, 0.08, 0.0), make_toon_mat(accent.darkened(0.35), 0, 1.0, false, accent, 0.7, accent, 0.48), 20)
	disc.name = "Disc"
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lbl: Label3D = make_label_3d(label_text, Vector3(0.0, 2.8, 0.0), 0.008, Color("#e8fffb"), 30)
	root.add_child(lbl)
	return root

static func build_return_portal(label_text: String, accent: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var ring_mat: ShaderMaterial = make_toon_mat(accent, 0, 1.0, false, Color("#d4fff9"), 1.0, accent, 1.65)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_torus_mesh(2.2, 2.55, 24, 12)
	mi.position = Vector3(0.0, 2.6, 0.0)
	mi.material_override = ring_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	add_cyl(root, 2.8, 3.2, 0.32, Vector3(0.0, 0.16, 0.0), make_toon_mat(Color("#dad4c6"), 1, 0.9, true), 16)
	var lbl: Label3D = make_label_3d(label_text, Vector3(0.0, 5.9, 0.0), 0.010, Color("#d8fff9"), 36)
	root.add_child(lbl)
	return root

static var _soft_particle_tex: ImageTexture = null

static func get_soft_particle_texture() -> ImageTexture:
	if _soft_particle_tex != null:
		return _soft_particle_tex
	var sz: int = 24
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_soft_particle_tex = ImageTexture.create_from_image(img)
	return _soft_particle_tex

static func build_ambient_weather_particles(weather_kind: String, area_extent: Vector3 = Vector3(54.0, 18.0, 54.0)) -> GPUParticles3D:
	var amount: int = 150
	var life: float = 5.5
	var col_a: Color = Color("#d8fff8")
	var col_b: Color = Color("#fff2c4")
	var dir: Vector3 = Vector3(0.35, 0.85, 0.25)
	var spread: float = 38.0
	var vel_min: float = 0.6
	var vel_max: float = 1.6
	var grav: Vector3 = Vector3(0.0, 0.05, 0.0)
	var quad_size: Vector2 = Vector2(0.38, 0.38)
	var billboard: bool = true
	var ang_vel: float = 0.0

	match weather_kind:
		"bamboo_leaves":
			amount = 190
			life = 6.2
			col_a = Color("#45c774")
			col_b = Color("#9ef2a6")
			dir = Vector3(0.75, -0.65, 0.32)
			spread = 28.0
			vel_min = 1.8
			vel_max = 3.6
			grav = Vector3(0.35, -0.6, 0.15)
			quad_size = Vector2(0.55, 0.20)
			billboard = false
			ang_vel = 95.0
		"demon_embers":
			amount = 240
			life = 3.8
			col_a = Color("#ff6224")
			col_b = Color("#ffd257")
			dir = Vector3(0.18, 1.0, 0.12)
			spread = 26.0
			vel_min = 2.8
			vel_max = 5.4
			grav = Vector3(0.15, 0.8, 0.1)
			quad_size = Vector2(0.42, 0.42)
		"immortal_snow":
			amount = 220
			life = 6.4
			col_a = Color("#eef9ff")
			col_b = Color("#a6e3ff")
			dir = Vector3(0.30, -1.0, 0.18)
			spread = 22.0
			vel_min = 2.2
			vel_max = 3.8
			grav = Vector3(0.12, -0.35, 0.08)
			quad_size = Vector2(0.38, 0.38)
		"immortal_petals":
			amount = 180
			life = 6.5
			col_a = Color("#ffb8cf")
			col_b = Color("#fff0f5")
			dir = Vector3(0.55, -0.78, 0.28)
			spread = 32.0
			vel_min = 1.2
			vel_max = 2.5
			grav = Vector3(0.22, -0.4, 0.12)
			quad_size = Vector2(0.46, 0.28)
			billboard = false
			ang_vel = 75.0
		"divine_stars":
			amount = 210
			life = 5.8
			col_a = Color("#ffe484")
			col_b = Color("#c0a6ff")
			dir = Vector3(0.10, 0.45, 0.10)
			spread = 68.0
			vel_min = 0.5
			vel_max = 1.4
			grav = Vector3(0.0, 0.06, 0.0)
			quad_size = Vector2(0.44, 0.44)
		"mortal_motes":
			amount = 150
			life = 5.4
			col_a = Color("#f5ecc8")
			col_b = Color("#7efcf0")
			dir = Vector3(0.28, 0.65, 0.22)
			spread = 45.0
			vel_min = 0.6
			vel_max = 1.5
			grav = Vector3(0.08, 0.04, 0.05)
			quad_size = Vector2(0.36, 0.36)
		_:
			# town_mist
			amount = 140
			life = 5.8
			col_a = Color("#d8fff8")
			col_b = Color("#fff2c4")
			dir = Vector3(0.25, 0.85, 0.20)
			spread = 42.0
			vel_min = 0.5
			vel_max = 1.4
			grav = Vector3(0.05, 0.05, 0.05)
			quad_size = Vector2(0.38, 0.38)

	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = area_extent * 0.5
	pmat.direction = dir.normalized()
	pmat.spread = spread
	pmat.initial_velocity_min = vel_min
	pmat.initial_velocity_max = vel_max
	pmat.gravity = grav
	pmat.scale_min = 0.65
	pmat.scale_max = 1.35
	if ang_vel > 0.0:
		pmat.angular_velocity_min = -ang_vel
		pmat.angular_velocity_max = ang_vel

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(col_a.r, col_a.g, col_a.b, 0.0),
		Color(col_a.r, col_a.g, col_a.b, 0.90),
		Color(col_b.r, col_b.g, col_b.b, 0.82),
		Color(col_b.r, col_b.g, col_b.b, 0.0),
	])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = grad
	pmat.color_ramp = ramp

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = get_soft_particle_texture()

	var qm: QuadMesh = QuadMesh.new()
	qm.size = quad_size
	qm.material = mat

	var gp: GPUParticles3D = GPUParticles3D.new()
	gp.name = "AmbientWeather_" + weather_kind
	gp.amount = amount
	gp.lifetime = life
	gp.preprocess = 2.5
	gp.visibility_aabb = AABB(Vector3(-85.0, -15.0, -85.0), Vector3(170.0, 65.0, 170.0))
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.process_material = pmat
	gp.draw_pass_1 = qm
	gp.emitting = true
	return gp
