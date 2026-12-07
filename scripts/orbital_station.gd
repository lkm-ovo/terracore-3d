extends Node3D

const TextureFactory = preload("res://scripts/texture_factory.gd")

var _ring_outer: Node3D
var _ring_inner: Node3D
var _dock_ring: MeshInstance3D
var _time: float = 0.0

func _ready() -> void:
	_build_station()

func _process(delta: float) -> void:
	_time += delta
	if _ring_outer != null:
		_ring_outer.rotation.y += delta * 0.22
	if _ring_inner != null:
		_ring_inner.rotation.y -= delta * 0.38
	if _dock_ring != null:
		var pulse: float = 0.96 + 0.06 * sin(_time * 4.0)
		_dock_ring.scale = Vector3(pulse, 1.0, pulse)

func _build_station() -> void:
	var tech_tex := TextureFactory.get_tech_panel_texture(Color("#cbd5e1"))
	var solar_tex := TextureFactory.get_solar_panel_texture()

	var hull := _mat(Color("#ffffff"), 0.65, 0.32, 0.0, 1.0, tech_tex)
	var dark := _mat(Color("#1e293b"), 0.72, 0.36)
	var cyan := _mat(Color("#38bdf8"), 0.2, 0.15, 2.8)
	var gold := _mat(Color("#fde047"), 0.6, 0.22, 1.8)
	var green_dock := _mat(Color("#34d399"), 0.1, 0.12, 3.2, 0.72)
	var solar := _mat(Color("#ffffff"), 0.75, 0.15, 0.45, 1.0, solar_tex)

	# 中央核心指挥塔柱
	_add_cyl(self, 3.2, 4.2, 22.0, Vector3.ZERO, dark, 16)
	_add_sphere(self, 5.2, Vector3(0, 7.5, 0), hull)
	_add_torus(self, 5.3, 5.8, Vector3(0, 7.5, 0), cyan)
	# 顶部通讯尖塔与信标
	_add_cyl(self, 0.25, 0.9, 12.0, Vector3(0, 16.5, 0), hull, 10)
	_add_sphere(self, 1.1, Vector3(0, 22.8, 0), gold)

	# 外层大型旋转重力居住环
	_ring_outer = Node3D.new()
	add_child(_ring_outer)
	_add_torus(_ring_outer, 16.5, 19.5, Vector3.ZERO, hull)
	_add_torus(_ring_outer, 19.3, 19.9, Vector3(0, 0.6, 0), cyan)
	_add_torus(_ring_outer, 19.3, 19.9, Vector3(0, -0.6, 0), cyan)
	# 4 根放射状承重对接通道
	for i in range(4):
		var a: float = float(i) * 90.0
		var spoke := Node3D.new()
		spoke.rotation_degrees.y = a
		_ring_outer.add_child(spoke)
		_add_box(spoke, Vector3(16.5, 1.8, 2.2), Vector3(8.5, 0, 0), dark)
		_add_box(spoke, Vector3(15.0, 0.35, 2.4), Vector3(8.5, 0, 0), cyan)

	# 4 翼巨型空间站太阳能帆阵
	for i in range(4):
		var a: float = float(i) * 90.0 + 45.0
		var wing := Node3D.new()
		wing.rotation_degrees.y = a
		wing.position = Vector3(0, 7.5, 0)
		add_child(wing)
		_add_box(wing, Vector3(18.0, 0.35, 5.2), Vector3(14.5, 0, 0), solar)
		_add_box(wing, Vector3(18.5, 0.5, 0.45), Vector3(14.5, 0, 0), hull)

	# 内层反向旋转科研环
	_ring_inner = Node3D.new()
	_ring_inner.position = Vector3(0, -5.0, 0)
	add_child(_ring_inner)
	_add_torus(_ring_inner, 9.5, 11.2, Vector3.ZERO, dark)
	_add_torus(_ring_inner, 10.8, 11.4, Vector3.ZERO, gold)

	# 底部飞船对接港与绿色全息引导环
	_add_cyl(self, 5.5, 7.2, 4.5, Vector3(0, -11.5, 0), dark, 16)
	_dock_ring = _add_torus(self, 7.2, 8.2, Vector3(0, -14.2, 0), green_dock)
	_add_torus(self, 4.8, 5.4, Vector3(0, -15.8, 0), cyan)

	# 空间站环境照明灯
	var light := OmniLight3D.new()
	light.position = Vector3(0, -14.5, 0)
	light.light_color = Color("#34d399")
	light.light_energy = 5.0
	light.omni_range = 42.0
	add_child(light)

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
