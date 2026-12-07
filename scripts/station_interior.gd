extends Node3D

const TextureFactory = preload("res://scripts/texture_factory.gd")

const HALL_HALF_X: float = 14.0
const HALL_HALF_Z: float = 12.0

var terminal_world_pos: Vector3 = Vector3.ZERO
var return_pad_world_pos: Vector3 = Vector3.ZERO
var _holo_globe: Node3D
var _time: float = 0.0

func _ready() -> void:
	_build_interior()
	terminal_world_pos = global_position + Vector3(0.0, 0.0, -7.2)
	return_pad_world_pos = global_position + Vector3(0.0, 0.0, 8.2)

func _process(delta: float) -> void:
	_time += delta
	if _holo_globe != null:
		_holo_globe.rotation.y += delta * 0.9
		_holo_globe.position.y = 2.45 + sin(_time * 2.2) * 0.14

func get_spawn_pos() -> Vector3:
	return global_position + Vector3(0.0, 0.05, 5.2)

func clamp_player_pos(pos: Vector3) -> Vector3:
	var local: Vector3 = pos - global_position
	local.x = clampf(local.x, -HALL_HALF_X + 1.1, HALL_HALF_X - 1.1)
	local.z = clampf(local.z, -HALL_HALF_Z + 1.1, HALL_HALF_Z - 1.1)
	local.y = max(0.0, local.y)
	return global_position + local

