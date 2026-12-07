extends RefCounted

const GameData = preload("res://scripts/game_data.gd")
const TextureFactory = preload("res://scripts/texture_factory.gd")
const GlbLoader = preload("res://scripts/glb_loader.gd")

static func _mat(col: Color, metallic: float = 0.25, roughness: float = 0.45, emission_energy: float = 0.0, alpha: float = 1.0, tex: Texture2D = null) -> StandardMaterial3D:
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

static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = segs
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, segs: int = 24, rings: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = segs
	mesh.rings = rings
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _add_torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

## 通用重工业科幻八角地基（含 4 组液压地脚、警示条纹边、配电盒）
static func _build_industrial_foundation(root: Node3D, primary: Material, glow: Material) -> void:
	var plate_tex := TextureFactory.get_tech_panel_texture(Color("#2d3a4b"))
	var hazard_tex := TextureFactory.get_hazard_stripe_texture()
	var base_mat := _mat(Color("#ffffff"), 0.55, 0.45, 0.0, 1.0, plate_tex)
	var dark_mat := _mat(Color("#151e2b"), 0.65, 0.4)
	var hazard_mat := _mat(Color("#ffffff"), 0.2, 0.5, 0.0, 1.0, hazard_tex)

	# 主体八角基座 + 上层装配台
	_add_cyl(root, 1.62, 1.85, 0.28, Vector3(0, 0.14, 0), base_mat, 8)
	_add_cyl(root, 1.38, 1.48, 0.14, Vector3(0, 0.35, 0), dark_mat, 8)
	# 四个角落重型液压支撑脚 + 警示挡板
	for i in range(4):
		var ang: float = float(i) * (PI * 0.5) + PI * 0.25
		var dir := Vector3(cos(ang), 0, sin(ang))
		var foot_pos := dir * 1.68 + Vector3(0, 0.12, 0)
		_add_box(root, Vector3(0.46, 0.24, 0.46), foot_pos, dark_mat, Vector3(0, -rad_to_deg(ang), 0))
		_add_cyl(root, 0.09, 0.11, 0.42, dir * 1.45 + Vector3(0, 0.28, 0), primary, 8, Vector3(0, 0, 0))
		# 角落微光状态灯
		_add_sphere(root, 0.07, dir * 1.68 + Vector3(0, 0.27, 0), glow, 8, 6)

	# 侧面警示条纹配电模块
	_add_box(root, Vector3(0.72, 0.34, 0.32), Vector3(0, 0.24, 1.56), dark_mat)
	_add_box(root, Vector3(0.66, 0.10, 0.34), Vector3(0, 0.12, 1.56), hazard_mat)

