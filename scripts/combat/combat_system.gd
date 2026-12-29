class_name CombatSystem
extends Node3D

signal damage_dealt(world_pos: Vector3, amount: int, is_crit: bool)
signal boss_state_changed(active: bool, boss_name: String, hp: int, max_hp: int)
signal chapter_progress_changed(kills: int, required: int, boss_active: bool)

var player: PlayerController = null
var orbit_camera: OrbitCamera = null
var enemies: Array[EnemyActor] = []
var active_boss: EnemyActor = null

var current_mode: String = "town"
var active_chapter_num: int = 1
var active_stage_id: String = "terrace"
var active_secret_realm_id: String = ""
var active_secret_tier: int = 1
var stage_builder: ChapterStageBuilder = null

var chapter_kills: int = 0
var kills_required_for_boss: int = 10
var boss_spawned_this_run: bool = false
var boss_cleared_this_run: bool = false
var secret_kills: int = 0
var current_enemy_level: int = 1
var enemy_pool: Array[String] = ["ink_wraith", "spirit_wolf", "thunder_guardian"]
var chapter_boss_kind: String = "primordial_dragon"

var _vfx_list: Array[Dictionary] = []
var _loot_beams: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _damage_buff_timer: float = 0.0
var _damage_buff_mult: float = 1.0
var _invuln_timer: float = 0.0
var _speed_buff_timer: float = 0.0
var _cd_buff_timer: float = 0.0
var _regen_accum: float = 0.0
var _gauntlet_idx: int = 0

func _ready() -> void:
	_rng.randomize()
	spawn_trial_wave()

func clear_combat_entities() -> void:
	for e: EnemyActor in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	active_boss = null
	for v: Dictionary in _vfx_list:
		var vn: Node3D = v.get("node") as Node3D
		if vn != null and is_instance_valid(vn):
			vn.queue_free()
	_vfx_list.clear()
	for lb: Dictionary in _loot_beams:
		var ln: Node3D = lb.get("node") as Node3D
		if ln != null and is_instance_valid(ln):
			ln.queue_free()
	_loot_beams.clear()
	for tg: Dictionary in _telegraphs:
		var tn: Node3D = tg.get("node") as Node3D
		if tn != null and is_instance_valid(tn):
			tn.queue_free()
	_telegraphs.clear()
	_damage_buff_timer = 0.0
	_damage_buff_mult = 1.0
	_invuln_timer = 0.0
	_speed_buff_timer = 0.0
	_cd_buff_timer = 0.0
	boss_state_changed.emit(false, "", 0, 1)

func configure_for_town() -> void:
	clear_combat_entities()
	current_mode = "town"
	stage_builder = null
	active_secret_realm_id = ""
	chapter_kills = 0
	boss_spawned_this_run = false
	boss_cleared_this_run = false
	current_enemy_level = maxi(1, GameState.level)
	enemy_pool = ["ink_wraith", "spirit_wolf", "thunder_guardian"]
	chapter_boss_kind = "boss_primordial_dragon"
	if player != null:
		player.stage_speed_bonus = 0.0
		player.speed_buff_mult = 1.0
		player.cd_reduction_mult = 1.0
	spawn_trial_wave()

func configure_for_chapter(chapter_num: int, target_stage_id: String, builder: ChapterStageBuilder) -> void:
	clear_combat_entities()
	current_mode = "chapter"
	active_chapter_num = chapter_num
	active_stage_id = target_stage_id
	active_secret_realm_id = ""
	stage_builder = builder
	var ch: Dictionary = GameState.get_chapter(chapter_num)
	var cfg: Dictionary = ChapterData.get_stage_config(target_stage_id)
	current_enemy_level = maxi(1, int(ch.get("recLevel", 1)))
	kills_required_for_boss = int(cfg.get("kills_for_boss_3d", 10))
	chapter_boss_kind = str(cfg.get("boss_kind", "primordial_dragon"))
	enemy_pool.clear()
	for ek: Variant in (cfg.get("enemy_pool", ["ink_wraith", "spirit_wolf"]) as Array):
		enemy_pool.append(str(ek))
	chapter_kills = 0
	boss_spawned_this_run = false
	boss_cleared_this_run = false
	if player != null:
		player.stage_speed_bonus = float(cfg.get("move_speed_bonus", 0.0))
	_spawn_stage_wave()
	chapter_progress_changed.emit(chapter_kills, kills_required_for_boss, false)

