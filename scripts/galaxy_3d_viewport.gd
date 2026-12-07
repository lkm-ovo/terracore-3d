extends SubViewportContainer

signal body_selected(body_id: String)
signal body_inspected(body_id: String)

const GameData = preload("res://scripts/game_data.gd")

var selected_id: String = "sun"
var inspect_mode: bool = false
var dyson_nodes: int = 0
var colony_levels: Dictionary = {}
var weapon_levels: Dictionary = {}
var home_atmo_color: Color = Color("#38bdf8")

var _vp: SubViewport
var _world_root: Node3D
var _cam: Camera3D
var _sun_node: Node3D
var _dyson_frame_root: Node3D
var _dyson_swarm_root: Node3D
var _dyson_shell_panels: Array[Node3D] = []
var _dyson_rings: Array[Node3D] = []
var _home_shield_mesh: MeshInstance3D
var _threat_node: Node3D
var _weapon_beams_root: Node3D
var _beam_timer: float = 0.0
var _bodies: Dictionary = {} # id -> {node, mesh, orbit_r, speed, angle, radius, sat_root}

var _cam_yaw: float = 0.45
var _cam_pitch: float = 0.62
var _cam_dist: float = 52.0
var _cur_look: Vector3 = Vector3.ZERO
var _rmb_drag: bool = false
var _time: float = 0.0
var _last_click_time: int = 0
var _last_click_id: String = ""

const PLANET_SPECS: Array[Dictionary] = [
	{"id": "vulcan",  "orbit_r": 9.5,  "radius": 1.25, "speed": 0.24, "phase": 0.5, "type": "lava"},
	{"id": "home",    "orbit_r": 14.5, "radius": 1.55, "speed": 0.16, "phase": 2.1, "type": "home"},
	{"id": "glacies", "orbit_r": 20.0, "radius": 1.35, "speed": 0.12, "phase": 4.2, "type": "ice"},
	{"id": "aether",  "orbit_r": 27.5, "radius": 2.35, "speed": 0.08, "phase": 1.1, "type": "gas"},
	{"id": "gaia",    "orbit_r": 35.0, "radius": 1.50, "speed": 0.06, "phase": 5.3, "type": "gaia"}
]

func _ready() -> void:
	stretch = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true # 独立 3D 世界，与主星球渲染完全隔离！
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)

	_world_root = Node3D.new()
	_vp.add_child(_world_root)

	_build_galaxy_environment()
	_build_sun_and_dyson()
	_build_planets()
	_build_defense_fx()

	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 400.0
	_world_root.add_child(_cam)
	_cam.position = Vector3(0, 28, 44)
	_cam.look_at(Vector3.ZERO, Vector3.UP)

func set_inspect_mode(enabled: bool, target_id: String = "") -> void:
	if target_id != "":
		selected_id = target_id
	inspect_mode = enabled
	if inspect_mode:
		var r: float = 3.2 if selected_id == "sun" else float(_bodies[selected_id]["radius"])
		_cam_dist = r * 3.8 + 1.8
		_cam_pitch = 0.32
	else:
		_cam_dist = 52.0
		_cam_pitch = 0.62

