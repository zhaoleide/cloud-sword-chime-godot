class_name CombatSystem
extends Node3D

signal damage_dealt(world_pos: Vector3, amount: int, is_crit: bool)
signal boss_state_changed(active: bool, boss_name: String, hp: int, max_hp: int)

var player: PlayerController = null
var orbit_camera: OrbitCamera = null
var enemies: Array[EnemyActor] = []
var active_boss: EnemyActor = null

var _vfx_list: Array[Dictionary] = []
var _loot_beams: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	spawn_trial_wave()

func spawn_trial_wave() -> void:
	var spots: Array[Array] = [
		["ink_wraith", Vector3(-11.0, 0.0, 56.0)],
		["spirit_wolf", Vector3(10.5, 0.0, 58.0)],
		["ink_wraith", Vector3(-16.0, 0.0, 72.0)],
		["thunder_guardian", Vector3(15.0, 0.0, 72.0)],
		["spirit_wolf", Vector3(-6.0, 0.0, 84.0)],
		["ink_wraith", Vector3(8.0, 0.0, 86.0)],
	]
	for s: Array in spots:
		spawn_enemy(str(s[0]), s[1] as Vector3)

func spawn_enemy(kind: String, pos: Vector3) -> EnemyActor:
	var e: EnemyActor = EnemyActor.new()
	var lvl_scale: float = 1.0 + float(maxi(0, GameState.level - 1)) * 0.10
	e.setup(kind, pos, lvl_scale)
	e.died.connect(_on_enemy_died)
	add_child(e)
	enemies.append(e)
	if e.is_boss:
		active_boss = e
		boss_state_changed.emit(true, e.display_name, e.hp, e.max_hp)
	return e

func summon_boss() -> EnemyActor:
	if active_boss != null and is_instance_valid(active_boss) and active_boss.alive:
		return active_boss
	var boss: EnemyActor = spawn_enemy("boss_primordial_dragon", Vector3(0.0, 0.0, 76.0))
	GameState.notice_requested.emit("首领降临 · 「太古青龙影」现身终南祭坛！")
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_thunder()
	if orbit_camera != null:
		orbit_camera.add_shake(0.35, 0.35)
	return boss

func _on_enemy_died(e: EnemyActor) -> void:
	enemies.erase(e)
	var drop_pos: Vector3 = e.global_position
	var was_boss: bool = e.is_boss
	if was_boss:
		active_boss = null
		boss_state_changed.emit(false, "", 0, 1)
	GameState.record_kill(was_boss)
	_spawn_loot_beam(drop_pos, "divine" if was_boss else ("spirit" if _rng.randf() < 0.4 else "fine"))
	# Respawn patrol if field clears out
	if enemies.size() < 3 and not was_boss:
		spawn_enemy(
			["ink_wraith", "spirit_wolf", "thunder_guardian"][_rng.randi_range(0, 2)],
			Vector3(_rng.randf_range(-20.0, 20.0), 0.0, _rng.randf_range(54.0, 92.0))
		)

func bind_player(p: PlayerController, cam: OrbitCamera) -> void:
	player = p
	orbit_camera = cam
	player.attack_triggered.connect(handle_combo_attack)
	player.skill_triggered.connect(handle_skill)

func handle_combo_attack(combo_step: int, origin: Vector3, forward_dir: Vector3) -> int:
	# Glowing crescent slash mesh
	var slash_col: Color = Color("#74f5e6") if combo_step < 2 else Color("#ffd464")
	var slash_mi: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 2.0 + float(combo_step) * 0.35
	torus.outer_radius = 2.38 + float(combo_step) * 0.35
	slash_mi.mesh = torus
	slash_mi.material_override = NprRigFactory.make_toon_mat(slash_col, 0, 1.0, false, slash_col, 1.0, slash_col, 2.2)
	slash_mi.position = origin + forward_dir * 1.4
	slash_mi.rotation_degrees = Vector3(12.0 * float(combo_step - 1), rad_to_deg(atan2(-forward_dir.x, -forward_dir.z)), 18.0 * float(combo_step))
	add_child(slash_mi)
	_vfx_list.append({"node": slash_mi, "life": 0.24, "max_life": 0.24, "grow": 2.4, "rise": 0.2})

	var dmg_mult: float = 1.0 + float(combo_step) * 0.22
	var hit_center: Vector3 = origin + forward_dir * 2.8
	return _apply_aoe_damage(hit_center, 4.8, dmg_mult)

