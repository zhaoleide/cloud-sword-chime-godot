class_name CombatSystem
extends Node3D

signal damage_dealt(world_pos: Vector3, amount: int, is_crit: bool)
signal boss_state_changed(active: bool, boss_name: String, hp: int, max_hp: int)
signal boss_poise_changed(cur_poise: int, max_poise: int, staggered: bool)
signal chapter_progress_changed(kills: int, required: int, boss_active: bool)
signal combo_changed(combo: int)
signal callout_triggered(world_pos: Vector3, text: String, color: Color)
signal lock_target_changed(target: Node3D)
signal boss_bgm_changed(active: bool)
signal boss_intro_triggered(boss_name: String, subtitle: String, accent_color: Color)
signal consumable_used(cid: String)

var player: PlayerController = null
var orbit_camera: OrbitCamera = null
var enemies: Array[EnemyActor] = []
var active_boss: EnemyActor = null
var locked_enemy: EnemyActor = null
var capture_mode: bool = false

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

var hit_combo: int = 0
var _hit_combo_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _hitstop_scale: float = 0.08
var _perfect_dodge_cd: float = 0.0
var last_boss_kill_slowmo_triggered: bool = false

var _vfx_list: Array[Dictionary] = []
var _loot_beams: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _boss_projectiles: Array[Dictionary] = []
var _lock_reticle: MeshInstance3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

static var _crescent_mesh_cache: Dictionary = {}
static var _slash_mat_cache: Dictionary = {}

static func get_crescent_cache_size() -> int:
	return _crescent_mesh_cache.size()

var _radar_enemies_cache: Array[Dictionary] = []
var _radar_pool: Array[Dictionary] = []

var _damage_buff_timer: float = 0.0
var _damage_buff_mult: float = 1.0
var _invuln_timer: float = 0.0
var _speed_buff_timer: float = 0.0
var _cd_buff_timer: float = 0.0
var _ward_buff_timer: float = 0.0
var _consumable_cds: Dictionary = {"heal_pill": 0.0, "spirit_pill": 0.0, "ward_talisman": 0.0}
var _regen_accum: float = 0.0
var _gauntlet_idx: int = 0

func _ready() -> void:
	_rng.randomize()
	spawn_trial_wave()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_hitstop_timer = 0.0

func _trigger_hitstop(dur: float) -> void:
	if capture_mode or DisplayServer.get_name() == "headless":
		return
	_hitstop_timer = maxf(_hitstop_timer, dur)
	_hitstop_scale = 0.08
	Engine.time_scale = 0.08

func _trigger_slowmo(dur: float, scale_val: float = 0.24) -> void:
	last_boss_kill_slowmo_triggered = true
	if capture_mode or DisplayServer.get_name() == "headless":
		return
	_hitstop_timer = maxf(_hitstop_timer, dur)
	_hitstop_scale = scale_val
	Engine.time_scale = scale_val

func clear_lock_on() -> void:
	locked_enemy = null
	if _lock_reticle != null and is_instance_valid(_lock_reticle):
		_lock_reticle.queue_free()
	_lock_reticle = null
	if player != null:
		player.lock_target = null
	if orbit_camera != null:
		orbit_camera.lock_target = null
	lock_target_changed.emit(null)

func toggle_lock_on() -> EnemyActor:
	if locked_enemy != null and is_instance_valid(locked_enemy) and locked_enemy.alive:
		clear_lock_on()
		return null
	if player == null:
		return null
	var p_pos: Vector3 = player.global_position
	var chosen: EnemyActor = null
	if active_boss != null and is_instance_valid(active_boss) and active_boss.alive:
		if active_boss.global_position.distance_to(p_pos) <= 36.0:
			chosen = active_boss
	if chosen == null:
		var best_dist: float = 36.0
		for e: EnemyActor in enemies:
			if is_instance_valid(e) and e.alive:
				var d: float = e.global_position.distance_to(p_pos)
				if d < best_dist:
					best_dist = d
					chosen = e
	if chosen == null:
		clear_lock_on()
		return null
	locked_enemy = chosen
	if _lock_reticle != null and is_instance_valid(_lock_reticle):
		_lock_reticle.queue_free()
	_lock_reticle = MeshInstance3D.new()
	var lr_in: float = 2.4 if chosen.is_boss else 1.15
	var lr_out: float = 2.75 if chosen.is_boss else 1.38
	_lock_reticle.mesh = NprRigFactory.get_torus_mesh(lr_in, lr_out, 24, 12)
	_lock_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lock_reticle.material_override = NprRigFactory.make_toon_mat(Color("#5ef2e1"), 0, 1.0, false, Color("#d4fff8"), 1.0, Color("#49e6d5"), 2.4)
	_lock_reticle.position = Vector3(chosen.global_position.x, 0.25, chosen.global_position.z)
	add_child(_lock_reticle)
	player.lock_target = chosen
	if orbit_camera != null:
		orbit_camera.lock_target = chosen
	lock_target_changed.emit(chosen)
	GameState.notice_requested.emit("锁定目标 · 「%s」" % chosen.display_name)
	return chosen

func clear_combat_entities() -> void:
	Engine.time_scale = 1.0
	_hitstop_timer = 0.0
	clear_lock_on()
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
	for bp: Dictionary in _boss_projectiles:
		var bn: Node3D = bp.get("node") as Node3D
		if bn != null and is_instance_valid(bn):
			bn.queue_free()
	_boss_projectiles.clear()
	_damage_buff_timer = 0.0
	_damage_buff_mult = 1.0
	_invuln_timer = 0.0
	_speed_buff_timer = 0.0
	_cd_buff_timer = 0.0
	_ward_buff_timer = 0.0
	_consumable_cds = {"heal_pill": 0.0, "spirit_pill": 0.0, "ward_talisman": 0.0}
	_perfect_dodge_cd = 0.0
	hit_combo = 0
	_hit_combo_timer = 0.0
	combo_changed.emit(0)
	boss_state_changed.emit(false, "", 0, 1)
	boss_poise_changed.emit(0, 1, false)
	boss_bgm_changed.emit(false)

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
	var affix_keys: Array = EnemyActor.ELITE_AFFIXES.keys()
	for i: int in range(spots.size()):
		var kind: String = enemy_pool[i % maxi(1, enemy_pool.size())]
		var affix: String = ""
		if i > 0 and (i + 1) % 4 == 0 and not affix_keys.is_empty():
			affix = str(affix_keys[int(i / 4) % affix_keys.size()])
		spawn_enemy(kind, spots[i], lvl_scale, affix)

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

func spawn_enemy(kind: String, pos: Vector3, level_scale: float = -1.0, elite_affix: String = "") -> EnemyActor:
	var e: EnemyActor = EnemyActor.new()
	var eff_scale: float = level_scale
	if eff_scale < 0.0:
		if ChapterData.is_boss_kind(kind) and current_mode == "chapter":
			eff_scale = 1.0
		elif ChapterData.is_boss_kind(kind) and current_mode == "secret_realm":
			eff_scale = 0.65 + float(active_secret_tier - 1) * 0.25
		else:
			eff_scale = 1.0 + float(maxi(0, GameState.level - 1)) * 0.10
	e.setup(kind, pos, eff_scale, elite_affix)
	if current_mode != "town":
		e.arena_x_limit = 48.0
		e.arena_z_min = -48.0
		e.arena_z_max = 48.0
	e.died.connect(_on_enemy_died)
	e.telegraph_attack_requested.connect(_spawn_boss_telegraph)
	if e.is_boss:
		e.phase_changed.connect(_on_boss_phase_changed)
		e.poise_changed.connect(_on_boss_poise_changed)
	else:
		e.projectile_requested.connect(_spawn_enemy_projectile)
	add_child(e)
	enemies.append(e)
	if e.is_boss:
		active_boss = e
		boss_state_changed.emit(true, e.display_name, e.hp, e.max_hp)
		boss_poise_changed.emit(e.poise, e.max_poise, false)
		boss_bgm_changed.emit(true)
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
	var intro_sub: String = "太古遗种 · 云深试炼首领"
	if current_mode == "chapter":
		var ch_meta: Dictionary = GameState.get_chapter(active_chapter_num)
		intro_sub = "第 %d 章 守关首领 · %s" % [active_chapter_num, str(ch_meta.get("title", ""))]
	elif current_mode == "secret_realm":
		intro_sub = "秘境第 %d 层 · 镇关首领" % active_secret_tier
	boss_intro_triggered.emit(boss.display_name, intro_sub, boss.accent_color)
	GameState.notice_requested.emit("首领降临 · 「%s」现身祭坛！" % boss.display_name)
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_boss_entrance()
	if orbit_camera != null:
		orbit_camera.add_shake(0.35, 0.35)
		if not capture_mode:
			orbit_camera.trigger_boss_intro(boss, 1.55)
	if current_mode == "chapter":
		chapter_progress_changed.emit(chapter_kills, kills_required_for_boss, true)
	return boss