func configure_for_secret_realm(realm_id: String, tier: int, builder: ChapterStageBuilder) -> void:
	clear_combat_entities()
	current_mode = "secret_realm"
	active_secret_realm_id = realm_id
	active_secret_tier = clampi(tier, 1, 10)
	var sr: Dictionary = ChapterData.get_secret_realm(realm_id)
	active_stage_id = str(sr.get("template_stage", "blood_sea"))
	stage_builder = builder
	var cfg: Dictionary = ChapterData.get_stage_config(active_stage_id)
	current_enemy_level = maxi(1, active_secret_tier * 8)
	enemy_pool.clear()
	for ek: Variant in (cfg.get("enemy_pool", ["blood_fiend", "magma_imp"]) as Array):
		enemy_pool.append(str(ek))
	secret_kills = 0
	_gauntlet_idx = 0
	if player != null:
		player.stage_speed_bonus = float(cfg.get("move_speed_bonus", 0.0))
	if bool(sr.get("boss_gauntlet", false)):
		summon_boss(ChapterData.BOSS_SPECS.keys()[0])
	else:
		_spawn_stage_wave()
	chapter_progress_changed.emit(secret_kills, 0, active_boss != null)

func _spawn_stage_wave() -> void:
	if stage_builder == null:
		return
	var spots: Array[Vector3] = stage_builder.get_enemy_spawn_points()
	var lvl_scale: float = 1.0 + float(maxi(0, current_enemy_level - 1)) * 0.14
	for i: int in range(spots.size()):
		var kind: String = enemy_pool[i % maxi(1, enemy_pool.size())]
		spawn_enemy(kind, spots[i], lvl_scale)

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

func spawn_enemy(kind: String, pos: Vector3, level_scale: float = -1.0) -> EnemyActor:
	var e: EnemyActor = EnemyActor.new()
	var eff_scale: float = level_scale
	if eff_scale < 0.0:
		if ChapterData.is_boss_kind(kind) and current_mode == "chapter":
			eff_scale = 1.0
		elif ChapterData.is_boss_kind(kind) and current_mode == "secret_realm":
			eff_scale = 0.65 + float(active_secret_tier - 1) * 0.25
		else:
			eff_scale = 1.0 + float(maxi(0, GameState.level - 1)) * 0.10
	e.setup(kind, pos, eff_scale)
	if current_mode != "town":
		e.arena_x_limit = 48.0
		e.arena_z_min = -48.0
		e.arena_z_max = 48.0
	e.died.connect(_on_enemy_died)
	if e.is_boss:
		e.telegraph_attack_requested.connect(_spawn_boss_telegraph)
		e.phase_changed.connect(_on_boss_phase_changed)
	add_child(e)
	enemies.append(e)
	if e.is_boss:
		active_boss = e
		boss_state_changed.emit(true, e.display_name, e.hp, e.max_hp)
	return e

func summon_boss(forced_kind: String = "") -> EnemyActor:
	if active_boss != null and is_instance_valid(active_boss) and active_boss.alive:
		return active_boss
	var b_kind: String = forced_kind
	var b_pos: Vector3 = Vector3(0.0, 0.0, 76.0)
	var b_scale: float = -1.0
	if current_mode == "chapter":
		if b_kind.is_empty():
			b_kind = chapter_boss_kind
		if stage_builder != null:
			b_pos = stage_builder.boss_altar_pos + Vector3(0.0, 0.0, 4.0)
		b_scale = 1.0
		boss_spawned_this_run = true
	elif current_mode == "secret_realm":
		var all_boss_keys: Array = ChapterData.BOSS_SPECS.keys()
		if b_kind.is_empty():
			b_kind = str(all_boss_keys[_gauntlet_idx % all_boss_keys.size()])
		if stage_builder != null:
			b_pos = stage_builder.boss_altar_pos + Vector3(0.0, 0.0, 5.0)
		b_scale = 0.65 + float(active_secret_tier - 1) * 0.25
	else:
		if b_kind.is_empty():
			b_kind = "boss_primordial_dragon"
	var boss: EnemyActor = spawn_enemy(b_kind, b_pos, b_scale)
	GameState.notice_requested.emit("首领降临 · 「%s」现身祭坛！" % boss.display_name)
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_thunder()
	if orbit_camera != null:
		orbit_camera.add_shake(0.35, 0.35)
	if current_mode == "chapter":
		chapter_progress_changed.emit(chapter_kills, kills_required_for_boss, true)
	return boss

