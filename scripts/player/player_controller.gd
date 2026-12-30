class_name PlayerController
extends CharacterBody3D

signal attack_triggered(combo_step: int, origin: Vector3, forward_dir: Vector3)
signal skill_triggered(skill_idx: int, origin: Vector3, forward_dir: Vector3)
signal treasure_triggered(origin: Vector3, forward_dir: Vector3)
signal flight_changed(is_flying: bool)
signal dodged(origin: Vector3, dir: Vector3)
signal flight_wake_requested(pos: Vector3, dir: Vector3)

const MOVE_SPEED: float = 9.2
const FLIGHT_SPEED: float = 21.0
const JUMP_VELOCITY: float = 8.4
const GRAVITY: float = 22.0

var orbit_camera: OrbitCamera = null
var bounds_provider: Node3D = null
var lock_target: Node3D = null
var is_flying: bool = false
var input_blocked: bool = false
var combo_step: int = 0
var speed_buff_mult: float = 1.0
var stage_speed_bonus: float = 0.0
var cd_reduction_mult: float = 1.0

var _combo_reset_timer: float = 0.0
var _attack_cd: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_invuln_timer: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _jumps_left: int = 2
var _walk_time: float = 0.0
var _slash_anim: float = 0.0
var _skill_cds: Array[float] = [0.0, 0.0, 0.0]
var _treasure_cd: float = 0.0
var _hit_flash_timer: float = 0.0
var _flight_trail_cd: float = 0.0

var _visual_root: Node3D = null
var _rig: Dictionary = {}
var _shader_mats: Array[ShaderMaterial] = []
var _is_custom_model: bool = false
var _body_rest_y: float = 0.0

func _ready() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)

	_rebuild_visuals()
	GameState.realm_ascended.connect(_on_realm_ascended)

func _build_aura_ring_node(realm_tier: int) -> Node3D:
	var aura_ring: Node3D = Node3D.new()
	aura_ring.position = Vector3(0.0, 1.38, 0.34)
	var halo_mi: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.58
	torus.rings = 28
	torus.ring_segments = 12
	halo_mi.mesh = torus
	halo_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var halo_col: Color = Color("#72f0e0") if realm_tier < 2 else Color("#ffd464")
	halo_mi.material_override = NprRigFactory.make_toon_mat(halo_col, 0, 1.0, false, halo_col, 0.8, halo_col, 0.95 + float(realm_tier) * 0.25)
	aura_ring.add_child(halo_mi)
	for i: int in range(3):
		var ang: float = float(i) * TAU / 3.0
		var gem: MeshInstance3D = NprRigFactory.add_box(aura_ring, Vector3(0.06, 0.28, 0.02), Vector3(cos(ang) * 0.68, sin(ang) * 0.68, 0.0), halo_mi.material_override)
		gem.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(ang))
	aura_ring.scale = Vector3.ONE * (0.72 + float(realm_tier) * 0.12)
	return aura_ring

func _build_custom_fly_sword() -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = "FlySwordPivot"
	pivot.position = Vector3(0.0, 0.08, 0.0)
	pivot.visible = is_flying
	var sw: Node3D = AssetSlots.try_load_slot("player/sword", 1.25)
	if sw == null:
		sw = NprRigFactory.build_sword_mesh(Color("#80f2e4"), Color("#e8bc54"))
	sw.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sw.position = Vector3(0.0, 0.0, 0.65)
	sw.scale = Vector3.ONE * 1.55
	pivot.add_child(sw)
	return pivot