static func create_building(bid: String, level: int = 1) -> Node3D:
	var root := Node3D.new()
	root.name = "Building_" + bid
	var cfg: Dictionary = GameData.BUILDINGS[bid]
	var col: Color = cfg["color"]
	var accent: Color = cfg["accent"]

	var tech_tex := TextureFactory.get_tech_panel_texture(Color("#475569"))
	var steel := _mat(Color("#ffffff"), 0.72, 0.32, 0.0, 1.0, tech_tex)
	var dark_steel := _mat(Color("#1e293b"), 0.68, 0.38)
	var chrome := _mat(Color("#cbd5e1"), 0.9, 0.18)
	var primary := _mat(col, 0.45, 0.3, 0.45)
	var glow := _mat(accent, 0.1, 0.15, 2.4)

	_build_industrial_foundation(root, primary, glow)

	# 如果 assets/models/<bid>.glb 存在，自动优先加载外部高模
	if GlbLoader.has_model(bid):
		var ext: Node3D = GlbLoader.load_normalized(bid, 3.2, 0.0)
		if ext != null:
			ext.position.y = 0.35
			root.add_child(ext)
			if level >= 2:
				var g1 := _mat(Color("#fde047"), 0.85, 0.18, 1.8)
				_add_torus(root, 1.66, 1.76, Vector3(0, 0.42, 0), g1)
			if level >= 3:
				var g2 := _mat(Color("#fef08a"), 0.85, 0.14, 2.6)
				_add_torus(root, 1.32, 1.40, Vector3(0, 0.92, 0), g2)
			var ext_body := StaticBody3D.new()
			ext_body.name = "HitBody"
			ext_body.collision_layer = 5
			var ext_shape := CollisionShape3D.new()
			var ext_box := BoxShape3D.new()
			ext_box.size = Vector3(3.3, 3.6, 3.3)
			ext_shape.shape = ext_box
			ext_shape.position = Vector3(0, 1.8, 0)
			ext_body.add_child(ext_shape)
			root.add_child(ext_body)
			return root

	var anim_node := Node3D.new()
	anim_node.name = "AnimPart"
	root.add_child(anim_node)

	match bid:
		"solar":
			# 精密双轴追日太阳能阵列：旋转基座 + 液压主杆 + 4块高反射硅片翼板 + 聚光仪
			_add_cyl(root, 0.48, 0.62, 0.42, Vector3(0, 0.56, 0), steel, 12)
			_add_cyl(root, 0.18, 0.24, 1.45, Vector3(0, 1.35, 0), chrome, 12)
			_add_torus(root, 0.22, 0.30, Vector3(0, 1.05, 0), primary)
			# 底座储能电池组
			for side in [-0.75, 0.75]:
				_add_box(root, Vector3(0.38, 0.42, 0.75), Vector3(side, 0.58, -0.45), dark_steel)
				_add_box(root, Vector3(0.12, 0.28, 0.55), Vector3(side, 0.62, -0.45), glow)

			var solar_tex := TextureFactory.get_solar_panel_texture()
			var panel_mat := _mat(Color("#ffffff"), 0.78, 0.14, 0.35, 1.0, solar_tex)
			anim_node.position = Vector3(0, 2.15, 0)
			# 万向云台横梁
			_add_cyl(anim_node, 0.14, 0.14, 3.6, Vector3.ZERO, chrome, 10, Vector3(0, 0, 90))
			_add_sphere(anim_node, 0.26, Vector3.ZERO, dark_steel, 12, 10)
			_add_sphere(anim_node, 0.13, Vector3(0, 0.22, 0), glow, 10, 8)
			# 左右双翼各 2 块带金属边框的高清光伏板
			for wx in [-1.15, 1.15]:
				for wz in [-0.52, 0.52]:
					var wing_holder := Node3D.new()
					wing_holder.position = Vector3(wx, 0.08, wz)
					wing_holder.rotation_degrees = Vector3(26, 0, 0)
					anim_node.add_child(wing_holder)
					_add_box(wing_holder, Vector3(1.52, 0.07, 0.92), Vector3.ZERO, chrome)
					_add_box(wing_holder, Vector3(1.42, 0.09, 0.82), Vector3(0, 0.01, 0), panel_mat)

		"drill":
			# 重型深层激光采矿井架：斜撑钢架 + 顶部电机舱 + 冷却管 + 旋转螺旋钻头 + 激光柱
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					# 倾斜井架主腿
					var rot_x: float = -10.0 * signf(sz)
					var rot_z: float = 10.0 * signf(sx)
					_add_box(root, Vector3(0.20, 2.95, 0.20), Vector3(sx * 0.88, 1.75, sz * 0.88), steel, Vector3(rot_x, 0, rot_z))
			# 中层加固横梁
			_add_box(root, Vector3(2.05, 0.16, 0.16), Vector3(0, 1.85, 0.85), dark_steel)
			_add_box(root, Vector3(2.05, 0.16, 0.16), Vector3(0, 1.85, -0.85), dark_steel)
			_add_box(root, Vector3(0.16, 0.16, 2.05), Vector3(0.85, 1.85, 0), dark_steel)
			_add_box(root, Vector3(0.16, 0.16, 2.05), Vector3(-0.85, 1.85, 0), dark_steel)
			# 顶部重型驱动机舱 + 警示信标
			_add_box(root, Vector3(1.85, 0.52, 1.85), Vector3(0, 3.2, 0), steel)
			_add_cyl(root, 0.52, 0.68, 0.55, Vector3(0, 3.72, 0), primary, 10)
			_add_sphere(root, 0.16, Vector3(0, 4.1, 0), glow, 10, 8)
			# 井口防爆环
			_add_torus(root, 0.62, 0.82, Vector3(0, 0.52, 0), dark_steel)

			# 动态激光螺旋钻头组
			anim_node.position = Vector3(0, 1.65, 0)
			_add_cyl(anim_node, 0.12, 0.12, 2.5, Vector3.ZERO, glow, 10)
			_add_cyl(anim_node, 0.42, 0.08, 1.15, Vector3(0, -0.65, 0), chrome, 6)
			for r_idx in range(3):
				_add_torus(anim_node, 0.34, 0.48, Vector3(0, -0.2 + r_idx * 0.45, 0), primary)

		"oxygen":
			# 三罐联立大气制氧塔：3 透明电解反应舱 + 金属法兰环 + 导管 + 顶部 6 叶涡轮
			var glass := _mat(Color("#22d3ee"), 0.08, 0.08, 0.95, 0.56)
			var core_glow := _mat(Color("#a5f3fc"), 0.0, 0.15, 2.5)
			for i in range(3):
				var ang: float = float(i) * (TAU / 3.0)
				var p := Vector3(cos(ang) * 0.78, 1.55, sin(ang) * 0.78)
				_add_cyl(root, 0.42, 0.42, 2.15, p, glass, 16)
				_add_cyl(root, 0.14, 0.14, 1.85, p, core_glow, 10)
				# 上下金属法兰箍
				_add_torus(root, 0.39, 0.48, p + Vector3(0, 0.85, 0), steel)
				_add_torus(root, 0.39, 0.48, p + Vector3(0, -0.85, 0), steel)
				_add_torus(root, 0.39, 0.46, p, dark_steel)
			# 中央加压主柱与顶部风道
			_add_cyl(root, 0.36, 0.48, 3.0, Vector3(0, 1.85, 0), steel, 12)
			_add_cyl(root, 0.95, 1.12, 0.48, Vector3(0, 3.05, 0), dark_steel, 16)
			_add_torus(root, 0.86, 1.02, Vector3(0, 3.35, 0), primary)

			# 顶部 6 叶倾斜高速涡轮
			anim_node.position = Vector3(0, 3.42, 0)
			_add_cyl(anim_node, 0.22, 0.26, 0.32, Vector3.ZERO, chrome, 12)
			for b in range(6):
				var b_ang: float = float(b) * 60.0
				var blade_root := Node3D.new()
				blade_root.rotation_degrees = Vector3(0, b_ang, 0)
				anim_node.add_child(blade_root)
				_add_box(blade_root, Vector3(0.95, 0.06, 0.24), Vector3(0.55, 0, 0), glow, Vector3(24, 0, 0))

		"thermal":
			# 地热融冰站：重型双层散热塔 + 8 片发光散热鳍片 + 磁约束环 + 脉动熔岩核
			_add_cyl(root, 0.92, 1.38, 1.45, Vector3(0, 1.08, 0), steel, 12)
			_add_cyl(root, 0.65, 0.88, 1.15, Vector3(0, 2.32, 0), dark_steel, 12)
			# 8 片外置散热鳍片（带赤红导热边）
			for f in range(8):
				var ang: float = float(f) * (TAU / 8.0)
				var fin_holder := Node3D.new()
				fin_holder.rotation.y = ang
				root.add_child(fin_holder)
				_add_box(fin_holder, Vector3(0.55, 2.25, 0.12), Vector3(1.08, 1.55, 0), dark_steel, Vector3(0, 0, 12))
				_add_box(fin_holder, Vector3(0.14, 1.95, 0.15), Vector3(1.28, 1.55, 0), primary, Vector3(0, 0, 12))
			# 顶部磁约束笼
			_add_torus(root, 0.72, 0.84, Vector3(0, 2.95, 0), chrome)
			_add_torus(root, 0.58, 0.68, Vector3(0, 3.45, 0), primary)

			anim_node.position = Vector3(0, 3.18, 0)
			_add_sphere(anim_node, 0.56, Vector3.ZERO, glow, 20, 14)
			_add_torus(anim_node, 0.72, 0.80, Vector3.ZERO, glow, Vector3(35, 0, 25))

		"biodome":
			# 测地线玻璃生态穹顶：气闸入口 + 金属经纬穹顶骨架 + 透明球罩 + 阶梯绿洲花园
			var dome_glass := _mat(Color("#a7f3d0"), 0.05, 0.06, 0.25, 0.30)
			var grass_mat := _mat(Color("#15803d"), 0.0, 0.82)
			var water_ring := _mat(Color("#38bdf8"), 0.2, 0.1, 0.8, 0.78)
			# 内部环形水渠与中心草坪台
			_add_cyl(root, 1.48, 1.52, 0.12, Vector3(0, 0.46, 0), water_ring, 20)
			_add_cyl(root, 1.18, 1.24, 0.22, Vector3(0, 0.54, 0), grass_mat, 18)
			# 前方科幻气闸舱门
			_add_box(root, Vector3(0.76, 0.86, 0.78), Vector3(0, 0.78, 1.45), steel)
			_add_box(root, Vector3(0.46, 0.62, 0.08), Vector3(0, 0.76, 1.85), glow)
			# 内部精细生态植物群（随氧气含量动态长大！）
			var flora_group := Node3D.new()
			flora_group.name = "FloraGroup"
			flora_group.position = Vector3(0, 0.60, 0)
			root.add_child(flora_group)
			var trunk_mat := _mat(Color("#78350f"), 0.0, 0.9)
			var leaf_mat := _mat(Color("#22c55e"), 0.0, 0.6, 0.35)
			var leaf_hi := _mat(Color("#4ade80"), 0.0, 0.55, 0.45)
			for tdata in [
				[Vector3(0, 0.02, 0), 1.0],
				[Vector3(-0.55, 0.0, 0.32), 0.72],
				[Vector3(0.52, 0.0, -0.35), 0.78],
				[Vector3(0.25, 0.0, 0.48), 0.62]
			]:
				var tp: Vector3 = tdata[0]
				var ts: float = tdata[1]
				_add_cyl(flora_group, 0.06 * ts, 0.10 * ts, 0.65 * ts, tp + Vector3(0, 0.32 * ts, 0), trunk_mat, 7)
				_add_cyl(flora_group, 0.04 * ts, 0.42 * ts, 0.58 * ts, tp + Vector3(0, 0.78 * ts, 0), leaf_mat, 8)
				_add_cyl(flora_group, 0.03 * ts, 0.30 * ts, 0.46 * ts, tp + Vector3(0, 1.12 * ts, 0), leaf_hi, 8)

			# 透明穹顶球体 + 金属经纬骨架环
			_add_sphere(root, 1.56, Vector3(0, 0.72, 0), dome_glass, 28, 18)
			_add_torus(root, 1.50, 1.58, Vector3(0, 0.72, 0), steel)
			_add_torus(root, 1.52, 1.58, Vector3(0, 0.72, 0), chrome, Vector3(90, 0, 0))
			_add_torus(root, 1.52, 1.58, Vector3(0, 0.72, 0), chrome, Vector3(90, 60, 0))
			_add_torus(root, 1.52, 1.58, Vector3(0, 0.72, 0), chrome, Vector3(90, 120, 0))

			# 顶部生态喷淋光环
			anim_node.position = Vector3(0, 2.38, 0)
			_add_torus(anim_node, 0.36, 0.46, Vector3.ZERO, glow)
			_add_sphere(anim_node, 0.14, Vector3.ZERO, glow, 10, 8)

		"orbital":
			# 量子科研塔：三足弧形发射台 + 螺旋能量柱 + 侧置雷达碟 + 双层反向陀螺仪核心
			_add_cyl(root, 0.34, 0.92, 2.55, Vector3(0, 1.62, 0), dark_steel, 12)
			for leg in range(3):
				var ang: float = float(leg) * (TAU / 3.0)
				var holder := Node3D.new()
				holder.rotation.y = ang
				root.add_child(holder)
				_add_box(holder, Vector3(0.28, 2.1, 0.22), Vector3(0.95, 1.25, 0), steel, Vector3(0, 0, 22))
				_add_box(holder, Vector3(0.10, 1.7, 0.10), Vector3(0.75, 1.35, 0), primary, Vector3(0, 0, 22))
			# 侧置碟形深空雷达天线
			_add_cyl(root, 0.08, 0.08, 0.65, Vector3(0.92, 2.05, 0), chrome, 8, Vector3(0, 0, -45))
			_add_cyl(root, 0.56, 0.12, 0.22, Vector3(1.18, 2.32, 0), chrome, 14, Vector3(0, 0, -45))
			_add_sphere(root, 0.11, Vector3(1.32, 2.46, 0), glow, 8, 6)

			# 顶部悬浮双环陀螺仪 + 发光量子棱晶
			anim_node.position = Vector3(0, 3.65, 0)
			_add_box(anim_node, Vector3(0.62, 0.62, 0.62), Vector3.ZERO, glow, Vector3(45, 45, 0))
			_add_torus(anim_node, 0.85, 0.95, Vector3.ZERO, primary, Vector3(32, 0, 0))
			_add_torus(anim_node, 1.12, 1.20, Vector3.ZERO, glow, Vector3(-42, 35, 0))

		"resort":
			# 星际观光站：双层发光全景落地玻璃观景塔 + 旋转全息观光招牌环
			var resort_glass := _mat(Color("#f472b6"), 0.1, 0.06, 0.85, 0.52)
			_add_cyl(root, 0.55, 0.72, 2.2, Vector3(0, 1.45, 0), steel, 12)
			# 下层大厅
			_add_cyl(root, 1.38, 1.42, 0.95, Vector3(0, 1.05, 0), resort_glass, 18)
			_add_torus(root, 1.36, 1.48, Vector3(0, 1.54, 0), chrome)
			# 上层 360° 全景观光厅
			_add_cyl(root, 1.25, 1.12, 0.92, Vector3(0, 2.55, 0), resort_glass, 18)
			_add_cyl(root, 1.32, 1.28, 0.18, Vector3(0, 3.08, 0), dark_steel, 18)
			_add_torus(root, 1.28, 1.40, Vector3(0, 3.12, 0), glow)
			# 顶部旋转全息霓虹星标
			anim_node.position = Vector3(0, 3.72, 0)
			_add_torus(anim_node, 0.65, 0.76, Vector3.ZERO, glow, Vector3(30, 0, 0))
			_add_sphere(anim_node, 0.24, Vector3.ZERO, glow, 12, 8)

		"tradeport":
			# 星际贸易港：发光停泊平台 + 货运集装箱堆 + 高耸航空指挥塔台 + 旋转雷达
			_add_box(root, Vector3(2.85, 0.20, 2.85), Vector3(0, 0.48, 0), dark_steel)
			_add_torus(root, 1.05, 1.18, Vector3(-0.35, 0.62, 0.25), glow)
			# 侧面航空指挥塔台
			_add_box(root, Vector3(0.75, 2.65, 0.85), Vector3(1.05, 1.75, -0.85), steel)
			_add_box(root, Vector3(0.95, 0.55, 0.95), Vector3(1.05, 3.15, -0.85), _mat(Color("#fef08a"), 0.15, 0.08, 1.6, 0.72))
			# 彩色星际集装箱
			_add_box(root, Vector3(0.55, 0.45, 0.95), Vector3(-1.05, 0.80, -0.82), primary)
			_add_box(root, Vector3(0.55, 0.45, 0.95), Vector3(-0.42, 0.80, -0.82), _mat(Color("#38bdf8"), 0.4, 0.35))
			# 塔顶旋转空管雷达
			anim_node.position = Vector3(1.05, 3.75, -0.85)
			_add_cyl(anim_node, 0.06, 0.08, 0.45, Vector3(0, -0.15, 0), chrome, 8)
			_add_box(anim_node, Vector3(1.25, 0.22, 0.12), Vector3(0, 0.12, 0), glow)

	# 等级强化光环（Lv2 / Lv3）
	if level >= 2:
		var gold := _mat(Color("#fde047"), 0.85, 0.18, 1.8)
		_add_torus(root, 1.66, 1.76, Vector3(0, 0.42, 0), gold)
	if level >= 3:
		var gold2 := _mat(Color("#fef08a"), 0.85, 0.14, 2.6)
		_add_torus(root, 1.32, 1.40, Vector3(0, 0.92, 0), gold2)

	# 碰撞体
	var body := StaticBody3D.new()
	body.name = "HitBody"
	body.collision_layer = 5
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(3.3, 3.6, 3.3)
	shape.shape = box_shape
	shape.position = Vector3(0, 1.8, 0)
	body.add_child(shape)
	root.add_child(body)

	return root