func _build_interior() -> void:
	var floor_tex := TextureFactory.get_tech_panel_texture(Color("#1e293b"))
	var wall_tex := TextureFactory.get_tech_panel_texture(Color("#334155"))

	var floor_mat := _mat(Color("#ffffff"), 0.55, 0.35, 0.0, 1.0, floor_tex)
	var wall_mat := _mat(Color("#ffffff"), 0.50, 0.42, 0.0, 1.0, wall_tex)
	var dark_mat := _mat(Color("#0f172a"), 0.72, 0.36)
	var cyan_glow := _mat(Color("#38bdf8"), 0.15, 0.12, 2.8)
	var green_glow := _mat(Color("#34d399"), 0.15, 0.12, 2.8)
	var gold_glow := _mat(Color("#fde047"), 0.25, 0.15, 2.2)
	var glass_mat := _mat(Color("#7dd3fc"), 0.1, 0.06, 0.25, 0.22)

	# 1. 空间站主甲板地板（28m x 24m）与天花板桁架
	_add_box(self, Vector3(28.0, 0.4, 24.0), Vector3(0, -0.2, 0), floor_mat)
	# 中央发光蓝色导引走廊条
	_add_box(self, Vector3(0.18, 0.04, 15.0), Vector3(-2.2, 0.02, 0.5), cyan_glow)
	_add_box(self, Vector3(0.18, 0.04, 15.0), Vector3(2.2, 0.02, 0.5), cyan_glow)

	# 顶棚与发光灯带
	_add_box(self, Vector3(28.0, 0.4, 24.0), Vector3(0, 7.2, 0), dark_mat)
	for z_beam in [-8.0, -2.5, 3.0, 8.5]:
		_add_box(self, Vector3(26.0, 0.28, 0.45), Vector3(0, 6.85, z_beam), wall_mat)
		_add_box(self, Vector3(18.0, 0.12, 0.22), Vector3(0, 6.68, z_beam), cyan_glow)

	# 左右侧舱壁 + 巨型支撑柱
	_add_box(self, Vector3(0.6, 7.2, 24.0), Vector3(-14.2, 3.6, 0), wall_mat)
	_add_box(self, Vector3(0.6, 7.2, 24.0), Vector3(14.2, 3.6, 0), wall_mat)
	_add_box(self, Vector3(28.0, 7.2, 0.6), Vector3(0, 3.6, 12.2), wall_mat)

	# 2. 前方（-Z 侧）巨型全景太空落地玻璃窗（直视深空星空！）
	_add_box(self, Vector3(28.0, 1.1, 0.6), Vector3(0, 0.55, -12.1), dark_mat)
	_add_box(self, Vector3(28.0, 1.0, 0.6), Vector3(0, 6.7, -12.1), dark_mat)
	_add_box(self, Vector3(26.8, 5.2, 0.12), Vector3(0, 3.65, -12.1), glass_mat)
	for px in [-9.0, -3.5, 3.5, 9.0]:
		_add_box(self, Vector3(0.45, 7.2, 0.8), Vector3(px, 3.6, -12.0), dark_mat)

	# 3. 中央【星际物资交易全息终端】（z = -7.2）
	var term := Node3D.new()
	term.position = Vector3(0, 0, -7.2)
	add_child(term)
	_add_cyl(term, 2.4, 2.8, 0.35, Vector3(0, 0.18, 0), dark_mat, 12)
	_add_torus(term, 2.35, 2.55, Vector3(0, 0.38, 0), green_glow)
	_add_box(term, Vector3(2.2, 1.15, 0.95), Vector3(0, 0.85, 0), wall_mat)
	_add_box(term, Vector3(1.8, 0.52, 0.10), Vector3(0, 1.25, 0.48), green_glow)

	# 悬浮旋转全息星球交易投影
	_holo_globe = Node3D.new()
	_holo_globe.position = Vector3(0, 2.45, 0)
	term.add_child(_holo_globe)
	_add_sphere(_holo_globe, 0.68, Vector3.ZERO, _mat(Color("#38bdf8"), 0.1, 0.1, 2.5, 0.55))
	_add_torus(_holo_globe, 0.95, 1.04, Vector3.ZERO, green_glow)
	var ring2 := _add_torus(_holo_globe, 1.18, 1.24, Vector3.ZERO, gold_glow)
	ring2.rotation_degrees = Vector3(45, 0, 28)

	# 4. 后方【星舰返航登舰舱门】（z = +8.2）
	var pad := Node3D.new()
	pad.position = Vector3(0, 0, 8.2)
	add_child(pad)
	_add_cyl(pad, 2.2, 2.5, 0.18, Vector3(0, 0.09, 0), dark_mat, 12)
	_add_torus(pad, 2.1, 2.35, Vector3(0, 0.22, 0), cyan_glow)
	_add_box(pad, Vector3(3.6, 3.4, 0.4), Vector3(0, 1.8, 3.4), dark_mat)
	_add_box(pad, Vector3(2.4, 2.6, 0.12), Vector3(0, 1.6, 3.16), cyan_glow)

	# 5. 两侧科幻展示柜（左侧：透明净水展示罐；右侧：发光外星生物生态培育缸 & 货箱）
	var water_glass := _mat(Color("#0ea5e9"), 0.1, 0.06, 1.2, 0.55)
	for wz in [-5.0, -1.0, 3.0]:
		_add_cyl(self, 1.15, 1.25, 0.4, Vector3(-10.5, 0.2, wz), dark_mat, 14)
		_add_cyl(self, 0.95, 0.95, 3.2, Vector3(-10.5, 2.0, wz), water_glass, 16)
		_add_torus(self, 0.96, 1.08, Vector3(-10.5, 3.6, wz), cyan_glow)

	var bio_glass := _mat(Color("#34d399"), 0.1, 0.06, 1.1, 0.48)
	for bz in [-5.0, -1.0, 3.0]:
		_add_cyl(self, 1.15, 1.25, 0.4, Vector3(10.5, 0.2, bz), dark_mat, 14)
		_add_cyl(self, 0.95, 0.95, 3.2, Vector3(10.5, 2.0, bz), bio_glass, 16)
		_add_torus(self, 0.96, 1.08, Vector3(10.5, 3.6, bz), green_glow)

	# 室内柔和明亮照明
	for lp in [Vector3(0, 5.5, -5.5), Vector3(0, 5.5, 4.5), Vector3(-8.0, 5.0, 0), Vector3(8.0, 5.0, 0)]:
		var lt := OmniLight3D.new()
		lt.position = lp
		lt.light_color = Color("#e0f2fe")
		lt.light_energy = 2.6
		lt.omni_range = 24.0
		add_child(lt)

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, tr: float, br: float, h: float, pos: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = tr
	m.bottom_radius = br
	m.height = h
	m.radial_segments = segs
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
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

func _add_torus(parent: Node3D, ir: float, orad: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = ir
	m.outer_radius = orad
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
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