func _rebuild_visuals() -> void:
	if _visual_root != null:
		_visual_root.queue_free()
	var r: Dictionary = GameState.get_current_realm()
	var tier: int = int(r.get("formTier", 0))
	var custom_hero: Node3D = AssetSlots.try_load_slot("player/hero", 1.78)
	if custom_hero != null:
		_visual_root = custom_hero
		_is_custom_model = true
		_rig = {}
		add_child(_visual_root)
		var body_n: Node3D = _visual_root.find_child("Body", true, false) as Node3D
		if body_n != null:
			_rig["body"] = body_n
			_body_rest_y = body_n.position.y
		var head_n: Node3D = _visual_root.find_child("Head", true, false) as Node3D
		if head_n != null:
			_rig["head"] = head_n
		var hair_n: Node3D = _visual_root.find_child("HairTail", true, false) as Node3D
		if hair_n != null:
			_rig["hair_tail"] = hair_n
		var st_n: Node3D = _visual_root.find_child("Streamers", true, false) as Node3D
		if st_n != null:
			_rig["streamers"] = st_n
		var arm_l: Node3D = _visual_root.find_child("ArmL", true, false) as Node3D
		if arm_l != null:
			_rig["left_arm"] = arm_l
		var arm_r: Node3D = _visual_root.find_child("ArmR", true, false) as Node3D
		if arm_r != null:
			_rig["right_arm"] = arm_r
		var leg_l: Node3D = _visual_root.find_child("LegL", true, false) as Node3D
		if leg_l != null:
			_rig["left_leg"] = leg_l
		var leg_r: Node3D = _visual_root.find_child("LegR", true, false) as Node3D
		if leg_r != null:
			_rig["right_leg"] = leg_r
		# Mount sword at WeaponSocket (fallback ArmR)
		var w_socket: Node3D = _visual_root.find_child("WeaponSocket", true, false) as Node3D
		var mount_parent: Node3D = w_socket if w_socket != null else arm_r
		if mount_parent != null:
			var held_sword: Node3D = AssetSlots.try_load_slot("player/sword", 1.25)
			if held_sword == null:
				held_sword = NprRigFactory.build_sword_mesh(Color("#80f2e4"), Color("#e8bc54"))
			if w_socket != null:
				held_sword.position = Vector3(0.06, -0.10, -0.06)
			else:
				held_sword.position = Vector3(0.06, -0.40, -0.10)
			held_sword.rotation_degrees = Vector3(-52.0, 0.0, -14.0)
			mount_parent.add_child(held_sword)
		# Attach flying sword & realm aura ring
		var fly_sw: Node3D = _build_custom_fly_sword()
		_visual_root.add_child(fly_sw)
		_rig["fly_sword"] = fly_sw
		var aura: Node3D = _build_aura_ring_node(tier)
		if body_n != null:
			body_n.add_child(aura)
		else:
			_visual_root.add_child(aura)
		_rig["aura_ring"] = aura
		# Auto-play idle AnimationPlayer if external VRoid/GLB has one and no custom named Body
		if body_n == null:
			var anim_p: AnimationPlayer = _visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if anim_p != null and anim_p.has_animation("Idle"):
				anim_p.play("Idle")
	else:
		_is_custom_model = false
		_body_rest_y = 0.0
		_rig = NprRigFactory.build_humanoid_rig(
			Color("#f2f4f0"),
			Color("#27807c") if tier < 2 else Color("#d9a93c"),
			Color("#1b2128"),
			true,
			tier
		)
		_visual_root = _rig["root"] as Node3D
		add_child(_visual_root)
		var fs: Node3D = _rig.get("fly_sword") as Node3D
		if fs != null:
			fs.visible = is_flying
	_shader_mats.clear()
	if _visual_root != null:
		_collect_shader_mats(_visual_root, _rig.get("aura_ring") as Node)

func _collect_shader_mats(node: Node, skip_subtree: Node = null) -> void:
	if skip_subtree != null and node == skip_subtree:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm: ShaderMaterial = mi.material_override as ShaderMaterial
			if sm.shader != null and sm.shader.resource_path.contains("npr_toon") and not _shader_mats.has(sm):
				_shader_mats.append(sm)
		if mi.mesh != null:
			for s_idx: int in range(mi.mesh.get_surface_count()):
				var surf_m: Material = mi.get_surface_override_material(s_idx)
				if surf_m is ShaderMaterial:
					var sm2: ShaderMaterial = surf_m as ShaderMaterial
					if sm2.shader != null and sm2.shader.resource_path.contains("npr_toon") and not _shader_mats.has(sm2):
						_shader_mats.append(sm2)
	for child: Node in node.get_children():
		_collect_shader_mats(child, skip_subtree)

func _set_hit_flash(val: float, col: Color = Color("#ff7b6b")) -> void:
	var clamped: float = clampf(val, 0.0, 1.0)
	for sm: ShaderMaterial in _shader_mats:
		if sm != null:
			sm.set_shader_parameter("hit_flash", clamped)
			sm.set_shader_parameter("hit_flash_color", col)

