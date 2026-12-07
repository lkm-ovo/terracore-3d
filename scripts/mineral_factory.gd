extends RefCounted

const TextureFactory = preload("res://scripts/texture_factory.gd")
const GlbLoader = preload("res://scripts/glb_loader.gd")

static var _boulder_meshes: Array[ArrayMesh] = []
static var _crystal_mesh: ArrayMesh = null

## 生成真实硬切面多面体岩石网格（FastNoiseLite 扰动球面）
static func _get_boulder_mesh(variant: int) -> ArrayMesh:
	if _boulder_meshes.is_empty():
		for v in range(4):
			_boulder_meshes.append(_build_faceted_boulder(101 + v * 37))
	return _boulder_meshes[variant % _boulder_meshes.size()]

static func _build_faceted_boulder(seed_val: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 1.65
	noise.fractal_octaves = 2

	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 10
	sph.rings = 6

	var mdt := MeshDataTool.new()
	var arr_src := ArrayMesh.new()
	arr_src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sph.get_mesh_arrays())
	mdt.create_from_surface(arr_src, 0)

	# 用噪声扰动顶点形成棱角分明的岩石
	var verts: Array[Vector3] = []
	verts.resize(mdt.get_vertex_count())
	for i in range(mdt.get_vertex_count()):
		var v: Vector3 = mdt.get_vertex(i)
		var n: float = noise.get_noise_3d(v.x, v.y, v.z)
		var displaced: Vector3 = v * (0.78 + n * 0.42)
		displaced.y *= 0.78 # 略扁更像自然嵌在地里的巨石
		verts[i] = displaced

	# 以独立三角形面片重建，获得锐利硬切面法线
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in range(mdt.get_face_count()):
		var i0: int = mdt.get_face_vertex(f, 0)
		var i1: int = mdt.get_face_vertex(f, 1)
		var i2: int = mdt.get_face_vertex(f, 2)
		var p0: Vector3 = verts[i0]
		var p1: Vector3 = verts[i1]
		var p2: Vector3 = verts[i2]
		var face_n: Vector3 = (p1 - p0).cross(p2 - p0).normalized()
		st.set_normal(-face_n)
		st.set_uv(Vector2(p0.x * 0.5 + 0.5, p0.z * 0.5 + 0.5))
		st.add_vertex(p0)
		st.set_uv(Vector2(p1.x * 0.5 + 0.5, p1.z * 0.5 + 0.5))
		st.add_vertex(p1)
		st.set_uv(Vector2(p2.x * 0.5 + 0.5, p2.z * 0.5 + 0.5))
		st.add_vertex(p2)

	return st.commit()

## 生成真实六棱柱尖顶石英水晶（带锐利 6 面金字塔尖顶）
static func _get_crystal_mesh() -> ArrayMesh:
	if _crystal_mesh != null:
		return _crystal_mesh

	var sides: int = 6
	var r_bot: float = 0.26
	var r_mid: float = 0.30
	var h_mid: float = 0.95
	var h_tip: float = 1.45

	var bot_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	for i in range(sides):
		var a: float = float(i) * (TAU / float(sides))
		# 轻微不对称让水晶更自然
		var jitter: float = 1.0 + (0.08 if (i % 2 == 0) else -0.06)
		bot_pts.append(Vector3(cos(a) * r_bot * jitter, 0.0, sin(a) * r_bot * jitter))
		mid_pts.append(Vector3(cos(a) * r_mid * jitter, h_mid, sin(a) * r_mid * jitter))
	var tip := Vector3(0.0, h_tip, 0.0)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(sides):
		var next: int = (i + 1) % sides
		var b0: Vector3 = bot_pts[i]
		var b1: Vector3 = bot_pts[next]
		var m0: Vector3 = mid_pts[i]
		var m1: Vector3 = mid_pts[next]

		# 柱身侧面（2 个三角形，硬切面法线）
		var side_n: Vector3 = (m0 - b0).cross(b1 - b0).normalized()
		st.set_normal(side_n)
		st.add_vertex(b0)
		st.add_vertex(b1)
		st.add_vertex(m1)
		st.set_normal(side_n)
		st.add_vertex(b0)
		st.add_vertex(m1)
		st.add_vertex(m0)

		# 顶部尖锥切面（1 个三角形）
		var tip_n: Vector3 = (tip - m0).cross(m1 - m0).normalized()
		st.set_normal(tip_n)
		st.add_vertex(m0)
		st.add_vertex(m1)
		st.add_vertex(tip)

	_crystal_mesh = st.commit()
	return _crystal_mesh

