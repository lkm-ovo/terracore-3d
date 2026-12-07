extends CharacterBody3D

const GlbLoader = preload("res://scripts/glb_loader.gd")
const TextureFactory = preload("res://scripts/texture_factory.gd")

const MAX_SPEED: float = 24.0
const BOOST_SPEED: float = 36.0
const ACCEL: float = 22.0
const TURN_SPEED: float = 2.2
const GRAVITY: float = 24.0

var world_ref: Node3D = null
var is_driven: bool = false
var speed_bonus_mult: float = 1.0
var _cur_speed: float = 0.0
var _vert_speed: float = 0.0
var _steer_angle: float = 0.0
var _wheel_spin: float = 0.0

var _wheels: Array[Node3D] = []
var _front_pivots: Array[Node3D] = []
var _radar_dish: Node3D
var _boost_flame_l: MeshInstance3D
var _boost_flame_r: MeshInstance3D
var _laser_mesh: MeshInstance3D
var _laser_timer: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	collision_layer = 5
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.5, 3.6)
	cs.shape = box
	cs.position = Vector3(0, 0.95, 0)
	add_child(cs)

	if GlbLoader.has_model("rover"):
		var ext: Node3D = GlbLoader.load_normalized("rover", 2.0, 180.0)
		if ext != null:
			add_child(ext)
			_setup_lights_and_laser()
			return

	_build_procedural_rover()
	_setup_lights_and_laser()

func _build_procedural_rover() -> void:
	var tech_tex := TextureFactory.get_tech_panel_texture(Color("#e2e8f0"))
	var hazard_tex := TextureFactory.get_hazard_stripe_texture()

	var hull := _mat(Color("#ffffff"), 0.5, 0.35, 0.0, 1.0, tech_tex)
	var dark := _mat(Color("#1e293b"), 0.65, 0.4)
	var accent := _mat(Color("#f97316"), 0.4, 0.32)
	var glass := _mat(Color("#38bdf8"), 0.15, 0.08, 0.55, 0.55)
	var hazard := _mat(Color("#ffffff"), 0.2, 0.5, 0.0, 1.0, hazard_tex)
	var cyan_glow := _mat(Color("#38bdf8"), 0.1, 0.15, 3.2)
	var red_glow := _mat(Color("#ef4444"), 0.1, 0.15, 2.4)
	var tire_mat := _mat(Color("#18181b"), 0.15, 0.85)
	var rim_mat := _mat(Color("#94a3b8"), 0.85, 0.25)

	_add_box(self, Vector3(1.55, 0.36, 3.35), Vector3(0, 0.68, 0), dark)
	_add_box(self, Vector3(1.75, 0.22, 0.25), Vector3(0, 0.66, -1.72), hazard)
	_add_box(self, Vector3(1.75, 0.22, 0.25), Vector3(0, 0.66, 1.72), dark)

	_add_box(self, Vector3(1.78, 0.56, 2.45), Vector3(0, 1.06, 0.15), hull)
	_add_box(self, Vector3(1.82, 0.12, 2.2), Vector3(0, 1.08, 0.15), accent)
	_add_box(self, Vector3(1.52, 0.58, 1.25), Vector3(0, 1.48, -0.45), glass, Vector3(14, 0, 0))
	_add_box(self, Vector3(1.58, 0.08, 1.15), Vector3(0, 1.78, -0.35), hull)
	_add_box(self, Vector3(1.56, 0.52, 1.15), Vector3(0, 1.52, 0.82), dark)
	_add_box(self, Vector3(0.95, 0.22, 0.65), Vector3(0, 1.72, 0.82), cyan_glow)

	_radar_dish = Node3D.new()
	_radar_dish.position = Vector3(0.45, 1.88, 0.95)
	add_child(_radar_dish)
	_add_cyl(_radar_dish, 0.06, 0.08, 0.38, Vector3(0, 0.18, 0), rim_mat, 8)
	_add_cyl(_radar_dish, 0.42, 0.10, 0.16, Vector3(0, 0.42, -0.05), hull, 12, Vector3(-35, 0, 0))
	_add_sphere(_radar_dish, 0.08, Vector3(0, 0.52, -0.14), cyan_glow)

	for sx in [-0.62, 0.62]:
		_add_box(self, Vector3(0.28, 0.16, 0.10), Vector3(sx, 1.05, -1.62), cyan_glow)
		_add_box(self, Vector3(0.28, 0.14, 0.10), Vector3(sx, 1.05, 1.68), red_glow)
		_add_cyl(self, 0.13, 0.16, 0.25, Vector3(sx * 0.72, 0.72, 1.82), rim_mat, 10, Vector3(90, 0, 0))

	_boost_flame_l = _add_cyl(self, 0.14, 0.01, 0.95, Vector3(-0.45, 0.72, 2.38), cyan_glow, 8, Vector3(-90, 0, 0))
	_boost_flame_r = _add_cyl(self, 0.14, 0.01, 0.95, Vector3(0.45, 0.72, 2.38), cyan_glow, 8, Vector3(-90, 0, 0))
	_boost_flame_l.visible = false
	_boost_flame_r.visible = false

	for row_idx in range(3):
		var wz: float = [-1.18, 0.05, 1.22][row_idx]
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 1.12, 0.46, wz)
			add_child(pivot)
			if row_idx == 0:
				_front_pivots.append(pivot)
			_add_box(self, Vector3(0.42, 0.12, 0.14), Vector3(side * 0.82, 0.60, wz), rim_mat)
			var wheel := Node3D.new()
			pivot.add_child(wheel)
			_add_cyl(wheel, 0.46, 0.46, 0.36, Vector3.ZERO, tire_mat, 14, Vector3(0, 0, 90))
			_add_cyl(wheel, 0.26, 0.26, 0.39, Vector3.ZERO, rim_mat, 8, Vector3(0, 0, 90))
			_add_box(wheel, Vector3(0.41, 0.10, 0.38), Vector3.ZERO, accent)
			_wheels.append(wheel)

