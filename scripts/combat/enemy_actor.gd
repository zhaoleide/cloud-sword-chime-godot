class_name EnemyActor
extends Node3D

signal died(enemy: EnemyActor)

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

var _visual: Node3D = null
var _hp_bar_fill: MeshInstance3D = null
var _time: float = 0.0
var _boss_ring: MeshInstance3D = null

func setup(enemy_kind: String, spawn_pos: Vector3, level_scale: float = 1.0) -> void:
	kind = enemy_kind
	is_boss = (kind == "boss_primordial_dragon")
	position = spawn_pos
	home_pos = spawn_pos

	var scale_mult: float = 1.0
	match kind:
		"boss_primordial_dragon":
			display_name = "太古青龙影"
			max_hp = int(980.0 * level_scale)
			atk_dmg = int(28.0 * level_scale)
			move_speed = 3.6
			aggro_range = 34.0
			scale_mult = 1.08
		"thunder_guardian":
			display_name = "雷纹镇守"
			max_hp = int(220.0 * level_scale)
			atk_dmg = int(18.0 * level_scale)
			move_speed = 2.6
			scale_mult = 1.08
		"spirit_wolf":
			display_name = "青影灵狼"
			max_hp = int(115.0 * level_scale)
			atk_dmg = int(13.0 * level_scale)
			move_speed = 4.6
			scale_mult = 1.05
		_:
			display_name = "浊墨幽魂"
			max_hp = int(135.0 * level_scale)
			atk_dmg = int(12.0 * level_scale)
			move_speed = 3.1
			scale_mult = 1.0
	hp = max_hp

	var custom: Node3D = AssetSlots.try_load_slot("enemies/" + kind, 5.8 if is_boss else 2.0)
	if custom != null:
		_visual = custom
	else:
		_visual = NprRigFactory.build_monster_rig(kind, scale_mult)
	add_child(_visual)

	if not is_boss:
		var lbl: Label3D = NprRigFactory.make_label_3d(display_name, Vector3(0.0, 2.95, 0.0), 0.0085, Color("#ffebd0"), 32)
		add_child(lbl)
		var bar_bg: MeshInstance3D = NprRigFactory.add_box(self, Vector3(1.4, 0.14, 0.06), Vector3(0.0, 2.58, 0.0), NprRigFactory.make_toon_mat(Color("#1f1e22"), 0, 1.0, false))
		_hp_bar_fill = NprRigFactory.add_box(bar_bg, Vector3(1.34, 0.10, 0.08), Vector3(0.0, 0.0, 0.01), NprRigFactory.make_toon_mat(Color("#e85042"), 0, 1.0, false, Color("#ff8f7d"), 0.8, Color("#d43a2c"), 0.5))
	else:
		# Telegraph ground ring for Boss
		_boss_ring = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 4.4
		torus.outer_radius = 4.8
		_boss_ring.mesh = torus
		_boss_ring.position = Vector3(0.0, 0.12, 0.0)
		_boss_ring.material_override = NprRigFactory.make_toon_mat(Color("#ff5b42"), 0, 1.0, false, Color("#ffb080"), 1.0, Color("#ff3b24"), 1.8)
		add_child(_boss_ring)

func take_damage(amount: int, from_pos: Vector3) -> int:
	if not alive:
		return 0
	var dmg: int = maxi(1, amount)
	hp = maxi(0, hp - dmg)
	flash_timer = 0.14
	var away: Vector3 = position - from_pos
	away.y = 0.0
	if away.length_squared() > 0.01:
		knockback_vel = away.normalized() * (2.2 if is_boss else 7.2)
	if _hp_bar_fill != null:
		var ratio: float = float(hp) / float(maxi(1, max_hp))
		_hp_bar_fill.scale.x = maxf(0.01, ratio)
		_hp_bar_fill.position.x = -(1.0 - ratio) * 0.67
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
	if _visual != null:
		_visual.position.y = sin(_time * (2.6 if is_boss else 3.4)) * (0.18 if is_boss else 0.08)
		if flash_timer > 0.0:
			flash_timer -= delta
			_visual.scale = Vector3.ONE * (1.14 if is_boss else 1.10)
		else:
			_visual.scale = Vector3.ONE * (1.08 if is_boss else 1.0)
	if _boss_ring != null:
		_boss_ring.rotation.y += delta * 1.4

	if knockback_vel.length_squared() > 0.05:
		position += knockback_vel * delta
		knockback_vel = knockback_vel.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))

	var to_p: Vector3 = player_pos - position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var dealt_damage: int = 0

	if dist < aggro_range and not player_flying:
		var stop_dist: float = 4.2 if is_boss else 2.2
		if dist > stop_dist and dist > 0.01:
			var dir: Vector3 = to_p / dist
			position += dir * move_speed * delta
			look_at(Vector3(player_pos.x, position.y, player_pos.z), Vector3.UP)
		elif attack_cd <= 0.0:
			attack_cd = 1.65 if is_boss else 1.35
			dealt_damage = atk_dmg
	else:
		# Gentle patrol around home
		var home_dir: Vector3 = home_pos - position
		home_dir.y = 0.0
		if home_dir.length() > 2.5:
			position += home_dir.normalized() * (move_speed * 0.6) * delta
	position.x = clampf(position.x, -48.0, 48.0)
	position.z = clampf(position.z, 38.0, 108.0)
	return dealt_damage