static func _make_rock_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = TextureFactory.get_terrain_albedo_texture()
	m.normal_enabled = true
	m.normal_texture = TextureFactory.get_terrain_normal_texture()
	m.normal_scale = 1.1
	m.roughness = 0.90
	m.metallic = 0.08
	return m

static func create_ore_deposit(is_crystal: bool, seed_idx: int = 0) -> Node3D:
	var model_key: String = "ore_crystal" if is_crystal else "ore_titanium"
	var root := Node3D.new()

	if GlbLoader.has_model(model_key):
		var ext: Node3D = GlbLoader.load_normalized(model_key, 1.8, 0.0)
		if ext != null:
			root.add_child(ext)
			_add_ore_collider(root)
			return root

	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 + seed_idx * 97

	if is_crystal:
		_build_crystal_cluster(root, rng)
	else:
		_build_titanium_vein(root, rng)

	_add_ore_collider(root)
	return root

## 💎 本星球特产稀有矿脉：黑曜石母岩 + 专属色泽璀璨六棱晶簇 + 中央悬浮发光八面体星核
static func create_specialty_deposit(spec_col: Color, bright_col: Color, seed_idx: int = 0) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9900 + seed_idx * 131

	var obsidian := _make_rock_mat(Color("#1a1626"))
	var base := MeshInstance3D.new()
	base.mesh = _get_boulder_mesh(rng.randi())
	base.material_override = obsidian
	base.scale = Vector3(1.32, 0.62, 1.25)
	base.position = Vector3(0, 0.25, 0)
	root.add_child(base)

	var mat_main := StandardMaterial3D.new()
	mat_main.albedo_color = Color(spec_col.r, spec_col.g, spec_col.b, 0.88)
	mat_main.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_main.metallic = 0.45
	mat_main.roughness = 0.06
	mat_main.emission_enabled = true
	mat_main.emission = spec_col
	mat_main.emission_energy_multiplier = 2.2

	var mat_core := StandardMaterial3D.new()
	mat_core.albedo_color = bright_col
	mat_core.metallic = 0.2
	mat_core.roughness = 0.05
	mat_core.emission_enabled = true
	mat_core.emission = bright_col
	mat_core.emission_energy_multiplier = 3.4

	var cry_mesh := _get_crystal_mesh()
	# 环绕 8 根高耸外倾的稀有六棱尖晶柱
	for i in range(8):
		var a: float = float(i) * (TAU / 8.0) + rng.randf_range(-0.12, 0.12)
		var mi := MeshInstance3D.new()
		mi.mesh = cry_mesh
		mi.material_override = mat_main
		var r_off: float = 0.48 if (i % 2 == 0) else 0.34
		mi.position = Vector3(cos(a) * r_off, 0.22, sin(a) * r_off)
		var h_sc: float = rng.randf_range(0.95, 1.45)
		mi.scale = Vector3(0.75, h_sc, 0.75)
		mi.rotation_degrees = Vector3(sin(a) * 26.0, rad_to_deg(a), -cos(a) * 26.0)
		root.add_child(mi)

	# 中央悬浮棱晶星核 + 细光环
	var core := MeshInstance3D.new()
	core.name = "SpecCore"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.46, 0.46)
	core.mesh = bm
	core.material_override = mat_core
	core.position = Vector3(0, 1.75, 0)
	core.rotation_degrees = Vector3(45, 45, 0)
	root.add_child(core)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.58
	ring.mesh = tm
	ring.material_override = mat_main
	ring.position = Vector3(0, 1.75, 0)
	ring.rotation_degrees = Vector3(28, 0, 18)
	root.add_child(ring)

	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.65, 0)
	light.light_color = spec_col
	light.light_energy = 2.4
	light.omni_range = 8.5
	root.add_child(light)

	_add_ore_collider(root)
	return root