func trigger_hit_flash() -> void:
	_hit_flash_timer = 0.22
	_set_hit_flash(1.0, Color("#ff7b6b"))

func _on_realm_ascended(_name: String, _idx: int) -> void:
	_rebuild_visuals()

func get_forward_dir() -> Vector3:
	return -_visual_root.global_basis.z if _visual_root != null else Vector3(0.0, 0.0, -1.0)

func get_skill_cooldown(idx: int) -> float:
	if idx < 0 or idx >= _skill_cds.size():
		return 0.0
	return maxf(0.0, _skill_cds[idx])

func get_treasure_cooldown() -> float:
	return maxf(0.0, _treasure_cd)

func reset_dodge_cd() -> void:
	_dodge_cd = 0.0

func is_dodge_invuln() -> bool:
	return _dodge_invuln_timer > 0.0

func get_dodge_cooldown() -> float:
	return maxf(0.0, _dodge_cd)

func trigger_dodge(custom_dir: Vector3 = Vector3.ZERO) -> bool:
	if _dodge_cd > 0.0:
		return false
	_dodge_cd = 1.05
	_dodge_timer = 0.20
	_dodge_invuln_timer = 0.36
	var d: Vector3 = Vector3(custom_dir.x, 0.0, custom_dir.z)
	if d.length_squared() < 0.01:
		d = get_forward_dir()
		d.y = 0.0
	if d.length_squared() < 0.001:
		d = Vector3(0.0, 0.0, -1.0)
	_dodge_dir = d.normalized()
	if _visual_root != null:
		_visual_root.rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	dodged.emit(global_position + Vector3(0.0, 0.9, 0.0), _dodge_dir)
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_dodge()
	return true

func _resolve_attack_forward() -> Vector3:
	if lock_target != null and is_instance_valid(lock_target):
		var delta: Vector3 = lock_target.global_position - global_position
		delta.y = 0.0
		if delta.length_squared() > 0.04:
			var aim_dir: Vector3 = delta.normalized()
			if _visual_root != null:
				_visual_root.rotation.y = atan2(-aim_dir.x, -aim_dir.z)
			return aim_dir
	return get_forward_dir()

func set_sword_flight(enable: bool) -> void:
	if is_flying == enable:
		return
	is_flying = enable
	if is_flying and position.y < 1.8:
		position.y = 2.6
		velocity.y = 0.0
	var fs: Node3D = _rig.get("fly_sword") as Node3D
	if fs != null:
		fs.visible = is_flying
	flight_changed.emit(is_flying)
	GameState.notice_requested.emit("御剑乘风起" if is_flying else "收剑落云端")

func toggle_sword_flight() -> bool:
	set_sword_flight(not is_flying)
	return is_flying

func trigger_combo_attack() -> bool:
	if _attack_cd > 0.0:
		return false
	_attack_cd = 0.28
	_slash_anim = 0.24
	combo_step = (combo_step + 1) % 3
	_combo_reset_timer = 1.25
	attack_triggered.emit(combo_step, global_position + Vector3(0.0, 1.1, 0.0), _resolve_attack_forward())
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_slash(combo_step)
	return true

func trigger_skill(skill_idx: int) -> bool:
	if skill_idx < 1 or skill_idx > 3:
		return false
	var arr_i: int = skill_idx - 1
	if _skill_cds[arr_i] > 0.0:
		return false
	var costs: Array[float] = [18.0, 24.0, 28.0]
	var cds: Array[float] = [3.6, 5.2, 6.5]
	if not GameState.spend_spirit(costs[arr_i]):
		GameState.notice_requested.emit("灵力不足，片刻调息再战")
		return false
	var cd_mult: float = clampf((1.0 - GameState.get_treasure_cd_cut()) * cd_reduction_mult, 0.45, 1.0)
	_skill_cds[arr_i] = cds[arr_i] * cd_mult
	_slash_anim = 0.34
	skill_triggered.emit(skill_idx, global_position + Vector3(0.0, 1.1, 0.0), _resolve_attack_forward())
	return true

