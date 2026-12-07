extends Node3D

const TextureFactory = preload("res://scripts/texture_factory.gd")
const PlanetWorld = preload("res://scripts/planet_world_3d.gd")

var roads: Array[Dictionary] = [] # {dir: Vector3, pos: Vector3, node: Node3D}
var _roads_root: Node3D
var _power_root: Node3D
var _pulses: Array[Dictionary] = []
var _wire_mat: StandardMaterial3D
var _pulse_mat: StandardMaterial3D

func _ready() -> void:
	_roads_root = Node3D.new()
	add_child(_roads_root)
	_power_root = Node3D.new()
	add_child(_power_root)

	_wire_mat = StandardMaterial3D.new()
	_wire_mat.albedo_color = Color("#38bdf8")
	_wire_mat.emission_enabled = true
	_wire_mat.emission = Color("#38bdf8")
	_wire_mat.emission_energy_multiplier = 2.0

	_pulse_mat = StandardMaterial3D.new()
	_pulse_mat.albedo_color = Color("#e0f2fe")
	_pulse_mat.emission_enabled = true
	_pulse_mat.emission = Color("#7dd3fc")
	_pulse_mat.emission_energy_multiplier = 3.8

func has_road_near(world_pos: Vector3, min_dist: float = 3.2) -> bool:
	for r in roads:
		if world_pos.distance_to(r["pos"]) < min_dist:
			return true
	return false

func is_on_road(world_pos: Vector3) -> bool:
	for r in roads:
		if world_pos.distance_to(r["pos"]) < 2.8:
			return true
	return false

func place_road(world_pos: Vector3, ref_forward: Vector3 = Vector3.FORWARD) -> void:
	var dir: Vector3 = world_pos.normalized()
	var tile := _create_road_tile()
	tile.position = world_pos + dir * 0.08
	tile.basis = PlanetWorld.make_surface_basis(dir, ref_forward)
	_roads_root.add_child(tile)
	roads.append({"dir": dir, "pos": world_pos, "node": tile})

func clear_all() -> void:
	for r in roads:
		if is_instance_valid(r["node"]):
			r["node"].queue_free()
	roads.clear()
	_clear_power_lines()

func _clear_power_lines() -> void:
	for c in _power_root.get_children():
		c.queue_free()
	_pulses.clear()

func rebuild_power_lines(buildings: Array) -> void:
	_clear_power_lines()
	if buildings.size() < 2:
		return

	var connected_pairs: Dictionary = {}
	for i in range(buildings.size()):
		var a_node: Node3D = buildings[i]["node"]
		if not is_instance_valid(a_node):
			continue
		var a_up: Vector3 = a_node.position.normalized()
		var a_pos: Vector3 = a_node.position + a_up * 1.55

		var candidates: Array = []
		for j in range(buildings.size()):
			if i == j:
				continue
			var b_node: Node3D = buildings[j]["node"]
			if not is_instance_valid(b_node):
				continue
			var b_up: Vector3 = b_node.position.normalized()
			var b_pos: Vector3 = b_node.position + b_up * 1.55
			var d: float = a_pos.distance_to(b_pos)
			if d <= 18.5:
				candidates.append({"dist": d, "idx": j, "pos": b_pos})

		candidates.sort_custom(func(x, y): return x["dist"] < y["dist"])
		for k in range(min(2, candidates.size())):
			var j_idx: int = int(candidates[k]["idx"])
			var pair_id: String = "%d_%d" % [min(i, j_idx), max(i, j_idx)]
			if connected_pairs.has(pair_id):
				continue
			connected_pairs[pair_id] = true
			_spawn_spherical_cable(a_pos, candidates[k]["pos"])

func _cable_point(a: Vector3, b: Vector3, t: float) -> Vector3:
	# 沿球面外弧平滑拱起，确保电缆始终悬于地表上方不穿地
	var lin: Vector3 = a.lerp(b, t)
	var avg_r: float = lerpf(a.length(), b.length(), t)
	var arch: float = sin(t * PI) * 0.85
	return lin.normalized() * (avg_r + arch)

