extends Node3D

const BuildingFactory = preload("res://scripts/building_factory.gd")
const TextureFactory = preload("res://scripts/texture_factory.gd")
const MineralFactory = preload("res://scripts/mineral_factory.gd")
const GameData = preload("res://scripts/game_data.gd")
const GlbLoader = preload("res://scripts/glb_loader.gd")

const PLANET_RADIUS: float = 520.0
const LANDING_DIR: Vector3 = Vector3(0.0, 0.0, 1.0) # 赤道着陆区：网格最均匀且日出日落最标准

var _noise: FastNoiseLite
var _ridge_noise: FastNoiseLite
var _biome_noise: FastNoiseLite
var current_sea_radius: float = PLANET_RADIUS - 12.0
var current_water_level: float = 0.0
var _planet_mesh: MeshInstance3D
var _terrain_mat: StandardMaterial3D
var _water_mesh: MeshInstance3D
var _atmo_mesh: MeshInstance3D
var _atmo_mat: StandardMaterial3D
var _sky_mat: ProceduralSkyMaterial
var _env: Environment
var _celestial_rig: Node3D
var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _dyson_root: Node3D
var _dyson_rings: Array[MeshInstance3D] = []
var _giant_planet: Node3D
var _stars_root: Node3D
var _craters: Array[Dictionary] = []
var _crater_beacons: Array[Node3D] = []
var _mining_beams: Array[Dictionary] = [] # 自动采矿机射向坑内矿石的动态激光束

var planet_spin_angle: float = 0.0
var planet_spin_speed: float = 0.045 # 星球自转角速度（约 2.3 分钟完成一次完整昼夜循环）

var _rocks: Array[Node3D] = []
var _flora_nodes: Array[Dictionary] = []
var _algae_nodes: Array[Dictionary] = []
var _ores: Array[Dictionary] = []
var _drones: Array[Node3D] = []
var _drone_root: Node3D
var _time: float = 0.0
var _seed_int: int = 2026
var _props_snapped: bool = false
var specialty_cfg: Dictionary = GameData.get_planet_specialty(1)
var active_atmo_cfg: Dictionary = GameData.get_atmosphere("nitrogen_oxygen")

func set_atmosphere_type(atmo_id: String) -> void:
	active_atmo_cfg = GameData.get_atmosphere(atmo_id)

## 更新恒星周围的 3D 戴森环可见度（节点越多，太阳周围亮起的黄金戴森环越多！）
func set_dyson_nodes(count: int) -> void:
	if _dyson_rings.size() >= 3:
		_dyson_rings[0].visible = count >= 1
		_dyson_rings[1].visible = count >= 5
		_dyson_rings[2].visible = count >= 12

func _ready() -> void:
	_init_noise(_seed_int)
	_build_space_environment()
	_build_planet_sphere()
	_build_ocean_and_atmosphere()
	_spawn_ores()
	_spawn_rocks()
	_spawn_flora_and_algae()
	_props_snapped = false
	_drone_root = Node3D.new()
	add_child(_drone_root)

func _physics_process(_delta: float) -> void:
	if not _props_snapped:
		_props_snapped = true
		_snap_props_to_mesh()

func _snap_props_to_mesh() -> void:
	for o in _ores:
		if is_instance_valid(o["node"]):
			var n: Node3D = o["node"]
			var d: Vector3 = n.position.normalized()
			var exact: Vector3 = get_exact_surface_point(d)
			n.position = exact - d * 0.10
			o["pos"] = exact
	for rk in _rocks:
		if is_instance_valid(rk):
			var d: Vector3 = rk.position.normalized()
			rk.position = get_exact_surface_point(d) - d * 0.12
	for bc in _crater_beacons:
		if is_instance_valid(bc):
			var d: Vector3 = bc.position.normalized()
			bc.position = get_exact_surface_point(d)
	for fl in _flora_nodes:
		if is_instance_valid(fl["node"]):
			var n: Node3D = fl["node"]
			var d: Vector3 = n.position.normalized()
			n.position = get_exact_surface_point(d) - d * 0.08
	for al in _algae_nodes:
		if is_instance_valid(al["node"]):
			var n: Node3D = al["node"]
			var d: Vector3 = n.position.normalized()
			n.position = get_exact_surface_point(d) - d * 0.06

func _init_noise(seed_v: int) -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = seed_v
	_noise.frequency = 2.6
	_noise.fractal_octaves = 4

	_ridge_noise = FastNoiseLite.new()
	_ridge_noise.seed = seed_v + 555
	_ridge_noise.frequency = 4.2
	_ridge_noise.fractal_octaves = 3

	_biome_noise = FastNoiseLite.new()
	_biome_noise.seed = seed_v + 999
	_biome_noise.frequency = 3.2
	_biome_noise.fractal_octaves = 3

	# 预生成 20 个陨石撞击环形山：前 8 个为富矿坑（含 2 座本星球专属特产稀有矿坑！）
	_craters.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 777
	var near_angles: Array[float] = [0.35, 1.85, 3.45, 4.95]
	var near_dists: Array[float] = [38.0, 62.0, 92.0, 108.0]
	for i in range(20):
		var c_dir: Vector3
		var c_rad: float
		var c_depth: float
		var is_mine_crater: bool = (i < 8)
		# 第 3 号（约 92m 处）与第 7 号（远方）设为本星球专属【特产稀有矿坑】
		var is_spec_crater: bool = (i == 2 or i == 6)
		var is_crystal_crater: bool = (i % 2 == 1) and not is_spec_crater
		if i < 4:
			var ang: float = near_angles[i]
			var dm: float = near_dists[i]
			c_dir = Vector3(cos(ang) * dm, sin(ang) * dm, PLANET_RADIUS).normalized()
			c_rad = 0.032 if i == 0 else rng.randf_range(0.036, 0.048)
			c_depth = rng.randf_range(5.5, 9.5)
		elif i < 8:
			var ang: float = float(i - 4) * (TAU / 4.0) + 0.9
			var dm: float = rng.randf_range(165.0, 240.0)
			c_dir = Vector3(cos(ang) * dm, sin(ang) * dm, PLANET_RADIUS).normalized()
			c_rad = rng.randf_range(0.045, 0.060)
			c_depth = rng.randf_range(9.0, 14.0)
		else:
			c_dir = _random_sphere_dir(rng)
			if c_dir.dot(LANDING_DIR) > 0.96:
				continue
			c_rad = rng.randf_range(0.055, 0.13)
			c_depth = rng.randf_range(12.0, 24.0)

		var c_name: String
		if is_spec_crater:
			c_name = "特产【%s】稀有矿坑" % specialty_cfg["name"]
		elif is_crystal_crater:
			c_name = "蓝晶能量矿坑 #%d" % (i + 1)
		else:
			c_name = "富钛金属矿坑 #%d" % (i + 1)

		_craters.append({
			"dir": c_dir,
			"rad": c_rad,
			"depth": c_depth,
			"is_mine": is_mine_crater,
			"is_specialty": is_spec_crater,
			"is_crystal": is_crystal_crater,
			"name": c_name
		})

