class_name EnemyActor
extends Node3D

signal died(enemy: EnemyActor)
signal telegraph_attack_requested(boss: EnemyActor, pattern: String, target_pos: Vector3, radius: float, damage: int, color: Color)
signal phase_changed(boss: EnemyActor, new_phase: int)
signal poise_changed(boss: EnemyActor, cur_poise: int, max_poise: int, staggered: bool)

var kind: String = "ink_wraith"
var display_name: String = "浊墨幽魂"
var is_boss: bool = false
var hp: int = 120
var max_hp: int = 120
var atk_dmg: int = 14
var move_speed: float = 3.2
var home_pos: Vector3 = Vector3.ZERO
var aggro_range: float = 18.0
var attack_cd: float = 0.0
var flash_timer: float = 0.0
var knockback_vel: Vector3 = Vector3.ZERO
var alive: bool = true

var boss_phase: int = 1
var special_cd: float = 3.6
var max_poise: int = 0
var poise: int = 0
var stagger_timer: float = 0.0
var _charge_vel: Vector3 = Vector3.ZERO
var _charge_timer: float = 0.0
var slow_timer: float = 0.0
var slow_factor: float = 1.0
var accent_color: Color = Color("#ff5b42")
var special_1: String = "nova_ring"
var special_2: String = "sky_pillars"
var phase2_line: String = ""

var arena_x_limit: float = 48.0
var arena_z_min: float = 38.0
var arena_z_max: float = 108.0

var _visual: Node3D = null
var _visual_is_custom: bool = false
var _visual_halo: Node3D = null
var _visual_arms: Array[Node3D] = []
var _hp_bar_fill: MeshInstance3D = null
var _time: float = 0.0
var _boss_ring: MeshInstance3D = null
var _base_scale: float = 1.0