func _spawn_ring_vfx(pos: Vector3, inner_r: float, outer_r: float, color: Color, life: float = 0.55, grow: float = 9.0, rise: float = 0.35) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var thickness: float = clampf((outer_r - inner_r) * 0.42, 0.08, 0.22)
	var mid_r: float = (inner_r + outer_r) * 0.5
	ring.mesh = NprRigFactory.get_torus_mesh(maxf(0.15, mid_r - thickness * 0.5), mid_r + thickness * 0.5, 24, 12)
	ring.position = Vector3(pos.x, maxf(0.22, pos.y), pos.z)
	ring.material_override = NprRigFactory.make_toon_mat(color, 0, 1.0, false, color.lightened(0.35), 0.75, color, 1.35)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_vfx_list.append({"node": ring, "life": life, "max_life": life, "grow": grow * 0.68, "rise": rise, "fade_alpha": true})

func _on_boss_phase_changed(boss: EnemyActor, _new_phase: int) -> void:
	if orbit_camera != null:
		orbit_camera.add_shake(0.42, 0.45)
	_spawn_ring_vfx(Vector3(boss.global_position.x, 0.35, boss.global_position.z), 2.6, 3.6, boss.accent_color, 0.65, 11.0, 0.4)
	callout_triggered.emit(boss.global_position + Vector3(0.0, 3.8, 0.0), "二阶段狂暴!", boss.accent_color)

func _on_boss_poise_changed(boss: EnemyActor, cur_poise: int, m_poise: int, staggered: bool) -> void:
	boss_poise_changed.emit(cur_poise, m_poise, staggered)
	if staggered and is_instance_valid(boss):
		callout_triggered.emit(boss.global_position + Vector3(0.0, 3.6, 0.0), "破防!", Color("#5ef2e1"))
		_spawn_ring_vfx(Vector3(boss.global_position.x, 0.45, boss.global_position.z), 2.2, 3.1, Color("#ffd859"), 0.72, 10.5, 0.6)
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_poise_break()
		_trigger_hitstop(0.065)
		if orbit_camera != null:
			orbit_camera.add_shake(0.36, 0.32)

func _on_player_dodged(origin: Vector3, dir: Vector3) -> void:
	var ghost: MeshInstance3D = NprRigFactory.add_sphere(
		self,
		0.55,
		origin,
		NprRigFactory.make_toon_mat(Color("#5ef2e1"), 0, 1.0, false, Color("#d4fff8"), 1.0, Color("#49e6d5"), 2.0),
		Vector3(0.85, 1.65, 0.85)
	)
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_list.append({"node": ghost, "life": 0.24, "max_life": 0.24, "vel": -dir * 2.5, "grow": 0.8, "rise": 0.3})
	_spawn_ring_vfx(Vector3(origin.x, 0.22, origin.z), 0.7, 0.95, Color("#6cf5e6"), 0.26, 4.5, 0.15)

func _on_player_parry_started(origin: Vector3, forward_dir: Vector3) -> void:
	var fwd: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0.0, 0.0, -1.0)
	fwd = fwd.normalized()
	var shield: MeshInstance3D = MeshInstance3D.new()
	shield.mesh = NprRigFactory.get_torus_mesh(0.72, 0.96, 24, 12)
	shield.position = origin + fwd * 1.15
	shield.rotation = Vector3(PI * 0.5, atan2(-fwd.x, -fwd.z), 0.0)
	shield.material_override = NprRigFactory.make_toon_mat(Color("#7efcf0"), 0, 1.0, false, Color("#fff2b0"), 1.0, Color("#ffd859"), 1.9)
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shield)
	_vfx_list.append({"node": shield, "life": 0.36, "max_life": 0.36, "grow": 1.1, "rise": 0.05, "fade_alpha": true})

func _on_flight_wake(pos: Vector3, dir: Vector3) -> void:
	var hdir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if hdir.length_squared() < 0.001:
		hdir = Vector3(0.0, 0.0, -1.0)
	hdir = hdir.normalized()
	var wake_yaw: float = atan2(-hdir.x, -hdir.z)
	var right: Vector3 = Vector3(-hdir.z, 0.0, hdir.x)
	var pal: Dictionary = GameState.get_weapon_visual_palette()
	var w_glow: Color = pal.get("glow", Color("#6ef5e6")) as Color
	var c_jade: Color = Color("#6ef5e6").lerp(w_glow, 0.50)
	var c_gold: Color = Color("#ffd96e").lerp(w_glow, 0.35)
	var mat_jade: ShaderMaterial = NprRigFactory.make_toon_mat(c_jade, 0, 1.0, false, Color("#e0fffb"), 0.9, c_jade, 1.6)
	var mat_gold: ShaderMaterial = NprRigFactory.make_toon_mat(c_gold, 0, 1.0, false, Color.WHITE, 0.9, c_gold, 1.4)
	for side: float in [-0.48, 0.48]:
		var ribbon: MeshInstance3D = NprRigFactory.add_sphere(
			self,
			0.18,
			pos + right * side - hdir * 0.9,
			mat_jade if side < 0.0 else mat_gold,
			Vector3(0.45, 0.22, 4.8)
		)
		ribbon.rotation.y = wake_yaw
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vfx_list.append({"node": ribbon, "life": 0.34, "max_life": 0.34, "vel": -hdir * 3.5, "grow": -0.35, "rise": -0.15})

func _spawn_enemy_projectile(enemy: EnemyActor, origin: Vector3, dir: Vector3, speed: float, dmg: int, color: Color) -> void:
	var orb_root: Node3D = Node3D.new()
	orb_root.position = Vector3(origin.x, 1.15, origin.z)
	var core: MeshInstance3D = NprRigFactory.add_sphere(
		orb_root,
		0.30,
		Vector3.ZERO,
		NprRigFactory.make_toon_mat(color.darkened(0.06), 0, 1.0, false, Color.WHITE, 0.85, color, 1.4)
	)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.mesh = NprRigFactory.get_torus_mesh(0.36, 0.46, 20, 10)
	halo.material_override = NprRigFactory.make_toon_mat(color.lightened(0.25), 0, 1.0, false, Color.WHITE, 0.8, color, 1.15)
	halo.rotation.x = PI * 0.5
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb_root.add_child(halo)
	add_child(orb_root)
	var hdir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if hdir.length_squared() < 0.001:
		hdir = Vector3(0.0, 0.0, 1.0)
	_boss_projectiles.append({
		"node": orb_root,
		"core": core,
		"halo": halo,
		"owner": enemy,
		"reflected": false,
		"dir": hdir.normalized(),
		"speed": speed,
		"damage": dmg,
		"life": 2.8,
		"color": color,
	})

func _spawn_boss_projectile(pos: Vector3, dir: Vector3, speed: float, dmg: int, color: Color, life: float = 3.2, owner_enemy: EnemyActor = null) -> void:
	var orb_root: Node3D = Node3D.new()
	orb_root.position = Vector3(pos.x, 1.15, pos.z)
	var core: MeshInstance3D = NprRigFactory.add_sphere(
		orb_root,
		0.48,
		Vector3.ZERO,
		NprRigFactory.make_toon_mat(color.darkened(0.08), 0, 1.0, false, Color("#ffe8a3"), 0.85, color, 1.45)
	)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.mesh = NprRigFactory.get_torus_mesh(0.58, 0.72, 20, 10)
	halo.material_override = NprRigFactory.make_toon_mat(Color("#ffcf66"), 0, 1.0, false, Color.WHITE, 0.9, Color("#ffae33"), 1.25)
	halo.rotation.x = PI * 0.5
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb_root.add_child(halo)
	add_child(orb_root)
	var hdir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if hdir.length_squared() < 0.001:
		hdir = Vector3(0.0, 0.0, 1.0)
	hdir = hdir.normalized()
	_boss_projectiles.append({
		"node": orb_root,
		"core": core,
		"halo": halo,
		"owner": owner_enemy,
		"reflected": false,
		"dir": hdir,
		"speed": speed,
		"damage": dmg,
		"life": life,
		"color": color,
	})

