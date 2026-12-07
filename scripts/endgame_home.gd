extends Node3D

const TextureFactory = preload("res://scripts/texture_factory.gd")
const PlanetWorld = preload("res://scripts/planet_world_3d.gd")
const GlbLoader = preload("res://scripts/glb_loader.gd")
const PlanetAnimalScript = preload("res://scripts/planet_animal.gd")

const TRACK_RADIUS: float = 28.0
const TRACK_HEIGHT: float = 8.5

var world_ref: Node3D = null
var is_built: bool = false
var _trains: Array[Node3D] = []
var _interactables: Array[Dictionary] = [] # {id, name, pos}
var _time: float = 0.0

func _ready() -> void:
	visible = false

func build_home_and_monorail(center_dir: Vector3) -> void:
	if is_built:
		visible = true
		return
	is_built = true
	visible = true

	var n_dir: Vector3 = center_dir.normalized()
	var base_pt: Vector3 = world_ref.get_exact_surface_point(n_dir) if world_ref != null else (n_dir * PlanetWorld.PLANET_RADIUS)
	position = base_pt
	basis = PlanetWorld.make_surface_basis(n_dir, Vector3.UP)

	_build_sightseeing_monorail()
	_build_commander_villa_and_tools()

func clear_endgame() -> void:
	is_built = false
	visible = false
	_trains.clear()
	_interactables.clear()
	for c in get_children():
		c.queue_free()

func find_nearest_tool(world_pos: Vector3, max_dist: float = 4.5) -> Dictionary:
	if not is_built:
		return {}
	var best: Dictionary = {}
	var best_d: float = max_dist
	for it in _interactables:
		var wp: Vector3 = to_global(it["local_pos"])
		var d: float = world_pos.distance_to(wp)
		if d < best_d:
			best_d = d
			best = it
	return best

func _process(delta: float) -> void:
	if not is_built:
		return
	_time += delta
	# 3 列全景磁悬浮观光列车沿高空环形轨道平稳巡游
	for i in range(_trains.size()):
		var tr: Node3D = _trains[i]
		var ang: float = _time * 0.28 + float(i) * (TAU / float(max(1, _trains.size())))
		tr.position = Vector3(cos(ang) * TRACK_RADIUS, TRACK_HEIGHT + 0.65, sin(ang) * TRACK_RADIUS)
		# 车头沿轨道切线方向前进
		var tangent := Vector3(-sin(ang), 0.0, cos(ang))
		tr.rotation.y = atan2(-tangent.x, -tangent.z)

## 1. 🎡 高空环形科幻观光轨道 + 3 列全景透明磁悬浮观光列车
func _build_sightseeing_monorail() -> void:
	var steel := _mat(Color("#475569"), 0.78, 0.28)
	var rail_glow := _mat(Color("#38bdf8"), 0.2, 0.15, 2.4)
	var warm_glow := _mat(Color("#fde047"), 0.15, 0.12, 2.6)
	var glass := _mat(Color("#bae6fd"), 0.1, 0.05, 0.85, 0.58)
	var body_white := _mat(Color("#f8fafc"), 0.55, 0.24)

	# 环形主轨道梁 + 双侧发光磁浮导轨
	_add_torus(self, TRACK_RADIUS - 0.55, TRACK_RADIUS + 0.55, Vector3(0, TRACK_HEIGHT, 0), steel)
	_add_torus(self, TRACK_RADIUS + 0.52, TRACK_RADIUS + 0.64, Vector3(0, TRACK_HEIGHT + 0.15, 0), rail_glow)
	_add_torus(self, TRACK_RADIUS - 0.64, TRACK_RADIUS - 0.52, Vector3(0, TRACK_HEIGHT + 0.15, 0), rail_glow)

	# 12 根流线型高架支撑立柱（带微光环）
	for i in range(12):
		var a: float = float(i) * (TAU / 12.0)
		var px: float = cos(a) * TRACK_RADIUS
		var pz: float = sin(a) * TRACK_RADIUS
		_add_cyl(self, 0.36, 0.58, TRACK_HEIGHT + 1.5, Vector3(px, (TRACK_HEIGHT - 1.5) * 0.5, pz), steel, 10)
		_add_torus(self, 0.44, 0.54, Vector3(px, TRACK_HEIGHT - 0.6, pz), rail_glow)

	# 3 列流线型透明全景观光列车
	_trains.clear()
	for t_i in range(3):
		var train := Node3D.new()
		add_child(train)
		# 车厢底盘 + 发光磁浮靴
		_add_box(train, Vector3(1.55, 0.36, 5.2), Vector3(0, 0.0, 0), steel)
		_add_box(train, Vector3(1.62, 0.14, 4.8), Vector3(0, -0.18, 0), rail_glow)
		# 流线白色车身 + 全景玻璃观景窗 + 车头灯
		_add_box(train, Vector3(1.48, 0.45, 4.9), Vector3(0, 0.35, 0), body_white)
		_add_box(train, Vector3(1.42, 0.72, 4.4), Vector3(0, 0.88, 0), glass)
		_add_box(train, Vector3(1.46, 0.16, 4.6), Vector3(0, 1.30, 0), body_white)
		_add_box(train, Vector3(1.1, 0.22, 0.14), Vector3(0, 0.38, -2.48), warm_glow)
		_trains.append(train)

