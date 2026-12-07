extends CharacterBody3D

const GlbLoader = preload("res://scripts/glb_loader.gd")

const SPEED: float = 11.5
const JUMP_VEL: float = 9.2
const GRAVITY: float = 22.0

var world_ref: Node3D = null
var interior_mode: bool = false
var interior_ref: Node3D = null
var active_control: bool = true
var speed_bonus_mult: float = 1.0
var camera_ref_basis: Basis = Basis.IDENTITY

var _model_root: Node3D
var _char_instance: Node3D
var _anim_player: AnimationPlayer
var _cur_anim: String = ""
var _char_skins: Array[Dictionary] = [
	{"id": "soldier", "name": "科幻先锋战士", "height": 1.85, "yaw": 0.0},
	{"id": "robot", "name": "科幻探索机器人", "height": 1.80, "yaw": 180.0}
]
var _skin_idx: int = 0

var _jet_flame_l: MeshInstance3D
var _jet_flame_r: MeshInstance3D
var _laser_mesh: MeshInstance3D
var _laser_timer: float = 0.0
var _time: float = 0.0
var _altitude: float = 0.0
var _vert_speed: float = 0.0
var _horiz_vel: Vector3 = Vector3.ZERO

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.78
	cs.shape = cap
	cs.position = Vector3(0, 0.90, 0)
	add_child(cs)

	_model_root = Node3D.new()
	add_child(_model_root)

	_setup_fx_and_light()
	if not GlbLoader.has_model("soldier"):
		_char_skins.pop_front()
	_load_skin(0)

func cycle_character_skin() -> String:
	_skin_idx = (_skin_idx + 1) % _char_skins.size()
	_load_skin(_skin_idx)
	return _char_skins[_skin_idx]["name"]

func _load_skin(idx: int) -> void:
	if _char_instance != null and is_instance_valid(_char_instance):
		_char_instance.queue_free()
		_char_instance = null
	_anim_player = null
	_cur_anim = ""

	var cfg: Dictionary = _char_skins[idx]
	var ext: Node3D = GlbLoader.load_normalized(cfg["id"], float(cfg["height"]), float(cfg["yaw"]))
	if ext != null:
		_char_instance = ext
		_model_root.add_child(_char_instance)
		_anim_player = _find_animation_player(_char_instance)
		if _anim_player != null:
			_configure_looping_animations(_anim_player)
			_play_state_anim("idle", 1.0)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_animation_player(c)
		if found != null:
			return found
	return null

