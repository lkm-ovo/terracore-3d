extends Node3D

signal launch_finished
signal landing_finished

const GlbLoader = preload("res://scripts/glb_loader.gd")
const TextureFactory = preload("res://scripts/texture_factory.gd")
const PlanetWorld = preload("res://scripts/planet_world_3d.gd")

enum ShipAnim { IDLE, LAUNCHING, LANDING }

var world_ref: Node3D = null
var anim_state: int = ShipAnim.IDLE
var home_dir: Vector3 = Vector3(-10.5, 0.0, 520.0).normalized()
var _anim_t: float = 0.0
var _altitude: float = 0.0
var _time: float = 0.0

var _visual_root: Node3D
var _landing_legs: Node3D
var _flames: Array[MeshInstance3D] = []
var _engine_light: OmniLight3D
var _beacon: MeshInstance3D

func _ready() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	if GlbLoader.has_model("starship"):
		var ext: Node3D = GlbLoader.load_normalized("starship", 10.5, 0.0)
		if ext != null:
			_visual_root.add_child(ext)
			_setup_raptor_flames()
			_setup_collision()
			return

	_build_spacex_starship()
	_setup_raptor_flames()
	_setup_collision()

func is_busy() -> bool:
	return anim_state != ShipAnim.IDLE

func play_launch_sequence() -> void:
	anim_state = ShipAnim.LAUNCHING
	_anim_t = 0.0
	_altitude = 0.0

func play_landing_sequence() -> void:
	anim_state = ShipAnim.LANDING
	_anim_t = 0.0
	_altitude = 135.0
	var surf_pt: Vector3 = world_ref.get_exact_surface_point(home_dir) if world_ref != null else (home_dir * PlanetWorld.PLANET_RADIUS)
	global_position = surf_pt + home_dir * _altitude
	basis = PlanetWorld.make_surface_basis(home_dir, Vector3.UP)