func reset_world_seed(seed_val: float, p_index: int = 1) -> void:
	specialty_cfg = GameData.get_planet_specialty(p_index)
	_seed_int = int(seed_val * 100.0)
	_init_noise(_seed_int)
	if _planet_mesh != null:
		_planet_mesh.queue_free()
	_build_planet_sphere()
	for o in _ores:
		if is_instance_valid(o["node"]):
			o["node"].queue_free()
	_ores.clear()
	for rk in _rocks:
		if is_instance_valid(rk):
			rk.queue_free()
	_rocks.clear()
	for bc in _crater_beacons:
		if is_instance_valid(bc):
			bc.queue_free()
	_crater_beacons.clear()
	for fl in _flora_nodes:
		if is_instance_valid(fl["node"]):
			fl["node"].queue_free()
	_flora_nodes.clear()
	for al in _algae_nodes:
		if is_instance_valid(al["node"]):
			al["node"].queue_free()
	_algae_nodes.clear()
	_spawn_ores()
	_spawn_rocks()
	_spawn_flora_and_algae()
	_props_snapped = false

## 给定单位方向，返回星球地表半径（北极出生区略平坦方便初期建基地）
## 给定单位方向，返回星球地表半径（大陆高原 + 陡峭山脊 + 陨石环形山 + 着陆盆地）
func get_surface_radius(dir: Vector3) -> float:
	var n_dir: Vector3 = dir.normalized()
	# 1. 大尺度大陆起伏与海盆
	var continent: float = _noise.get_noise_3d(n_dir.x, n_dir.y, n_dir.z) * 26.0
	# 2. 锐利山脉脊线（Ridged Noise）
	var rn: float = 1.0 - absf(_ridge_noise.get_noise_3d(n_dir.x, n_dir.y, n_dir.z))
	var mountains: float = pow(clampf(rn, 0.0, 1.0), 3.0) * 34.0 * smoothstep(-4.0, 14.0, continent)
	var h: float = continent + mountains

	# 3. 陨石撞击环形山（中心下凹 + 环形隆起坑缘）
	for c in _craters:
		var ang_dist: float = acos(clampf(n_dir.dot(c["dir"]), -1.0, 1.0))
		var r_ang: float = float(c["rad"])
		if ang_dist < r_ang * 1.45:
			var u: float = ang_dist / r_ang
			if u < 1.0:
				var bowl: float = (u * u - 1.0) * float(c["depth"])
				h += bowl
			else:
				var rim_u: float = (u - 1.0) / 0.45
				var rim: float = sin((1.0 - rim_u) * PI) * float(c["depth"]) * 0.28
				h += rim

	# 4. 赤道着陆区（约 70m 宽阔平缓盆地），往外即见起伏丘陵、山脉、陨石坑与东南景观海湾
	var landing_flat: float = smoothstep(0.994, 0.9992, n_dir.dot(LANDING_DIR))
	h = lerpf(h, 1.5, landing_flat)

	# 5. 东南侧 78m 处雕凿天然景观海湾（铺展海洋后形成澄澈海湾，内有游鱼与水草，岸边接壤森林！）
	var bay_dir: Vector3 = Vector3(cos(-0.85) * 78.0, sin(-0.85) * 78.0, PLANET_RADIUS).normalized()
	var bay_ang: float = acos(clampf(n_dir.dot(bay_dir), -1.0, 1.0))
	if bay_ang < 0.068:
		var bu: float = bay_ang / 0.068
		var bay_carve: float = (1.0 - bu * bu) * 9.5
		h -= bay_carve
	return PLANET_RADIUS + h

## 返回指定球面方向所属的自然生态地貌（海洋 / 湿地海滩 / 茂密森林 / 高山针叶林 / 开阔草原 / 雪峰）
func get_biome_at(dir: Vector3) -> String:
	var n_dir: Vector3 = dir.normalized()
	var elev: float = get_surface_radius(n_dir) - PLANET_RADIUS
	if elev < -1.0:
		return "ocean"
	if elev < 1.1:
		return "wetland"
	if elev >= 20.0:
		return "snow_peak"
	if elev >= 10.5:
		return "alpine_forest"

	# 在着陆盆地北侧与西侧预留两片成片近景密林带，便于玩家落地即见森林地貌
	var grove1: Vector3 = Vector3(-42.0, 48.0, PLANET_RADIUS).normalized()
	var grove2: Vector3 = Vector3(58.0, 36.0, PLANET_RADIUS).normalized()
	if n_dir.dot(grove1) > 0.9945 or n_dir.dot(grove2) > 0.9940:
		return "dense_forest"

	var bn: float = _biome_noise.get_noise_3d(n_dir.x, n_dir.y, n_dir.z) if _biome_noise != null else 0.0
	if bn > 0.06:
		return "dense_forest"
	return "grassland"