func _spawn_boss_telegraph(boss: EnemyActor, pattern: String, target_pos: Vector3, radius: float, damage: int, color: Color) -> void:
	var phase2: bool = (boss != null and is_instance_valid(boss) and boss.boss_phase >= 2)
	var origin: Vector3 = boss.global_position if (boss != null and is_instance_valid(boss)) else target_pos
	var to_t: Vector3 = Vector3(target_pos.x - origin.x, 0.0, target_pos.z - origin.z)
	var fwd: Vector3 = to_t.normalized() if to_t.length_squared() > 0.04 else Vector3(0.0, 0.0, -1.0)

	match pattern:
		"ground_slam":
			var slam_warn: MeshInstance3D = MeshInstance3D.new()
			slam_warn.mesh = NprRigFactory.get_torus_mesh(maxf(0.4, radius - 0.42), radius, 24, 12)
			slam_warn.position = Vector3(target_pos.x, 0.14, target_pos.z)
			slam_warn.material_override = NprRigFactory.make_toon_mat(color, 0, 1.0, false, Color("#ffdf88"), 0.9, color, 1.8)
			slam_warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(slam_warn)
			_telegraphs.append({
				"node": slam_warn,
				"pos": Vector3(target_pos.x, 0.0, target_pos.z),
				"radius": radius,
				"damage": damage,
				"timer": 0.62,
				"color": color,
				"pattern": "ground_slam",
				"owner": boss,
			})
		"sky_pillars":
			var count: int = 5 if phase2 else 3
			for i: int in range(count):
				var p_pos: Vector3 = Vector3(target_pos.x, 0.0, target_pos.z)
				if i > 0:
					var ang: float = float(i - 1) * TAU / float(maxi(1, count - 1)) + _rng.randf_range(-0.25, 0.25)
					var off_r: float = _rng.randf_range(4.6, 6.8)
					p_pos += Vector3(cos(ang) * off_r, 0.0, sin(ang) * off_r)
				var warn: MeshInstance3D = MeshInstance3D.new()
				warn.mesh = NprRigFactory.get_torus_mesh(maxf(0.4, radius * 0.72), radius, 24, 12)
				warn.position = Vector3(p_pos.x, 0.16, p_pos.z)
				warn.material_override = NprRigFactory.make_toon_mat(color, 0, 1.0, false, Color.WHITE, 1.0, color, 2.2)
				warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(warn)
				_telegraphs.append({
					"node": warn,
					"pos": p_pos,
					"radius": radius,
					"damage": damage,
					"timer": 0.74 + float(i) * 0.16,
					"color": color,
					"pattern": pattern,
					"owner": boss,
				})
		"line_barrage":
			var lane_len: float = 16.0
			var lane: MeshInstance3D = NprRigFactory.add_box(
				self,
				Vector3(3.4, 0.14, lane_len),
				Vector3(origin.x, 0.14, origin.z) + fwd * (lane_len * 0.5),
				NprRigFactory.make_toon_mat(color, 0, 1.0, false, Color.WHITE, 1.0, color, 2.1)
			)
			lane.rotation.y = atan2(-fwd.x, -fwd.z)
			lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_telegraphs.append({
				"node": lane,
				"pos": Vector3(origin.x, 0.0, origin.z) + fwd * 1.8,
				"dir": fwd,
				"radius": 2.6,
				"damage": damage,
				"timer": 0.65,
				"color": color,
				"pattern": pattern,
				"proj_count": 5 if phase2 else 3,
				"owner": boss,
			})
		"charge_cleave":
			var c_len: float = 12.5
			var c_lane: MeshInstance3D = NprRigFactory.add_box(
				self,
				Vector3(4.2, 0.16, c_len),
				Vector3(origin.x, 0.15, origin.z) + fwd * (c_len * 0.5),
				NprRigFactory.make_toon_mat(color, 0, 1.0, false, Color("#ffdf88"), 1.0, color, 2.5)
			)
			c_lane.rotation.y = atan2(-fwd.x, -fwd.z)
			c_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if boss != null and is_instance_valid(boss) and not boss.is_staggered():
				boss.start_charge_dash(fwd, 26.0, 0.42)
			_telegraphs.append({
				"node": c_lane,
				"pos": Vector3(origin.x, 0.0, origin.z) + fwd * 10.2,
				"origin": Vector3(origin.x, 0.0, origin.z),
				"dir": fwd,
				"radius": maxf(4.8, radius),
				"damage": int(round(float(damage) * 1.15)),
				"timer": 0.50,
				"color": color,
				"pattern": pattern,
				"owner": boss,
			})
		_:
			# nova_ring: dual concentric rings + radial projectiles on detonation
			var warn_outer: MeshInstance3D = MeshInstance3D.new()
			warn_outer.mesh = NprRigFactory.get_torus_mesh(maxf(0.5, radius - 0.55), radius, 28, 12)
			warn_outer.position = Vector3(target_pos.x, 0.16, target_pos.z)
			warn_outer.material_override = NprRigFactory.make_toon_mat(color, 0, 1.0, false, Color.WHITE, 1.0, color, 2.2)
			warn_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(warn_outer)

			var warn_inner: MeshInstance3D = MeshInstance3D.new()
			warn_inner.mesh = NprRigFactory.get_torus_mesh(maxf(0.3, radius * 0.46 - 0.35), radius * 0.46, 24, 12)
			warn_inner.position = Vector3(0.0, 0.02, 0.0)
			warn_inner.material_override = warn_outer.material_override
			warn_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			warn_outer.add_child(warn_inner)

			_telegraphs.append({
				"node": warn_outer,
				"pos": Vector3(target_pos.x, 0.0, target_pos.z),
				"radius": radius,
				"damage": damage,
				"timer": 0.85,
				"color": color,
				"pattern": "nova_ring",
				"proj_count": 12 if phase2 else 8,
				"owner": boss,
			})

func _on_enemy_died(e: EnemyActor) -> void:
	enemies.erase(e)
	if locked_enemy == e:
		clear_lock_on()
	var drop_pos: Vector3 = e.global_position
	var was_boss: bool = e.is_boss
	var was_elite: bool = e.is_elite
	var b_name: String = e.display_name
	if was_boss:
		active_boss = null
		boss_state_changed.emit(false, "", 0, 1)
		boss_poise_changed.emit(0, 1, false)
		boss_bgm_changed.emit(false)
		_trigger_slowmo(0.38, 0.24)
		callout_triggered.emit(drop_pos + Vector3(0.0, 3.6, 0.0), "首领伏诛!", Color("#ffe066"))
		_spawn_ring_vfx(Vector3(drop_pos.x, 0.45, drop_pos.z), 2.4, 3.6, Color("#ffd859"), 0.78, 12.0, 0.5)
		var shard_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#ffe066"), 0, 1.0, false, Color.WHITE, 1.0, Color("#5ef2e1"), 2.2)
		for si: int in range(6):
			var sa: float = float(si) * TAU / 6.0
			var shard: MeshInstance3D = NprRigFactory.add_sphere(self, 0.34, drop_pos + Vector3(0.0, 1.6, 0.0), shard_mat, Vector3(0.6, 1.6, 0.6))
			_vfx_list.append({"node": shard, "life": 0.62, "max_life": 0.62, "vel": Vector3(cos(sa) * 11.0, 5.5, sin(sa) * 11.0), "grow": -0.4, "rise": 0.0, "fade_alpha": true})
		if orbit_camera != null:
			orbit_camera.add_shake(0.42, 0.35)
	GameState.record_kill(was_boss, b_name, current_enemy_level, was_elite)
	_spawn_loot_beam(drop_pos, "divine" if was_boss else ("immortal" if was_elite else ("spirit" if _rng.randf() < 0.4 else "fine")))

	var affix_keys: Array = EnemyActor.ELITE_AFFIXES.keys()
	if current_mode == "chapter":
		chapter_kills += 1
		if was_boss:
			boss_cleared_this_run = true
			GameState.record_chapter_clear(active_stage_id)
		elif not boss_spawned_this_run and not boss_cleared_this_run and chapter_kills >= kills_required_for_boss:
			summon_boss()
		elif enemies.size() < 4 and not boss_cleared_this_run:
			var kind: String = enemy_pool[_rng.randi_range(0, maxi(0, enemy_pool.size() - 1))]
			var af: String = str(affix_keys[_rng.randi_range(0, affix_keys.size() - 1)]) if (_rng.randf() < 0.28 and not affix_keys.is_empty()) else ""
			spawn_enemy(kind, Vector3(_rng.randf_range(-24.0, 24.0), 0.0, _rng.randf_range(-26.0, 22.0)), -1.0, af)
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
			var af2: String = str(affix_keys[_rng.randi_range(0, affix_keys.size() - 1)]) if (_rng.randf() < 0.28 and not affix_keys.is_empty()) else ""
			spawn_enemy(kind2, Vector3(_rng.randf_range(-26.0, 26.0), 0.0, _rng.randf_range(-28.0, 22.0)), -1.0, af2)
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
	player.heavy_slash_triggered.connect(handle_heavy_slash)
	player.parry_started.connect(_on_player_parry_started)
	player.skill_triggered.connect(handle_skill)
	player.treasure_triggered.connect(handle_treasure_skill)
	player.dodged.connect(_on_player_dodged)
	player.flight_wake_requested.connect(_on_flight_wake)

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