static func create_preview_mesh(bid: String) -> Node3D:
	var root := Node3D.new()
	var cfg: Dictionary = GameData.BUILDINGS[bid]
	var holo := _mat(cfg["color"], 0.1, 0.2, 1.9, 0.42)
	_add_cyl(root, 1.65, 1.85, 0.24, Vector3(0, 0.14, 0), holo, 8)
	_add_cyl(root, 1.05, 1.25, 2.4, Vector3(0, 1.35, 0), holo, 8)
	_add_torus(root, 1.72, 1.85, Vector3(0, 0.28, 0), holo)
	return root

static func create_ore_node(is_crystal: bool) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _mat(Color("#3b2f2f"), 0.15, 0.92)
	var mat: StandardMaterial3D
	if is_crystal:
		mat = _mat(Color("#38bdf8"), 0.25, 0.12, 2.3, 0.88)
	else:
		mat = _mat(Color("#f59e0b"), 0.82, 0.28, 1.05)

	# 底部多面体母岩
	_add_cyl(root, 0.72, 1.05, 0.45, Vector3(0, 0.18, 0), rock_mat, 7)
	# 6 根高低错落的六棱柱晶簇/矿脉
	var specs := [
		[Vector3(0.0, 0.85, 0.0), 0.34, 1.55, Vector3(4, 0, -6)],
		[Vector3(0.42, 0.62, 0.22), 0.26, 1.15, Vector3(16, 12, -26)],
		[Vector3(-0.44, 0.58, -0.18), 0.25, 1.08, Vector3(-18, 0, 24)],
		[Vector3(0.18, 0.52, -0.42), 0.22, 0.92, Vector3(-25, 0, -12)],
		[Vector3(-0.22, 0.48, 0.40), 0.21, 0.86, Vector3(24, 0, 18)],
		[Vector3(0.55, 0.38, -0.20), 0.18, 0.68, Vector3(-10, 0, -38)]
	]
	for sp in specs:
		_add_cyl(root, 0.04, sp[1], sp[2], sp[0], mat, 6, sp[3])

	var body := StaticBody3D.new()
	body.name = "OreBody"
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.15
	shape.shape = sph
	shape.position = Vector3(0, 0.65, 0)
	body.add_child(shape)
	root.add_child(body)
	return root