## SpaceX 星舰（Starship）立式不锈钢航天器：镜面不锈钢箭体 + 黑隔热瓦 + 4 片标志性襟翼 + 6 台猛禽引擎
func _build_spacex_starship() -> void:
	var tech_tex := TextureFactory.get_tech_panel_texture(Color("#e2e8f0"))
	var stainless := _mat(Color("#f1f5f9"), 0.92, 0.16, 0.0, 1.0, tech_tex)
	var ring_steel := _mat(Color("#94a3b8"), 0.95, 0.22)
	var heatshield := _mat(Color("#111318"), 0.22, 0.72) # 黑色陶瓷隔热瓦
	var dark_metal := _mat(Color("#1e293b"), 0.82, 0.32)
	var window_glow := _mat(Color("#7dd3fc"), 0.1, 0.08, 2.6)
	var red_beacon := _mat(Color("#ef4444"), 0.1, 0.15, 3.2)

	# 1. 主体不锈钢圆柱箭体（高约 7.2m，外径 2.4m）
	_add_cyl(_visual_root, 1.22, 1.22, 6.8, Vector3(0, 4.4, 0), stainless, 28)

	# 不锈钢分段焊缝环（标志性环段细节）
	for ry in [1.6, 2.8, 4.0, 5.2, 6.4, 7.6]:
		_add_torus(_visual_root, 1.19, 1.245, Vector3(0, ry, 0), ring_steel)

	# 2. 流线型抛物线弹头整流罩（3 段平滑收拢至顶部鼻锥）
	_add_cyl(_visual_root, 1.02, 1.22, 1.25, Vector3(0, 8.42, 0), stainless, 28)
	_add_cyl(_visual_root, 0.62, 1.02, 1.25, Vector3(0, 9.67, 0), stainless, 24)
	_add_cyl(_visual_root, 0.16, 0.62, 0.95, Vector3(0, 10.75, 0), stainless, 20)
	_add_sphere(_visual_root, 0.17, Vector3(0, 11.20, 0), heatshield, 14, 10)
	_beacon = _add_sphere(_visual_root, 0.11, Vector3(0, 11.40, 0), red_beacon, 10, 8)

	# 3. 腹面（-Z 侧）经典黑色陶瓷隔热瓦覆盖层
	var hs_main := _add_cyl(_visual_root, 1.235, 1.235, 6.8, Vector3(0, 4.4, -0.06), heatshield, 24)
	hs_main.scale = Vector3(0.96, 1.0, 0.96)
	var hs_nose1 := _add_cyl(_visual_root, 1.03, 1.23, 1.25, Vector3(0, 8.42, -0.06), heatshield, 22)
	hs_nose1.scale = Vector3(0.96, 1.0, 0.96)
	var hs_nose2 := _add_cyl(_visual_root, 0.63, 1.03, 1.25, Vector3(0, 9.67, -0.06), heatshield, 20)
	hs_nose2.scale = Vector3(0.96, 1.0, 0.96)

	# 4. 乘员舱全景弧形舷窗（+Z 银色面高层）
	for wx in [-0.52, -0.26, 0.0, 0.26, 0.52]:
		var z_off: float = sqrt(max(0.01, 1.22 * 1.22 - wx * wx)) + 0.02
		_add_box(_visual_root, Vector3(0.18, 0.52, 0.06), Vector3(wx, 7.15, z_off), window_glow, Vector3(0, rad_to_deg(atan2(wx, z_off)), 0))
	# 顶部两扇高层观景窗
	for wx in [-0.24, 0.24]:
		_add_box(_visual_root, Vector3(0.20, 0.38, 0.06), Vector3(wx, 8.25, 1.12), window_glow, Vector3(-10, rad_to_deg(atan2(wx, 1.12)), 0))

	# 5. 4 片标志性星舰襟翼（2 片前翼 + 2 片大后翼，均带铰链整流罩与黑色前缘）
	for side in [-1.0, 1.0]:
		# 前翼（顶部两侧小鸭翼）
		_visual_root.add_child(_create_starship_flap(
			side,
			Vector3(side * 0.98, 9.85, 0.0),
			Vector3(side * 1.12, 8.45, 0.0),
			Vector3(side * 1.88, 8.92, -0.10),
			Vector3(side * 1.95, 8.28, -0.10),
			0.11, stainless, heatshield
		))
		# 前翼铰链整流罩
		_add_cyl(_visual_root, 0.14, 0.16, 1.55, Vector3(side * 1.08, 9.15, 0.0), ring_steel, 10, Vector3(0, 0, side * 9.0))

		# 后翼（底部两侧巨型梯形襟翼）
		_visual_root.add_child(_create_starship_flap(
			side,
			Vector3(side * 1.18, 4.15, 0.0),
			Vector3(side * 1.18, 1.15, 0.0),
			Vector3(side * 2.65, 2.85, -0.15),
			Vector3(side * 2.65, 1.05, -0.15),
			0.16, stainless, heatshield
		))
		# 后翼铰链整流罩
		_add_cyl(_visual_root, 0.18, 0.22, 3.1, Vector3(side * 1.24, 2.65, 0.0), ring_steel, 10)

	# 6. 尾部引擎裙段 + 6 台猛禽发动机喷口（内圈 3 台主推 + 外圈 3 台真空大喷口）
	_add_cyl(_visual_root, 1.22, 1.26, 0.72, Vector3(0, 0.92, 0), dark_metal, 24)
	for i in range(3):
		var a1: float = float(i) * (TAU / 3.0)
		_add_cyl(_visual_root, 0.18, 0.30, 0.58, Vector3(cos(a1) * 0.42, 0.55, sin(a1) * 0.42), dark_metal, 12)
		var a2: float = a1 + PI / 3.0
		_add_cyl(_visual_root, 0.24, 0.44, 0.66, Vector3(cos(a2) * 0.82, 0.52, sin(a2) * 0.82), ring_steel, 14)

	# 7. 底部 4 支可收放着陆腿
	_landing_legs = Node3D.new()
	_visual_root.add_child(_landing_legs)
	for i in range(4):
		var ang: float = float(i) * (PI * 0.5) + PI * 0.25
		var leg_holder := Node3D.new()
		leg_holder.rotation.y = ang
		_landing_legs.add_child(leg_holder)
		_add_cyl(leg_holder, 0.08, 0.11, 1.15, Vector3(1.25, 0.52, 0), dark_metal, 8, Vector3(0, 0, -24))
		_add_box(leg_holder, Vector3(0.45, 0.10, 0.45), Vector3(1.52, 0.05, 0), ring_steel)

func _create_starship_flap(side: float, rt: Vector3, rb: Vector3, tt: Vector3, tb: Vector3, half_thick: float, mat_silver: Material, mat_black: Material) -> Node3D:
	var holder := Node3D.new()
	var dz := Vector3(0, 0, half_thick)
	# +Z 银色面 + 厚度边
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	if side > 0.0:
		_add_quad(st_s, rt + dz, tt + dz, tb + dz, rb + dz)
		_add_quad(st_s, rt + dz, rt - dz, tt - dz, tt + dz)
		_add_quad(st_s, tt + dz, tt - dz, tb - dz, tb + dz)
		_add_quad(st_s, rb + dz, tb + dz, tb - dz, rb - dz)
	else:
		_add_quad(st_s, rt + dz, rb + dz, tb + dz, tt + dz)
		_add_quad(st_s, rt + dz, tt + dz, tt - dz, rt - dz)
		_add_quad(st_s, tt + dz, tb + dz, tb - dz, tt - dz)
		_add_quad(st_s, rb + dz, rb - dz, tb - dz, tb + dz)
	st_s.generate_normals()
	var mi_s := MeshInstance3D.new()
	mi_s.mesh = st_s.commit()
	mi_s.material_override = mat_silver
	holder.add_child(mi_s)

	# -Z 黑色隔热瓦面
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	if side > 0.0:
		_add_quad(st_b, rt - dz, rb - dz, tb - dz, tt - dz)
	else:
		_add_quad(st_b, rt - dz, tt - dz, tb - dz, rb - dz)
	st_b.generate_normals()
	var mi_b := MeshInstance3D.new()
	mi_b.mesh = st_b.commit()
	mi_b.material_override = mat_black
	holder.add_child(mi_b)
	return holder

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _setup_raptor_flames() -> void:
	# 猛禽甲烷发动机蓝紫核心 + 亮白马赫环尾焰（向下喷射！）
	var flame_core := _mat(Color("#e0f2fe"), 0.0, 0.05, 6.0, 0.92)
	var flame_outer := _mat(Color("#38bdf8"), 0.0, 0.1, 4.5, 0.72)

	var main_f := _add_cyl(_visual_root, 0.85, 0.05, 4.6, Vector3(0, -1.95, 0), flame_outer, 14)
	main_f.visible = false
	_flames.append(main_f)

	var inner_f := _add_cyl(_visual_root, 0.42, 0.02, 3.2, Vector3(0, -1.35, 0), flame_core, 12)
	inner_f.visible = false
	_flames.append(inner_f)

	_engine_light = OmniLight3D.new()
	_engine_light.position = Vector3(0, -0.8, 0)
	_engine_light.light_color = Color("#7dd3fc")
	_engine_light.light_energy = 0.0
	_engine_light.omni_range = 32.0
	_visual_root.add_child(_engine_light)