## 2. 🏡 专属科幻海景/星景别墅 + 🛠️ 温馨生活工具庭院
func _build_commander_villa_and_tools() -> void:
	var villa := Node3D.new()
	# 建在着陆区前方开阔黄金视野位置
	villa.position = Vector3(0.0, 0.0, -15.5)
	add_child(villa)

	var wall_tex := TextureFactory.get_tech_panel_texture(Color("#f1f5f9"))
	var wall_white := _mat(Color("#ffffff"), 0.25, 0.42, 0.0, 1.0, wall_tex)
	var wood_deck := _mat(Color("#9a5b32"), 0.05, 0.78) # 温馨原木色户外露台
	var dark_frame := _mat(Color("#1e293b"), 0.65, 0.35)
	var warm_window := _mat(Color("#fde68a"), 0.05, 0.10, 1.85, 0.78) # 温暖室内灯光玻璃
	var solar_roof := _mat(Color("#0f4c81"), 0.75, 0.18, 0.25)
	var grass_mat := _mat(Color("#22c55e"), 0.0, 0.75, 0.15)
	var fire_glow := _mat(Color("#fb923c"), 0.0, 0.15, 3.8)
	var cyan_glow := _mat(Color("#38bdf8"), 0.2, 0.15, 2.2)

	# 别墅宽阔原木风露台地基（13m x 10m）
	_add_box(villa, Vector3(13.0, 0.45, 10.2), Vector3(0, 0.22, 0), dark_frame)
	_add_box(villa, Vector3(12.6, 0.12, 9.8), Vector3(0, 0.48, 0), wood_deck)

	# 优先加载真实现代建筑 3D 高模 house.glb！
	if GlbLoader.has_model("house"):
		var ext_house: Node3D = GlbLoader.load_normalized("house", 6.4, 0.0)
		if ext_house != null:
			ext_house.position = Vector3(-1.8, 0.54, -1.2)
			villa.add_child(ext_house)
	else:
		_add_box(villa, Vector3(6.8, 2.8, 5.2), Vector3(-1.4, 1.92, -1.2), wall_white)
		_add_box(villa, Vector3(5.6, 2.1, 0.12), Vector3(-1.4, 1.85, 1.42), warm_window)

	# 别墅右侧清澈生态观赏鱼池（内有水草藻类 + 4 条真实 3D 游动海鱼 fish.glb！）
	var pool_pos := Vector3(5.6, 0.42, -1.0)
	_add_cyl(villa, 3.6, 3.8, 0.55, pool_pos, dark_frame, 24)
	var pool_water_mat := _mat(Color("#0284c7"), 0.12, 0.08, 0.45, 0.62)
	_add_cyl(villa, 3.35, 3.35, 0.48, pool_pos + Vector3(0, 0.06, 0), pool_water_mat, 24)
	# 池底摇曳水草与藻类
	var algae_mat := _mat(Color("#10b981"), 0.0, 0.55, 0.55)
	for ai in range(8):
		var aa: float = float(ai) * (TAU / 8.0)
		_add_cyl(villa, 0.06, 0.18, 0.65, pool_pos + Vector3(cos(aa) * 2.4, 0.12, sin(aa) * 2.4), algae_mat, 6, Vector3(12, rad_to_deg(aa), 0))
	# 池中 4 条真实 3D 游动大鱼！
	for fi in range(4):
		var fish := Node3D.new()
		fish.set_script(PlanetAnimalScript)
		fish.is_fish = true
		fish.pool_center = pool_pos + Vector3(0, 0.15, 0)
		fish.pool_radius = 1.4 + float(fi % 2) * 0.95
		fish.target_growth_scale = 1.15
		villa.add_child(fish)

	# 温馨室内外暖光照亮庭院
	var home_light := OmniLight3D.new()
	home_light.position = Vector3(0.0, 3.8, 3.2)
	home_light.light_color = Color("#fde68a")
	home_light.light_energy = 3.2
	home_light.omni_range = 18.0
	villa.add_child(home_light)

	# ========== 4 件可互动 3D 生活工具（走近按 E 键互动！）==========
	# 工具 1：☕ 露台星际咖啡吧台与休闲桌椅
	var cafe_pos := Vector3(3.2, 0.54, 1.8)
	_add_cyl(villa, 0.72, 0.72, 0.08, cafe_pos + Vector3(0, 0.78, 0), wall_white, 14)
	_add_cyl(villa, 0.12, 0.16, 0.76, cafe_pos + Vector3(0, 0.38, 0), dark_frame, 10)
	_add_box(villa, Vector3(0.32, 0.42, 0.28), cafe_pos + Vector3(0, 1.02, -0.15), dark_frame) # 咖啡机
	_add_sphere(villa, 0.07, cafe_pos + Vector3(0.18, 0.90, 0.18), warm_window) # 热咖啡杯
	for cx in [-0.95, 0.95]:
		_add_box(villa, Vector3(0.48, 0.10, 0.48), cafe_pos + Vector3(cx, 0.45, 0), wood_deck)
		_add_box(villa, Vector3(0.10, 0.48, 0.48), cafe_pos + Vector3(cx * 1.2, 0.72, 0), dark_frame)
	_interactables.append({"id": "coffee", "name": "☕ 星际咖啡桌", "local_pos": villa.position + cafe_pos})

	# 工具 2：🔭 庭院天文观星望远镜
	var scope_pos := Vector3(3.8, 0.54, -2.2)
	for la in [0.0, 120.0, 240.0]:
		var lr := Node3D.new()
		lr.position = scope_pos
		lr.rotation_degrees.y = la
		villa.add_child(lr)
		_add_cyl(lr, 0.04, 0.05, 1.25, Vector3(0.28, 0.58, 0), dark_frame, 6, Vector3(0, 0, 22))
	_add_cyl(villa, 0.14, 0.18, 1.45, scope_pos + Vector3(0, 1.38, -0.15), wall_white, 12, Vector3(52, 0, 0))
	_add_torus(villa, 0.14, 0.18, scope_pos + Vector3(0, 1.82, -0.68), cyan_glow, Vector3(52, 0, 0))
	_interactables.append({"id": "telescope", "name": "🔭 天文观星望远镜", "local_pos": villa.position + scope_pos})

	# 工具 3：🛏️ 露台恒温休眠仓 / 卧室休息床（按 E 休息快进至清晨！）
	var bed_pos := Vector3(-3.6, 0.54, 3.0)
	_add_box(villa, Vector3(2.2, 0.42, 1.15), bed_pos + Vector3(0, 0.22, 0), dark_frame)
	_add_box(villa, Vector3(2.0, 0.18, 1.0), bed_pos + Vector3(0, 0.50, 0), wall_white)
	_add_box(villa, Vector3(0.45, 0.18, 0.85), bed_pos + Vector3(-0.72, 0.65, 0), cyan_glow) # 枕头
	_interactables.append({"id": "bed", "name": "🛏️ 恒温休息舱", "local_pos": villa.position + bed_pos})

	# 工具 4：🌱 庭院迷你水培菜园箱 & 暖意篝火炉
	var garden_pos := Vector3(0.2, 0.54, 3.2)
	_add_box(villa, Vector3(2.4, 0.46, 1.05), garden_pos + Vector3(0, 0.24, 0), wood_deck)
	_add_box(villa, Vector3(2.2, 0.14, 0.88), garden_pos + Vector3(0, 0.52, 0), grass_mat)
	for gx in [-0.7, 0.0, 0.7]:
		_add_sphere(villa, 0.22, garden_pos + Vector3(gx, 0.72, 0), grass_mat)
	# 旁边的温暖庭院篝火盆
	_add_cyl(villa, 0.52, 0.42, 0.45, garden_pos + Vector3(1.85, 0.24, 0), dark_frame, 10)
	_add_sphere(villa, 0.28, garden_pos + Vector3(1.85, 0.58, 0), fire_glow)
	_interactables.append({"id": "garden", "name": "🌱 水培小菜园与暖炉", "local_pos": villa.position + garden_pos})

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

func _add_cyl(parent: Node3D, tr: float, br: float, h: float, pos: Vector3, mat: Material, segs: int = 12, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