func _configure_looping_animations(ap: AnimationPlayer) -> void:
	var loop_names := ["idle", "walk", "walking", "run", "running"]
	for anim_name in ap.get_animation_list():
		var lower: String = String(anim_name).to_lower()
		for kw in loop_names:
			if lower == kw:
				var anim: Animation = ap.get_animation(anim_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR

func _pick_anim(candidates: Array[String]) -> String:
	if _anim_player == null:
		return ""
	var avail: PackedStringArray = _anim_player.get_animation_list()
	for want in candidates:
		for a in avail:
			if String(a).to_lower() == want:
				return String(a)
	return ""

func _play_state_anim(state: String, spd_scale: float = 1.0) -> void:
	if _anim_player == null:
		return
	var target: String = ""
	match state:
		"idle":
			target = _pick_anim(["idle", "standing"])
		"walk":
			target = _pick_anim(["walk", "walking", "run", "running"])
		"run":
			target = _pick_anim(["run", "running", "walk", "walking"])
		"jump":
			target = _pick_anim(["jump", "walkjump", "run", "running"])
		"mine":
			target = _pick_anim(["punch", "wave", "idle"])
	if target == "":
		return
	_anim_player.speed_scale = spd_scale
	if _cur_anim != target:
		_cur_anim = target
		_anim_player.play(target, 0.18)

func get_model_yaw() -> float:
	return _model_root.rotation.y if _model_root != null else 0.0

func is_moving_horizontally() -> bool:
	return _horiz_vel.length() > 1.2

func _setup_fx_and_light() -> void:
	# 强力头盔前照聚光灯（黑夜清晰照亮前方 42 米！）
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0.0, 1.58, -0.28)
	lamp.rotation_degrees = Vector3(-14.0, 0.0, 0.0)
	lamp.light_color = Color("#f0f9ff")
	lamp.light_energy = 7.8
	lamp.spot_range = 42.0
	lamp.spot_angle = 52.0
	lamp.spot_attenuation = 0.75
	_model_root.add_child(lamp)

	# 宇航服随身柔光照明（黑夜清晰照亮人物自身与周围 14 米范围）
	var aura := OmniLight3D.new()
	aura.position = Vector3(0.0, 1.45, 0.0)
	aura.light_color = Color("#e0f2fe")
	aura.light_energy = 3.0
	aura.omni_range = 15.0
	aura.omni_attenuation = 0.85
	_model_root.add_child(aura)

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color("#38bdf8")
	flame_mat.emission_enabled = true
	flame_mat.emission = Color("#38bdf8")
	flame_mat.emission_energy_multiplier = 3.8
	var f_mesh := CylinderMesh.new()
	f_mesh.top_radius = 0.08
	f_mesh.bottom_radius = 0.01
	f_mesh.height = 0.45

	_jet_flame_l = MeshInstance3D.new()
	_jet_flame_l.mesh = f_mesh
	_jet_flame_l.material_override = flame_mat
	_jet_flame_l.position = Vector3(-0.15, 0.72, 0.28)
	_jet_flame_l.visible = false
	_model_root.add_child(_jet_flame_l)

	_jet_flame_r = MeshInstance3D.new()
	_jet_flame_r.mesh = f_mesh
	_jet_flame_r.material_override = flame_mat
	_jet_flame_r.position = Vector3(0.15, 0.72, 0.28)
	_jet_flame_r.visible = false
	_model_root.add_child(_jet_flame_r)

	_laser_mesh = MeshInstance3D.new()
	var beam := CylinderMesh.new()
	beam.top_radius = 0.045
	beam.bottom_radius = 0.075
	beam.height = 1.0
	_laser_mesh.mesh = beam
	var l_mat := StandardMaterial3D.new()
	l_mat.albedo_color = Color("#38bdf8")
	l_mat.emission_enabled = true
	l_mat.emission = Color("#38bdf8")
	l_mat.emission_energy_multiplier = 4.2
	_laser_mesh.material_override = l_mat
	_laser_mesh.visible = false
	add_child(_laser_mesh)

func fire_mining_beam(target_world: Vector3) -> void:
	var target_local: Vector3 = to_local(target_world)
	var flat_local := Vector3(target_local.x, 0.0, target_local.z)
	if flat_local.length() > 0.1:
		_model_root.rotation.y = atan2(-flat_local.x, -flat_local.z)

	var start_local := Vector3(0.32, 1.15, -0.45).rotated(Vector3.UP, _model_root.rotation.y)
	var diff: Vector3 = target_local - start_local
	var dist: float = max(0.1, diff.length())
	_laser_mesh.position = start_local + diff * 0.5
	_laser_mesh.scale = Vector3(1.0, dist, 1.0)
	if diff.normalized().abs().is_equal_approx(Vector3.UP):
		_laser_mesh.rotation = Vector3.ZERO
	else:
		_laser_mesh.look_at(target_world, global_transform.basis.y)
		_laser_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_laser_mesh.visible = true
	_laser_timer = 0.28
	_play_state_anim("mine", 1.35)