## ⚡ 蓝晶能量矿簇：暗玄武岩母岩 + 10 根六棱尖顶透明发光水晶 + 底部微光点光源
static func _build_crystal_cluster(root: Node3D, rng: RandomNumberGenerator) -> void:
	var base_mat := _make_rock_mat(Color("#2a2d3a"))

	# 暗色母岩基底（2 块交错多面体巨石）
	var r1 := MeshInstance3D.new()
	r1.mesh = _get_boulder_mesh(rng.randi())
	r1.material_override = base_mat
	r1.scale = Vector3(1.15, 0.55, 1.05)
	r1.position = Vector3(0, 0.22, 0)
	root.add_child(r1)

	var r2 := MeshInstance3D.new()
	r2.mesh = _get_boulder_mesh(rng.randi())
	r2.material_override = base_mat
	r2.scale = Vector3(0.75, 0.42, 0.72)
	r2.position = Vector3(0.55, 0.14, 0.35)
	r2.rotation_degrees = Vector3(10, 42, -12)
	root.add_child(r2)

	# 晶莹剔透的外层蓝晶材质 + 高亮内芯材质
	var cry_outer := StandardMaterial3D.new()
	cry_outer.albedo_color = Color(0.18, 0.78, 1.0, 0.84)
	cry_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cry_outer.metallic = 0.25
	cry_outer.roughness = 0.08
	cry_outer.emission_enabled = true
	cry_outer.emission = Color("#38bdf8")
	cry_outer.emission_energy_multiplier = 1.65

	var cry_bright := StandardMaterial3D.new()
	cry_bright.albedo_color = Color("#bae6fd")
	cry_bright.metallic = 0.15
	cry_bright.roughness = 0.10
	cry_bright.emission_enabled = true
	cry_bright.emission = Color("#7dd3fc")
	cry_bright.emission_energy_multiplier = 2.6

	var cry_mesh := _get_crystal_mesh()

	# 主晶柱 + 9 根放射状次级六棱尖顶水晶
	var specs := [
		[Vector3(0.0, 0.25, 0.0), Vector3(1.15, 1.35, 1.15), Vector3(4, 15, -5), true],
		[Vector3(0.32, 0.22, 0.18), Vector3(0.82, 1.05, 0.82), Vector3(18, 40, -24), false],
		[Vector3(-0.34, 0.20, 0.16), Vector3(0.80, 0.98, 0.80), Vector3(20, 110, 26), false],
		[Vector3(0.12, 0.22, -0.35), Vector3(0.76, 0.95, 0.76), Vector3(-26, 75, -10), true],
		[Vector3(-0.28, 0.18, -0.26), Vector3(0.70, 0.85, 0.70), Vector3(-22, 190, 22), false],
		[Vector3(0.56, 0.14, -0.14), Vector3(0.58, 0.72, 0.58), Vector3(-12, 30, -42), false],
		[Vector3(-0.55, 0.14, -0.05), Vector3(0.55, 0.68, 0.55), Vector3(8, 220, 44), true],
		[Vector3(0.08, 0.12, 0.54), Vector3(0.54, 0.64, 0.54), Vector3(42, 15, -8), false],
		[Vector3(-0.18, 0.10, -0.58), Vector3(0.48, 0.58, 0.48), Vector3(-44, 65, 14), false],
		[Vector3(0.45, 0.08, 0.48), Vector3(0.44, 0.52, 0.44), Vector3(36, 145, -36), true]
	]
	for sp in specs:
		var mi := MeshInstance3D.new()
		mi.mesh = cry_mesh
		mi.material_override = cry_bright if sp[3] else cry_outer
		mi.position = sp[0]
		mi.scale = sp[1]
		mi.rotation_degrees = sp[2]
		root.add_child(mi)

	# 柔和的蓝色能量点光源，把周围地表照亮
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.15, 0)
	light.light_color = Color("#38bdf8")
	light.light_energy = 1.6
	light.omni_range = 6.5
	root.add_child(light)