func setup(enemy_kind: String, spawn_pos: Vector3, level_scale: float = 1.0) -> void:
	kind = enemy_kind
	is_boss = ChapterData.is_boss_kind(kind)
	position = spawn_pos
	home_pos = spawn_pos
	boss_phase = 1
	stagger_timer = 0.0
	_charge_timer = 0.0
	_charge_vel = Vector3.ZERO
	slow_timer = 0.0
	slow_factor = 1.0
	special_cd = 3.6

	var diff: Dictionary = GameState.get_difficulty()
	var diff_hp: float = float(diff.get("enemyHpMult", 1.0))
	var diff_dmg: float = float(diff.get("enemyDmgMult", 1.0))
	var diff_spd: float = float(diff.get("enemySpdMult", 1.0))

	var target_h: float = 2.0
	if is_boss:
		var spec: Dictionary = ChapterData.get_boss_spec(kind)
		display_name = str(spec.get("display_name", "太古青龙影"))
		if kind == "boss_primordial_dragon":
			display_name = "太古青龙影"
		max_hp = maxi(100, int(round(float(spec.get("hp_base", 980)) * level_scale * diff_hp)))
		atk_dmg = maxi(5, int(round(float(spec.get("atk_base", 28)) * level_scale * diff_dmg)))
		move_speed = float(spec.get("move_speed", 3.6)) * diff_spd
		aggro_range = float(spec.get("aggro_range", 38.0))
		_base_scale = float(spec.get("scale_mult", 1.08))
		target_h = float(spec.get("height", 5.8))
		accent_color = Color(str(spec.get("accent_color", "#ff5b42")))
		special_1 = str(spec.get("special_1", "nova_ring"))
		special_2 = str(spec.get("special_2", "sky_pillars"))
		phase2_line = str(spec.get("phase2_line", "%s进入狂暴形态！" % display_name))
	else:
		match kind:
			"thunder_guardian":
				display_name = "雷纹镇守"
				max_hp = maxi(60, int(round(220.0 * level_scale * diff_hp)))
				atk_dmg = maxi(4, int(round(18.0 * level_scale * diff_dmg)))
				move_speed = 2.6 * diff_spd
				_base_scale = 1.08
			"spirit_wolf":
				display_name = "青影灵狼"
				max_hp = maxi(40, int(round(115.0 * level_scale * diff_hp)))
				atk_dmg = maxi(3, int(round(13.0 * level_scale * diff_dmg)))
				move_speed = 4.6 * diff_spd
				_base_scale = 1.05
			"bamboo_mantis":
				display_name = "翠竹刀螂"
				max_hp = maxi(45, int(round(130.0 * level_scale * diff_hp)))
				atk_dmg = maxi(4, int(round(15.0 * level_scale * diff_dmg)))
				move_speed = 4.9 * diff_spd
				_base_scale = 1.06
			"sword_puppet":
				display_name = "断剑尸傀"
				max_hp = maxi(65, int(round(185.0 * level_scale * diff_hp)))
				atk_dmg = maxi(4, int(round(17.0 * level_scale * diff_dmg)))
				move_speed = 3.3 * diff_spd
				_base_scale = 1.08
			"magma_imp":
				display_name = "地火魔傀"
				max_hp = maxi(55, int(round(165.0 * level_scale * diff_hp)))
				atk_dmg = maxi(4, int(round(19.0 * level_scale * diff_dmg)))
				move_speed = 3.9 * diff_spd
				_base_scale = 1.05
			"blood_fiend":
				display_name = "嗜血怨鬼"
				max_hp = maxi(60, int(round(180.0 * level_scale * diff_hp)))
				atk_dmg = maxi(5, int(round(20.0 * level_scale * diff_dmg)))
				move_speed = 4.5 * diff_spd
				_base_scale = 1.06
			"frost_wraith":
				display_name = "寒渊冰灵"
				max_hp = maxi(55, int(round(170.0 * level_scale * diff_hp)))
				atk_dmg = maxi(4, int(round(17.0 * level_scale * diff_dmg)))
				move_speed = 3.7 * diff_spd
				_base_scale = 1.04
			_:
				display_name = "浊墨幽魂"
				max_hp = maxi(45, int(round(135.0 * level_scale * diff_hp)))
				atk_dmg = maxi(3, int(round(12.0 * level_scale * diff_dmg)))
				move_speed = 3.1 * diff_spd
				_base_scale = 1.0
	hp = max_hp
	if is_boss:
		max_poise = maxi(120, int(round(float(max_hp) * 0.22)))
		poise = max_poise
	else:
		max_poise = 0
		poise = 0

	var custom: Node3D = AssetSlots.try_load_slot("enemies/" + kind, target_h)
	_visual_arms.clear()
	_visual_halo = null
	if custom != null:
		_visual = custom
		_visual_is_custom = true
		_visual_halo = custom.find_child("Halo", true, false) as Node3D
		for nm: String in ["ArmL", "ArmR", "ArmL2", "ArmR2"]:
			var an: Node3D = custom.find_child(nm, true, false) as Node3D
			if an != null:
				_visual_arms.append(an)
	else:
		_visual_is_custom = false
		_visual = NprRigFactory.build_monster_rig(kind, _base_scale)
	add_child(_visual)

	if not is_boss:
		var lbl: Label3D = NprRigFactory.make_label_3d(display_name, Vector3(0.0, 2.95, 0.0), 0.0085, Color("#ffebd0"), 32)
		add_child(lbl)
		var bar_bg: MeshInstance3D = NprRigFactory.add_box(self, Vector3(1.4, 0.14, 0.06), Vector3(0.0, 2.58, 0.0), NprRigFactory.make_toon_mat(Color("#1f1e22"), 0, 1.0, false))
		_hp_bar_fill = NprRigFactory.add_box(bar_bg, Vector3(1.34, 0.10, 0.08), Vector3(0.0, 0.0, 0.01), NprRigFactory.make_toon_mat(Color("#e85042"), 0, 1.0, false, Color("#ff8f7d"), 0.8, Color("#d43a2c"), 0.5))
	else:
		_boss_ring = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 4.4
		torus.outer_radius = 4.8
		_boss_ring.mesh = torus
		_boss_ring.position = Vector3(0.0, 0.12, 0.0)
		_boss_ring.material_override = NprRigFactory.make_toon_mat(accent_color, 0, 1.0, false, accent_color.lightened(0.35), 1.0, accent_color, 1.7)
		add_child(_boss_ring)

func is_staggered() -> bool:
	return stagger_timer > 0.0

func start_charge_dash(dir: Vector3, speed: float, dur: float) -> void:
	var hdir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if hdir.length_squared() < 0.001:
		return
	_charge_vel = hdir.normalized() * speed
	_charge_timer = dur

func apply_slow(duration: float, factor: float = 0.45) -> void:
	slow_timer = maxf(slow_timer, duration)
	slow_factor = minf(slow_factor, clampf(factor, 0.0, 1.0))

func apply_pull(toward_pos: Vector3, strength: float) -> void:
	if not alive:
		return
	var dir: Vector3 = toward_pos - position
	dir.y = 0.0
	if dir.length_squared() > 0.25:
		var mult: float = 0.35 if is_boss else 1.0
		knockback_vel += dir.normalized() * strength * mult