func sync_state(d_nodes: int, c_levels: Dictionary, home_col: Color, w_levels: Dictionary = {}, threat_active: bool = false, threat_progress: float = 0.0) -> void:
	dyson_nodes = d_nodes
	colony_levels = c_levels
	weapon_levels = w_levels
	home_atmo_color = home_col

	# 更新写实 3D 戴森球进度：骨架环 + 黄金光帆云 + 20 组逐块拼合的戴森吸能壳板！
	if _dyson_frame_root != null:
		_dyson_frame_root.visible = dyson_nodes >= 1
	if _dyson_swarm_root != null:
		_dyson_swarm_root.visible = dyson_nodes >= 1
		for idx in range(_dyson_swarm_root.get_child_count()):
			var show_n: int = int(ceil(float(dyson_nodes) / 20.0 * float(_dyson_swarm_root.get_child_count())))
			_dyson_swarm_root.get_child(idx).visible = idx < show_n
	for idx in range(_dyson_shell_panels.size()):
		_dyson_shell_panels[idx].visible = idx < dyson_nodes

	# 更新主星 3D 引力偏导护盾罩
	if _home_shield_mesh != null:
		var sh_lv: int = int(weapon_levels.get("plasma_shield", 0))
		_home_shield_mesh.visible = sh_lv > 0

	# 更新来袭 3D 红色危险目标位置（从星系外缘向主星逼近！）
	if _threat_node != null:
		_threat_node.visible = threat_active
		if threat_active and _bodies.has("home"):
			var home_p: Vector3 = (_bodies["home"]["node"] as Node3D).position
			var start_p: Vector3 = home_p.normalized() * 44.0 + Vector3(0, 6.0, 0)
			_threat_node.position = start_p.lerp(home_p, clampf(threat_progress, 0.0, 0.92))

	# 更新每颗行星的 3D 轨道开发卫星/空间站数量
	for pid in _bodies.keys():
		if pid == "sun" or pid == "home":
			continue
		var lv: int = int(colony_levels.get(pid, 0))
		var sat_root: Node3D = _bodies[pid]["sat_root"]
		if sat_root != null:
			for idx in range(sat_root.get_child_count()):
				sat_root.get_child(idx).visible = (idx < lv)

## 触发 3D 星系全武器齐射拦截光束特效！
func trigger_weapon_salvo() -> void:
	if _weapon_beams_root == null or _threat_node == null or not _bodies.has("home"):
		return
	for c in _weapon_beams_root.get_children():
		c.queue_free()
	var target_p: Vector3 = _threat_node.position if _threat_node.visible else Vector3(24, 3, 24)
	var home_p: Vector3 = (_bodies["home"]["node"] as Node3D).position

	var beam_specs := [
		["laser_grid", home_p + Vector3(0, 1.5, 0), Color("#38bdf8"), 0.09],
		["missile_silo", home_p + Vector3(1.5, 0.5, 0), Color("#fb923c"), 0.14],
		["stellar_railgun", Vector3(0, 3.8, 0), Color("#c084fc"), 0.22]
	]
	for bs in beam_specs:
		if int(weapon_levels.get(bs[0], 0)) > 0 or bs[0] == "laser_grid":
			_spawn_beam(bs[1], target_p, bs[2], float(bs[3]))
	_beam_timer = 0.85