static func create_rock(seed_i: int) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _mat(Color("#5c3a31"), 0.1, 0.94)
	var r1: float = 0.45 + float(seed_i % 5) * 0.18
	var h1: float = 0.38 + float(seed_i % 4) * 0.16
	_add_cyl(root, r1 * 0.55, r1, h1, Vector3(0, h1 * 0.42, 0), rock_mat, 6, Vector3(8, float(seed_i * 37), -6))
	_add_cyl(root, r1 * 0.3, r1 * 0.65, h1 * 0.7, Vector3(r1 * 0.45, h1 * 0.25, r1 * 0.25), rock_mat, 5, Vector3(-14, 22, 12))
	return root

static func create_tree() -> Node3D:
	var root := Node3D.new()
	var trunk := _mat(Color("#6b3a1e"), 0.0, 0.92)
	var leaf1 := _mat(Color("#14532d"), 0.0, 0.78, 0.10)
	var leaf2 := _mat(Color("#16a34a"), 0.0, 0.68, 0.22)
	var leaf3 := _mat(Color("#4ade80"), 0.0, 0.58, 0.32)
	# 树根 + 主干
	_add_cyl(root, 0.15, 0.30, 1.35, Vector3(0, 0.65, 0), trunk, 7)
	# 四层错落松针树冠
	_add_cyl(root, 0.12, 1.25, 1.15, Vector3(0, 1.55, 0), leaf1, 8)
	_add_cyl(root, 0.08, 1.02, 1.05, Vector3(0, 2.25, 0), leaf2, 8, Vector3(0, 22, 0))
	_add_cyl(root, 0.05, 0.76, 0.95, Vector3(0, 2.90, 0), leaf2, 8, Vector3(0, 45, 0))
	_add_cyl(root, 0.02, 0.48, 0.78, Vector3(0, 3.45, 0), leaf3, 7)
	return root

static func create_drone() -> Node3D:
	var root := Node3D.new()
	var hull := _mat(Color("#e2e8f0"), 0.75, 0.22)
	var dark := _mat(Color("#1e293b"), 0.7, 0.35)
	var core := _mat(Color("#a78bfa"), 0.2, 0.15, 2.8)
	var scan := _mat(Color("#38bdf8"), 0.0, 0.1, 1.6, 0.22)
	# 中央机身 + 环形护翼
	_add_sphere(root, 0.34, Vector3.ZERO, hull, 16, 12)
	_add_box(root, Vector3(1.15, 0.08, 0.16), Vector3.ZERO, dark)
	_add_box(root, Vector3(0.16, 0.08, 1.15), Vector3.ZERO, dark)
	for p in [Vector3(0.55, 0.05, 0), Vector3(-0.55, 0.05, 0), Vector3(0, 0.05, 0.55), Vector3(0, 0.05, -0.55)]:
		_add_torus(root, 0.16, 0.22, p, core)
	# 底部蓝色全息扫描光锥
	_add_cyl(root, 0.12, 0.95, 2.4, Vector3(0, -1.35, 0), scan, 12)
	return root