## 返回景观海湾中心方向（供海洋鱼群优先在近岸海湾成群游动）
func get_scenic_bay_dir() -> Vector3:
	return Vector3(cos(-0.85) * 78.0, sin(-0.85) * 78.0, PLANET_RADIUS).normalized()

## 查询某个 3D 位置是否位于富矿坑内（用于深层采矿机自动采矿加成）
func get_crater_at(world_pos: Vector3) -> Dictionary:
	var n_dir: Vector3 = world_pos.normalized()
	for c in _craters:
		if not c.get("is_mine", false):
			continue
		var ang_dist: float = acos(clampf(n_dir.dot(c["dir"]), -1.0, 1.0))
		if ang_dist <= float(c["rad"]) * 1.25:
			return c
	return {}

## 返回距离 world_pos 最近的矿坑信息
func get_nearest_mine_crater(world_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_ang: float = 999.0
	var n_dir: Vector3 = world_pos.normalized()
	for c in _craters:
		if not c.get("is_mine", false):
			continue
		var a: float = acos(clampf(n_dir.dot(c["dir"]), -1.0, 1.0))
		if a < best_ang:
			best_ang = a
			best = c
	return best

## 返回当前着陆点所在经度的太阳高度角（>0 为白昼，<0 为黑夜）
func get_sun_elevation_at(world_pos: Vector3) -> float:
	if _sun == null:
		return 1.0
	var sun_dir: Vector3 = _sun.global_transform.basis.z.normalized()
	return world_pos.normalized().dot(sun_dir)

func get_surface_point(dir: Vector3) -> Vector3:
	return get_exact_surface_point(dir)

## 对真实渲染的地形网格发射垂直球心射线，100% 精确贴合三角面（彻底消除中空/埋地/浮空）
func get_exact_surface_point(dir: Vector3) -> Vector3:
	var n_dir: Vector3 = dir.normalized()
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var from: Vector3 = n_dir * (PLANET_RADIUS + 140.0)
			var to: Vector3 = n_dir * (PLANET_RADIUS - 120.0)
			var query := PhysicsRayQueryParameters3D.create(from, to)
			query.collision_mask = 2 # 仅检测 TerrainBody 所在第 2 层
			var hit: Dictionary = space.intersect_ray(query)
			if not hit.is_empty():
				return hit["position"]
	return n_dir * get_surface_radius(n_dir)

## 构造 Y 轴对齐球面法线 dir 的正交基底
static func make_surface_basis(up_dir: Vector3, ref_forward: Vector3 = Vector3.FORWARD) -> Basis:
	var y_axis: Vector3 = up_dir.normalized()
	var f: Vector3 = ref_forward - y_axis * ref_forward.dot(y_axis)
	if f.length_squared() < 0.0001:
		f = Vector3.RIGHT - y_axis * Vector3.RIGHT.dot(y_axis)
	var z_axis: Vector3 = -f.normalized()
	var x_axis: Vector3 = y_axis.cross(z_axis).normalized()
	z_axis = x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)

func is_buildable(world_pos: Vector3) -> bool:
	var dir: Vector3 = world_pos.normalized()
	var r: float = get_surface_radius(dir)
	# 不在水下过深处即可建造
	return r >= PLANET_RADIUS - 0.55

func set_drone_count(count: int) -> void:
	count = clampi(count, 0, 8)
	while _drones.size() < count:
		var d: Node3D = BuildingFactory.create_drone()
		_drone_root.add_child(d)
		_drones.append(d)
	while _drones.size() > count:
		var last: Node3D = _drones.pop_back()
		last.queue_free()

func find_nearest_ore(pos: Vector3, max_dist: float = 6.5) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	for o in _ores:
		if not o["alive"]:
			continue
		var d: float = pos.distance_to(o["pos"])
		if d < best_d:
			best_d = d
			best = o
	return best

func find_ore_by_collider(col: Object) -> Dictionary:
	for o in _ores:
		if o["alive"] and is_instance_valid(o["node"]):
			var o_node: Node3D = o["node"]
			var body: Node = o_node.get_node_or_null("OreBody")
			if body == col:
				return o
	return {}

func harvest_ore(ore: Dictionary) -> Dictionary:
	ore["hp"] -= 1
	var node: Node3D = ore["node"]
	if ore["hp"] <= 0:
		ore["alive"] = false
		ore["respawn"] = 24.0
		node.visible = false
	else:
		var s: float = 0.55 + 0.45 * (float(ore["hp"]) / float(ore["max_hp"]))
		node.scale = Vector3(s, s, s)
	var is_spec: bool = bool(ore.get("is_specialty", false))
	return {
		"is_crystal": ore["is_crystal"],
		"is_specialty": is_spec,
		"minerals": 2.0 if is_spec else (6.0 if not ore["is_crystal"] else 3.0),
		"energy": 4.0 if is_spec else (8.0 if ore["is_crystal"] else 0.0),
		"specialty": 2.0 if is_spec else 0.0,
		"depleted": not ore["alive"]
	}