func _on_boss_phase_changed(boss: EnemyActor, _new_phase: int) -> void:
	if orbit_camera != null:
		orbit_camera.add_shake(0.42, 0.45)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 3.6
	ring.mesh = tm
	ring.position = Vector3(boss.global_position.x, 0.35, boss.global_position.z)
	ring.material_override = NprRigFactory.make_toon_mat(boss.accent_color, 0, 1.0, false, Color.WHITE, 1.0, boss.accent_color, 2.5)
	add_child(ring)
	_vfx_list.append({"node": ring, "life": 0.65, "max_life": 0.65, "grow": 11.0, "rise": 0.4})

func _spawn_boss_telegraph(_boss: EnemyActor, pattern: String, target_pos: Vector3, radius: float, damage: int, color: Color) -> void:
	var warn: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = maxf(0.4, radius - 0.55)
	tm.outer_radius = radius
	warn.mesh = tm
	warn.position = Vector3(target_pos.x, 0.16, target_pos.z)
	warn.material_override = NprRigFactory.make_toon_mat(color, 0, 1.0, false, Color.WHITE, 1.0, color, 2.1)
	add_child(warn)
	_telegraphs.append({
		"node": warn,
		"pos": Vector3(target_pos.x, 0.0, target_pos.z),
		"radius": radius,
		"damage": damage,
		"timer": 0.85,
		"color": color,
		"pattern": pattern,
	})

func _on_enemy_died(e: EnemyActor) -> void:
	enemies.erase(e)
	var drop_pos: Vector3 = e.global_position
	var was_boss: bool = e.is_boss
	var b_name: String = e.display_name
	if was_boss:
		active_boss = null
		boss_state_changed.emit(false, "", 0, 1)
	GameState.record_kill(was_boss, b_name, current_enemy_level)
	_spawn_loot_beam(drop_pos, "divine" if was_boss else ("spirit" if _rng.randf() < 0.4 else "fine"))

	if current_mode == "chapter":
		chapter_kills += 1
		if was_boss:
			boss_cleared_this_run = true
			GameState.record_chapter_clear(active_stage_id)
		elif not boss_spawned_this_run and not boss_cleared_this_run and chapter_kills >= kills_required_for_boss:
			summon_boss()
		elif enemies.size() < 4 and not boss_cleared_this_run:
			var kind: String = enemy_pool[_rng.randi_range(0, maxi(0, enemy_pool.size() - 1))]
			spawn_enemy(kind, Vector3(_rng.randf_range(-24.0, 24.0), 0.0, _rng.randf_range(-26.0, 22.0)))
		chapter_progress_changed.emit(chapter_kills, kills_required_for_boss, active_boss != null)
	elif current_mode == "secret_realm":
		secret_kills += 1
		var sr: Dictionary = ChapterData.get_secret_realm(active_secret_realm_id)
		if bool(sr.get("boss_gauntlet", false)):
			if was_boss:
				_gauntlet_idx += 1
				var all_b: Array = ChapterData.BOSS_SPECS.keys()
				summon_boss(str(all_b[_gauntlet_idx % all_b.size()]))
		elif enemies.size() < 5:
			var kind2: String = enemy_pool[_rng.randi_range(0, maxi(0, enemy_pool.size() - 1))]
			spawn_enemy(kind2, Vector3(_rng.randf_range(-26.0, 26.0), 0.0, _rng.randf_range(-28.0, 22.0)))
		chapter_progress_changed.emit(secret_kills, 0, active_boss != null)
	else:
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
	player.treasure_triggered.connect(handle_treasure_skill)