func _setup_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "ShipBody"
	body.collision_layer = 5
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.65
	cyl.height = 11.0
	cs.shape = cyl
	cs.position = Vector3(0, 5.5, 0)
	body.add_child(cs)
	add_child(body)

func _physics_process(delta: float) -> void:
	_time += delta
	if _beacon != null:
		_beacon.visible = fmod(_time, 1.3) < 0.25

	var surf_pt: Vector3 = world_ref.get_exact_surface_point(home_dir) if world_ref != null else (home_dir * PlanetWorld.PLANET_RADIUS)
	var thrusting: bool = false
	var boost_fx: bool = false

	match anim_state:
		ShipAnim.IDLE:
			_altitude = 0.0
			global_position = surf_pt
			basis = PlanetWorld.make_surface_basis(home_dir, Vector3.UP)
			_visual_root.rotation = Vector3.ZERO

		ShipAnim.LAUNCHING:
			_anim_t += delta
			thrusting = true
			boost_fx = _anim_t > 0.8
			# 前 0.7s 点火震颤蓄力，随后二次加速一飞冲天！
			if _anim_t < 0.7:
				_altitude = 0.0
				_visual_root.position = Vector3(randf_range(-0.06, 0.06), 0, randf_range(-0.06, 0.06))
			else:
				_visual_root.position = Vector3.ZERO
				var u: float = (_anim_t - 0.7) / 2.6
				_altitude = pow(u, 2.3) * 185.0
			global_position = surf_pt + home_dir * _altitude
			basis = PlanetWorld.make_surface_basis(home_dir, Vector3.UP)
			if _anim_t >= 3.3:
				anim_state = ShipAnim.IDLE
				launch_finished.emit()

		ShipAnim.LANDING:
			_anim_t += delta
			thrusting = true
			boost_fx = _anim_t > 1.2
			# 3.0s 反推精准减速着陆
			var u: float = clampf(_anim_t / 3.0, 0.0, 1.0)
			_altitude = pow(1.0 - u, 2.2) * 135.0
			global_position = surf_pt + home_dir * _altitude
			basis = PlanetWorld.make_surface_basis(home_dir, Vector3.UP)
			_visual_root.rotation = Vector3.ZERO
			if u >= 1.0:
				_altitude = 0.0
				anim_state = ShipAnim.IDLE
				landing_finished.emit()

	if _landing_legs != null:
		var leg_y: float = 0.0 if _altitude < 8.0 else 0.95
		_landing_legs.position.y = lerpf(_landing_legs.position.y, leg_y, min(1.0, delta * 5.0))
		_landing_legs.visible = _landing_legs.position.y < 0.85

	for i in range(_flames.size()):
		var fl: MeshInstance3D = _flames[i]
		fl.visible = thrusting
		if thrusting:
			var base_sc: float = 2.1 if boost_fx else 1.25
			fl.scale.y = base_sc + 0.35 * sin(_time * 55.0 + float(i) * 2.0)
	_engine_light.light_energy = (9.0 if boost_fx else 5.0) if thrusting else 0.0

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

func _add_cyl(parent: Node3D, tr: float, br: float, h: float, pos: Vector3, mat: Material, segs: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = tr
	m.bottom_radius = br
	m.height = h
	m.radial_segments = segs
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, segs: int = 16, rings: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = rings
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _add_torus(parent: Node3D, ir: float, orad: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = ir
	m.outer_radius = orad
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _mat(col: Color, metallic: float = 0.4, roughness: float = 0.4, emission_energy: float = 0.0, alpha: float = 1.0, tex: Texture2D = null) -> StandardMaterial3D:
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