## ⛏️ 富钛金属矿脉：层叠棱角巨石 + 裂隙中嵌出的闪亮金属矿块 + 周围碎矿渣
static func _build_titanium_vein(root: Node3D, rng: RandomNumberGenerator) -> void:
	var host_rock := _make_rock_mat(Color("#4c352d"))
	var dark_rock := _make_rock_mat(Color("#2f2320"))

	# 金属原矿材质（高金属反光 + 暖琥珀微光）
	var ore_mat := StandardMaterial3D.new()
	ore_mat.albedo_color = Color("#f59e0b")
	ore_mat.metallic = 0.92
	ore_mat.roughness = 0.22
	ore_mat.emission_enabled = true
	ore_mat.emission = Color("#d97706")
	ore_mat.emission_energy_multiplier = 0.75

	var ore_gold := StandardMaterial3D.new()
	ore_gold.albedo_color = Color("#fcd34d")
	ore_gold.metallic = 0.95
	ore_gold.roughness = 0.16
	ore_gold.emission_enabled = true
	ore_gold.emission = Color("#f59e0b")
	ore_gold.emission_energy_multiplier = 1.25

	# 主体层叠巨岩（3 块大小不一的硬切面岩石）
	var host_specs := [
		[Vector3(0.0, 0.52, 0.0), Vector3(1.18, 0.98, 1.08), Vector3(6, 20, -8), host_rock],
		[Vector3(0.68, 0.34, 0.32), Vector3(0.76, 0.65, 0.72), Vector3(-12, 110, 14), dark_rock],
		[Vector3(-0.62, 0.30, -0.28), Vector3(0.72, 0.58, 0.68), Vector3(14, 240, -10), host_rock]
	]
	for hs in host_specs:
		var r := MeshInstance3D.new()
		r.mesh = _get_boulder_mesh(rng.randi())
		r.material_override = hs[3]
		r.position = hs[0]
		r.scale = hs[1]
		r.rotation_degrees = hs[2]
		root.add_child(r)

	# 嵌在岩石表面的 9 块多面体闪亮钛金属矿脉块
	var vein_specs := [
		[Vector3(0.24, 0.96, 0.15), Vector3(0.42, 0.48, 0.36), Vector3(18, 35, -22), true],
		[Vector3(-0.35, 0.86, 0.26), Vector3(0.38, 0.42, 0.34), Vector3(-14, 90, 28), false],
		[Vector3(0.05, 0.78, -0.45), Vector3(0.40, 0.36, 0.38), Vector3(-28, 140, -10), true],
		[Vector3(0.62, 0.66, -0.18), Vector3(0.36, 0.40, 0.32), Vector3(10, 210, -34), false],
		[Vector3(-0.64, 0.58, 0.18), Vector3(0.34, 0.38, 0.30), Vector3(24, 45, 32), true],
		[Vector3(0.48, 0.50, 0.56), Vector3(0.30, 0.32, 0.28), Vector3(32, 15, -18), false],
		# 地面散落的剥落富钛矿石块
		[Vector3(1.12, 0.16, -0.35), Vector3(0.26, 0.22, 0.24), Vector3(12, 80, 15), true],
		[Vector3(-1.05, 0.14, 0.45), Vector3(0.24, 0.20, 0.22), Vector3(-18, 165, -20), false],
		[Vector3(0.18, 0.15, 1.08), Vector3(0.28, 0.22, 0.25), Vector3(8, 250, 10), true]
	]
	for vs in vein_specs:
		var v := MeshInstance3D.new()
		v.mesh = _get_boulder_mesh(rng.randi())
		v.material_override = ore_gold if vs[3] else ore_mat
		v.position = vs[0]
		v.scale = vs[1]
		v.rotation_degrees = vs[2]
		root.add_child(v)

	# 暖金色微弱点光源突出金属质感
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.15, 0)
	light.light_color = Color("#fbbf24")
	light.light_energy = 1.1
	light.omni_range = 5.5
	root.add_child(light)

## 真实硬切面外星岩石（用于地表自然散布）
static func create_natural_rock(seed_i: int) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _make_rock_mat(Color("#5a3b32"))
	var main := MeshInstance3D.new()
	main.mesh = _get_boulder_mesh(seed_i)
	main.material_override = rock_mat
	main.scale = Vector3(0.85, 0.65, 0.78)
	main.position = Vector3(0, 0.32, 0)
	root.add_child(main)

	if seed_i % 2 == 0:
		var sub := MeshInstance3D.new()
		sub.mesh = _get_boulder_mesh(seed_i + 1)
		sub.material_override = rock_mat
		sub.scale = Vector3(0.48, 0.38, 0.45)
		sub.position = Vector3(0.55, 0.18, 0.28)
		sub.rotation_degrees = Vector3(12, 48, -10)
		root.add_child(sub)
	return root

static func _add_ore_collider(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "OreBody"
	body.collision_layer = 5
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.25
	shape.shape = sph
	shape.position = Vector3(0, 0.65, 0)
	body.add_child(shape)
	root.add_child(body)