func take_damage(amount: int, from_pos: Vector3, poise_dmg: int = 0) -> int:
	if not alive:
		return 0
	var dmg: int = maxi(1, amount)
	if is_boss and stagger_timer > 0.0:
		dmg = maxi(1, int(round(float(dmg) * 1.35)))
	hp = maxi(0, hp - dmg)
	flash_timer = 0.14
	var away: Vector3 = position - from_pos
	away.y = 0.0
	if away.length_squared() > 0.01:
		knockback_vel = away.normalized() * (2.0 if is_boss else 7.2)
	if _hp_bar_fill != null:
		var ratio: float = float(hp) / float(maxi(1, max_hp))
		_hp_bar_fill.scale.x = maxf(0.01, ratio)
		_hp_bar_fill.position.x = -(1.0 - ratio) * 0.67
	if is_boss and poise_dmg > 0 and stagger_timer <= 0.0 and hp > 0 and max_poise > 0:
		poise = maxi(0, poise - poise_dmg)
		if poise <= 0:
			stagger_timer = 3.5
			_charge_timer = 0.0
			poise_changed.emit(self, 0, max_poise, true)
			GameState.notice_requested.emit("破防！「%s」陷入僵直，受创 +35%%！" % display_name)
		else:
			poise_changed.emit(self, poise, max_poise, false)
	if is_boss and boss_phase == 1 and hp > 0 and float(hp) <= float(max_hp) * 0.5:
		boss_phase = 2
		move_speed *= 1.18
		special_cd = minf(special_cd, 1.2)
		phase_changed.emit(self, 2)
		if not phase2_line.is_empty():
			GameState.notice_requested.emit(phase2_line)
	if hp <= 0:
		alive = false
		died.emit(self)
		queue_free()
	return dmg

func tick_ai(delta: float, player_pos: Vector3, player_flying: bool) -> int:
	if not alive:
		return 0
	_time += delta
	attack_cd = maxf(0.0, attack_cd - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			slow_factor = 1.0

	if _visual != null:
		_visual.position.y = sin(_time * (2.6 if is_boss else 3.4)) * (0.18 if is_boss else 0.08)
		var base_s: float = 1.0 if _visual_is_custom else _base_scale
		if flash_timer > 0.0:
			flash_timer -= delta
			_visual.scale = Vector3.ONE * (base_s * (1.08 if is_boss else 1.10))
		else:
			_visual.scale = Vector3.ONE * base_s
		if stagger_timer > 0.0:
			_visual.rotation.z = sin(_time * 18.0) * 0.08
		else:
			_visual.rotation.z = 0.0
	if _visual_halo != null:
		_visual_halo.rotation.z += delta * ((0.25 if stagger_timer > 0.0 else (1.8 if boss_phase == 2 else 0.85)) if is_boss else 1.15)
	for ai: int in range(_visual_arms.size()):
		var arm: Node3D = _visual_arms[ai]
		if arm != null:
			var sgn: float = -1.0 if (ai % 2 == 0) else 1.0
			arm.rotation.x = sin(_time * 2.4 + float(ai) * 1.1) * 0.16 * sgn
	if _boss_ring != null:
		_boss_ring.rotation.y += delta * (0.4 if stagger_timer > 0.0 else (2.4 if boss_phase == 2 else 1.4))

	if _charge_timer > 0.0:
		_charge_timer = maxf(0.0, _charge_timer - delta)
		position += _charge_vel * delta
		position.x = clampf(position.x, -arena_x_limit, arena_x_limit)
		position.z = clampf(position.z, arena_z_min, arena_z_max)
		return 0

	if stagger_timer > 0.0:
		stagger_timer -= delta
		if stagger_timer <= 0.0:
			stagger_timer = 0.0
			poise = max_poise
			poise_changed.emit(self, poise, max_poise, false)
		return 0

	if knockback_vel.length_squared() > 0.05:
		position += knockback_vel * delta
		knockback_vel = knockback_vel.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))

	var eff_speed: float = move_speed * slow_factor
	var to_p: Vector3 = player_pos - position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var dealt_damage: int = 0

	# Boss telegraphed special attack (works even if player is flying!)
	if is_boss and dist < aggro_range * 1.15:
		special_cd -= delta
		if special_cd <= 0.0:
			special_cd = 3.0 if boss_phase == 2 else 4.5
			var pattern: String = special_2 if (boss_phase == 2 and randf() < 0.55) else special_1
			var rad: float = 7.5 if pattern == "nova_ring" else (5.0 if pattern == "sky_pillars" else 6.2)
			var spec_dmg: int = int(round(float(atk_dmg) * (1.45 if boss_phase == 2 else 1.25)))
			var tgt: Vector3 = position if pattern == "nova_ring" else Vector3(player_pos.x, 0.0, player_pos.z)
			telegraph_attack_requested.emit(self, pattern, tgt, rad, spec_dmg, accent_color)

	if dist < aggro_range and (not player_flying or is_boss):
		var stop_dist: float = 4.2 if is_boss else 2.2
		if dist > stop_dist and dist > 0.01:
			var dir: Vector3 = to_p / dist
			position += dir * eff_speed * delta
			look_at(Vector3(player_pos.x, position.y, player_pos.z), Vector3.UP)
		elif attack_cd <= 0.0 and not player_flying:
			attack_cd = (1.30 if boss_phase == 2 else 1.65) if is_boss else 1.35
			dealt_damage = atk_dmg
	else:
		var home_dir: Vector3 = home_pos - position
		home_dir.y = 0.0
		if home_dir.length() > 2.5:
			position += home_dir.normalized() * (eff_speed * 0.6) * delta

	position.x = clampf(position.x, -arena_x_limit, arena_x_limit)
	position.z = clampf(position.z, arena_z_min, arena_z_max)
	return dealt_damage