func handle_skill(skill_idx: int, origin: Vector3, forward_dir: Vector3) -> int:
	var total_dmg: int = 0
	if skill_idx == 1:
		# 万剑归宗: Fan of 7 glowing spirit swords
		GameState.notice_requested.emit("仙术 · 万剑归宗！")
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_chime(1.3)
		for i: int in range(7):
			var spread: float = (float(i) - 3.0) * 0.16
			var dir: Vector3 = forward_dir.rotated(Vector3.UP, spread).normalized()
			var sw: Node3D = NprRigFactory.build_sword_mesh(Color("#7ffcf0"), Color("#ffdb70"))
			sw.scale = Vector3.ONE * 1.35
			add_child(sw)
			sw.look_at_from_position(
				origin + Vector3(0.0, 1.15 + float(i % 2) * 0.45, 0.0) + dir * 1.4,
				origin + Vector3(0.0, 1.15 + float(i % 2) * 0.45, 0.0) + dir * 7.4,
				Vector3.UP
			)
			sw.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
			_vfx_list.append({"node": sw, "life": 0.65, "max_life": 0.65, "vel": dir * 24.0, "grow": 0.0, "rise": 0.0})
		total_dmg += _apply_aoe_damage(origin + forward_dir * 6.5, 8.8, 1.75)
	elif skill_idx == 2:
		# 业火红莲: Expanding fiery lotus AoE ring
		GameState.notice_requested.emit("仙术 · 业火红莲！")
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_chime(0.85)
		var lotus: MeshInstance3D = MeshInstance3D.new()
		var t: TorusMesh = TorusMesh.new()
		t.inner_radius = 1.6
		t.outer_radius = 2.6
		lotus.mesh = t
		lotus.position = Vector3(origin.x, 0.25, origin.z)
		lotus.material_override = NprRigFactory.make_toon_mat(Color("#ff623d"), 0, 1.0, false, Color("#ffdc85"), 1.0, Color("#ff491c"), 2.8)
		add_child(lotus)
		_vfx_list.append({"node": lotus, "life": 0.68, "max_life": 0.68, "grow": 6.5, "rise": 0.8})
		for i: int in range(6):
			var ang: float = float(i) * TAU / 6.0
			var petal: MeshInstance3D = NprRigFactory.add_sphere(self, 0.65, origin + Vector3(cos(ang) * 2.2, 0.2, sin(ang) * 2.2), lotus.material_override, Vector3(1.2, 2.1, 0.7))
			_vfx_list.append({"node": petal, "life": 0.55, "max_life": 0.55, "vel": Vector3(cos(ang) * 8.0, 2.0, sin(ang) * 8.0), "grow": 0.6, "rise": 0.0})
		total_dmg += _apply_aoe_damage(origin, 9.5, 2.05)
	elif skill_idx == 3:
		# 九天引雷诀: Skyward violet-gold lightning pillars hitting enemies
		GameState.notice_requested.emit("仙术 · 九天引雷诀！")
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_thunder()
		var bolt_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#7c4dff"), 0, 1.0, false, Color("#c9b0ff"), 0.8, Color("#6e35ff"), 1.35)
		var struck: int = 0
		for e: EnemyActor in enemies.duplicate():
			if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 20.0 and struck < 5:
				var pillar: MeshInstance3D = NprRigFactory.add_cyl(self, 0.28, 0.52, 22.0, e.global_position + Vector3(0.0, 11.0, 0.0), bolt_mat, 10)
				_vfx_list.append({"node": pillar, "life": 0.42, "max_life": 0.42, "grow": 0.8, "rise": 0.0})
				struck += 1
		if struck == 0:
			var p2: MeshInstance3D = NprRigFactory.add_cyl(self, 0.30, 0.58, 22.0, origin + forward_dir * 6.0 + Vector3(0.0, 11.0, 0.0), bolt_mat, 10)
			_vfx_list.append({"node": p2, "life": 0.42, "max_life": 0.42, "grow": 0.8, "rise": 0.0})
		total_dmg += _apply_aoe_damage(origin + forward_dir * 4.5, 13.5, 2.55)
	if orbit_camera != null:
		orbit_camera.add_shake(0.26, 0.24)
	return total_dmg