func _make_crescent_slash_mesh(inner_r: float, outer_r: float, arc_rad: float, base_col: Color, peak_alpha: float = 0.92, segments: int = 24, reverse_sweep: bool = false) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid_r: float = (inner_r + outer_r) * 0.5
	var max_half_w: float = (outer_r - inner_r) * 0.5
	for i: int in range(segments):
		var t0: float = float(i) / float(segments)
		var t1: float = float(i + 1) / float(segments)
		var p0: float = pow(sin(t0 * PI), 0.72)
		var p1: float = pow(sin(t1 * PI), 0.72)
		var a0: float = -PI * 0.5 + lerpf(-arc_rad * 0.5, arc_rad * 0.5, t0)
		var a1: float = -PI * 0.5 + lerpf(-arc_rad * 0.5, arc_rad * 0.5, t1)
		var r_out0: float = mid_r + max_half_w * 1.15 * p0
		var r_in0: float = mid_r - max_half_w * 0.85 * p0
		var r_out1: float = mid_r + max_half_w * 1.15 * p1
		var r_in1: float = mid_r - max_half_w * 0.85 * p1
		var lead0: float = (0.35 + 0.65 * (1.0 - t0)) if reverse_sweep else (0.35 + 0.65 * t0)
		var lead1: float = (0.35 + 0.65 * (1.0 - t1)) if reverse_sweep else (0.35 + 0.65 * t1)
		var alpha0: float = clampf(peak_alpha * pow(sin(t0 * PI), 0.60) * lead0, 0.0, 1.0)
		var alpha1: float = clampf(peak_alpha * pow(sin(t1 * PI), 0.60) * lead1, 0.0, 1.0)
		var c_out0: Color = Color(base_col.r, base_col.g, base_col.b, alpha0)
		var c_in0: Color = Color(base_col.r, base_col.g, base_col.b, alpha0 * 0.42)
		var c_out1: Color = Color(base_col.r, base_col.g, base_col.b, alpha1)
		var c_in1: Color = Color(base_col.r, base_col.g, base_col.b, alpha1 * 0.42)
		var v_in0: Vector3 = Vector3(cos(a0) * r_in0, 0.0, sin(a0) * r_in0)
		var v_out0: Vector3 = Vector3(cos(a0) * r_out0, 0.0, sin(a0) * r_out0)
		var v_in1: Vector3 = Vector3(cos(a1) * r_in1, 0.0, sin(a1) * r_in1)
		var v_out1: Vector3 = Vector3(cos(a1) * r_out1, 0.0, sin(a1) * r_out1)
		st.set_color(c_in0); st.add_vertex(v_in0)
		st.set_color(c_out0); st.add_vertex(v_out0)
		st.set_color(c_out1); st.add_vertex(v_out1)
		st.set_color(c_in0); st.add_vertex(v_in0)
		st.set_color(c_out1); st.add_vertex(v_out1)
		st.set_color(c_in1); st.add_vertex(v_in1)
	var mesh: ArrayMesh = st.commit()
	return mesh

func _get_cached_crescent_mesh(inner_r: float, outer_r: float, arc_rad: float, peak_alpha: float = 0.92, segments: int = 24, reverse_sweep: bool = false) -> ArrayMesh:
	var key: String = "%.2f|%.2f|%.3f|%.2f|%d|%s" % [inner_r, outer_r, arc_rad, peak_alpha, segments, str(reverse_sweep)]
	if _crescent_mesh_cache.has(key):
		return _crescent_mesh_cache[key] as ArrayMesh
	var mesh: ArrayMesh = _make_crescent_slash_mesh(inner_r, outer_r, arc_rad, Color.WHITE, peak_alpha, segments, reverse_sweep)
	_crescent_mesh_cache[key] = mesh
	return mesh

func _get_slash_material(tint_col: Color) -> StandardMaterial3D:
	var key: String = tint_col.to_html(true)
	if _slash_mat_cache.has(key):
		return _slash_mat_cache[key] as StandardMaterial3D
	var mat: StandardMaterial3D = _make_slash_material()
	mat.albedo_color = Color(tint_col.r, tint_col.g, tint_col.b, 1.0)
	_slash_mat_cache[key] = mat
	return mat

func _make_slash_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat

func handle_combo_attack(combo_step: int, origin: Vector3, forward_dir: Vector3) -> int:
	var w_pal: Dictionary = GameState.get_weapon_visual_palette()
	var w_glow: Color = w_pal.get("glow", Color("#64c4be")) as Color
	var base_core: Color = Color("#ebfffd") if combo_step == 0 else (Color("#b8ffe8") if combo_step == 1 else Color("#fff6c4"))
	var base_trail: Color = Color("#45e0d4") if combo_step == 0 else (Color("#30d6a0") if combo_step == 1 else Color("#ffbe3d"))
	var blend_w: float = 0.55 if combo_step == 2 else 0.35
	var core_col: Color = base_core.lerp(w_glow.lightened(0.35), blend_w * 0.65)
	var trail_col: Color = base_trail.lerp(w_glow, blend_w)
	var base_yaw: float = rad_to_deg(atan2(-forward_dir.x, -forward_dir.z))
	var tilt: Vector3 = Vector3(12.0, base_yaw, -22.0) if combo_step == 0 else (Vector3(-10.0, base_yaw, 24.0) if combo_step == 1 else Vector3(5.0, base_yaw, 0.0))
	var reverse_sw: bool = (combo_step == 1)

	# Outer glowing crescent trail ribbon
	var outer_arc: MeshInstance3D = MeshInstance3D.new()
	var outer_span: float = deg_to_rad(195.0 if combo_step == 2 else 148.0)
	outer_arc.mesh = _get_cached_crescent_mesh(1.55 + float(combo_step) * 0.28, 2.75 + float(combo_step) * 0.36, outer_span, 0.88, 26, reverse_sw)
	outer_arc.material_override = _get_slash_material(trail_col)
	outer_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outer_arc.position = origin + forward_dir * 0.55 + Vector3(0.0, 0.12, 0.0)
	outer_arc.rotation_degrees = tilt
	add_child(outer_arc)
	_vfx_list.append({"node": outer_arc, "life": 0.28, "max_life": 0.28, "grow": 1.15 if combo_step == 2 else 0.85, "rise": 0.12, "fade_alpha": true})

	# Inner bright blade edge ribbon
	var inner_arc: MeshInstance3D = MeshInstance3D.new()
	var inner_span: float = deg_to_rad(172.0 if combo_step == 2 else 128.0)
	inner_arc.mesh = _get_cached_crescent_mesh(2.15 + float(combo_step) * 0.30, 2.68 + float(combo_step) * 0.35, inner_span, 0.96, 22, reverse_sw)
	inner_arc.material_override = _get_slash_material(core_col)
	inner_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner_arc.position = origin + forward_dir * 0.62 + Vector3(0.0, 0.18, 0.0)
	inner_arc.rotation_degrees = tilt + Vector3(0.0, 8.0 if combo_step == 0 else -8.0, 0.0)
	add_child(inner_arc)
	_vfx_list.append({"node": inner_arc, "life": 0.22, "max_life": 0.22, "grow": 1.35, "rise": 0.18, "fade_alpha": true})

	var dmg_mult: float = (1.0 + float(combo_step) * 0.22) * (1.0 + GameState.get_school_bonus("sword"))
	var poise_dmg: int = 42 if combo_step == 2 else 18
	var hit_center: Vector3 = origin + forward_dir * 2.8
	_check_breakable_props(hit_center, 4.8)
	return _apply_aoe_damage(hit_center, 4.8, dmg_mult, poise_dmg)