func trigger_treasure_skill() -> bool:
	if _treasure_cd > 0.0:
		return false
	var eq_t: Dictionary = GameState.get_equipped_treasure()
	var base_cd: float = float(eq_t.get("cd", 16.0))
	var cd_mult: float = clampf((1.0 - GameState.get_treasure_cd_cut()) * cd_reduction_mult, 0.45, 1.0)
	_treasure_cd = base_cd * cd_mult
	_slash_anim = 0.38
	treasure_triggered.emit(global_position + Vector3(0.0, 1.1, 0.0), _resolve_attack_forward())
	return true

func _physics_process(delta: float) -> void:
	GameState.regen_spirit(delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_dodge_invuln_timer = maxf(0.0, _dodge_invuln_timer - delta)
	_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
	_slash_anim = maxf(0.0, _slash_anim - delta)
	_treasure_cd = maxf(0.0, _treasure_cd - delta)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		_set_hit_flash(clampf(_hit_flash_timer / 0.22, 0.0, 1.0), Color("#ff7b6b"))
	if _combo_reset_timer <= 0.0:
		combo_step = 0
	for i: int in range(_skill_cds.size()):
		_skill_cds[i] = maxf(0.0, _skill_cds[i] - delta)

	var move_input: Vector2 = Vector2.ZERO
	if not input_blocked:
		move_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("fly_toggle"):
			toggle_sword_flight()
		if Input.is_action_just_pressed("attack"):
			trigger_combo_attack()
		if Input.is_action_just_pressed("skill_1"):
			trigger_skill(1)
		if Input.is_action_just_pressed("skill_2"):
			trigger_skill(2)
		if Input.is_action_just_pressed("skill_3"):
			trigger_skill(3)
		if Input.is_action_just_pressed("treasure_skill"):
			trigger_treasure_skill()
		if Input.is_action_just_pressed("dodge"):
			trigger_dodge(_compute_world_move(move_input))

	var world_dir: Vector3 = _compute_world_move(move_input)
	var base_spd: float = FLIGHT_SPEED if is_flying else MOVE_SPEED
	var spd: float = base_spd * speed_buff_mult * (1.0 + stage_speed_bonus)

	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * spd * 2.25
		velocity.z = _dodge_dir.z * spd * 2.25
	else:
		velocity.x = lerpf(velocity.x, world_dir.x * spd, 1.0 - exp(-12.0 * delta))
		velocity.z = lerpf(velocity.z, world_dir.z * spd, 1.0 - exp(-12.0 * delta))

	if is_flying:
		var vy: float = 0.0
		if not input_blocked:
			if Input.is_action_pressed("jump"):
				vy += 10.5
			if Input.is_action_pressed("fly_down"):
				vy -= 9.5
		velocity.y = lerpf(velocity.y, vy, 1.0 - exp(-8.0 * delta))
		if position.y < 1.25 and vy <= 0.0:
			position.y = 1.25
		if position.y > 42.0:
			position.y = 42.0
		var fly_hspd: float = Vector2(velocity.x, velocity.z).length()
		if fly_hspd > 3.0:
			_flight_trail_cd -= delta
			if _flight_trail_cd <= 0.0:
				_flight_trail_cd = 0.065
				flight_wake_requested.emit(global_position + Vector3(0.0, 0.25, 0.0), get_forward_dir())
	else:
		_flight_trail_cd = 0.0
		if is_on_floor():
			_jumps_left = 2
		else:
			velocity.y -= GRAVITY * delta
		if not input_blocked and Input.is_action_just_pressed("jump") and _jumps_left > 0:
			velocity.y = JUMP_VELOCITY
			_jumps_left -= 1

	move_and_slide()

	if bounds_provider != null and is_instance_valid(bounds_provider) and bounds_provider.has_method("clamp_player_pos"):
		position = bounds_provider.call("clamp_player_pos", position, is_flying) as Vector3
	else:
		var max_x: float = 92.0 if is_flying else 70.0
		if position.x > 28.0 and not is_flying:
			if position.z < -11.5 or position.z > 3.5:
				position.x = minf(position.x, 28.5)
		position.x = clampf(position.x, -86.0, max_x)
		position.z = clampf(position.z, -66.0, 112.0)

	if world_dir.length_squared() > 0.02 and _visual_root != null:
		var desired_yaw: float = atan2(-world_dir.x, -world_dir.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, desired_yaw, 1.0 - exp(-12.0 * delta))

	_animate_rig(delta, Vector2(velocity.x, velocity.z).length())

func _compute_world_move(inp: Vector2) -> Vector3:
	if inp.length_squared() < 0.001:
		return Vector3.ZERO
	var cam_yaw: float = orbit_camera.get_yaw() if orbit_camera != null else 0.0
	var basis_y: Basis = Basis(Vector3.UP, cam_yaw)
	var fwd: Vector3 = basis_y * Vector3(0.0, 0.0, inp.y)
	var right: Vector3 = basis_y * Vector3(inp.x, 0.0, 0.0)
	var v: Vector3 = fwd + right
	v.y = 0.0
	return v.normalized()

func _animate_rig(delta: float, horiz_speed: float) -> void:
	if _rig.is_empty():
		return
	var body: Node3D = _rig.get("body") as Node3D
	var l_arm: Node3D = _rig.get("left_arm") as Node3D
	var r_arm: Node3D = _rig.get("right_arm") as Node3D
	var l_leg: Node3D = _rig.get("left_leg") as Node3D
	var r_leg: Node3D = _rig.get("right_leg") as Node3D
	var aura: Node3D = _rig.get("aura_ring") as Node3D
	var hair_tail: Node3D = _rig.get("hair_tail") as Node3D
	var streamers: Node3D = _rig.get("streamers") as Node3D

	if aura != null:
		aura.rotation.z += delta * (0.9 if is_flying else 0.45)

	if is_flying:
		_walk_time += delta * 2.8
		if body != null:
			body.position.y = _body_rest_y + sin(_walk_time) * 0.06
			body.rotation.x = deg_to_rad(minf(18.0, horiz_speed * 0.9))
	else:
		var moving: bool = horiz_speed > 0.6
		_walk_time += delta * (10.5 if moving else 2.2)
		var swing: float = sin(_walk_time) * (0.55 if moving else 0.04)
		if body != null:
			body.position.y = _body_rest_y + absf(sin(_walk_time)) * (0.06 if moving else 0.015)
			body.rotation.x = deg_to_rad(minf(10.0, horiz_speed * 0.7))
		if l_leg != null:
			l_leg.rotation.x = swing
		if r_leg != null:
			r_leg.rotation.x = -swing
		if l_arm != null:
			l_arm.rotation.x = -swing * 0.65

	if is_flying:
		if l_leg != null:
			l_leg.rotation.x = deg_to_rad(14.0)
		if r_leg != null:
			r_leg.rotation.x = deg_to_rad(-10.0)

	if body != null:
		if _slash_anim > 0.0:
			var t_s: float = clampf(_slash_anim / 0.24, 0.0, 1.0)
			var twist: float = -0.38 * sin(t_s * PI) if combo_step == 0 else (0.42 * sin(t_s * PI) if combo_step == 1 else (1.0 - t_s) * TAU * 0.5)
			body.rotation.y = twist
		else:
			body.rotation.y = lerp_angle(body.rotation.y, 0.0, 1.0 - exp(-12.0 * delta))

	if hair_tail != null:
		var wind: float = clampf(horiz_speed * 0.045, 0.0, 0.42)
		hair_tail.rotation.x = wind + sin(_walk_time * 0.9) * (0.08 if is_flying else 0.04)
	if streamers != null:
		var sw_wind: float = clampf(horiz_speed * 0.055, 0.0, 0.50)
		streamers.rotation.x = sw_wind + sin(_walk_time * 1.1 + 0.7) * 0.08
		streamers.rotation.z = cos(_walk_time * 0.8) * 0.05

	if r_arm != null:
		if _slash_anim > 0.0:
			var t: float = _slash_anim / 0.24
			r_arm.rotation.x = deg_to_rad(-88.0 + t * 120.0)
			r_arm.rotation.z = deg_to_rad(-35.0 * float(combo_step - 1))
		else:
			r_arm.rotation.x = lerpf(r_arm.rotation.x, deg_to_rad(12.0), 1.0 - exp(-10.0 * delta))
			r_arm.rotation.z = lerpf(r_arm.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))
