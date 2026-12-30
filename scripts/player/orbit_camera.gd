class_name OrbitCamera
extends Node3D

signal lock_on_requested

@export var target_path: NodePath

var yaw: float = 0.0
var pitch: float = -0.32
var target_pitch: float = -0.32
var distance: float = 7.6
var target_distance: float = 7.6
var height_offset: float = 2.15
var shake_timer: float = 0.0
var shake_amp: float = 0.0
var input_blocked: bool = false
var lock_target: Node3D = null
var sensitivity_mult: float = 1.0

var _target: Node3D = null
var _spring: SpringArm3D = null
var _cam: Camera3D = null
var _orbit_dragging: bool = false
var _intro_timer: float = 0.0
var _intro_target: Node3D = null
var _saved_fov: float = 54.0
var _saved_dist: float = 7.6

func _ready() -> void:
	_spring = SpringArm3D.new()
	_spring.collision_mask = 0
	_spring.spring_length = distance
	add_child(_spring)

	_cam = Camera3D.new()
	_cam.near = 0.2
	_cam.far = 900.0
	_cam.fov = 54.0
	_cam.current = true
	_spring.add_child(_cam)

	apply_preset(GameState.camera_preset_index, true)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D

func set_target(node: Node3D) -> void:
	_target = node
	if _target != null:
		global_position = _target.global_position + Vector3(0.0, height_offset, 0.0)

func get_camera() -> Camera3D:
	return _cam

func get_yaw() -> float:
	return yaw

func add_shake(amp: float = 0.22, dur: float = 0.20) -> void:
	shake_amp = maxf(shake_amp, amp)
	shake_timer = maxf(shake_timer, dur)

func trigger_boss_intro(boss_node: Node3D, dur: float = 1.55) -> void:
	if boss_node == null or not is_instance_valid(boss_node):
		return
	if _intro_timer <= 0.0:
		_saved_fov = _cam.fov if _cam != null else 54.0
		_saved_dist = target_distance
	_intro_target = boss_node
	_intro_timer = maxf(_intro_timer, dur)

func cycle_preset() -> Dictionary:
	GameState.camera_preset_index = (GameState.camera_preset_index + 1) % GameState.CAMERA_PRESETS.size()
	var preset: Dictionary = apply_preset(GameState.camera_preset_index, false)
	GameState.notice_requested.emit("视角切换 · %s (%s)" % [str(preset.get("name", "")), str(preset.get("deg", ""))])
	GameState.stats_changed.emit()
	return preset

func apply_preset(idx: int, instant: bool = false) -> Dictionary:
	var preset: Dictionary = GameState.CAMERA_PRESETS[clampi(idx, 0, GameState.CAMERA_PRESETS.size() - 1)]
	target_pitch = float(preset.get("pitch", -0.32))
	target_distance = float(preset.get("dist", 7.6))
	height_offset = float(preset.get("height", 2.15))
	_saved_fov = float(preset.get("fov", 54.0))
	_saved_dist = target_distance
	if _cam != null:
		_cam.fov = _saved_fov
	if instant:
		pitch = target_pitch
		distance = target_distance
		if _spring != null:
			_spring.spring_length = distance
		rotation = Vector3(pitch, yaw, 0.0)
	return preset

func set_view_instant(new_yaw: float, new_pitch: float, new_dist: float) -> void:
	_intro_timer = 0.0
	_intro_target = null
	if _cam != null:
		_cam.fov = _saved_fov
	yaw = new_yaw
	pitch = new_pitch
	target_pitch = new_pitch
	distance = new_dist
	target_distance = new_dist
	if _target != null:
		global_position = _target.global_position + Vector3(0.0, height_offset, 0.0)
	if _spring != null:
		_spring.spring_length = distance
	rotation = Vector3(pitch, yaw, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if input_blocked:
		_orbit_dragging = false
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_MIDDLE:
			lock_on_requested.emit()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_distance = clampf(target_distance - 1.0, 4.5, 24.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_distance = clampf(target_distance + 1.0, 4.5, 24.0)
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var s: float = clampf(sensitivity_mult, 0.35, 2.5)
		yaw -= mm.relative.x * 0.0065 * s
		target_pitch = clampf(target_pitch - mm.relative.y * 0.0055 * s, -1.18, -0.06)

func _process(delta: float) -> void:
	if not input_blocked:
		var s: float = clampf(sensitivity_mult, 0.35, 2.5)
		if Input.is_action_pressed("orbit_left"):
			yaw += delta * 1.85 * s
		if Input.is_action_pressed("orbit_right"):
			yaw -= delta * 1.85 * s

	var intro_active: bool = false
	if _intro_timer > 0.0:
		_intro_timer = maxf(0.0, _intro_timer - delta)
		if _intro_target != null and is_instance_valid(_intro_target) and not _orbit_dragging and _target != null:
			intro_active = true
			var to_b: Vector3 = _intro_target.global_position - _target.global_position
			to_b.y = 0.0
			if to_b.length_squared() > 0.36:
				yaw = lerp_angle(yaw, atan2(-to_b.x, -to_b.z), 1.0 - exp(-5.0 * delta))
			if _cam != null:
				_cam.fov = lerpf(_cam.fov, 44.0, 1.0 - exp(-5.5 * delta))
		if _intro_timer <= 0.0:
			_intro_target = null
	elif _cam != null and absf(_cam.fov - _saved_fov) > 0.05:
		_cam.fov = lerpf(_cam.fov, _saved_fov, 1.0 - exp(-4.8 * delta))

	if not intro_active and lock_target != null and is_instance_valid(lock_target) and not _orbit_dragging and _target != null:
		var to_t: Vector3 = lock_target.global_position - _target.global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.36:
			var desired_yaw: float = atan2(-to_t.x, -to_t.z)
			yaw = lerp_angle(yaw, desired_yaw, 1.0 - exp(-5.5 * delta))

	var follow: float = 1.0 - exp(-10.0 * delta)
	pitch = lerpf(pitch, target_pitch, follow)
	distance = lerpf(distance, target_distance, follow)
	if _spring != null:
		_spring.spring_length = distance
	rotation = Vector3(pitch, yaw, 0.0)

	if _target != null:
		var desired_pos: Vector3 = _target.global_position + Vector3(0.0, height_offset, 0.0)
		if shake_timer > 0.0:
			shake_timer = maxf(0.0, shake_timer - delta)
			desired_pos += Vector3(
				randf_range(-shake_amp, shake_amp),
				randf_range(-shake_amp * 0.6, shake_amp * 0.6),
				0.0
			)
			if shake_timer <= 0.0:
				shake_amp = 0.0
		global_position = global_position.lerp(desired_pos, follow)