func handle_heavy_slash(charge_ratio: float, origin: Vector3, forward_dir: Vector3) -> int:
	var cr: float = clampf(charge_ratio, 0.0, 1.0)
	var w_pal: Dictionary = GameState.get_weapon_visual_palette()
	var w_glow: Color = w_pal.get("glow", Color("#ffd859")) as Color
	var trail_col: Color = Color("#ffd052").lerp(w_glow, 0.62)
	var core_col: Color = Color("#fff8d6").lerp(w_glow.lightened(0.45), 0.45)
	var base_yaw: float = rad_to_deg(atan2(-forward_dir.x, -forward_dir.z))

	var outer_arc: MeshInstance3D = MeshInstance3D.new()
	outer_arc.mesh = _get_cached_crescent_mesh(2.15, 3.92, deg_to_rad(225.0), 0.96, 32, false)
	outer_arc.material_override = _get_slash_material(trail_col)
	outer_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outer_arc.position = origin + forward_dir * 0.85 + Vector3(0.0, 0.12, 0.0)
	outer_arc.rotation_degrees = Vector3(8.0, base_yaw, -12.0)
	add_child(outer_arc)
	_vfx_list.append({"node": outer_arc, "life": 0.42, "max_life": 0.42, "grow": 1.35, "rise": 0.14, "fade_alpha": true})

	var inner_arc: MeshInstance3D = MeshInstance3D.new()
	inner_arc.mesh = _get_cached_crescent_mesh(2.85, 3.82, deg_to_rad(198.0), 1.0, 26, false)
	inner_arc.material_override = _get_slash_material(core_col)
	inner_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner_arc.position = origin + forward_dir * 0.95 + Vector3(0.0, 0.22, 0.0)
	inner_arc.rotation_degrees = Vector3(8.0, base_yaw + 6.0, -10.0)
	add_child(inner_arc)
	_vfx_list.append({"node": inner_arc, "life": 0.34, "max_life": 0.34, "grow": 1.55, "rise": 0.22, "fade_alpha": true})

	_spawn_ring_vfx(Vector3(origin.x, 0.28, origin.z) + forward_dir * 2.4, 1.4, 2.1, trail_col, 0.42, 7.8, 0.2)

	var dmg_mult: float = (1.55 + cr * 1.30) * (1.0 + GameState.get_school_bonus("sword"))
	var poise_dmg: int = 68 if cr >= 0.45 else 44
	var hit_center: Vector3 = origin + forward_dir * 3.4
	_check_breakable_props(hit_center, 6.2)
	var dealt: int = _apply_aoe_damage(hit_center, 6.2, dmg_mult, poise_dmg)
	if cr >= 0.45:
		callout_triggered.emit(origin + forward_dir * 2.2 + Vector3(0.0, 1.8, 0.0), "破甲重斩!", Color("#ffe066"))
		if orbit_camera != null:
			orbit_camera.add_shake(0.26, 0.22)
		_trigger_hitstop(0.052)
	return dealt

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
		total_dmg += _apply_aoe_damage(c1, 8.8, 1.75 * (1.0 + GameState.get_school_bonus("sword")), 48)
	elif skill_idx == 2:
		GameState.notice_requested.emit("仙术 · 业火红莲！")
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_chime(0.85)
		var lotus: MeshInstance3D = MeshInstance3D.new()
		lotus.mesh = NprRigFactory.get_torus_mesh(1.6, 2.6, 24, 12)
		lotus.position = Vector3(origin.x, 0.25, origin.z)
		lotus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lotus.material_override = NprRigFactory.make_toon_mat(Color("#ff623d"), 0, 1.0, false, Color("#ffdc85"), 1.0, Color("#ff491c"), 2.8)
		add_child(lotus)
		_vfx_list.append({"node": lotus, "life": 0.68, "max_life": 0.68, "grow": 6.5, "rise": 0.8})
		for i: int in range(6):
			var ang: float = float(i) * TAU / 6.0
			var petal: MeshInstance3D = NprRigFactory.add_sphere(self, 0.65, origin + Vector3(cos(ang) * 2.2, 0.2, sin(ang) * 2.2), lotus.material_override, Vector3(1.2, 2.1, 0.7))
			petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_vfx_list.append({"node": petal, "life": 0.55, "max_life": 0.55, "vel": Vector3(cos(ang) * 8.0, 2.0, sin(ang) * 8.0), "grow": 0.6, "rise": 0.0})
		_check_breakable_props(origin, 9.5)
		total_dmg += _apply_aoe_damage(origin, 9.5, 2.05 * (1.0 + GameState.get_school_bonus("fire")), 58)
	elif skill_idx == 3:
		GameState.notice_requested.emit("仙术 · 九天引雷诀！")
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_thunder()
		var bolt_mat: ShaderMaterial = NprRigFactory.make_toon_mat(Color("#7c4dff"), 0, 1.0, false, Color("#c9b0ff"), 0.8, Color("#6e35ff"), 1.35)
		var struck: int = 0
		for e: EnemyActor in enemies.duplicate():
			if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 20.0 and struck < 5:
				var pillar: MeshInstance3D = NprRigFactory.add_cyl(self, 0.28, 0.52, 22.0, e.global_position + Vector3(0.0, 11.0, 0.0), bolt_mat, 10)
				pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_vfx_list.append({"node": pillar, "life": 0.42, "max_life": 0.42, "grow": 0.8, "rise": 0.0})
				struck += 1
		if struck == 0:
			var p2: MeshInstance3D = NprRigFactory.add_cyl(self, 0.30, 0.58, 22.0, origin + forward_dir * 6.0 + Vector3(0.0, 11.0, 0.0), bolt_mat, 10)
			p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_vfx_list.append({"node": p2, "life": 0.42, "max_life": 0.42, "grow": 0.8, "rise": 0.0})
		var c3: Vector3 = origin + forward_dir * 4.5
		_check_breakable_props(c3, 13.5)
		total_dmg += _apply_aoe_damage(c3, 13.5, 2.55 * (1.0 + GameState.get_school_bonus("thunder")), 72)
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
	ring.mesh = NprRigFactory.get_torus_mesh(2.0, 2.8, 24, 12)
	ring.position = Vector3(origin.x, 0.35, origin.z)
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			total_dmg = _apply_aoe_damage(origin, 14.0, 2.9 * star_mult, 95)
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
			total_dmg = _apply_aoe_damage(origin, 15.0, 2.8 * star_mult, 95)
		"heaven_seal":
			var seal: MeshInstance3D = NprRigFactory.add_box(self, Vector3(4.2, 3.6, 4.2), origin + Vector3(0.0, 8.5, 0.0), ring_mat)
			_vfx_list.append({"node": seal, "life": 0.45, "max_life": 0.45, "vel": Vector3(0.0, -18.0, 0.0), "grow": 0.5, "rise": 0.0})
			for e: EnemyActor in enemies.duplicate():
				if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 16.0:
					e.apply_slow(3.5, 0.35)
			total_dmg = _apply_aoe_damage(origin, 16.0, 3.6 * star_mult, 110)
		"asura_banner":
			_damage_buff_timer = 6.0
			_damage_buff_mult = 1.38
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(GameState.max_hp * 0.25))
			total_dmg = _apply_aoe_damage(origin, 14.0, 2.6 * star_mult, 95)
		"thunder_drum":
			for i: int in range(8):
				var ang: float = float(i) * TAU / 8.0
				var bolt: MeshInstance3D = NprRigFactory.add_cyl(self, 0.32, 0.58, 22.0, origin + Vector3(cos(ang) * 5.5, 11.0, sin(ang) * 5.5), ring_mat, 8)
				_vfx_list.append({"node": bolt, "life": 0.48, "max_life": 0.48, "grow": 0.8, "rise": 0.0})
			total_dmg = _apply_aoe_damage(origin, 18.0, 3.4 * star_mult, 105)
		"frost_mirror":
			_invuln_timer = 2.2
			for tg: Dictionary in _telegraphs:
				var tn: Node3D = tg.get("node") as Node3D
				if tn != null and is_instance_valid(tn):
					tn.queue_free()
			_telegraphs.clear()
			for bp: Dictionary in _boss_projectiles:
				var bn: Node3D = bp.get("node") as Node3D
				if bn != null and is_instance_valid(bn):
					bn.queue_free()
			_boss_projectiles.clear()
			for e: EnemyActor in enemies.duplicate():
				if is_instance_valid(e) and e.alive and e.global_position.distance_to(origin) < 18.0:
					e.apply_slow(4.0, 0.0)
			total_dmg = _apply_aoe_damage(origin, 16.0, 2.7 * star_mult, 95)
		"jade_lotus_seat":
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(GameState.max_hp * 0.45))
			GameState.spirit = GameState.max_spirit
			total_dmg = _apply_aoe_damage(origin, 16.0, 2.8 * star_mult, 95)
		"donghuang_bell":
			_invuln_timer = 3.2
			var bell: MeshInstance3D = NprRigFactory.add_cyl(self, 1.4, 2.2, 3.4, origin + Vector3(0.0, 2.5, 0.0), ring_mat, 14)
			_vfx_list.append({"node": bell, "life": 0.65, "max_life": 0.65, "grow": 4.2, "rise": 0.6})
			total_dmg = _apply_aoe_damage(origin, 18.0, 3.5 * star_mult, 105)
		"zhuxian_scroll":
			for i: int in range(4):
				var ang: float = float(i) * TAU / 4.0 + 0.78
				var col_vfx: MeshInstance3D = NprRigFactory.add_cyl(self, 0.45, 0.85, 24.0, origin + Vector3(cos(ang) * 7.0, 12.0, sin(ang) * 7.0), ring_mat, 8)
				_vfx_list.append({"node": col_vfx, "life": 0.65, "max_life": 0.65, "grow": 1.6, "rise": 0.0})
			total_dmg = _apply_aoe_damage(origin, 22.0, 4.2 * star_mult, 115)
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
			total_dmg = _apply_aoe_damage(origin, 24.0, 4.8 * star_mult, 125)

	_check_breakable_props(origin, 16.0)
	if orbit_camera != null:
		orbit_camera.add_shake(0.38, 0.34)
	GameState.stats_changed.emit()
	return total_dmg