func _check_breakable_props(center: Vector3, radius: float) -> void:
	if stage_builder == null:
		return
	for i: int in range(stage_builder.breakable_props.size()):
		var entry: Dictionary = stage_builder.breakable_props[i]
		if bool(entry.get("broken", false)):
			continue
		var p_pos: Vector3 = entry["pos"] as Vector3
		if p_pos.distance_to(Vector3(center.x, p_pos.y, center.z)) <= radius + 1.4:
			if stage_builder.break_prop(i):
				GameState.record_prop_broken()
				var burst: MeshInstance3D = NprRigFactory.add_sphere(self, 0.55, p_pos + Vector3(0.0, 0.6, 0.0), NprRigFactory.make_toon_mat(Color("#ffdb70"), 0, 1.0, false, Color.WHITE, 1.0, Color("#ffd458"), 1.8))
				_vfx_list.append({"node": burst, "life": 0.28, "max_life": 0.28, "grow": 3.5, "rise": 1.2})

func handle_combo_attack(combo_step: int, origin: Vector3, forward_dir: Vector3) -> int:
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

	var dmg_mult: float = (1.0 + float(combo_step) * 0.22) * (1.0 + GameState.get_school_bonus("sword"))
	var hit_center: Vector3 = origin + forward_dir * 2.8
	_check_breakable_props(hit_center, 4.8)
	return _apply_aoe_damage(hit_center, 4.8, dmg_mult)

func handle_skill(skill_idx: int, origin: Vector3, forward_dir: Vector3) -> int:
	var total_dmg: int = 0
	if skill_idx == 1:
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
		var c1: Vector3 = origin + forward_dir * 6.5
		_check_breakable_props(c1, 8.8)
		total_dmg += _apply_aoe_damage(c1, 8.8, 1.75 * (1.0 + GameState.get_school_bonus("sword")))
	elif skill_idx == 2:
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
		_check_breakable_props(origin, 9.5)
		total_dmg += _apply_aoe_damage(origin, 9.5, 2.05 * (1.0 + GameState.get_school_bonus("fire")))
	elif skill_idx == 3:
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
		var c3: Vector3 = origin + forward_dir * 4.5
		_check_breakable_props(c3, 13.5)
		total_dmg += _apply_aoe_damage(c3, 13.5, 2.55 * (1.0 + GameState.get_school_bonus("thunder")))
	if orbit_camera != null:
		orbit_camera.add_shake(0.26, 0.24)
	return total_dmg

