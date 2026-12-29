class_name NprRigFactory
extends RefCounted

const TOON_SHADER: Shader = preload("res://shaders/npr_toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/toon_outline.gdshader")

static var _mat_cache: Dictionary = {}
static var _outline_mat: ShaderMaterial = null
static var _cjk_font: SystemFont = null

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
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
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
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = height
	cyl.radial_segments = segments
	mi.mesh = cyl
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
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 16
	sph.rings = 10
	mi.mesh = sph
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
		weapon_pivot.add_child(sword)

	# Floating immortal Realm Halo Ring behind back
	var aura_ring: Node3D = Node3D.new()
	aura_ring.position = Vector3(0.0, 1.38, 0.34)
	body.add_child(aura_ring)
	if is_hero:
		var halo_mi: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.52
		torus.outer_radius = 0.58
		torus.rings = 28
		torus.ring_segments = 12
		halo_mi.mesh = torus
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

static func build_monster_rig(kind: String, scale_mult: float = 1.0) -> Node3D:
	var root: Node3D = Node3D.new()
	if kind == "boss_primordial_dragon":
		var body_mat: ShaderMaterial = make_toon_mat(Color("#164a46"), 0, 1.0, true, Color("#5cdbc5"), 0.45, Color("#0d3330"), 0.14)
		var belly_mat: ShaderMaterial = make_toon_mat(Color("#c4a86e"), 0, 1.0, true, Color("#f2e0ad"), 0.32)
		var gold_mat: ShaderMaterial = make_toon_mat(Color("#d9a232"), 0, 1.0, true, Color("#ffe99a"), 0.55, Color("#b87f1a"), 0.32, 0.68, 0.26)
		var eye_mat: ShaderMaterial = make_toon_mat(Color("#ff4733"), 0, 1.0, false, Color("#ff8f70"), 0.9, Color("#ff2e1a"), 1.8)
		# Coiled serpentine dragon torso, golden belly plates & dorsal spine fins
		for i: int in range(7):
			var t: float = float(i)
			var y: float = 0.65 + t * 0.66
			var rad: float = 1.18 - t * 0.10
			var seg_x: float = sin(t * 0.92) * 0.95
			var seg_z: float = cos(t * 0.72) * 0.55
			add_sphere(root, rad, Vector3(seg_x, y, seg_z), body_mat, Vector3(1.12, 0.78, 0.92))
			add_box(root, Vector3(rad * 1.18, 0.22, 0.36), Vector3(seg_x, y, seg_z - rad * 0.62), belly_mat)
			add_cyl(root, 0.03, 0.16, 0.62, Vector3(seg_x, y + rad * 0.76, seg_z + 0.42), gold_mat, 5).rotation_degrees = Vector3(36.0, 0.0, 0.0)
		# Sculpted dragon skull, elongated snout, lower jaw, brow ridges & whiskers
		var hx: float = sin(6.0 * 0.92) * 0.35
		add_box(root, Vector3(1.42, 0.88, 1.48), Vector3(hx, 4.95, -0.35), body_mat)
		add_box(root, Vector3(0.96, 0.54, 1.38), Vector3(hx, 4.82, -1.48), body_mat)
		add_box(root, Vector3(0.84, 0.26, 1.18), Vector3(hx, 4.38, -1.36), belly_mat, Vector3(14.0, 0.0, 0.0))
		# Fierce glowing brows & amber eyes
		add_box(root, Vector3(0.52, 0.16, 0.62), Vector3(hx - 0.46, 5.26, -1.05), gold_mat, Vector3(10.0, 12.0, -18.0))
		add_box(root, Vector3(0.52, 0.16, 0.62), Vector3(hx + 0.46, 5.26, -1.05), gold_mat, Vector3(10.0, -12.0, 18.0))
		add_sphere(root, 0.16, Vector3(hx - 0.48, 5.06, -1.48), eye_mat, Vector3(1.0, 0.72, 1.0))
		add_sphere(root, 0.16, Vector3(hx + 0.48, 5.06, -1.48), eye_mat, Vector3(1.0, 0.72, 1.0))
		# Branching golden stag antlers & mane fins
		add_cyl(root, 0.04, 0.16, 1.75, Vector3(hx - 0.68, 5.98, 0.22), gold_mat, 8).rotation_degrees = Vector3(28.0, 0.0, 22.0)
		add_cyl(root, 0.04, 0.16, 1.75, Vector3(hx + 0.68, 5.98, 0.22), gold_mat, 8).rotation_degrees = Vector3(28.0, 0.0, -22.0)
		add_box(root, Vector3(0.18, 0.85, 0.55), Vector3(hx - 0.85, 5.15, -0.05), gold_mat, Vector3(0.0, 24.0, 28.0))
		add_box(root, Vector3(0.18, 0.85, 0.55), Vector3(hx + 0.85, 5.15, -0.05), gold_mat, Vector3(0.0, -24.0, -28.0))
		# Massive dragon whiskers
		add_cyl(root, 0.02, 0.045, 1.85, Vector3(hx - 0.72, 4.62, -1.85), gold_mat, 6).rotation_degrees = Vector3(18.0, 0.0, 72.0)
		add_cyl(root, 0.02, 0.045, 1.85, Vector3(hx + 0.72, 4.62, -1.85), gold_mat, 6).rotation_degrees = Vector3(18.0, 0.0, -72.0)
		# Massive divine halo ring behind boss
		var ring: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 2.65
		torus.outer_radius = 2.86
		ring.mesh = torus
		ring.position = Vector3(0.0, 3.6, 1.15)
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring.material_override = gold_mat
		root.add_child(ring)
	elif kind == "spirit_wolf":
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
	elif kind == "thunder_guardian":
		var bronze_mat: ShaderMaterial = make_toon_mat(Color("#6b5231"), 0, 1.0, true, Color("#ffda75"), 0.48, Color.BLACK, 0.0, 0.6, 0.35)
		var core_mat: ShaderMaterial = make_toon_mat(Color("#a886ff"), 0, 1.0, false, Color("#d4c2ff"), 1.0, Color("#7c4eff"), 1.8)
		add_cyl(root, 0.46, 0.58, 1.35, Vector3(0.0, 1.15, 0.0), bronze_mat, 8)
		add_sphere(root, 0.34, Vector3(0.0, 2.08, 0.0), bronze_mat)
		add_sphere(root, 0.22, Vector3(0.0, 1.35, -0.44), core_mat)
		add_box(root, Vector3(0.55, 0.28, 0.42), Vector3(-0.68, 1.65, 0.0), bronze_mat)
		add_box(root, Vector3(0.55, 0.28, 0.42), Vector3(0.68, 1.65, 0.0), bronze_mat)
		add_cyl(root, 0.04, 0.04, 2.65, Vector3(0.88, 1.35, -0.22), core_mat, 8)
	else:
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
	add_cyl(root, radius * 0.28, radius, height, Vector3(0.0, height * 0.5, 0.0), rock_mat, 7)
	add_cyl(root, radius * 0.08, radius * 0.48, height * 0.22, Vector3(0.0, height * 0.92, 0.0), cap_mat, 7)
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