func _apply_aoe_damage(center: Vector3, radius: float, mult: float) -> int:
	var total: int = 0
	for e: EnemyActor in enemies.duplicate():
		if not is_instance_valid(e) or not e.alive:
			continue
		if e.global_position.distance_to(center) <= radius + (2.4 if e.is_boss else 0.8):
			var is_crit: bool = _rng.randf() < GameState.crit_rate
			var raw: float = float(GameState.attack_power) * mult * (1.75 if is_crit else 1.0)
			var dealt: int = e.take_damage(int(raw), center)
			total += dealt
			damage_dealt.emit(e.global_position + Vector3(0.0, 2.4, 0.0), dealt, is_crit)
			if e.is_boss and e.alive:
				boss_state_changed.emit(true, e.display_name, e.hp, e.max_hp)
	return total

func _spawn_loot_beam(pos: Vector3, rarity: String) -> void:
	var col: Color = GameState.RARITY_COLORS.get(rarity, Color("#55c69d")) as Color
	var beam: MeshInstance3D = NprRigFactory.add_cyl(
		self,
		0.10,
		0.24,
		4.8 if rarity == "divine" else 3.4,
		pos + Vector3(0.0, 1.7, 0.0),
		NprRigFactory.make_toon_mat(col, 0, 1.0, false, col, 0.65, col, 1.05),
		10
	)
	_loot_beams.append({"node": beam, "pos": pos, "life": 18.0, "rarity": rarity})

func get_radar_enemies() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for e: EnemyActor in enemies:
		if is_instance_valid(e) and e.alive:
			arr.append({"pos": Vector2(e.global_position.x, e.global_position.z), "is_boss": e.is_boss})
	return arr

func _process(delta: float) -> void:
	# Update VFX lifetimes
	for i: int in range(_vfx_list.size() - 1, -1, -1):
		var v: Dictionary = _vfx_list[i]
		var life: float = float(v["life"]) - delta
		v["life"] = life
		var node: Node3D = v["node"] as Node3D
		if life <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_vfx_list.remove_at(i)
			continue
		var vel: Variant = v.get("vel", Vector3.ZERO)
		node.position += (vel as Vector3) * delta
		node.position.y += float(v.get("rise", 0.0)) * delta
		var g: float = float(v.get("grow", 0.0))
		if g > 0.0:
			node.scale += Vector3(g * delta, 0.0, g * delta)

	# Update loot beams magnet pickup
	if player != null:
		var p_pos: Vector3 = player.global_position
		for i: int in range(_loot_beams.size() - 1, -1, -1):
			var lb: Dictionary = _loot_beams[i]
			var node: Node3D = lb["node"] as Node3D
			var life: float = float(lb["life"]) - delta
			lb["life"] = life
			if life <= 0.0 or not is_instance_valid(node):
				if is_instance_valid(node):
					node.queue_free()
				_loot_beams.remove_at(i)
				continue
			if node.global_position.distance_to(p_pos) < 4.5:
				GameState.add_spirit_stones(45)
				node.queue_free()
				_loot_beams.remove_at(i)

	# Tick enemy AI
	if player != null:
		for e: EnemyActor in enemies.duplicate():
			if not is_instance_valid(e) or not e.alive:
				continue
			var dmg: int = e.tick_ai(delta, player.global_position, player.is_flying)
			if dmg > 0:
				var taken: int = GameState.take_damage(dmg)
				damage_dealt.emit(player.global_position + Vector3(0.0, 2.0, 0.0), taken, false)
				if GameState.hp <= 0:
					GameState.heal_full()
					player.position = Vector3(0.0, 0.2, 4.0)
					GameState.notice_requested.emit("道心受创，已瞬回云深仙镇调息满血")