func _spawn_spherical_cable(a: Vector3, b: Vector3) -> void:
	var segs: int = 8
	var prev: Vector3 = a
	for s in range(1, segs + 1):
		var t: float = float(s) / float(segs)
		var cur: Vector3 = _cable_point(a, b, t)
		var seg_diff: Vector3 = cur - prev
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.038
		cm.bottom_radius = 0.038
		cm.height = max(0.05, seg_diff.length())
		cm.radial_segments = 6
		cyl.mesh = cm
		cyl.material_override = _wire_mat
		cyl.position = (prev + cur) * 0.5
		_power_root.add_child(cyl)
		var up_ref: Vector3 = cyl.position.normalized()
		if not seg_diff.normalized().abs().is_equal_approx(up_ref):
			cyl.look_at(cur, up_ref)
			cyl.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		prev = cur

	var pulse := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.13
	sph.height = 0.26
	pulse.mesh = sph
	pulse.material_override = _pulse_mat
	_power_root.add_child(pulse)
	_pulses.append({
		"node": pulse,
		"a": a,
		"b": b,
		"t": randf(),
		"speed": randf_range(0.32, 0.52)
	})

func update_network(delta: float, low_power: bool) -> void:
	var wire_col: Color = Color("#f43f5e") if low_power else Color("#38bdf8")
	_wire_mat.albedo_color = wire_col
	_wire_mat.emission = wire_col

	for p in _pulses:
		var node: Node3D = p["node"]
		if not is_instance_valid(node):
			continue
		p["t"] = fmod(float(p["t"]) + delta * float(p["speed"]), 1.0)
		node.position = _cable_point(p["a"], p["b"], float(p["t"]))

func _create_road_tile() -> Node3D:
	var root := Node3D.new()
	var tech_tex := TextureFactory.get_tech_panel_texture(Color("#273447"))
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = tech_tex
	road_mat.metallic = 0.45
	road_mat.roughness = 0.55

	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color("#38bdf8")
	strip_mat.emission_enabled = true
	strip_mat.emission = Color("#38bdf8")
	strip_mat.emission_energy_multiplier = 1.6

	var center_mat := StandardMaterial3D.new()
	center_mat.albedo_color = Color("#f59e0b")
	center_mat.emission_enabled = true
	center_mat.emission = Color("#f59e0b")
	center_mat.emission_energy_multiplier = 1.2

	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.85, 0.16, 3.85)
	slab.mesh = bm
	slab.material_override = road_mat
	root.add_child(slab)

	for pos_sz in [
		[Vector3(0, 0.09, 1.78), Vector3(3.5, 0.04, 0.10)],
		[Vector3(0, 0.09, -1.78), Vector3(3.5, 0.04, 0.10)],
		[Vector3(1.78, 0.09, 0), Vector3(0.10, 0.04, 3.5)],
		[Vector3(-1.78, 0.09, 0), Vector3(0.10, 0.04, 3.5)]
	]:
		var s := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = pos_sz[1]
		s.mesh = sm
		s.position = pos_sz[0]
		s.material_override = strip_mat
		root.add_child(s)

	var c1 := MeshInstance3D.new()
	var cm1 := BoxMesh.new()
	cm1.size = Vector3(0.85, 0.04, 0.12)
	c1.mesh = cm1
	c1.position = Vector3(0, 0.09, 0)
	c1.material_override = center_mat
	root.add_child(c1)

	var c2 := MeshInstance3D.new()
	var cm2 := BoxMesh.new()
	cm2.size = Vector3(0.12, 0.04, 0.85)
	c2.mesh = cm2
	c2.position = Vector3(0, 0.09, 0)
	c2.material_override = center_mat
	root.add_child(c2)

	return root
