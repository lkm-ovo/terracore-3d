extends Node3D

const GlbLoader = preload("res://scripts/glb_loader.gd")

## 真实 3D 生态动物系统：
## - 小型动物 (small): 幼狐/灵狐 (0.55~0.85m)
## - 中型动物 (medium): 成年红狐/中型驹 (1.25~1.85m)
## - 大型动物 (large): 高大草原骏马/巨兽 (2.8~4.2m)
## - 飞禽 (bird): 鹦鹉/火烈鸟/白鹳 (空中盘旋滑翔)
## - 水中鱼群 (fish_small / fish_medium / fish_large): 严格在水下巡游，绝不游出水面或上岸！
var world_ref: Node3D = null
var is_fish: bool = false
var is_bird: bool = false
var animal_category: String = "" # small / medium / large / bird / fish_small / fish_medium / fish_large
var fish_swim_radius: float = 0.0
var pool_center: Vector3 = Vector3.ZERO # 别墅观赏水池中心
var pool_radius: float = 3.2
var target_growth_scale: float = 1.0

var _cur_growth_scale: float = 1.0
var _body_root: Node3D
var _anim_player: AnimationPlayer
var _cur_anim: String = ""

var _state_timer: float = 2.5
var _is_walking: bool = true
var _turn_rate: float = 0.0
var _speed: float = 2.8
var _swim_angle: float = 0.0
var _swim_depth_ratio: float = 0.5 # 鱼在水柱中的深度比例 (0.25=浅层, 0.75=深层)
var _bird_alt: float = 12.0
var _time: float = 0.0

func _ready() -> void:
	_body_root = Node3D.new()
	add_child(_body_root)
	_swim_angle = randf_range(0.0, TAU)
	_swim_depth_ratio = randf_range(0.28, 0.72)
	_bird_alt = randf_range(8.5, 22.0)
	_state_timer = randf_range(2.0, 5.0)
	_load_real_model()

func _load_real_model() -> void:
	var model_id: String = "fox"
	var base_h: float = 1.2
	var yaw_deg: float = 180.0

	if is_fish:
		model_id = "fish"
		yaw_deg = 90.0
		if animal_category == "fish_small":
			base_h = randf_range(0.36, 0.52)
			_speed = randf_range(3.2, 4.4)
		elif animal_category == "fish_large":
			base_h = randf_range(1.45, 2.05)
			_speed = randf_range(2.0, 2.8)
		else:
			base_h = randf_range(0.75, 1.15)
			_speed = randf_range(2.6, 3.5)
	elif is_bird or animal_category == "bird":
		is_bird = true
		yaw_deg = 180.0
		var b_roll: int = randi() % 3
		if b_roll == 0 and GlbLoader.has_model("parrot"):
			model_id = "parrot"
			base_h = randf_range(0.65, 0.95)
			_speed = randf_range(6.5, 8.5)
		elif b_roll == 1 and GlbLoader.has_model("flamingo"):
			model_id = "flamingo"
			base_h = randf_range(1.15, 1.55)
			_speed = randf_range(5.8, 7.4)
		else:
			model_id = "stork" if GlbLoader.has_model("stork") else "parrot"
			base_h = randf_range(1.25, 1.75)
			_speed = randf_range(5.5, 7.0)
	else:
		if animal_category == "":
			var r: float = randf()
			if r < 0.34:
				animal_category = "small"
			elif r < 0.70:
				animal_category = "medium"
			else:
				animal_category = "large"

		match animal_category:
			"small":
				model_id = "fox"
				base_h = randf_range(0.55, 0.85)
				_speed = randf_range(3.4, 4.4)
			"large":
				model_id = "horse" if GlbLoader.has_model("horse") else "fox"
				base_h = randf_range(2.75, 4.10)
				_speed = randf_range(2.2, 3.0)
			_:
				# medium
				if randf() < 0.55:
					model_id = "fox"
					base_h = randf_range(1.25, 1.65)
				else:
					model_id = "horse" if GlbLoader.has_model("horse") else "fox"
					base_h = randf_range(1.55, 1.95)
				_speed = randf_range(2.8, 3.5)

	var ext: Node3D = GlbLoader.load_normalized(model_id, base_h, yaw_deg)
	if ext != null:
		_body_root.add_child(ext)
		_anim_player = _find_anim(ext)
		if _anim_player != null:
			for aname in _anim_player.get_animation_list():
				var a: Animation = _anim_player.get_animation(aname)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
			_play_best(["walk", "horse_a_", "parrot_a_", "flamingo_a_", "stork_a_", "run", "survey"])

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_anim(c)
		if f != null:
			return f
	return null

func _play_best(cands: Array[String]) -> void:
	if _anim_player == null:
		return
	var avail: PackedStringArray = _anim_player.get_animation_list()
	for want in cands:
		for a in avail:
			if String(a).to_lower() == want:
				if _cur_anim != String(a):
					_cur_anim = String(a)
					_anim_player.play(_cur_anim, 0.2)
				return
	if avail.size() > 0 and _cur_anim == "":
		_cur_anim = String(avail[0])
		_anim_player.play(_cur_anim)