func update_terra_visuals(delta: float, atmo: float, water: float, green: float, bio_scale: float = 1.0) -> void:
	_time += delta

	# 0. 星球自转（23.5° 倾角天体穹顶与太阳光实时旋转，产生真实昼夜交替与移动阴影）
	planet_spin_angle = wrapf(planet_spin_angle + planet_spin_speed * delta, 0.0, TAU)
	if _celestial_rig != null:
		_celestial_rig.rotation = Vector3(deg_to_rad(23.5), planet_spin_angle, 0.0)
	if _dyson_root != null:
		_dyson_root.rotation.y += delta * 0.35
		_dyson_root.rotation.x += delta * 0.14

	# 1. 球体地表颜色从火星红岩平滑过渡为生机宜居色调（叠加顶点地质色）
	var barren := Color("#d89a82")
	var mid_soil := Color("#b8b296")
	var lush_tint := Color("#8bc49c")
	_terrain_mat.albedo_color = barren.lerp(mid_soil, clampf(atmo * 1.1, 0.0, 1.0)).lerp(lush_tint, green)

	# 2. 3D 球形液态海洋随 water 膨胀浮现
	current_water_level = water
	_water_mesh.visible = water > 0.03
	var sea_r: float = lerpf(PLANET_RADIUS - 12.0, PLANET_RADIUS - 0.8, water)
	current_sea_radius = sea_r
	var s_ratio: float = sea_r / PLANET_RADIUS
	_water_mesh.scale = Vector3(s_ratio, s_ratio, s_ratio)

	# 2b. 真实 3D 陆地植被（橡树、松树、草丛、灌木）随绿化显形并随高氧巨型化成长！
	var show_flora: bool = green > 0.45
	var flora_growth: float = clampf(0.85 + (bio_scale - 0.85) * 0.55, 0.85, 1.85)
	for fl in _flora_nodes:
		var fn: Node3D = fl["node"]
		if not is_instance_valid(fn):
			continue
		fn.visible = show_flora
		if show_flora:
			var target_s: float = float(fl["base_scale"]) * flora_growth
			fn.scale = fn.scale.lerp(Vector3(target_s, target_s, target_s), min(1.0, delta * 2.5))

	# 2c. 真实 3D 水草与海底藻类随海洋浮现并轻柔摇曳
	var show_algae: bool = water > 0.25
	for al in _algae_nodes:
		var an: Node3D = al["node"]
		if not is_instance_valid(an):
			continue
		an.visible = show_algae
		if show_algae:
			var kelp: Node3D = al.get("kelp")
			if kelp != null and is_instance_valid(kelp):
				var ph: float = float(al["phase"])
				kelp.rotation.z = sin(_time * 1.5 + ph) * 0.14
				kelp.rotation.x = cos(_time * 1.2 + ph * 0.7) * 0.10

	# 3. 3D 球形外层发光大气罩 + 光照颜色随所选大气结构实时演变！
	var a_col: Color = active_atmo_cfg["color"]
	var vis_strength: float = max(0.18, atmo) # 更换大气结构后立即可见光晕效果
	_atmo_mesh.visible = atmo > 0.04 or active_atmo_cfg["id"] != "nitrogen_oxygen"
	_atmo_mat.albedo_color = Color(a_col.r, a_col.g, a_col.b, clampf(vis_strength * 0.24, 0.0, 0.28))
	_atmo_mat.emission = a_col
	_atmo_mat.emission_energy_multiplier = 0.75 + vis_strength * 1.5
	if _env != null:
		_env.ambient_light_color = _env.ambient_light_color.lerp(active_atmo_cfg["ambient"], min(1.0, delta * 2.5))
	if _sun != null:
		_sun.light_color = _sun.light_color.lerp(active_atmo_cfg["sun_tint"], min(1.0, delta * 2.5))
	if _fill_light != null:
		_fill_light.light_color = _fill_light.light_color.lerp(a_col, min(1.0, delta * 2.5))

	# 4. 矿石自动再生 & 特产矿脉悬浮晶核动画
	for o in _ores:
		if not o["alive"]:
			o["respawn"] -= delta
			if o["respawn"] <= 0.0:
				o["alive"] = true
				o["hp"] = o["max_hp"]
				o["node"].visible = true
				o["node"].scale = Vector3.ONE
		elif bool(o.get("is_specialty", false)) and is_instance_valid(o["node"]):
			var o_node: Node3D = o["node"]
			var core: Node3D = o_node.get_node_or_null("SpecCore") as Node3D
			if core != null:
				core.rotation.y += delta * 1.8
				core.position.y = 1.75 + sin(_time * 2.8) * 0.16

	# 6. 远处巨行星缓慢自转
	if _giant_planet != null:
		_giant_planet.rotation.y += delta * 0.03

	# 5. 轨道无人机绕赤道着陆基地上空巡航
	for i in range(_drones.size()):
		var d: Node3D = _drones[i]
		var ang: float = _time * (0.45 + float(i % 2) * 0.2) + float(i) * (TAU / max(1, _drones.size()))
		var r_off: float = 14.0 + float(i % 3) * 8.0
		var dir: Vector3 = Vector3(cos(ang) * r_off, sin(ang) * r_off, PLANET_RADIUS).normalized()
		var surf_r: float = get_surface_radius(dir)
		d.position = dir * (surf_r + 9.0 + sin(_time * 2.0 + float(i)) * 1.2)
		d.basis = make_surface_basis(dir, Vector3(-sin(ang), cos(ang), 0))