func handle_treasure_skill(origin: Vector3, _forward_dir: Vector3) -> int:
	var tid: String = GameState.equipped_treasure_id
	var t_meta: Dictionary = GameState.get_equipped_treasure()
	var t_name: String = str(t_meta.get("name", "本命法宝"))
	var t_col: Color = Color(str(t_meta.get("color", "#4fd6cf")))
	var stars: float = float(maxi(1, int(GameState.unlocked_treasures.get(tid, 1))))
	var star_mult: float = 1.0 + (stars - 1.0) * 0.22
	GameState.notice_requested.emit("祭出法宝 · 「%s」！" % t_name)
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_breakthrough()

	var total_dmg: int = 0
	var ring_mat: ShaderMaterial = NprRigFactory.make_toon_mat(t_col, 0, 1.0, false, Color.WHITE, 1.0, t_col, 2.2)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 2.0
	tm.outer_radius = 2.8
	ring.mesh = tm
	ring.position = Vector3(origin.x, 0.35, origin.z)
	ring.material_override = ring_mat
	add_child(ring)
	_vfx_list.append({"node": ring, "life": 0.72, "max_life": 0.72, "grow": 10.5, "rise": 0.3})

	match tid:
		"sword_box":
			for i: int in range(12):
				var ang: float = float(i) * TAU / 12.0
				var sw: Node3D = NprRigFactory.build_sword_mesh(t_col, Color("#ffd464"))
				sw.position = origin + Vector3(cos(ang) * 4.5, 4.5, sin(ang) * 4.5)
				sw.rotation_degrees = Vector3(180.0, rad_to_deg(ang), 0.0)
				add_child(sw)
				_vfx_list.append({"node": sw, "life": 0.55, "max_life": 0.55, "vel": Vector3(0.0, -9.0, 0.0), "grow": 0.0, "rise": 0.0})
			GameState.spirit = minf(GameState.max_spirit, GameState.spirit + GameState.max_spirit * 0.35)
			total_dmg = _apply_aoe_damage(origin, 14.0, 2.9 * star_mult)
		"devour_gourd":
			for e: EnemyActor in enemies.duplicate():
				if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 22.0:
					e.apply_pull(origin, 16.0)
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(GameState.max_hp * 0.20))
			for lb: Dictionary in _loot_beams.duplicate():
				var ln: Node3D = lb.get("node") as Node3D
				if ln != null and is_instance_valid(ln):
					GameState.add_spirit_stones(45)
					ln.queue_free()
				_loot_beams.erase(lb)
			total_dmg = _apply_aoe_damage(origin, 15.0, 2.8 * star_mult)
		"heaven_seal":
			var seal: MeshInstance3D = NprRigFactory.add_box(self, Vector3(4.2, 3.6, 4.2), origin + Vector3(0.0, 8.5, 0.0), ring_mat)
			_vfx_list.append({"node": seal, "life": 0.45, "max_life": 0.45, "vel": Vector3(0.0, -18.0, 0.0), "grow": 0.5, "rise": 0.0})
			for e: EnemyActor in enemies.duplicate():
				if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 16.0:
					e.apply_slow(3.5, 0.35)
			total_dmg = _apply_aoe_damage(origin, 16.0, 3.6 * star_mult)
		"asura_banner":
			_damage_buff_timer = 6.0
			_damage_buff_mult = 1.38
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(GameState.max_hp * 0.25))
			total_dmg = _apply_aoe_damage(origin, 14.0, 2.6 * star_mult)
		"thunder_drum":
			for i: int in range(8):
				var ang: float = float(i) * TAU / 8.0
				var bolt: MeshInstance3D = NprRigFactory.add_cyl(self, 0.32, 0.58, 22.0, origin + Vector3(cos(ang) * 5.5, 11.0, sin(ang) * 5.5), ring_mat, 8)
				_vfx_list.append({"node": bolt, "life": 0.48, "max_life": 0.48, "grow": 0.8, "rise": 0.0})
			total_dmg = _apply_aoe_damage(origin, 18.0, 3.4 * star_mult)
		"frost_mirror":
			_invuln_timer = 2.2
			for tg: Dictionary in _telegraphs:
				var tn: Node3D = tg.get("node") as Node3D
				if tn != null and is_instance_valid(tn):
					tn.queue_free()
			_telegraphs.clear()
			for e: EnemyActor in enemies.duplicate():
				if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 18.0:
					e.apply_slow(4.0, 0.0)
			total_dmg = _apply_aoe_damage(origin, 16.0, 2.7 * star_mult)
		"jade_lotus_seat":
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(GameState.max_hp * 0.45))
			GameState.spirit = GameState.max_spirit
			total_dmg = _apply_aoe_damage(origin, 16.0, 2.8 * star_mult)
		"donghuang_bell":
			_invuln_timer = 3.2
			var bell: MeshInstance3D = NprRigFactory.add_cyl(self, 1.4, 2.2, 3.4, origin + Vector3(0.0, 2.5, 0.0), ring_mat, 14)
			_vfx_list.append({"node": bell, "life": 0.65, "max_life": 0.65, "grow": 4.2, "rise": 0.6})
			total_dmg = _apply_aoe_damage(origin, 18.0, 3.5 * star_mult)
		"zhuxian_scroll":
			for i: int in range(4):
				var ang: float = float(i) * TAU / 4.0 + 0.78
				var col_vfx: MeshInstance3D = NprRigFactory.add_cyl(self, 0.45, 0.85, 24.0, origin + Vector3(cos(ang) * 7.0, 12.0, sin(ang) * 7.0), ring_mat, 8)
				_vfx_list.append({"node": col_vfx, "life": 0.65, "max_life": 0.65, "grow": 1.6, "rise": 0.0})
			total_dmg = _apply_aoe_damage(origin, 22.0, 4.2 * star_mult)
		_:
			# hongmeng_pagoda
			_damage_buff_timer = 6.0
			_damage_buff_mult = 1.45
			if player != null:
				player.reset_dodge_cd()
			for i: int in range(9):
				var ang: float = float(i) * TAU / 9.0
				var pillar: MeshInstance3D = NprRigFactory.add_cyl(self, 0.35, 0.72, 24.0, origin + Vector3(cos(ang) * 8.0, 12.0, sin(ang) * 8.0), ring_mat, 8)
				_vfx_list.append({"node": pillar, "life": 0.60, "max_life": 0.60, "grow": 1.2, "rise": 0.0})
			total_dmg = _apply_aoe_damage(origin, 24.0, 4.8 * star_mult)

	_check_breakable_props(origin, 16.0)
	if orbit_camera != null:
		orbit_camera.add_shake(0.38, 0.34)
	GameState.stats_changed.emit()
	return total_dmg

