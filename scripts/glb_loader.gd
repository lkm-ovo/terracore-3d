extends RefCounted

## 通用外部 .glb 高模加载器（支持已导入资源 & 磁盘实时热加载 + 自动归一化尺寸与贴地对齐）
static var _scene_cache: Dictionary = {}

static func has_model(model_name: String) -> bool:
	var res_path := "res://assets/models/%s.glb" % model_name
	return ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path)

static func load_normalized(model_name: String, target_height: float, yaw_deg: float = 0.0) -> Node3D:
	var raw: Node3D = _instantiate_raw(model_name)
	if raw == null:
		return null

	var wrapper := Node3D.new()
	wrapper.name = "GLB_" + model_name
	var pivot := Node3D.new()
	pivot.rotation_degrees.y = yaw_deg
	wrapper.add_child(pivot)
	pivot.add_child(raw)

	# 递归计算 AABB 并自动缩放 & 底部贴地
	var bounds: Dictionary = {"init": false, "aabb": AABB()}
	_collect_aabb(raw, Transform3D.IDENTITY, bounds)
	if bounds["init"]:
		var aabb: AABB = bounds["aabb"]
		var h: float = max(0.001, aabb.size.y)
		var sc: float = target_height / h
		raw.scale = Vector3(sc, sc, sc)
		var center_xz := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
		raw.position = -center_xz * sc

	return wrapper

static func _instantiate_raw(model_name: String) -> Node3D:
	var res_path := "res://assets/models/%s.glb" % model_name
	if _scene_cache.has(res_path):
		var cached = _scene_cache[res_path]
		if cached is PackedScene:
			return cached.instantiate() as Node3D

	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path)
		if packed is PackedScene:
			_scene_cache[res_path] = packed
			return packed.instantiate() as Node3D

	# 回退：直接通过 GLTFDocument 实时解析用户拖入的 .glb 文件
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(abs_path, state)
		if err == OK:
			var generated := doc.generate_scene(state)
			if generated is Node3D:
				return generated
	return null

static func _collect_aabb(node: Node, parent_xform: Transform3D, bounds: Dictionary) -> void:
	var cur_xform := parent_xform
	if node is Node3D:
		cur_xform = parent_xform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		var local_aabb: AABB = node.mesh.get_aabb()
		for i in range(8):
			var pt: Vector3 = cur_xform * local_aabb.get_endpoint(i)
			if not bounds["init"]:
				bounds["aabb"] = AABB(pt, Vector3.ZERO)
				bounds["init"] = true
			else:
				bounds["aabb"] = bounds["aabb"].expand(pt)
	for child in node.get_children():
		_collect_aabb(child, cur_xform, bounds)