func _spawn_beam(a: Vector3, b: Vector3, col: Color, rad: float) -> void:
	var diff: Vector3 = b - a
	var dist: float = max(0.5, diff.length())
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = dist
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 4.5
	mi.material_override = m
	mi.position = (a + b) * 0.5
	_weapon_beams_root.add_child(mi)
	if not diff.normalized().abs().is_equal_approx(Vector3.UP):
		mi.look_at(b, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_drag = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			var min_d: float = 3.2 if inspect_mode else 18.0
			_cam_dist = max(min_d, _cam_dist * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			var max_d: float = 18.0 if inspect_mode else 88.0
			_cam_dist = min(max_d, _cam_dist * 1.12)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick_body_at(event.position)
	elif event is InputEventMouseMotion and _rmb_drag:
		_cam_yaw -= event.relative.x * 0.007
		_cam_pitch = clampf(_cam_pitch + event.relative.y * 0.006, -0.45, 1.38)

func _pick_body_at(screen_pos: Vector2) -> void:
	if _cam == null:
		return
	var best_id: String = ""
	var best_d: float = 42.0
	for bid in _bodies.keys():
		var node: Node3D = _bodies[bid]["node"]
		if _cam.is_position_behind(node.global_position):
			continue
		var sp: Vector2 = _cam.unproject_position(node.global_position)
		var d: float = sp.distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best_id = bid
	if best_id != "":
		var now: int = Time.get_ticks_msec()
		var is_double: bool = (best_id == _last_click_id and (now - _last_click_time) < 380)
		_last_click_id = best_id
		_last_click_time = now
		selected_id = best_id
		body_selected.emit(best_id)
		if is_double:
			set_inspect_mode(true, best_id)
			body_inspected.emit(best_id)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if _beam_timer > 0.0:
		_beam_timer -= delta
		if _beam_timer <= 0.0 and _weapon_beams_root != null:
			for c in _weapon_beams_root.get_children():
				c.queue_free()
	if _threat_node != null and _threat_node.visible:
		_threat_node.rotation.y += delta * 2.4
		_threat_node.rotation.x += delta * 1.3

	# 恒星、戴森球金属骨架与黄金光帆云多轴缓慢运转
	if _sun_node != null:
		_sun_node.rotation.y += delta * 0.12
	if _dyson_frame_root != null and _dyson_frame_root.visible:
		_dyson_frame_root.rotation.y += delta * 0.14
	if _dyson_swarm_root != null and _dyson_swarm_root.visible:
		_dyson_swarm_root.rotation.y -= delta * 0.32
		_dyson_swarm_root.rotation.z += delta * 0.06

	# 行星公转、自转与轨道开发卫星绕行
	var orbit_time_scale: float = 0.15 if inspect_mode else 1.0
	for bid in _bodies.keys():
		if bid == "sun":
			continue
		var b: Dictionary = _bodies[bid]
		b["angle"] = float(b["angle"]) + float(b["speed"]) * delta * orbit_time_scale
		var ang: float = float(b["angle"])
		var r: float = float(b["orbit_r"])
		var node: Node3D = b["node"]
		node.position = Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var mesh_n: Node3D = b["mesh"]
		mesh_n.rotation.y += delta * 0.35
		var sat_root: Node3D = b["sat_root"]
		if sat_root != null:
			sat_root.rotation.y += delta * 0.9

	# 相机平滑聚焦（星系总览聚焦球心，近景特写聚焦选中天体！）
	var target_pos := Vector3.ZERO
	if inspect_mode and _bodies.has(selected_id):
		target_pos = (_bodies[selected_id]["node"] as Node3D).global_position
	_cur_look = _cur_look.lerp(target_pos, min(1.0, delta * 8.0))

	if not _rmb_drag and inspect_mode:
		_cam_yaw += delta * 0.18 # 近景特写优雅缓慢环绕展示

	var offset := Vector3(
		cos(_cam_pitch) * sin(_cam_yaw),
		sin(_cam_pitch),
		cos(_cam_pitch) * cos(_cam_yaw)
	) * _cam_dist
	_cam.position = _cam.position.lerp(_cur_look + offset, min(1.0, delta * 7.5))
	_cam.look_at(_cur_look, Vector3.UP)

func _build_galaxy_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#02050d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#243b55")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.35
	we.environment = env
	_world_root.add_child(we)

	# 深空 3D 星空背景球壳
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	var s_mat := StandardMaterial3D.new()
	s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.albedo_color = Color("#dbeafe")
	for i in range(180):
		var st := MeshInstance3D.new()
		st.mesh = sm
		st.material_override = s_mat
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		st.position = d * rng.randf_range(95.0, 145.0)
		var sc: float = rng.randf_range(0.5, 1.8)
		st.scale = Vector3(sc, sc, sc)
		_world_root.add_child(st)

func _build_sun_and_dyson() -> void:
	_sun_node = Node3D.new()
	_world_root.add_child(_sun_node)

	# 写实 3D 发光恒星（带日冕噪点纹理）
	var sun_mesh := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 3.2
	sph.height = 6.4
	sph.radial_segments = 40
	sph.rings = 24
	sun_mesh.mesh = sph
	var s_tex := _generate_planet_texture("sun", 11)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_texture = s_tex
	s_mat.emission_enabled = true
	s_mat.emission_texture = s_tex
	s_mat.emission_energy_multiplier = 2.6
	sun_mesh.material_override = s_mat
	_sun_node.add_child(sun_mesh)

	# 恒星主点光源：实时照亮整个星系所有 3D 行星的昼夜面！
	var sun_light := OmniLight3D.new()
	sun_light.light_color = Color("#fff3d6")
	sun_light.light_energy = 4.2
	sun_light.omni_range = 120.0
	sun_light.omni_attenuation = 0.35
	_sun_node.add_child(sun_light)

	# 写实硬核 3D 戴森球系统（金属测地线骨架 + 96 片黄金光帆云 + 20 组逐块拼合的六角戴森壳板）
	_dyson_frame_root = Node3D.new()
	_dyson_frame_root.visible = false
	_world_root.add_child(_dyson_frame_root)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color("#334155")
	frame_mat.metallic = 0.92
	frame_mat.roughness = 0.24
	frame_mat.emission_enabled = true
	frame_mat.emission = Color("#0ea5e9")
	frame_mat.emission_energy_multiplier = 0.28

	# 精细钛合金经纬骨架环（细而锋利，绝非粗白灯管）
	var frame_r: float = 4.55
	for rot_d in [
		Vector3(0, 0, 0),
		Vector3(90, 0, 0),
		Vector3(90, 60, 0),
		Vector3(90, 120, 0),
		Vector3(35, 25, 0),
		Vector3(-35, -25, 0)
	]:
		var fr := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = frame_r - 0.06
		tm.outer_radius = frame_r + 0.06
		tm.rings = 48
		fr.mesh = tm
		fr.material_override = frame_mat
		fr.rotation_degrees = rot_d
		_dyson_frame_root.add_child(fr)

	# 20 组逐块包覆太阳的硬核暗金六边形戴森壳板（每发射 1 个节点拼合一块！）
	var panel_mat := StandardMaterial3D.new()
	panel_mat.albedo_color = Color("#1e293b")
	panel_mat.metallic = 0.88
	panel_mat.roughness = 0.22
	panel_mat.emission_enabled = true
	panel_mat.emission = Color("#f59e0b")
	panel_mat.emission_energy_multiplier = 0.32

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#fbbf24")
	trim_mat.metallic = 0.90
	trim_mat.roughness = 0.18
	trim_mat.emission_enabled = true
	trim_mat.emission = Color("#38bdf8")
	trim_mat.emission_energy_multiplier = 0.95

	_dyson_shell_panels.clear()
	var golden_angle: float = PI * (3.0 - sqrt(5.0))
	for i in range(20):
		var y_u: float = 1.0 - (float(i) / 19.0) * 1.7 + 0.15
		y_u = clampf(y_u, -0.82, 0.82)
		var r_xz: float = sqrt(max(0.01, 1.0 - y_u * y_u))
		var theta: float = golden_angle * float(i)
		var dir := Vector3(cos(theta) * r_xz, y_u, sin(theta) * r_xz).normalized()

		var p_holder := Node3D.new()
		p_holder.position = dir * frame_r
		p_holder.visible = false
		_dyson_frame_root.add_child(p_holder)
		if not dir.abs().is_equal_approx(Vector3.UP):
			p_holder.look_at(Vector3.ZERO, Vector3.UP)
			p_holder.rotate_object_local(Vector3.RIGHT, PI * 0.5)

		# 六边形暗金太阳能收集壳板 + 发光汇能中心核
		var hex := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.18
		cm.bottom_radius = 1.18
		cm.height = 0.08
		cm.radial_segments = 6
		hex.mesh = cm
		hex.material_override = panel_mat
		p_holder.add_child(hex)

		var node_dot := MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = 0.24
		cm2.bottom_radius = 0.24
		cm2.height = 0.12
		cm2.radial_segments = 6
		node_dot.mesh = cm2
		node_dot.material_override = trim_mat
		p_holder.add_child(node_dot)

		_dyson_shell_panels.append(p_holder)

	# 72 片绕太阳高速运行的黄金光伏帆云（Dyson Swarm）
	_dyson_swarm_root = Node3D.new()
	_dyson_swarm_root.visible = false
	_world_root.add_child(_dyson_swarm_root)
	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = Color("#fcd34d")
	sail_mat.metallic = 0.92
	sail_mat.roughness = 0.14
	sail_mat.emission_enabled = true
	sail_mat.emission = Color("#f59e0b")
	sail_mat.emission_energy_multiplier = 0.85
	var sail_mesh := BoxMesh.new()
	sail_mesh.size = Vector3(0.38, 0.02, 0.24)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260
	for s_i in range(72):
		var sa: float = (float(s_i) / 72.0) * TAU
		var sr: float = rng.randf_range(5.05, 5.85)
		var sy: float = rng.randf_range(-1.45, 1.45)
		var sm := MeshInstance3D.new()
		sm.mesh = sail_mesh
		sm.material_override = sail_mat
		sm.position = Vector3(cos(sa) * sr, sy, sin(sa) * sr)
		sm.rotation = Vector3(rng.randf_range(-0.4, 0.4), -sa, rng.randf_range(-0.4, 0.4))
		sm.visible = false
		_dyson_swarm_root.add_child(sm)

	_bodies["sun"] = {"node": _sun_node, "mesh": sun_mesh, "radius": 3.2, "sat_root": null}

func _build_planets() -> void:
	var orbit_mat := StandardMaterial3D.new()
	orbit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orbit_mat.albedo_color = Color(0.25, 0.65, 1.0, 0.22)
	orbit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for idx in range(PLANET_SPECS.size()):
		var sp: Dictionary = PLANET_SPECS[idx]
		var r_orb: float = float(sp["orbit_r"])
		var rad: float = float(sp["radius"])

		# 3D 细轨环线
		var orb_line := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for k in range(97):
			var ka: float = float(k) / 96.0 * TAU
			im.surface_add_vertex(Vector3(cos(ka) * r_orb, 0.0, sin(ka) * r_orb))
		im.surface_end()
		orb_line.mesh = im
		orb_line.material_override = orbit_mat
		_world_root.add_child(orb_line)

		# 行星根节点
		var p_node := Node3D.new()
		var ang: float = float(sp["phase"])
		p_node.position = Vector3(cos(ang) * r_orb, 0.0, sin(ang) * r_orb)
		_world_root.add_child(p_node)

		# 写实 3D 行星球体（专属程序化高细节 PBR 贴图）
		var p_mesh := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = rad
		sph.height = rad * 2.0
		sph.radial_segments = 40
		sph.rings = 24
		p_mesh.mesh = sph
		var tex := _generate_planet_texture(sp["type"], 100 + idx * 37)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = 0.25 if sp["type"] == "ice" else 0.72
		mat.metallic = 0.15 if sp["type"] == "ice" else 0.05
		if sp["type"] == "lava":
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 0.45
		p_mesh.material_override = mat
		p_node.add_child(p_mesh)

		# 半透明外层大气光晕球
		var atmo := MeshInstance3D.new()
		var asph := SphereMesh.new()
		asph.radius = rad * 1.10
		asph.height = rad * 2.20
		atmo.mesh = asph
		var amat := StandardMaterial3D.new()
		var acol: Color = Color("#38bdf8") if sp["type"] in ["home", "ice"] else (Color("#34d399") if sp["type"] == "gaia" else (Color("#c084fc") if sp["type"] == "gas" else Color("#fb7185")))
		amat.albedo_color = Color(acol.r, acol.g, acol.b, 0.14)
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.emission_enabled = true
		amat.emission = acol
		amat.emission_energy_multiplier = 0.55
		atmo.material_override = amat
		p_node.add_child(atmo)

		# 气态巨星 3D 倾斜土星光环
		if sp["type"] == "gas":
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = rad * 1.35
			tm.outer_radius = rad * 2.05
			ring.mesh = tm
			ring.scale = Vector3(1.0, 0.04, 1.0)
			ring.rotation_degrees = Vector3(22, 0, -16)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = Color(0.82, 0.72, 1.0, 0.62)
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.emission_enabled = true
			rmat.emission = Color("#a78bfa")
			rmat.emission_energy_multiplier = 0.35
			ring.material_override = rmat
			p_node.add_child(ring)

		# 5 颗轨道开发空间站/卫星（随 Lv.1~5 逐一亮起，近景特写清晰可见！）
		var sat_root := Node3D.new()
		p_node.add_child(sat_root)
		var sat_mat := StandardMaterial3D.new()
		sat_mat.albedo_color = Color("#e2e8f0")
		sat_mat.emission_enabled = true
		sat_mat.emission = Color("#38bdf8")
		sat_mat.emission_energy_multiplier = 2.0
		for lv_i in range(5):
			var sa: float = float(lv_i) * (TAU / 5.0)
			var sat := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.24, 0.12, 0.42)
			sat.mesh = bm
			sat.material_override = sat_mat
			sat.position = Vector3(cos(sa) * (rad + 0.65), sin(sa * 2.0) * 0.35, sin(sa) * (rad + 0.65))
			sat.visible = false
			sat_root.add_child(sat)

		_bodies[sp["id"]] = {
			"node": p_node,
			"mesh": p_mesh,
			"orbit_r": r_orb,
			"speed": float(sp["speed"]),
			"angle": ang,
			"radius": rad,
			"sat_root": sat_root
		}

func _build_defense_fx() -> void:
	# 主星外围 3D 引力偏导护盾罩
	if _bodies.has("home"):
		var home_n: Node3D = _bodies["home"]["node"]
		_home_shield_mesh = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 2.05
		sph.height = 4.10
		_home_shield_mesh.mesh = sph
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.20, 0.92, 0.72, 0.24)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.emission_enabled = true
		sm.emission = Color("#34d399")
		sm.emission_energy_multiplier = 1.6
		_home_shield_mesh.material_override = sm
		_home_shield_mesh.visible = false
		home_n.add_child(_home_shield_mesh)

	# 深空来袭危险目标（发光红色多面体威胁集群）
	_threat_node = Node3D.new()
	_threat_node.visible = false
	_world_root.add_child(_threat_node)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color("#ef4444")
	t_mat.emission_enabled = true
	t_mat.emission = Color("#f43f5e")
	t_mat.emission_energy_multiplier = 3.2
	for off in [Vector3.ZERO, Vector3(0.9, 0.4, -0.5), Vector3(-0.8, -0.3, 0.6)]:
		var tm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.75, 0.75, 0.75)
		tm.mesh = bm
		tm.position = off
		tm.rotation_degrees = Vector3(35, 45, 20)
		tm.material_override = t_mat
		_threat_node.add_child(tm)
	var warn_ring := MeshInstance3D.new()
	var tr := TorusMesh.new()
	tr.inner_radius = 1.55
	tr.outer_radius = 1.72
	warn_ring.mesh = tr
	warn_ring.material_override = t_mat
	_threat_node.add_child(warn_ring)

	_weapon_beams_root = Node3D.new()
	_world_root.add_child(_weapon_beams_root)