func _build_space_environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color("#030612")
	_sky_mat.sky_horizon_color = Color("#081124")
	_sky_mat.ground_bottom_color = Color("#030612")
	_sky_mat.ground_horizon_color = Color("#081124")
	sky.sky_material = _sky_mat

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#4a6b94")
	_env.ambient_light_energy = 0.64
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.65
	_env.glow_bloom = 0.28
	we.environment = _env
	add_child(we)

	# 23.5° 自转轴天体旋转框架（挂载太阳光、星空、远处星环巨行星）
	_celestial_rig = Node3D.new()
	_celestial_rig.rotation_degrees = Vector3(23.5, 0.0, 0.0)
	add_child(_celestial_rig)

	# 主恒星方向光（初始斜照赤道着陆区呈明朗白昼，带干净锐利阴影）
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-28, 22, 0)
	_sun.light_energy = 1.75
	_sun.light_color = Color("#fff5e4")
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 180.0
	_sun.shadow_bias = 0.06
	_sun.shadow_normal_bias = 1.4
	_celestial_rig.add_child(_sun)

	# 恒星可见太阳球（挂在太阳光照反方向远空，抬头可见日出日落！）
	var sun_orb := MeshInstance3D.new()
	var s_sph := SphereMesh.new()
	s_sph.radius = 95.0
	s_sph.height = 190.0
	sun_orb.mesh = s_sph
	var s_mat := StandardMaterial3D.new()
	s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.albedo_color = Color("#fff7d6")
	s_mat.emission_enabled = true
	s_mat.emission = Color("#fde047")
	s_mat.emission_energy_multiplier = 3.5
	sun_orb.material_override = s_mat
	sun_orb.position = _sun.basis.z * 3400.0
	_celestial_rig.add_child(sun_orb)

	# 恒星周围 3 层写实 3D 钛金戴森球桁架环（随玩家发射戴森光帆逐层点亮！）
	_dyson_root = Node3D.new()
	_dyson_root.position = sun_orb.position
	_celestial_rig.add_child(_dyson_root)
	var dyson_mat := StandardMaterial3D.new()
	dyson_mat.albedo_color = Color("#334155")
	dyson_mat.metallic = 0.92
	dyson_mat.roughness = 0.28
	dyson_mat.emission_enabled = true
	dyson_mat.emission = Color("#d97706")
	dyson_mat.emission_energy_multiplier = 0.75
	var ring_configs := [
		[142.0, 154.0, Vector3(18, 0, 12)],
		[176.0, 186.0, Vector3(-48, 35, -20)],
		[210.0, 222.0, Vector3(68, -42, 30)]
	]
	_dyson_rings.clear()
	for rc in ring_configs:
		var rm := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(rc[0])
		tm.outer_radius = float(rc[1])
		rm.mesh = tm
		rm.material_override = dyson_mat
		rm.rotation_degrees = rc[2]
		rm.visible = false
		_dyson_root.add_child(rm)
		_dyson_rings.append(rm)

	_fill_light = DirectionalLight3D.new()
	_fill_light.rotation_degrees = Vector3(45, -140, 0)
	_fill_light.light_energy = 0.28
	_fill_light.light_color = Color("#38bdf8")
	_celestial_rig.add_child(_fill_light)

	# 3D 环绕宇宙繁星（随星球自转在夜空缓缓流转）
	_stars_root = Node3D.new()
	_celestial_rig.add_child(_stars_root)
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.65
	star_mesh.height = 1.3
	star_mesh.radial_segments = 6
	star_mesh.rings = 4
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color("#e0f2fe")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9999
	for i in range(360):
		var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var s := MeshInstance3D.new()
		s.mesh = star_mesh
		s.material_override = star_mat
		s.position = dir * rng.randf_range(3100.0, 4600.0)
		var sc: float = rng.randf_range(4.0, 12.0)
		s.scale = Vector3(sc, sc, sc)
		_stars_root.add_child(s)

	# 远方天际带光环的巨行星（挂在天体框架上随星球自转升起落下）
	_giant_planet = Node3D.new()
	_giant_planet.position = Vector3(-1900, 1350, -2400)
	_giant_planet.scale = Vector3(8.0, 8.0, 8.0)
	_celestial_rig.add_child(_giant_planet)
	var p_mesh := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 26.0
	sph.height = 52.0
	p_mesh.mesh = sph
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color("#2e4f7d")
	p_mat.emission_enabled = true
	p_mat.emission = Color("#1e3a5f")
	p_mat.emission_energy_multiplier = 0.45
	p_mesh.material_override = p_mat
	_giant_planet.add_child(p_mesh)

	var ring := MeshInstance3D.new()
	var t_mesh := TorusMesh.new()
	t_mesh.inner_radius = 33.0
	t_mesh.outer_radius = 49.0
	ring.mesh = t_mesh
	ring.scale = Vector3(1.0, 0.06, 1.0)
	ring.rotation_degrees = Vector3(24, 0, -18)
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.65, 0.85, 1.0, 0.52)
	r_mat.emission_enabled = true
	r_mat.emission = Color("#7dd3fc")
	r_mat.emission_energy_multiplier = 0.45
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = r_mat
	_giant_planet.add_child(ring)