func _apply_aoe_damage(center: Vector3, radius: float, mult: float) -> int:
	var total: int = 0
	var buff_m: float = _damage_buff_mult if _damage_buff_timer > 0.0 else 1.0
	for e: EnemyActor in enemies.duplicate():
		if not is_instance_valid(e) or not e.alive:
			continue
		if e.global_position.distance_to(center) <= radius + (2.4 if e.is_boss else 0.8):
			var is_crit: bool = _rng.randf() < GameState.crit_rate
			var raw: float = float(GameState.attack_power) * mult * buff_m * (1.75 if is_crit else 1.0)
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

func _tick_stage_mechanics(delta: float) -> void:
	if stage_builder == null or player == null:
		return
	var p_pos: Vector3 = player.global_position
	var in_cd_zone: bool = false
	for mz: Dictionary in stage_builder.mechanic_zones:
		var cd: float = maxf(0.0, float(mz.get("cooldown", 0.0)) - delta)
		mz["cooldown"] = cd
		var m_pos: Vector3 = mz["pos"] as Vector3
		var rad: float = float(mz.get("radius", 4.2))
		var dist: float = Vector2(p_pos.x - m_pos.x, p_pos.z - m_pos.z).length()
		if dist > rad:
			continue
		var mech_id: String = str(mz.get("mechanic_id", "taiji_spring"))
		var accent: Color = mz.get("accent", Color("#5ef2e1")) as Color
		if mech_id == "blood_spring":
			in_cd_zone = true
		if cd > 0.0:
			continue
		match mech_id:
			"taiji_spring", "jade_lotus_pad":
				mz["cooldown"] = 2.0
				GameState.hp = mini(GameState.max_hp, GameState.hp + maxi(8, int(GameState.max_hp * 0.08)))
				GameState.spirit = minf(GameState.max_spirit, GameState.spirit + 20.0)
				if mech_id == "jade_lotus_pad":
					_apply_aoe_damage(m_pos, 9.0, 1.35)
				GameState.stats_changed.emit()
			"bamboo_vortex", "sword_platform":
				mz["cooldown"] = 3.0
				_speed_buff_timer = 3.5
				if mech_id == "sword_platform":
					player.reset_dodge_cd()
				_apply_aoe_damage(m_pos, 10.5, 1.45)
			"lava_geyser", "chaos_eye":
				mz["cooldown"] = 3.2
				_damage_buff_timer = 4.5
				_damage_buff_mult = 1.25
				_apply_aoe_damage(m_pos, 11.0, 1.65)
			"frost_lotus":
				mz["cooldown"] = 2.8
				for e: EnemyActor in enemies.duplicate():
					if is_instance_valid(e) and e.alive and e.global_position.distance_to(m_pos) < 11.0:
						e.apply_slow(3.0, 0.55)
				_apply_aoe_damage(m_pos, 10.0, 1.4)
			"blood_spring":
				mz["cooldown"] = 2.2
				GameState.hp = mini(GameState.max_hp, GameState.hp + maxi(6, int(GameState.max_hp * 0.06)))
				GameState.stats_changed.emit()
			_:
				# sword_stele, demon_monolith, star_pivot, thunder_pillar
				mz["cooldown"] = 2.8
				GameState.spirit = minf(GameState.max_spirit, GameState.spirit + 28.0)
				_apply_aoe_damage(m_pos, 12.5, 1.75)
		var pulse: MeshInstance3D = MeshInstance3D.new()
		var tm: TorusMesh = TorusMesh.new()
		tm.inner_radius = 1.8
		tm.outer_radius = 2.3
		pulse.mesh = tm
		pulse.position = Vector3(m_pos.x, 0.25, m_pos.z)
		pulse.material_override = NprRigFactory.make_toon_mat(accent, 0, 1.0, false, Color.WHITE, 1.0, accent, 1.9)
		add_child(pulse)
		_vfx_list.append({"node": pulse, "life": 0.45, "max_life": 0.45, "grow": 7.5, "rise": 0.2})

	player.cd_reduction_mult = 0.72 if in_cd_zone else 1.0