## 程序化生成写实风格行星表面纹理（256x128 等距柱状投影）
func _generate_planet_texture(ptype: String, seed_v: int) -> ImageTexture:
	var n1 := FastNoiseLite.new()
	n1.seed = seed_v
	n1.frequency = 0.035
	n1.fractal_octaves = 4
	var w: int = 256
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var lat: float = absf((float(y) / float(h)) * 2.0 - 1.0)
		for x in range(w):
			var v: float = n1.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var col := Color.WHITE
			match ptype:
				"sun":
					col = Color("#ea580c").lerp(Color("#fde047"), clampf(v * 1.2, 0.0, 1.0)).lerp(Color("#ffffff"), smoothstep(0.68, 0.92, v))
				"lava":
					if v < 0.36:
						col = Color("#f97316").lerp(Color("#fde047"), clampf((0.36 - v) * 3.0, 0.0, 1.0))
					else:
						col = Color("#241b1b").lerp(Color("#4a332d"), (v - 0.36) / 0.64)
				"home":
					col = Color("#6b382a").lerp(Color("#b0684c"), v)
				"ice":
					col = Color("#0c4a6e").lerp(Color("#bae6fd"), smoothstep(0.28, 0.72, v)).lerp(Color("#ffffff"), smoothstep(0.75, 0.95, lat))
				"gas":
					var band: float = sin(float(y) * 0.28 + v * 3.5) * 0.5 + 0.5
					col = Color("#3b1d5e").lerp(Color("#a78bfa"), band).lerp(Color("#e9d5ff"), smoothstep(0.72, 0.95, v) * 0.5)
				"gaia":
					if v < 0.48:
						col = Color("#0b3b6e").lerp(Color("#0284c7"), v / 0.48)
					else:
						col = Color("#15803d").lerp(Color("#4ade80"), (v - 0.48) / 0.52)
					col = col.lerp(Color("#f8fafc"), smoothstep(0.78, 0.96, lat) * 0.85)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