func _spawn_impact_sparks(pos: Vector3, from_pos: Vector3, is_crit: bool) -> void:
	var out_dir: Vector3 = pos - from_pos
	out_dir.y = 0.0
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3(0.0, 0.0, 1.0)
	else:
		out_dir = out_dir.normalized()
	var spark_col: Color = Color("#ffe066") if is_crit else Color("#7efcf0")
	var spark_mat: ShaderMaterial = NprRigFactory.make_toon_mat(spark_col, 0, 1.0, false, Color.WHITE, 1.0, spark_col, 2.5)
	for i: int in range(3):
		var spread: float = (float(i) - 1.0) * 0.58 + _rng.randf_range(-0.18, 0.18)
		var d: Vector3 = out_dir.rotated(Vector3.UP, spread)
		var spd: float = _rng.randf_range(7.0, 12.0)
		var spark: MeshInstance3D = NprRigFactory.add_sphere(self, 0.18 if is_crit else 0.14, pos + Vector3(0.0, 1.3, 0.0), spark_mat, Vector3(0.7, 0.7, 2.2))
		spark.rotation.y = atan2(-d.x, -d.z)
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vfx_list.append({"node": spark, "life": 0.22, "max_life": 0.22, "vel": d * spd + Vector3(0.0, _rng.randf_range(1.2, 3.2), 0.0), "grow": 0.0, "rise": 0.0})

func _apply_aoe_damage(center: Vector3, radius: float, mult: float, poise_dmg: int = 12) -> int:
	var total: int = 0
	var hit_any: bool = false
	var any_crit: bool = false
	var buff_m: float = _damage_buff_mult if _damage_buff_timer > 0.0 else 1.0
	if _ward_buff_timer > 0.0:
		buff_m *= 1.20
	for e: EnemyActor in enemies.duplicate():
		if not is_instance_valid(e) or not e.alive:
			continue
		if e.global_position.distance_to(center) <= radius + (2.4 if e.is_boss else 0.8):
			hit_any = true
			var is_crit: bool = _rng.randf() < GameState.crit_rate
			if is_crit:
				any_crit = true
			var raw: float = float(GameState.attack_power) * mult * buff_m * (1.75 if is_crit else 1.0)
			var dealt: int = e.take_damage(int(raw), center, poise_dmg, is_crit or poise_dmg >= 42)
			total += dealt
			hit_combo += 1
			_hit_combo_timer = 3.8
			combo_changed.emit(hit_combo)
			_spawn_impact_sparks(e.global_position, center, is_crit)
			damage_dealt.emit(e.global_position + Vector3(0.0, 2.4, 0.0), dealt, is_crit)
			if e.is_boss and e.alive:
				boss_state_changed.emit(true, e.display_name, e.hp, e.max_hp)
	if hit_any:
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_hit(any_crit)
		if any_crit or poise_dmg >= 42:
			_trigger_hitstop(0.038)
	return total

func _trigger_perfect_dodge() -> void:
	if player == null or _perfect_dodge_cd > 0.0:
		return
	_perfect_dodge_cd = 0.45
	_invuln_timer = maxf(_invuln_timer, 0.55)
	GameState.spirit = minf(GameState.max_spirit, GameState.spirit + 18.0)
	GameState.stats_changed.emit()
	GameState.notice_requested.emit("极限闪避！灵力 +18")
	callout_triggered.emit(player.global_position + Vector3(0.0, 2.5, 0.0), "极限闪避!", Color("#7efcf0"))
	_spawn_ring_vfx(Vector3(player.global_position.x, 0.25, player.global_position.z), 0.9, 1.35, Color("#7efcf0"), 0.42, 7.5, 0.25)
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_perfect_dodge()
	if orbit_camera != null:
		orbit_camera.add_shake(0.16, 0.14)