func _physics_process(delta: float) -> void:
	_time += delta
	_cur_growth_scale = lerpf(_cur_growth_scale, target_growth_scale, min(1.0, delta * 2.2))
	if _body_root != null:
		var s: float = _cur_growth_scale * (0.78 if is_fish else 1.0)
		_body_root.scale = Vector3(s, s, s)

	# 1. 别墅庭院观赏水池鱼群（严格在池水内部绕圈游动）
	if is_fish and pool_center != Vector3.ZERO:
		_swim_angle += delta * 0.85
		var local_p := Vector3(cos(_swim_angle) * pool_radius, 0.0, sin(_swim_angle) * pool_radius * 0.72)
		position = pool_center + local_p
		var tan_v := Vector3(-sin(_swim_angle) * pool_radius, 0.0, cos(_swim_angle) * pool_radius * 0.72)
		rotation.y = atan2(-tan_v.x, -tan_v.z)
		_body_root.rotation.y = sin(_time * 8.5) * 0.16
		return

	var up_dir: Vector3 = global_position.normalized()
	if up_dir.length_squared() < 0.01:
		return

	var cur_y: Vector3 = global_transform.basis.y
	if cur_y.dot(up_dir) < 0.9999:
		var q := Quaternion(cur_y, up_dir)
		global_transform.basis = (Basis(q) * global_transform.basis).orthonormalized()

	# 2. 全球海洋水中鱼群巡游（严格限制在海平面以下与海底以上的水体中，遇浅滩自动掉头！）
	if is_fish:
		if world_ref == null or world_ref.current_water_level <= 0.05:
			visible = false
			return
		visible = true
		var sea_r: float = world_ref.current_sea_radius
		rotate_object_local(Vector3.UP, sin(_time * 0.55 + _swim_angle) * 0.42 * delta)
		var fwd: Vector3 = -global_transform.basis.z
		# 向前探测 3.5m：如果前方接近岸边或陆地，立即转向深水区，绝不游出水面或上岸！
		var probe_dir: Vector3 = (global_position + fwd * 3.8).normalized()
		var probe_terrain_r: float = world_ref.get_surface_radius(probe_dir)
		if probe_terrain_r > sea_r - 1.35:
			rotate_object_local(Vector3.UP, 2.4 * delta)
			fwd = -global_transform.basis.z
			probe_dir = (global_position + fwd * 2.5).normalized()
			probe_terrain_r = world_ref.get_surface_radius(probe_dir)
			if probe_terrain_r > sea_r - 1.20:
				rotate_object_local(Vector3.UP, PI * 0.65)
				return

		var next_dir: Vector3 = (global_position + fwd * (_speed * delta)).normalized()
		var cur_terrain_r: float = world_ref.get_surface_radius(next_dir)
		var min_r: float = cur_terrain_r + 0.55
		var max_r: float = sea_r - 0.58
		if min_r >= max_r:
			rotate_object_local(Vector3.UP, PI * 0.5)
			return
		var target_r: float = lerpf(min_r, max_r, _swim_depth_ratio) + sin(_time * 1.4 + _swim_angle) * 0.22
		target_r = clampf(target_r, min_r, max_r)
		global_position = next_dir * target_r
		_body_root.rotation.y = sin(_time * 9.0 + _swim_angle) * 0.18
		return

	# 3. 空中飞禽（鹦鹉/火烈鸟/白鹳）在森林、草原与海湾上空振翅滑翔
	if is_bird:
		rotate_object_local(Vector3.UP, (0.28 + sin(_time * 0.4 + _swim_angle) * 0.22) * delta)
		var fwd_b: Vector3 = -global_transform.basis.z
		var next_dir_b: Vector3 = (global_position + fwd_b * (_speed * delta)).normalized()
		var base_r: float = world_ref.get_surface_radius(next_dir_b) if world_ref != null else global_position.length()
		if world_ref != null and world_ref.current_water_level > 0.05:
			base_r = max(base_r, world_ref.current_sea_radius)
		var fly_r: float = base_r + _bird_alt + sin(_time * 1.3 + _swim_angle) * 1.8
		global_position = next_dir_b * fly_r
		return

	# 4. 陆地真实动物（小型/中型/大型）沿球面自由奔跑，自动避开深水区
	_state_timer -= delta
	if _state_timer <= 0.0:
		_is_walking = not _is_walking
		_state_timer = randf_range(3.2, 6.8) if _is_walking else randf_range(1.4, 3.0)
		_turn_rate = randf_range(-0.55, 0.55) if _is_walking else 0.0

	if _is_walking:
		rotate_object_local(Vector3.UP, _turn_rate * delta)
		var fwd: Vector3 = -global_transform.basis.z
		var next_pos: Vector3 = global_position + fwd * (_speed * sqrt(_cur_growth_scale) * delta)
		var new_dir: Vector3 = next_pos.normalized()
		if world_ref != null:
			# 如果前方进入海洋水域，掉头回到陆地
			var next_r: float = world_ref.get_surface_radius(new_dir)
			if world_ref.current_water_level > 0.1 and next_r < world_ref.current_sea_radius + 0.25:
				rotate_object_local(Vector3.UP, PI * 0.72)
				return
			global_position = world_ref.get_exact_surface_point(new_dir)
		else:
			global_position = new_dir * global_position.length()
		_play_best(["walk", "horse_a_", "run"])
	else:
		_play_best(["survey", "idle", "walk"])