func _process(delta: float) -> void:
	if _damage_buff_timer > 0.0:
		_damage_buff_timer = maxf(0.0, _damage_buff_timer - delta)
		if _damage_buff_timer <= 0.0:
			_damage_buff_mult = 1.0
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _speed_buff_timer > 0.0:
		_speed_buff_timer = maxf(0.0, _speed_buff_timer - delta)
	if player != null:
		player.speed_buff_mult = 1.32 if _speed_buff_timer > 0.0 else 1.0

	# Difficulty extraRegen passive HP recovery
	var extra_regen: float = float(GameState.get_difficulty().get("extraRegen", 0.0))
	if extra_regen > 0.0 and GameState.hp < GameState.max_hp:
		_regen_accum += extra_regen * delta
		if _regen_accum >= 1.0:
			var add_hp: int = int(_regen_accum)
			_regen_accum -= float(add_hp)
			GameState.hp = mini(GameState.max_hp, GameState.hp + add_hp)
			GameState.stats_changed.emit()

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

	# Update telegraphed boss attacks
	for ti: int in range(_telegraphs.size() - 1, -1, -1):
		var tg: Dictionary = _telegraphs[ti]
		var rem: float = float(tg["timer"]) - delta
		tg["timer"] = rem
		var tnode: Node3D = tg.get("node") as Node3D
		if rem <= 0.0:
			var tpos: Vector3 = tg["pos"] as Vector3
			var trad: float = float(tg["radius"])
			var tdmg: int = int(tg["damage"])
			var tcol: Color = tg["color"] as Color
			if tnode != null and is_instance_valid(tnode):
				tnode.queue_free()
			var burst: MeshInstance3D = NprRigFactory.add_cyl(self, trad * 0.25, trad * 0.55, 16.0, tpos + Vector3(0.0, 8.0, 0.0), NprRigFactory.make_toon_mat(tcol, 0, 1.0, false, Color.WHITE, 1.0, tcol, 2.3), 12)
			_vfx_list.append({"node": burst, "life": 0.36, "max_life": 0.36, "grow": 1.2, "rise": 0.0})
			if player != null and _invuln_timer <= 0.0:
				var pdist: float = Vector2(player.global_position.x - tpos.x, player.global_position.z - tpos.z).length()
				if pdist <= trad:
					_apply_player_damage(tdmg)
			_telegraphs.remove_at(ti)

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
			if node.global_position.distance_to(p_pos) < 5.0:
				GameState.add_spirit_stones(45 + current_enemy_level * 2)
				node.queue_free()
				_loot_beams.remove_at(i)

	# Tick stage mechanics
	_tick_stage_mechanics(delta)

	# Tick enemy AI
	if player != null:
		for e: EnemyActor in enemies.duplicate():
			if not is_instance_valid(e) or not e.alive:
				continue
			var dmg: int = e.tick_ai(delta, player.global_position, player.is_flying)
			if dmg > 0 and _invuln_timer <= 0.0:
				_apply_player_damage(dmg)

func _apply_player_damage(raw_dmg: int) -> void:
	if player == null:
		return
	var taken: int = GameState.take_damage(raw_dmg)
	damage_dealt.emit(player.global_position + Vector3(0.0, 2.0, 0.0), taken, false)
	if GameState.hp <= 0:
		GameState.heal_full()
		if stage_builder != null:
			player.position = stage_builder.spawn_pos
			GameState.notice_requested.emit("道心受创，已退回本关归阵调息满血")
		else:
			player.position = Vector3(0.0, 0.2, 4.0)
			GameState.notice_requested.emit("道心受创，已瞬回云深仙镇调息满血")