func _trigger_perfect_parry(attacker: EnemyActor, proj: Dictionary = {}) -> void:
	if player == null:
		return
	player.on_parry_success()
	_invuln_timer = maxf(_invuln_timer, 0.50)
	GameState.spirit = minf(GameState.max_spirit, GameState.spirit + 22.0)
	GameState.stats_changed.emit()
	callout_triggered.emit(player.global_position + Vector3(0.0, 2.7, 0.0), "完美弹反!", Color("#ffe066"))
	_spawn_ring_vfx(Vector3(player.global_position.x, 0.35, player.global_position.z), 1.0, 1.55, Color("#ffe066"), 0.42, 8.8, 0.25)
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_parry()
	if orbit_camera != null:
		orbit_camera.add_shake(0.28, 0.22)
	if not proj.is_empty():
		proj["reflected"] = true
		proj["speed"] = 24.0
		proj["life"] = 2.4
		var p_node: Node3D = proj.get("node") as Node3D
		var cur_dir: Vector3 = proj.get("dir", Vector3(0.0, 0.0, 1.0)) as Vector3
		var target_enemy: EnemyActor = attacker if (attacker != null and is_instance_valid(attacker) and attacker.alive) else null
		if target_enemy == null and p_node != null:
			var best_d: float = 48.0
			for e: EnemyActor in enemies:
				if is_instance_valid(e) and e.alive:
					var d: float = e.global_position.distance_to(p_node.position)
					if d < best_d:
						best_d = d
						target_enemy = e
		if target_enemy != null and p_node != null:
			var aim: Vector3 = target_enemy.global_position - p_node.position
			aim.y = 0.0
			proj["dir"] = aim.normalized() if aim.length_squared() > 0.01 else -cur_dir
		else:
			proj["dir"] = -cur_dir
		var core: MeshInstance3D = proj.get("core") as MeshInstance3D
		if core != null:
			core.material_override = NprRigFactory.make_toon_mat(Color("#7efcf0"), 0, 1.0, false, Color.WHITE, 1.0, Color("#ffe066"), 2.1)
		var halo: MeshInstance3D = proj.get("halo") as MeshInstance3D
		if halo != null:
			halo.material_override = NprRigFactory.make_toon_mat(Color("#ffe066"), 0, 1.0, false, Color.WHITE, 1.0, Color("#ffd464"), 1.8)
		_trigger_hitstop(0.050)
		GameState.notice_requested.emit("完美弹反！弹幕反击 · 灵力 +22")
	else:
		# Melee or telegraph parry riposte shockwave
		var hit_dealt: int = _apply_aoe_damage(player.global_position, 6.8, 1.85, 75)
		if attacker != null and is_instance_valid(attacker) and attacker.alive:
			if attacker.global_position.distance_to(player.global_position) > 6.8 + (2.4 if attacker.is_boss else 0.8):
				var r_dmg: int = attacker.take_damage(int(float(GameState.attack_power) * 1.85), player.global_position, 75, true)
				damage_dealt.emit(attacker.global_position + Vector3(0.0, 2.5, 0.0), r_dmg, true)
				hit_dealt += r_dmg
				if attacker.is_boss and attacker.alive:
					boss_state_changed.emit(true, attacker.display_name, attacker.hp, attacker.max_hp)
		_trigger_hitstop(0.055)
		GameState.notice_requested.emit("完美弹反！反击剑波造成 %d 伤害并大幅削韧" % hit_dealt)

func get_consumable_cooldown(cid: String) -> float:
	return maxf(0.0, float(_consumable_cds.get(cid, 0.0)))

func get_ward_remaining() -> float:
	return maxf(0.0, _ward_buff_timer)

func use_consumable(cid: String) -> bool:
	if player == null or not GameState.CONSUMABLE_SPECS.has(cid):
		return false
	var spec: Dictionary = GameState.CONSUMABLE_SPECS[cid] as Dictionary
	if not bool(spec.get("is_combat", false)):
		return false
	if get_consumable_cooldown(cid) > 0.0:
		GameState.notice_requested.emit("「%s」调息中（剩余 %.1fs）" % [str(spec.get("short_name", "")), get_consumable_cooldown(cid)])
		return false
	if cid == "heal_pill" and GameState.hp >= GameState.max_hp:
		GameState.notice_requested.emit("气血已满，无需服用回春灵丹")
		return false
	if not GameState.consume_item(cid):
		GameState.notice_requested.emit("「%s」已耗尽，可赴青莲丹房炼制" % str(spec.get("name", "")))
		return false
	_consumable_cds[cid] = float(spec.get("cd", 6.0))
	match cid:
		"heal_pill":
			var gain: int = maxi(20, int(round(float(GameState.max_hp) * 0.45)))
			GameState.hp = mini(GameState.max_hp, GameState.hp + gain)
			_spawn_ring_vfx(Vector3(player.global_position.x, 0.25, player.global_position.z), 0.9, 1.35, Color("#4ce8a8"), 0.48, 5.2, 0.6)
			callout_triggered.emit(player.global_position + Vector3(0.0, 2.5, 0.0), "+%d 气血" % gain, Color("#4ce8a8"))
			GameState.notice_requested.emit("服下回春灵丹 · 气血 +%d" % gain)
		"spirit_pill":
			GameState.spirit = minf(GameState.max_spirit, GameState.spirit + 65.0)
			player.reduce_skill_cooldowns(0.30)
			_spawn_ring_vfx(Vector3(player.global_position.x, 0.25, player.global_position.z), 0.9, 1.35, Color("#5ef2e1"), 0.48, 5.6, 0.5)
			callout_triggered.emit(player.global_position + Vector3(0.0, 2.5, 0.0), "灵力 +65", Color("#5ef2e1"))
			GameState.notice_requested.emit("服下聚灵凝元丹 · 灵力 +65 且技能冷却 -30%")
		"ward_talisman":
			_ward_buff_timer = 10.0
			_spawn_ring_vfx(Vector3(player.global_position.x, 0.35, player.global_position.z), 1.1, 1.65, Color("#ffd464"), 0.56, 6.0, 0.55)
			callout_triggered.emit(player.global_position + Vector3(0.0, 2.6, 0.0), "玄罡护体!", Color("#ffd464"))
			GameState.notice_requested.emit("祭出玄罡金刚符 · 10 秒减伤 45% 且全攻 +20%")
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_pill_use()
	GameState.stats_changed.emit()
	consumable_used.emit(cid)
	return true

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
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_loot_beams.append({"node": beam, "pos": pos, "life": 18.0, "rarity": rarity})

func get_radar_enemies() -> Array[Dictionary]:
	_radar_enemies_cache.clear()
	var idx: int = 0
	for e: EnemyActor in enemies:
		if is_instance_valid(e) and e.alive:
			if idx >= _radar_pool.size():
				_radar_pool.append({"pos": Vector2.ZERO, "is_boss": false, "is_elite": false})
			var d: Dictionary = _radar_pool[idx]
			d["pos"] = Vector2(e.global_position.x, e.global_position.z)
			d["is_boss"] = e.is_boss
			d["is_elite"] = e.is_elite
			_radar_enemies_cache.append(d)
			idx += 1
	return _radar_enemies_cache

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
		_spawn_ring_vfx(Vector3(m_pos.x, 0.25, m_pos.z), 1.8, 2.3, accent, 0.45, 7.5, 0.2)

	player.cd_reduction_mult = 0.72 if in_cd_zone else 1.0