func _build_planet_sphere() -> void:
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 192
	sph.rings = 112

	var arr_src := ArrayMesh.new()
	arr_src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sph.get_mesh_arrays())

	var mdt := MeshDataTool.new()
	mdt.create_from_surface(arr_src, 0)
	for i in range(mdt.get_vertex_count()):
		var dir: Vector3 = mdt.get_vertex(i).normalized()
		var r: float = get_surface_radius(dir)
		mdt.set_vertex(i, dir * r)

		# 按海拔与自然地貌赋予地质+生态顶点色：深海玄武岩 / 滨海湿沙 / 森林深苔 / 草原暖壤 / 高山针叶岩 / 峰顶霜雪
		var elev: float = r - PLANET_RADIUS
		var biome: String = get_biome_at(dir)
		var vcol: Color
		if elev < -3.5:
			vcol = Color("#2e3038") # 深海盆玄武岩
		elif biome == "ocean" or biome == "wetland":
			vcol = Color("#9b8668") # 浅海与海岸沙洲
		elif biome == "dense_forest":
			vcol = Color("#4d6e4a") # 森林腐殖深绿苔土
		elif biome == "grassland":
			vcol = Color("#8f8a5e") # 开阔草原暖黄绿壤
		elif biome == "alpine_forest":
			vcol = Color("#58685c") # 高山针叶冷绿岩坡
		else:
			vcol = Color("#6b5e58").lerp(Color("#dce6f2"), clampf((elev - 19.0) / 14.0, 0.0, 1.0))
		mdt.set_vertex_color(i, vcol)

	var final_mesh := ArrayMesh.new()
	mdt.commit_to_surface(final_mesh)

	var st := SurfaceTool.new()
	st.create_from(final_mesh, 0)
	st.generate_normals()
	var smooth_mesh := st.commit()

	_planet_mesh = MeshInstance3D.new()
	_planet_mesh.mesh = smooth_mesh
	_terrain_mat = StandardMaterial3D.new()
	_terrain_mat.vertex_color_use_as_albedo = true
	_terrain_mat.albedo_color = Color("#d89a82")
	_terrain_mat.albedo_texture = TextureFactory.get_terrain_albedo_texture()
	_terrain_mat.normal_enabled = true
	_terrain_mat.normal_texture = TextureFactory.get_terrain_normal_texture()
	_terrain_mat.normal_scale = 0.65
	_terrain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# 世界空间三平面投影 + 0.28 高密清晰平铺：近看每一粒砂岩锐利清晰
	_terrain_mat.uv1_triplanar = true
	_terrain_mat.uv1_world_triplanar = true
	_terrain_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
	_terrain_mat.roughness = 0.88
	_planet_mesh.material_override = _terrain_mat
	add_child(_planet_mesh)

	var sb := StaticBody3D.new()
	sb.name = "TerrainBody"
	sb.collision_layer = 3 # 第 1 层供鼠标拾取，第 2 层专供精确贴地射线
	var cs := CollisionShape3D.new()
	cs.shape = smooth_mesh.create_trimesh_shape()
	sb.add_child(cs)
	_planet_mesh.add_child(sb)

func _build_ocean_and_atmosphere() -> void:
	# 3D 球形海洋
	_water_mesh = MeshInstance3D.new()
	var w_sph := SphereMesh.new()
	w_sph.radius = PLANET_RADIUS
	w_sph.height = PLANET_RADIUS * 2.0
	w_sph.radial_segments = 64
	w_sph.rings = 32
	_water_mesh.mesh = w_sph
	var w_mat := StandardMaterial3D.new()
	w_mat.albedo_color = Color(0.06, 0.45, 0.72, 0.84)
	w_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w_mat.roughness = 0.12
	w_mat.metallic = 0.22
	w_mat.emission_enabled = true
	w_mat.emission = Color("#0ea5e9")
	w_mat.emission_energy_multiplier = 0.18
	_water_mesh.material_override = w_mat
	_water_mesh.visible = false
	add_child(_water_mesh)

	# 3D 球形发光大气层外罩
	_atmo_mesh = MeshInstance3D.new()
	var a_sph := SphereMesh.new()
	a_sph.radius = PLANET_RADIUS + 48.0
	a_sph.height = (PLANET_RADIUS + 48.0) * 2.0
	a_sph.radial_segments = 48
	a_sph.rings = 24
	_atmo_mesh.mesh = a_sph
	_atmo_mat = StandardMaterial3D.new()
	_atmo_mat.albedo_color = Color(0.22, 0.76, 1.0, 0.0)
	_atmo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_atmo_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_atmo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_atmo_mat.emission_enabled = true
	_atmo_mat.emission = Color("#38bdf8")
	_atmo_mesh.material_override = _atmo_mat
	_atmo_mesh.visible = false
	add_child(_atmo_mesh)

func _random_sphere_dir(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()

func _spawn_ores() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_int + 111
	var ore_idx: int = 0

	# 所有矿脉集中生成在 8 座富矿陨石坑的坑底与内壁，并立起柔和的探测光柱信标
	for c in _craters:
		if not c.get("is_mine", false):
			continue
		var c_dir: Vector3 = c["dir"]
		var c_rad_m: float = float(c["rad"]) * PLANET_RADIUS
		var is_spec: bool = bool(c.get("is_specialty", false))
		var is_cry: bool = bool(c["is_crystal"])
		var basis_c: Basis = make_surface_basis(c_dir, Vector3.UP)

		# 坑中央淡色探测光柱（特产矿坑光柱更高更璀璨！）
		var beacon := Node3D.new()
		var b_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12 if is_spec else 0.08
		cyl.bottom_radius = 0.58 if is_spec else 0.42
		cyl.height = 56.0 if is_spec else 38.0
		cyl.radial_segments = 10
		b_mesh.mesh = cyl
		b_mesh.position = Vector3(0, cyl.height * 0.5, 0)
		var b_mat := StandardMaterial3D.new()
		var b_col: Color
		if is_spec:
			var sc: Color = specialty_cfg["color"]
			b_col = Color(sc.r, sc.g, sc.b, 0.34)
		elif is_cry:
			b_col = Color(0.22, 0.78, 1.0, 0.22)
		else:
			b_col = Color(0.98, 0.72, 0.18, 0.22)
		b_mat.albedo_color = b_col
		b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b_mat.emission_enabled = true
		b_mat.emission = b_col
		b_mat.emission_energy_multiplier = 2.4 if is_spec else 1.6
		b_mesh.material_override = b_mat
		beacon.add_child(b_mesh)
		beacon.position = c_dir * get_surface_radius(c_dir)
		beacon.basis = basis_c
		add_child(beacon)
		_crater_beacons.append(beacon)

		# 每个矿坑内部密集生成矿脉（特产坑生成 8 处璀璨特产晶脉）
		var count: int = 8 if is_spec else (12 if c_rad_m > 18.0 else 9)
		for k in range(count):
			var ang: float = (float(k) / float(count)) * TAU + rng.randf_range(-0.22, 0.22)
			var dist_in: float = rng.randf_range(2.8, c_rad_m * 0.76)
			var tangent_off: Vector3 = (basis_c.x * cos(ang) + basis_c.z * sin(ang)) * dist_in
			var o_dir: Vector3 = (c_dir * PLANET_RADIUS + tangent_off).normalized()
			var node: Node3D
			if is_spec:
				node = MineralFactory.create_specialty_deposit(specialty_cfg["color"], specialty_cfg["bright"], ore_idx)
			else:
				node = MineralFactory.create_ore_deposit(is_cry, ore_idx)
			ore_idx += 1
			var pos: Vector3 = o_dir * (get_surface_radius(o_dir) - 0.10)
			node.position = pos
			node.basis = make_surface_basis(o_dir, Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5))
			add_child(node)
			_ores.append({
				"node": node,
				"pos": pos,
				"is_crystal": is_cry,
				"is_specialty": is_spec,
				"hp": 6 if is_spec else 5,
				"max_hp": 6 if is_spec else 5,
				"alive": true,
				"respawn": 0.0
			})