func _physics_process(delta: float) -> void:
	_time += delta
	if _laser_timer > 0.0:
		_laser_timer -= delta
		if _laser_timer <= 0.0:
			_laser_mesh.visible = false

	if not visible:
		return

	# 1. 重力上方向：空间站大厅内为标准 Vector3.UP，星球表面为球心法线
	var up_dir: Vector3 = Vector3.UP if interior_mode else global_position.normalized()
	if up_dir.length_squared() < 0.01:
		up_dir = Vector3.UP
	up_direction = up_dir

	var cur_y: Vector3 = global_transform.basis.y
	if cur_y.dot(up_dir) < 0.9999:
		var rot_q := Quaternion(cur_y, up_dir)
		global_transform.basis = (Basis(rot_q) * global_transform.basis).orthonormalized()

	# 2. 基于当前相机投影到球面切平面的移动方向
	var cam_fwd: Vector3 = -camera_ref_basis.z
	cam_fwd = (cam_fwd - up_dir * cam_fwd.dot(up_dir))
	if cam_fwd.length_squared() < 0.001:
		cam_fwd = -global_transform.basis.z
	cam_fwd = cam_fwd.normalized()
	var cam_right: Vector3 = cam_fwd.cross(up_dir).normalized()

	var move_dir := Vector3.ZERO
	if active_control:
		var ix: float = 0.0
		var iz: float = 0.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			iz += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			iz -= 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			ix -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			ix += 1.0
		if ix != 0.0 or iz != 0.0:
			move_dir = (cam_fwd * iz + cam_right * ix).normalized()

	var on_ground: bool = (_altitude <= 0.02 and _vert_speed <= 0.0)
	if active_control and Input.is_key_pressed(KEY_SPACE) and on_ground:
		_vert_speed = JUMP_VEL
		on_ground = false

	# 切平面平滑速度
	var target_vel: Vector3 = move_dir * (SPEED * speed_bonus_mult)
	_horiz_vel = _horiz_vel - up_dir * _horiz_vel.dot(up_dir)
	_horiz_vel = _horiz_vel.lerp(target_vel, min(1.0, delta * 12.0))

	if move_dir.length() > 0.05:
		var local_move: Vector3 = global_transform.basis.inverse() * move_dir
		var target_yaw: float = atan2(-local_move.x, -local_move.z)
		_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, min(1.0, delta * 12.0))

	if interior_mode:
		var next_pos: Vector3 = global_position + _horiz_vel * delta
		if not on_ground:
			_vert_speed -= GRAVITY * delta
			_altitude += _vert_speed * delta
			if _altitude <= 0.0:
				_altitude = 0.0
				_vert_speed = 0.0
				on_ground = true
		if interior_ref != null:
			next_pos = interior_ref.clamp_player_pos(next_pos)
		global_position = Vector3(next_pos.x, (interior_ref.global_position.y if interior_ref != null else 0.0) + _altitude, next_pos.z)
	else:
		# 精确球面解析贴地推进 + 实体防穿模阻挡检测（仅检测 layer 4 的飞船/建筑/行星车/矿石）
		var step_vec: Vector3 = _horiz_vel * delta
		var next_pos: Vector3 = global_position + step_vec
		if step_vec.length_squared() > 0.00001 and is_inside_tree():
			if _is_blocked_at(next_pos, up_dir):
				var slide_x: Vector3 = global_position + cam_right * step_vec.dot(cam_right)
				var slide_z: Vector3 = global_position + cam_fwd * step_vec.dot(cam_fwd)
				if not _is_blocked_at(slide_x, up_dir):
					next_pos = slide_x
				elif not _is_blocked_at(slide_z, up_dir):
					next_pos = slide_z
				else:
					next_pos = global_position
					_horiz_vel = Vector3.ZERO
		var new_dir: Vector3 = next_pos.normalized()
		if not on_ground:
			_vert_speed -= GRAVITY * delta
			_altitude += _vert_speed * delta
			if _altitude <= 0.0:
				_altitude = 0.0
				_vert_speed = 0.0
				on_ground = true

		var surf_pt: Vector3 = world_ref.get_exact_surface_point(new_dir) if world_ref != null else global_position
		global_position = surf_pt + new_dir * _altitude

	# 3. 驱动骨骼动画状态机
	var h_spd: float = _horiz_vel.length()
	if _laser_timer <= 0.0:
		if not on_ground:
			_play_state_anim("jump", 1.0)
		elif h_spd > 4.5:
			_play_state_anim("run", clampf(h_spd / 9.0, 0.85, 1.55))
		elif h_spd > 0.45:
			_play_state_anim("walk", clampf(h_spd / 4.5, 0.75, 1.25))
		else:
			_play_state_anim("idle", 1.0)

	var jet_on: bool = not on_ground and _vert_speed > -2.0
	_jet_flame_l.visible = jet_on
	_jet_flame_r.visible = jet_on
	if jet_on:
		var fl: float = 0.85 + 0.35 * sin(_time * 40.0)
		_jet_flame_l.scale.y = fl
		_jet_flame_r.scale.y = fl

func _is_blocked_at(pos: Vector3, up_dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.48
	query.shape = sph
	query.transform = Transform3D(Basis.IDENTITY, pos + up_dir * (0.95 + _altitude))
	query.collision_mask = 4 # 仅检测实体阻挡层（飞船、行星车、建筑、矿石）
	query.exclude = [get_rid()]
	return not space.intersect_shape(query, 1).is_empty()