func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.001)
		_hitstop_timer -= unscaled_dt
		if _hitstop_timer <= 0.0:
			_hitstop_timer = 0.0
			Engine.time_scale = 1.0

	if _perfect_dodge_cd > 0.0:
		_perfect_dodge_cd = maxf(0.0, _perfect_dodge_cd - delta)
	if _hit_combo_timer > 0.0:
		_hit_combo_timer = maxf(0.0, _hit_combo_timer - delta)
		if _hit_combo_timer <= 0.0 and hit_combo > 0:
			hit_combo = 0
			combo_changed.emit(0)
	if _damage_buff_timer > 0.0:
		_damage_buff_timer = maxf(0.0, _damage_buff_timer - delta)
		if _damage_buff_timer <= 0.0:
			_damage_buff_mult = 1.0
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _speed_buff_timer > 0.0:
		_speed_buff_timer = maxf(0.0, _speed_buff_timer - delta)
	if _ward_buff_timer > 0.0:
		_ward_buff_timer = maxf(0.0, _ward_buff_timer - delta)
	for ck: Variant in _consumable_cds.keys():
		var cval: float = float(_consumable_cds[ck])
		if cval > 0.0:
			_consumable_cds[ck] = maxf(0.0, cval - delta)
	if player != null:
		player.speed_buff_mult = 1.32 if _speed_buff_timer > 0.0 else 1.0

	# Maintain lock-on reticle
	if locked_enemy != null:
		if not is_instance_valid(locked_enemy) or not locked_enemy.alive or player == null or locked_enemy.global_position.distance_to(player.global_position) > 48.0:
			clear_lock_on()
		elif _lock_reticle != null and is_instance_valid(_lock_reticle):
			_lock_reticle.position = Vector3(locked_enemy.global_position.x, 0.25, locked_enemy.global_position.z)
			_lock_reticle.rotation.y += delta * 2.2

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
		if g != 0.0:
			node.scale = Vector3(
				maxf(0.05, node.scale.x + g * delta),
				node.scale.y,
				maxf(0.05, node.scale.z + g * delta)
			)
		if bool(v.get("fade_alpha", false)) and node is GeometryInstance3D:
			var max_l: float = maxf(0.001, float(v.get("max_life", 0.25)))
			(node as GeometryInstance3D).transparency = clampf(1.0 - (life / max_l), 0.0, 1.0)

	# Update boss/ranged enemy projectiles
	for pi: int in range(_boss_projectiles.size() - 1, -1, -1):
		var bp: Dictionary = _boss_projectiles[pi]
		var p_life: float = float(bp["life"]) - delta
		bp["life"] = p_life
		var p_node: Node3D = bp.get("node") as Node3D
		if p_life <= 0.0 or p_node == null or not is_instance_valid(p_node):
			if p_node != null and is_instance_valid(p_node):
				p_node.queue_free()
			_boss_projectiles.remove_at(pi)
			continue
		var p_dir: Vector3 = bp["dir"] as Vector3
		p_node.position += p_dir * float(bp["speed"]) * delta
		p_node.rotation.y += delta * 6.5
		if bool(bp.get("reflected", false)):
			var hit_enemy: bool = false
			for e: EnemyActor in enemies.duplicate():
				if not is_instance_valid(e) or not e.alive:
					continue
				var edist: float = Vector2(e.global_position.x - p_node.position.x, e.global_position.z - p_node.position.z).length()
				if edist <= (2.4 if e.is_boss else 1.6):
					var r_dmg: int = maxi(int(bp["damage"]) * 3, int(round(float(GameState.attack_power) * 2.2)))
					var dealt: int = e.take_damage(r_dmg, p_node.position, 55, true)
					_spawn_impact_sparks(e.global_position, p_node.position, true)
					damage_dealt.emit(e.global_position + Vector3(0.0, 2.5, 0.0), dealt, true)
					callout_triggered.emit(e.global_position + Vector3(0.0, 3.1, 0.0), "弹反命中!", Color("#ffe066"))
					if e.is_boss and e.alive:
						boss_state_changed.emit(true, e.display_name, e.hp, e.max_hp)
					if DisplayServer.get_name() != "headless":
						XianxiaAudio.play_hit(true)
					p_node.queue_free()
					_boss_projectiles.remove_at(pi)
					hit_enemy = true
					break
			if hit_enemy:
				continue
		elif player != null and player.global_position.y < 3.2:
			var hdist: float = Vector2(player.global_position.x - p_node.position.x, player.global_position.z - p_node.position.z).length()
			if hdist <= 1.65:
				if player.is_parry_active():
					_trigger_perfect_parry(bp.get("owner") as EnemyActor, bp)
					continue
				elif player.is_dodge_invuln():
					_trigger_perfect_dodge()
					p_node.queue_free()
					_boss_projectiles.remove_at(pi)
					continue
				elif _invuln_timer <= 0.0:
					var proj_dmg: int = int(bp["damage"])
					if player.is_guard_active():
						proj_dmg = maxi(1, int(round(float(proj_dmg) * 0.45)))
						callout_triggered.emit(player.global_position + Vector3(0.0, 2.4, 0.0), "格挡", Color("#9fd8ff"))
						if DisplayServer.get_name() != "headless":
							XianxiaAudio.play_guard()
					_apply_player_damage(proj_dmg)
					p_node.queue_free()
					_boss_projectiles.remove_at(pi)
					continue

	# Update telegraphed boss & heavy enemy attacks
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
			var pat: String = str(tg.get("pattern", "nova_ring"))
			var tg_owner: EnemyActor = tg.get("owner") as EnemyActor
			if tnode != null and is_instance_valid(tnode):
				tnode.queue_free()
			match pat:
				"ground_slam":
					_spawn_ring_vfx(Vector3(tpos.x, 0.25, tpos.z), trad * 0.45, trad, Color("#ffaa44"), 0.36, 7.5, 0.2)
					if orbit_camera != null:
						orbit_camera.add_shake(0.20, 0.18)
				"nova_ring":
					_spawn_ring_vfx(Vector3(tpos.x, 0.35, tpos.z), trad * 0.65, trad, tcol, 0.42, 8.5, 0.3)
					var n_cnt: int = int(tg.get("proj_count", 8))
					for k: int in range(n_cnt):
						var ang: float = float(k) * TAU / float(maxi(1, n_cnt))
						_spawn_boss_projectile(tpos, Vector3(cos(ang), 0.0, sin(ang)), 12.5, int(round(float(tdmg) * 0.72)), tcol, 3.0, tg_owner)
				"line_barrage":
					var l_dir: Vector3 = tg.get("dir", Vector3(0.0, 0.0, -1.0)) as Vector3
					var f_cnt: int = int(tg.get("proj_count", 3))
					var half_span: float = 0.24 * float(f_cnt - 1) * 0.5
					for k: int in range(f_cnt):
						var yaw_off: float = -half_span + (0.24 * float(k) if f_cnt > 1 else 0.0)
						var p_d: Vector3 = l_dir.rotated(Vector3.UP, yaw_off)
						_spawn_boss_projectile(tpos, p_d, 15.5, int(round(float(tdmg) * 0.85)), tcol, 2.8, tg_owner)
				"charge_cleave":
					_spawn_ring_vfx(Vector3(tpos.x, 0.35, tpos.z), trad * 0.5, trad, Color("#ffd859"), 0.45, 9.5, 0.25)
					if orbit_camera != null:
						orbit_camera.add_shake(0.38, 0.32)
				_:
					var burst: MeshInstance3D = NprRigFactory.add_cyl(self, trad * 0.25, trad * 0.55, 16.0, tpos + Vector3(0.0, 8.0, 0.0), NprRigFactory.make_toon_mat(tcol, 0, 1.0, false, Color.WHITE, 1.0, tcol, 2.3), 12)
					_vfx_list.append({"node": burst, "life": 0.36, "max_life": 0.36, "grow": 1.2, "rise": 0.0})
			if player != null and pat != "line_barrage":
				var pdist: float = Vector2(player.global_position.x - tpos.x, player.global_position.z - tpos.z).length()
				if pdist <= trad:
					if player.is_parry_active():
						_trigger_perfect_parry(tg_owner, {})
					elif player.is_dodge_invuln():
						_trigger_perfect_dodge()
					elif _invuln_timer <= 0.0:
						var hit_tdmg: int = tdmg
						if player.is_guard_active():
							hit_tdmg = maxi(1, int(round(float(hit_tdmg) * 0.45)))
							callout_triggered.emit(player.global_position + Vector3(0.0, 2.4, 0.0), "格挡", Color("#9fd8ff"))
							if DisplayServer.get_name() != "headless":
								XianxiaAudio.play_guard()
						_apply_player_damage(hit_tdmg)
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
			if dmg > 0:
				if player.is_parry_active():
					_trigger_perfect_parry(e, {})
				elif player.is_dodge_invuln():
					_trigger_perfect_dodge()
				elif _invuln_timer <= 0.0:
					var eff_dmg: int = dmg
					if player.is_guard_active():
						eff_dmg = maxi(1, int(round(float(eff_dmg) * 0.45)))
						callout_triggered.emit(player.global_position + Vector3(0.0, 2.4, 0.0), "格挡", Color("#9fd8ff"))
						if DisplayServer.get_name() != "headless":
							XianxiaAudio.play_guard()
					_apply_player_damage(eff_dmg)
					if e.is_elite and e.elite_affix == "vampiric" and e.alive:
						var healed: int = e.heal_vampiric()
						if healed > 0:
							_spawn_ring_vfx(Vector3(e.global_position.x, 0.25, e.global_position.z), 0.9, 1.35, Color("#c65cff"), 0.35, 4.2, 0.3)
							callout_triggered.emit(e.global_position + Vector3(0.0, 3.2, 0.0), "噬魂回血", Color("#d67aff"))

func _apply_player_damage(raw_dmg: int) -> void:
	if player == null:
		return
	var eff_raw: int = raw_dmg
	if _ward_buff_timer > 0.0:
		eff_raw = maxi(1, int(round(float(eff_raw) * 0.55)))
	var taken: int = GameState.take_damage(eff_raw)
	player.trigger_hit_flash()
	damage_dealt.emit(player.global_position + Vector3(0.0, 2.0, 0.0), taken, false)
	if GameState.hp <= 0:
		GameState.heal_full()
		if stage_builder != null:
			player.position = stage_builder.spawn_pos
			GameState.notice_requested.emit("道心受创，已退回本关归阵调息满血")
		else:
			player.position = Vector3(0.0, 0.2, 4.0)
			GameState.notice_requested.emit("道心受创，已瞬回云深仙镇调息满血")