func _spawn_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_int + 222
	# 赤道基地周围 22m~220m 散布 95 块自然巨岩
	for i in range(180):
		var dir: Vector3
		if i < 95:
			var ang: float = rng.randf_range(0.0, TAU)
			var dist_m: float = rng.randf_range(22.0, 220.0)
			dir = Vector3(cos(ang) * dist_m, sin(ang) * dist_m, PLANET_RADIUS).normalized()
		else:
			dir = _random_sphere_dir(rng)
			if dir.dot(LANDING_DIR) > 0.99:
				continue
		var r: float = get_surface_radius(dir)
		if r < PLANET_RADIUS - 1.0:
			continue
		var rock: Node3D = MineralFactory.create_natural_rock(i)
		rock.position = dir * (r - 0.12)
		rock.basis = make_surface_basis(dir, Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5))
		var sc: float = rng.randf_range(0.9, 2.8)
		rock.scale = Vector3(sc, sc, sc)
		add_child(rock)
		_rocks.append(rock)

## 按生态地貌生成真实 3D 植物群落（森林/高山针叶林/开阔草原/滨海湿地/海底水草藻类），并赋予多层次高矮体型！
func _spawn_flora_and_algae() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_int + 333

	# 辅助：在指定球面方向放置一株真实 3D 植物
	var place_plant := func(dir: Vector3, model_key: String, target_h: float) -> void:
		var r: float = get_surface_radius(dir)
		if r < PLANET_RADIUS - 0.15:
			return
		var plant: Node3D = GlbLoader.load_normalized(model_key, target_h, 0.0)
		if plant == null:
			return
		plant.position = dir * (r - 0.08)
		plant.basis = make_surface_basis(dir, Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5))
		plant.visible = false
		add_child(plant)
		_flora_nodes.append({
			"node": plant,
			"base_scale": 1.0
		})

	# 1. 近景两片成片【茂密阔叶森林地貌】（距基地仅 26m~105m，含参天巨木/中层乔木/幼树/林下灌木与草丛）
	var near_forest_centers: Array[Vector3] = [
		Vector3(-42.0, 48.0, PLANET_RADIUS).normalized(),
		Vector3(58.0, 36.0, PLANET_RADIUS).normalized()
	]
	for fc in near_forest_centers:
		var fb: Basis = make_surface_basis(fc, Vector3.UP)
		for k in range(32):
			var ang: float = rng.randf_range(0.0, TAU)
			var rad_m: float = sqrt(rng.randf()) * 36.0
			var d: Vector3 = (fc * PLANET_RADIUS + (fb.x * cos(ang) + fb.z * sin(ang)) * rad_m).normalized()
			if d.dot(LANDING_DIR) > 0.9991:
				continue # 避开着陆点与别墅正中
			var roll: float = rng.randf()
			if roll < 0.18:
				# 参天古树巨木 (12.5m ~ 19.0m)
				place_plant.call(d, "tree_oak" if rng.randf() < 0.7 else "tree_pine", rng.randf_range(12.5, 19.0))
			elif roll < 0.52:
				# 中层成熟乔木 (5.8m ~ 10.5m)
				place_plant.call(d, "tree_oak" if rng.randf() < 0.65 else "tree_pine", rng.randf_range(5.8, 10.5))
			elif roll < 0.68:
				# 幼树/小树 (2.6m ~ 4.6m)
				place_plant.call(d, "tree_oak" if rng.randf() < 0.5 else "tree_pine", rng.randf_range(2.6, 4.6))
			elif roll < 0.84:
				# 林下灌木 (1.1m ~ 2.6m)
				place_plant.call(d, "bush", rng.randf_range(1.1, 2.6))
			else:
				# 林地低矮草丛 (0.55m ~ 1.45m)
				place_plant.call(d, "grass", rng.randf_range(0.55, 1.45))

	# 2. 基地周边的【草原、湿地岸边与高山针叶林】（22m~165m，按地貌自动分配高低植物）
	for i in range(95):
		var ang: float = rng.randf_range(0.0, TAU)
		var dist_m: float = rng.randf_range(22.0, 165.0)
		var dir: Vector3 = Vector3(cos(ang) * dist_m, sin(ang) * dist_m, PLANET_RADIUS).normalized()
		var biome: String = get_biome_at(dir)
		if biome == "ocean" or biome == "snow_peak":
			continue
		var roll: float = rng.randf()
		if biome == "dense_forest":
			if roll < 0.25:
				place_plant.call(dir, "tree_oak", rng.randf_range(10.5, 17.5))
			elif roll < 0.60:
				place_plant.call(dir, "tree_oak" if rng.randf() < 0.7 else "tree_pine", rng.randf_range(4.5, 9.0))
			else:
				place_plant.call(dir, "bush" if rng.randf() < 0.5 else "grass", rng.randf_range(0.7, 2.2))
		elif biome == "alpine_forest":
			if roll < 0.72:
				place_plant.call(dir, "tree_pine", rng.randf_range(4.2, 14.5))
			else:
				place_plant.call(dir, "bush", rng.randf_range(0.9, 2.0))
		elif biome == "wetland":
			# 海岸/海湾湿地：高芦苇草与滨水灌木
			if roll < 0.68:
				place_plant.call(dir, "grass", rng.randf_range(1.1, 2.3))
			else:
				place_plant.call(dir, "bush", rng.randf_range(1.2, 2.4))
		else:
			# 开阔草原：高低起伏草丛为主 + 散落灌木 + 偶见孤立大树
			if roll < 0.62:
				place_plant.call(dir, "grass", rng.randf_range(0.5, 1.75))
			elif roll < 0.86:
				place_plant.call(dir, "bush", rng.randf_range(1.0, 2.4))
			else:
				place_plant.call(dir, "tree_oak", rng.randf_range(5.5, 10.5))

	# 3. 全球大陆的【森林集群 + 高山针叶林 + 草原地貌】（分布于整颗 520m 星球各地！）
	var global_forest_seeds: int = 0
	for attempt in range(120):
		if global_forest_seeds >= 10:
			break
		var c_dir: Vector3 = _random_sphere_dir(rng)
		if c_dir.dot(LANDING_DIR) > 0.94:
			continue
		var cb: String = get_biome_at(c_dir)
		if cb != "dense_forest" and cb != "alpine_forest":
			continue
		global_forest_seeds += 1
		var fb: Basis = make_surface_basis(c_dir, Vector3.UP)
		var is_alpine: bool = (cb == "alpine_forest")
		for k in range(10):
			var a: float = rng.randf_range(0.0, TAU)
			var rm: float = sqrt(rng.randf()) * 42.0
			var td: Vector3 = (c_dir * PLANET_RADIUS + (fb.x * cos(a) + fb.z * sin(a)) * rm).normalized()
			var key: String = "tree_pine" if is_alpine else ("tree_oak" if rng.randf() < 0.72 else "tree_pine")
			var h: float = rng.randf_range(4.5, 18.5)
			place_plant.call(td, key, h)

	# 4. 海底水草与发光藻类群落（严格在水下海盆生成，优先丰富东南景观海湾 + 全球海域，含低/中/高海藻！）
	var kelp_mat := StandardMaterial3D.new()
	kelp_mat.albedo_color = Color("#0f766e")
	kelp_mat.roughness = 0.55
	kelp_mat.emission_enabled = true
	kelp_mat.emission = Color("#14b8a6")
	kelp_mat.emission_energy_multiplier = 0.35

	var algae_mat := StandardMaterial3D.new()
	algae_mat.albedo_color = Color(0.08, 0.58, 0.42, 0.88)
	algae_mat.roughness = 0.45
	algae_mat.emission_enabled = true
	algae_mat.emission = Color("#10b981")
	algae_mat.emission_energy_multiplier = 0.25

	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.28, 3.0, 0.06)

	var bay_dir: Vector3 = get_scenic_bay_dir()
	var bay_b: Basis = make_surface_basis(bay_dir, Vector3.UP)
	var algae_placed: int = 0
	for attempt in range(460):
		if algae_placed >= 70:
			break
		var dir: Vector3
		if attempt < 40:
			# 先在东南景观海湾内生成一片繁茂的水下水草与藻类群
			var a: float = rng.randf_range(0.0, TAU)
			var rm: float = sqrt(rng.randf()) * 24.0
			dir = (bay_dir * PLANET_RADIUS + (bay_b.x * cos(a) + bay_b.z * sin(a)) * rm).normalized()
		elif attempt < 200:
			var ang: float = rng.randf_range(0.0, TAU)
			var dm: float = rng.randf_range(95.0, 340.0)
			dir = Vector3(cos(ang) * dm, sin(ang) * dm, PLANET_RADIUS).normalized()
		else:
			dir = _random_sphere_dir(rng)
		var r: float = get_surface_radius(dir)
		if r >= PLANET_RADIUS - 1.5:
			continue # 严格位于水下海盆

		var root := Node3D.new()
		root.position = dir * (r - 0.06)
		root.basis = make_surface_basis(dir, Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5))
		root.visible = false

		# 海底藻团（高低不一：0.9m~2.8m）
		var bush_algae: Node3D = GlbLoader.load_normalized("bush", rng.randf_range(0.9, 2.8), 0.0)
		if bush_algae != null:
			_tint_meshes_recursive(bush_algae, algae_mat)
			root.add_child(bush_algae)

		# 摇曳水草长叶片束（根据水深自适应高度，绝不露出水面！）
		var water_depth: float = max(1.0, (PLANET_RADIUS - 0.9) - r)
		var kelp_pivot := Node3D.new()
		var blade_count: int = rng.randi_range(3, 6)
		for b in range(blade_count):
			var bl := MeshInstance3D.new()
			bl.mesh = blade_mesh
			bl.material_override = kelp_mat
			var max_blade_h: float = clampf((water_depth - 0.5) / 3.0, 0.35, 2.4)
			var bh: float = rng.randf_range(0.35, max_blade_h)
			bl.scale = Vector3(1.0, bh, 1.0)
			bl.position = Vector3(rng.randf_range(-0.65, 0.65), 1.5 * bh, rng.randf_range(-0.65, 0.65))
			bl.rotation_degrees = Vector3(rng.randf_range(-10, 10), rng.randf_range(0, 180), rng.randf_range(-10, 10))
			kelp_pivot.add_child(bl)
		root.add_child(kelp_pivot)

		add_child(root)
		_algae_nodes.append({
			"node": root,
			"kelp": kelp_pivot,
			"phase": rng.randf_range(0.0, TAU)
		})
		algae_placed += 1

func _tint_meshes_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_tint_meshes_recursive(c, mat)