func _setup_lights_and_laser() -> void:
	for sx in [-0.62, 0.62]:
		var hl := SpotLight3D.new()
		hl.position = Vector3(sx, 1.12, -1.7)
		hl.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		hl.light_color = Color("#f0f9ff")
		hl.light_energy = 8.5
		hl.spot_range = 52.0
		hl.spot_angle = 50.0
		hl.spot_attenuation = 0.75
		add_child(hl)
	var rover_aura := OmniLight3D.new()
	rover_aura.position = Vector3(0, 1.8, 0)
	rover_aura.light_color = Color("#bae6fd")
	rover_aura.light_energy = 2.8
	rover_aura.omni_range = 16.0
	add_child(rover_aura)

	_laser_mesh = MeshInstance3D.new()
	var beam := CylinderMesh.new()
	beam.top_radius = 0.05
	beam.bottom_radius = 0.09
	beam.height = 1.0
	_laser_mesh.mesh = beam
	_laser_mesh.material_override = _mat(Color("#a78bfa"), 0.0, 0.1, 4.2)
	_laser_mesh.visible = false
	add_child(_laser_mesh)

func fire_auto_miner(target_world: Vector3) -> void:
	var start_local := Vector3(0.45, 2.25, 0.95)
	var target_local: Vector3 = to_local(target_world)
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
	_laser_timer = 0.26

func _physics_process(delta: float) -> void:
	_time += delta
	if _radar_dish != null:
		_radar_dish.rotation.y += delta * 1.4
	if _laser_timer > 0.0:
		_laser_timer -= delta
		if _laser_timer <= 0.0:
			_laser_mesh.visible = false

	# 1. 球心万有引力对齐
	var up_dir: Vector3 = global_position.normalized()
	if up_dir.length_squared() < 0.01:
		up_dir = Vector3.UP
	up_direction = up_dir

	var cur_y: Vector3 = global_transform.basis.y
	if cur_y.dot(up_dir) < 0.9999:
		var rot_q := Quaternion(cur_y, up_dir)
		global_transform.basis = (Basis(rot_q) * global_transform.basis).orthonormalized()

	var throttle: float = 0.0
	var steer: float = 0.0
	var boosting: bool = false

	if is_driven:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			throttle -= 0.75
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			steer += 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			steer -= 1.0
		boosting = Input.is_key_pressed(KEY_SHIFT) and throttle > 0.1

	var top_spd: float = (BOOST_SPEED if boosting else MAX_SPEED) * speed_bonus_mult
	var target_spd: float = throttle * top_spd
	_cur_speed = move_toward(_cur_speed, target_spd, (ACCEL * 1.4 if boosting else ACCEL) * delta)

	# 绕本地上方向转向
	_steer_angle = lerpf(_steer_angle, steer * 0.42, min(1.0, delta * 9.0))
	if absf(_cur_speed) > 0.35:
		var dir_sign: float = 1.0 if _cur_speed >= 0.0 else -1.0
		var yaw_delta: float = steer * TURN_SPEED * dir_sign * clampf(absf(_cur_speed) / 6.0, 0.25, 1.0) * delta
		rotate_object_local(Vector3.UP, yaw_delta)

	# 精确球面解析贴地行驶 + 实体防穿模阻挡（不穿飞船/建筑/矿石）
	var forward: Vector3 = -global_transform.basis.z
	var next_pos: Vector3 = global_position + forward * (_cur_speed * delta)
	if absf(_cur_speed) > 0.1 and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var query := PhysicsShapeQueryParameters3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 1.35
			query.shape = sph
			query.transform = Transform3D(Basis.IDENTITY, next_pos + up_dir * 1.1)
			query.collision_mask = 4
			query.exclude = [get_rid()]
			if not space.intersect_shape(query, 1).is_empty():
				next_pos = global_position
				_cur_speed = 0.0
	var new_dir: Vector3 = next_pos.normalized()
	var surf_pt: Vector3 = world_ref.get_exact_surface_point(new_dir) if world_ref != null else global_position
	global_position = surf_pt + new_dir * 0.02

	for fp in _front_pivots:
		fp.rotation.y = _steer_angle
	_wheel_spin -= (_cur_speed / 0.46) * delta
	for w in _wheels:
		w.rotation.x = _wheel_spin

	if _boost_flame_l != null:
		_boost_flame_l.visible = boosting
		_boost_flame_r.visible = boosting
		if boosting:
			var fl: float = 0.85 + 0.35 * sin(_time * 42.0)
			_boost_flame_l.scale.y = fl
			_boost_flame_r.scale.y = fl

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 12, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _mat(col: Color, metallic: float = 0.3, roughness: float = 0.45, emission_energy: float = 0.0, alpha: float = 1.0, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.metallic = metallic
	m.roughness = roughness
	if tex != null:
		m.albedo_texture = tex
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission_energy
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
