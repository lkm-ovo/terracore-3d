extends Node3D

const GameData = preload("res://scripts/game_data.gd")
const BuildingFactory = preload("res://scripts/building_factory.gd")
const PlanetWorld = preload("res://scripts/planet_world_3d.gd")
const PlanetAnimalScript = preload("res://scripts/planet_animal.gd")
const Galaxy3DScript = preload("res://scripts/galaxy_3d_viewport.gd")

const SAVE_PATH: String = "user://terracore3d_sphere_save.json"
const TARGET_OXYGEN: float = 650.0
const TARGET_BIOMASS: float = 550.0
const WATER_THRESHOLD: int = 50  # 水仓库攒满 50 舱铺展全球海洋
const FLORA_THRESHOLD: int = 40  # 植物仓库攒满 40 舱覆盖全球绿洲地貌
const ANIMAL_THRESHOLD: int = 30 # 动物仓库攒满 30 舱释放外星兽群

enum CameraMode { ASTRONAUT, GOD_VIEW }

@onready var world: Node3D = $PlanetWorld
@onready var base_net: Node3D = $BaseNetwork
@onready var endgame_home: Node3D = $EndgameHome
@onready var station: Node3D = $OrbitalStation
@onready var station_interior: Node3D = $StationInterior
@onready var astronaut: CharacterBody3D = $Astronaut
@onready var rover: CharacterBody3D = $Rover
@onready var starship: Node3D = $Starship
@onready var camera: Camera3D = $Camera3D
@onready var ui_root: Control = $CanvasLayer/UIRoot

# 双视角与空间站状态
var cam_mode: int = CameraMode.ASTRONAUT
var driving_rover: bool = false
var in_station: bool = false
var in_ship_cutscene: bool = false
var demo_mode: bool = false
var road_build_mode: bool = false
var _rover_mine_cd: float = 0.0
var _animals_root: Node3D
var animals: Array[Dictionary] = [] # {dir: Vector3, node: Node3D}

var surface_cam_yaw: float = 0.0
var surface_cam_pitch: float = 0.34
var surface_cam_dist: float = 10.5

var orbit_yaw: float = 0.0
var orbit_pitch: float = 0.05
var orbit_dist: float = 950.0
var _rmb_dragging: bool = false

# 建筑列表：Array[Dictionary] -> {id, level, rot, dir, pos, node}
var buildings: Array = []
var _buildings_root: Node3D
var selected_build_id: String = ""
var build_rot_steps: int = 0
var _preview_node: Node3D
var _preview_pos: Vector3 = Vector3.ZERO
var _preview_valid: bool = false
var _selected_building_idx: int = -1

# 资源、货舱与进度
var credits: float = 1500000.0
var energy: float = 40.0
var minerals: float = 75.0
var oxygen: float = 0.0
var biomass: float = 0.0
var specialty: float = 0.0
var water_bonus: float = 0.0
var flora_surface_applied: bool = false
var ocean_surface_applied: bool = false
var _ocean_fish_spawned: bool = false
var endgame_home_built: bool = false
var active_atmosphere: String = "nitrogen_oxygen"
var unlocked_atmospheres: Array = ["nitrogen_oxygen"]
var dyson_nodes: int = 0
const MAX_DYSON_NODES: int = 20
var colony_levels: Dictionary = {
	"vulcan": 0,
	"glacies": 0,
	"aether": 0,
	"gaia": 0
}
var weapon_levels: Dictionary = {
	"laser_grid": 0,
	"missile_silo": 0,
	"plasma_shield": 0,
	"stellar_railgun": 0
}
var active_threat: Dictionary = {} # {type, name, power, timer, max_time, reward_credits, reward_minerals}
var threat_spawn_timer: float = 65.0
var _galaxy_tab_defense: bool = false
var airdrop_timer: float = 30.0
var cargo_items: Dictionary = {
	"water_tank": 0,
	"animal_pod": 0,
	"oxygen_tank": 0,
	"bio_pod": 0
}
var cargo_specialties: Dictionary = {
	"void_amethyst": 0,
	"solar_ruby": 0,
	"astral_emerald": 0,
	"cryo_sapphire": 0
}
var market_prices: Dictionary = {}
var market_trends: Dictionary = {}
var market_timer: float = 45.0

var rate_credits: float = 0.0
var rate_energy: float = 0.0
var rate_minerals: float = 0.0
var rate_oxygen: float = 0.0
var rate_biomass: float = 0.0
var rate_specialty: float = 0.0

var planet_index: int = 1
var prestige_bonus: float = 0.0
var planet_seed: float = 20.26
var victory_shown: bool = false
var last_stage_name: String = "荒芜死星"

var solar_flare_timer: float = 0.0
var event_timer: float = 48.0
var active_event: Dictionary = {}
var save_timer: float = 15.0
var _time: float = 0.0
var _mine_cd: float = 0.0

# UI 引用
var _lbl_credits: Label
var _lbl_energy: Label
var _lbl_minerals: Label
var _lbl_oxygen: Label
var _lbl_biomass: Label
var _lbl_specialty: Label
var _btn_catalyze: Button
var _btn_deploy_cargo: Button
var _btn_galaxy: Button
var _btn_save_menu: Button
var _save_overlay: ColorRect
var _save_rows_box: VBoxContainer
var _trade_overlay: ColorRect
var _trade_credits_lbl: Label
var _trade_rows_box: VBoxContainer
var _deploy_overlay: ColorRect
var _deploy_rows_box: VBoxContainer
var _galaxy_overlay: ColorRect
var _galaxy_3d: SubViewportContainer
var _galaxy_detail_box: VBoxContainer
var _galaxy_selected_body: String = "sun"
var _galaxy_inspecting: bool = false
var _lbl_planet_title: Label
var _lbl_stage: Label
var _progress_bar: ProgressBar
var _lbl_progress_pct: Label
var _btn_mode: Button
var _btn_mute: Button
var _lbl_hint: Label

var _build_buttons: Dictionary = {}
var _btn_road: Button
var _slot_panel: PanelContainer
var _slot_title: Label
var _slot_desc: Label
var _slot_stats: Label
var _btn_upgrade: Button
var _btn_demolish: Button

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _event_overlay: ColorRect
var _event_title: Label
var _event_desc: Label
var _event_btn_a: Button
var _event_btn_b: Button

var _victory_overlay: ColorRect
var _victory_desc: Label

func _ready() -> void:
	_setup_system_font()
	_buildings_root = Node3D.new()
	add_child(_buildings_root)
	_animals_root = Node3D.new()
	add_child(_animals_root)

	astronaut.world_ref = world
	astronaut.interior_ref = station_interior
	rover.world_ref = world
	starship.world_ref = world
	endgame_home.world_ref = world
	starship.launch_finished.connect(_on_ship_launch_finished)
	starship.landing_finished.connect(_on_ship_landing_finished)
	_place_actors_at_north_pole()
	_refresh_market_prices()
	var up0: Vector3 = astronaut.global_position.normalized()
	camera.global_position = astronaut.global_position + up0 * 5.0 + astronaut.global_transform.basis.z * 9.5

	_build_ui()
	var want_demo: bool = OS.get_cmdline_args().has("--demo") or OS.get_cmdline_user_args().has("--demo")
	if want_demo:
		_apply_demo_endgame_showcase()
		print("DEMO_MODE_ACTIVATED: buildings=%d animals=%d" % [buildings.size(), animals.size()])
	else:
		_load_game()
	base_net.rebuild_power_lines(buildings)
	_recalc_rates()
	_refresh_ui()
	if demo_mode:
		_show_toast("🎬 终局最终效果预览：高空磁悬浮观光轨道、专属别墅(走近按E互动)、高氧巨兽鹿群、按 O 看 3D 戴森环与全星系！", Color("#f472b6"))
	else:
		var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
		_show_toast("走近左侧银色星舰按 G 自动发射前往远方空间站买卖水/动物/物资，买回后按 I 投放到星球上！本星特产：【%s】" % spec_cfg["name"], spec_cfg["color"])

func _place_actors_at_north_pole() -> void:
	# 降落在赤道着陆盆地（网格最细腻无极点畸变，日出日落最标准）
	var astro_dir := Vector3(0.0, 0.0, PlanetWorld.PLANET_RADIUS).normalized()
	astronaut.global_position = astro_dir * world.get_surface_radius(astro_dir)
	astronaut.basis = PlanetWorld.make_surface_basis(astro_dir, Vector3.UP)

	var rover_dir := Vector3(6.5, 0.0, PlanetWorld.PLANET_RADIUS).normalized()
	rover.global_position = rover_dir * (world.get_surface_radius(rover_dir) + 0.02)
	rover.basis = PlanetWorld.make_surface_basis(rover_dir, Vector3.UP)

	var ship_dir := Vector3(-10.5, 0.0, PlanetWorld.PLANET_RADIUS).normalized()
	starship.home_dir = ship_dir
	starship.global_position = ship_dir * world.get_surface_radius(ship_dir)
	starship.basis = PlanetWorld.make_surface_basis(ship_dir, Vector3.UP)

	# 远方轨道空间站外观悬浮在 680m 高空（遥远深空中的璀璨太空城）
	var st_dir: Vector3 = PlanetWorld.LANDING_DIR
	station.global_position = st_dir * (PlanetWorld.PLANET_RADIUS + 680.0)
	station.basis = PlanetWorld.make_surface_basis(st_dir, Vector3.UP)
	station.scale = Vector3(2.2, 2.2, 2.2)

func _setup_system_font() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei"])
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var t := Theme.new()
	t.default_font = sf
	ui_root.theme = t

func _unhandled_input(event: InputEvent) -> void:
	if in_ship_cutscene:
		return
	if _trade_overlay.visible:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_E):
			_trade_overlay.visible = false
		return
	if _deploy_overlay.visible:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_I):
			_deploy_overlay.visible = false
		return
	if _galaxy_overlay.visible:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_O):
			_galaxy_overlay.visible = false
		return
	if _save_overlay != null and _save_overlay.visible:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_K):
			_save_overlay.visible = false
		return
	if _event_overlay.visible or _victory_overlay.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				if not in_station:
					_toggle_camera_mode()
			KEY_I:
				if not in_station:
					_open_deploy_panel()
			KEY_O:
				_open_galaxy_panel()
			KEY_K:
				_open_save_panel()
			KEY_F5:
				_save_to_slot("slot_1", true)
			KEY_F8:
				_load_from_slot("slot_1")
			KEY_F9:
				if not demo_mode:
					_apply_demo_endgame_showcase()
					base_net.rebuild_power_lines(buildings)
					_recalc_rates()
					_refresh_ui()
					SfxManager.play_milestone()
					_show_toast("🎬 已切换至 100% 终局成品预览！前方为专属别墅与高空观光轨道，按 O 看满级 3D 星系！", Color("#f472b6"))
			KEY_E:
				if in_station:
					if astronaut.global_position.distance_to(station_interior.terminal_world_pos) <= 5.5:
						_open_trade_market()
					else:
						_show_toast("请走到大厅前方的绿色全息交易终端旁按 E 打开交易所！", Color("#34d399"))
				elif cam_mode == CameraMode.ASTRONAUT and not driving_rover:
					var near_tool: Dictionary = endgame_home.find_nearest_tool(astronaut.global_position, 4.2)
					if not near_tool.is_empty():
						_use_living_tool(near_tool)
					else:
						_try_astronaut_mine_nearest()
			KEY_F:
				if not in_station and cam_mode == CameraMode.ASTRONAUT:
					_toggle_rover_driving()
			KEY_G:
				if in_station:
					if astronaut.global_position.distance_to(station_interior.return_pad_world_pos) <= 6.0:
						_start_return_to_planet()
					else:
						_show_toast("请走到大厅后方的蓝色返航登舰舱门旁按 G 乘星舰返回星球！", Color("#38bdf8"))
				elif cam_mode == CameraMode.ASTRONAUT and not driving_rover:
					_start_launch_to_station()
			KEY_C:
				if cam_mode == CameraMode.ASTRONAUT and not driving_rover:
					var skin_name: String = astronaut.cycle_character_skin()
					SfxManager.play_click()
					_show_toast("已切换角色外观：【%s】" % skin_name, Color("#38bdf8"))
			KEY_T:
				if absf(world.planet_spin_speed - 0.045) < 0.01:
					world.planet_spin_speed = 0.28
					_show_toast("☀ 星球自转加速 6x：快速欣赏日出日落与太空晨昏线！", Color("#fde047"))
				elif world.planet_spin_speed > 0.1:
					world.planet_spin_speed = 0.0
					_show_toast("⏸ 星球自转已暂停（再按 T 恢复常速）。", Color("#94a3b8"))
				else:
					world.planet_spin_speed = 0.045
					_show_toast("🌍 星球自转恢复常速（1x）。", Color("#38bdf8"))
				SfxManager.play_click()
			KEY_R:
				if selected_build_id != "":
					build_rot_steps = (build_rot_steps + 1) % 4
					SfxManager.play_click()
			KEY_ESCAPE:
				_cancel_build_mode()
				_selected_building_idx = -1
				_update_slot_panel()
			KEY_1: _on_build_card_pressed(GameData.BUILDING_ORDER[0])
			KEY_2: _on_build_card_pressed(GameData.BUILDING_ORDER[1])
			KEY_3: _on_build_card_pressed(GameData.BUILDING_ORDER[2])
			KEY_4: _on_build_card_pressed(GameData.BUILDING_ORDER[3])
			KEY_5: _on_build_card_pressed(GameData.BUILDING_ORDER[4])
			KEY_6: _on_build_card_pressed(GameData.BUILDING_ORDER[5])
			KEY_7: _on_road_button_pressed()

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if selected_build_id != "" or road_build_mode:
					_cancel_build_mode()
				else:
					_rmb_dragging = true
			else:
				_rmb_dragging = false
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if cam_mode == CameraMode.ASTRONAUT:
				surface_cam_dist = max(6.5, surface_cam_dist * 0.88)
			else:
				var alt: float = max(28.0, (orbit_dist - PlanetWorld.PLANET_RADIUS) * 0.82)
				orbit_dist = PlanetWorld.PLANET_RADIUS + alt
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if cam_mode == CameraMode.ASTRONAUT:
				surface_cam_dist = min(36.0, surface_cam_dist * 1.12)
			else:
				var alt: float = min(1550.0, (orbit_dist - PlanetWorld.PLANET_RADIUS) * 1.22)
				orbit_dist = PlanetWorld.PLANET_RADIUS + alt
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_world_left_click(event.position)

	elif event is InputEventMouseMotion and _rmb_dragging:
		if cam_mode == CameraMode.ASTRONAUT:
			surface_cam_yaw -= event.relative.x * 0.0055
			surface_cam_pitch = clampf(surface_cam_pitch + event.relative.y * 0.0045, 0.12, 1.15)
		else:
			orbit_yaw -= event.relative.x * 0.006
			orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.005, -1.35, 1.35)

func _toggle_camera_mode() -> void:
	if cam_mode == CameraMode.ASTRONAUT:
		cam_mode = CameraMode.GOD_VIEW
		astronaut.active_control = false
		rover.is_driven = false
		var actor_pos: Vector3 = rover.global_position if driving_rover else astronaut.global_position
		var dir: Vector3 = actor_pos.normalized()
		orbit_yaw = atan2(dir.x, dir.z)
		orbit_pitch = asin(clampf(dir.y, -0.995, 0.995))
		orbit_dist = PlanetWorld.PLANET_RADIUS + 85.0
		_btn_mode.text = "🧑‍🚀 地面视角 (Tab)"
		_show_toast("已进入【太空轨道上帝视角】：WASD 或右键 360° 环绕整颗星球，滚轮缩放，任意位置建造！", Color("#a78bfa"))
	else:
		cam_mode = CameraMode.ASTRONAUT
		astronaut.active_control = not driving_rover
		rover.is_driven = driving_rover
		surface_cam_dist = 15.0 if driving_rover else 10.5
		_btn_mode.text = "🛸 太空上帝视角 (Tab)"
		_show_toast("已返回地表视角！", Color("#38bdf8"))
	SfxManager.play_click()

## 纯动画自动发射前往远方空间站（无需任何飞行操作）
func _start_launch_to_station() -> void:
	if astronaut.global_position.distance_to(starship.global_position) > 10.5:
		SfxManager.play_error()
		_show_toast("请走近停靠在基地左侧的银色星舰再按 G 发射前往空间站！", Color("#fbbf24"))
		return
	_cancel_build_mode()
	in_ship_cutscene = true
	astronaut.active_control = false
	astronaut.visible = false
	starship.play_launch_sequence()
	SfxManager.play_milestone()
	_show_toast("🚀 星舰猛禽引擎点火！正在自动垂直发射前往远方轨道空间站...", Color("#38bdf8"))

func _on_ship_launch_finished() -> void:
	in_ship_cutscene = false
	in_station = true
	astronaut.interior_mode = true
	astronaut.global_position = station_interior.get_spawn_pos()
	astronaut.basis = Basis.IDENTITY
	astronaut.visible = true
	astronaut.active_control = true
	surface_cam_yaw = 0.0
	surface_cam_pitch = 0.28
	surface_cam_dist = 7.5
	camera.global_position = astronaut.global_position + Vector3(0, 3.2, 7.2)
	SfxManager.play_event()
	_show_toast("🛰️ 已抵达遥远的轨道空间站交易大厅！WASD 自由走动：前方绿台按 E 交易，后方蓝门按 G 返航！", Color("#34d399"))

## 纯动画自动返航着陆星球
func _start_return_to_planet() -> void:
	_trade_overlay.visible = false
	in_station = false
	in_ship_cutscene = true
	astronaut.interior_mode = false
	astronaut.active_control = false
	astronaut.visible = false
	starship.play_landing_sequence()
	SfxManager.play_milestone()
	_show_toast("🚀 星舰脱离空间站，正在执行垂直反推着陆返回星球基地...", Color("#38bdf8"))

func _on_ship_landing_finished() -> void:
	in_ship_cutscene = false
	var exit_dir: Vector3 = (starship.global_position + starship.global_transform.basis.x * 5.6).normalized()
	astronaut.global_position = world.get_exact_surface_point(exit_dir)
	astronaut.basis = PlanetWorld.make_surface_basis(exit_dir, Vector3.UP)
	astronaut.visible = true
	astronaut.active_control = true
	surface_cam_dist = 10.5
	SfxManager.play_upgrade()
	_show_toast("★ 星舰已稳稳着陆！按 I 键打开【货舱投放面板】，将买回来的水与动物投放到星球上！", Color("#34d399"))

func _toggle_rover_driving() -> void:
	if driving_rover:
		driving_rover = false
		rover.is_driven = false
		var exit_dir: Vector3 = (rover.global_position + rover.global_transform.basis.x * 2.8).normalized()
		astronaut.global_position = exit_dir * (world.get_surface_radius(exit_dir) + 0.8)
		astronaut.basis = PlanetWorld.make_surface_basis(exit_dir, -rover.global_transform.basis.z)
		astronaut.visible = true
		astronaut.active_control = true
		surface_cam_dist = 12.5
		SfxManager.play_click()
		_show_toast("已离开行星车，恢复宇航员探索。", Color("#38bdf8"))
	else:
		if astronaut.global_position.distance_to(rover.global_position) > 7.0:
			SfxManager.play_error()
			_show_toast("请走近 6 轮行星车再按 F 上车驾驶！", Color("#fbbf24"))
			return
		driving_rover = true
		astronaut.active_control = false
		astronaut.visible = false
		rover.is_driven = true
		surface_cam_dist = 15.5
		SfxManager.play_upgrade()
		_show_toast("🚙 已驾驶 6 轮行星车！绕整颗星球飙车，Shift 氮气加速，靠近矿脉自动采集！", Color("#38bdf8"))

func _physics_process(delta: float) -> void:
	_update_camera(delta)

func _process(delta: float) -> void:
	_time += delta
	if _mine_cd > 0.0:
		_mine_cd -= delta
	if _rover_mine_cd > 0.0:
		_rover_mine_cd -= delta

	# 道路移速加成
	astronaut.speed_bonus_mult = 1.35 if base_net.is_on_road(astronaut.global_position) else 1.0
	rover.speed_bonus_mult = 1.35 if base_net.is_on_road(rover.global_position) else 1.0

	# 行星车自动激光采矿
	if driving_rover and cam_mode == CameraMode.ASTRONAUT and _rover_mine_cd <= 0.0:
		var near_ore: Dictionary = world.find_nearest_ore(rover.global_position, 7.8)
		if not near_ore.is_empty():
			_rover_mine_cd = 0.55
			rover.fire_auto_miner(near_ore["pos"])
			var res: Dictionary = world.harvest_ore(near_ore)
			var mult: float = 1.0 + prestige_bonus
			minerals += float(res["minerals"]) * mult
			energy += float(res["energy"]) * mult
			specialty += float(res.get("specialty", 0.0)) * mult
			SfxManager.play_mine()

	# 外星殖民开发每 30 秒自动空投水/植物/动物舱到货舱
	var glacies_lv: int = int(colony_levels.get("glacies", 0))
	var gaia_lv: int = int(colony_levels.get("gaia", 0))
	if glacies_lv > 0 or gaia_lv > 0:
		airdrop_timer -= delta
		if airdrop_timer <= 0.0:
			airdrop_timer = 30.0
			var drops: Array[String] = []
			if glacies_lv > 0:
				var w_add: int = glacies_lv * 2
				cargo_items["water_tank"] = int(cargo_items["water_tank"]) + w_add
				drops.append("💧+%d 净水" % w_add)
			if gaia_lv > 0:
				var b_add: int = gaia_lv * 2
				var a_add: int = gaia_lv
				cargo_items["bio_pod"] = int(cargo_items["bio_pod"]) + b_add
				cargo_items["animal_pod"] = int(cargo_items["animal_pod"]) + a_add
				drops.append("🌿+%d 植物 · 🐾+%d 动物" % [b_add, a_add])
			if not drops.is_empty():
				_show_toast("📦 外星殖民站定期空投抵达货舱：%s" % " / ".join(drops), Color("#34d399"))
				if _deploy_overlay.visible:
					_rebuild_deploy_rows()

	# 深空危险威胁仅在开始开发恒星（dyson_nodes >= 1）后才会触发！
	if dyson_nodes >= 1:
		if active_threat.is_empty():
			threat_spawn_timer -= delta
			if threat_spawn_timer <= 0.0:
				_spawn_galaxy_threat()
				threat_spawn_timer = randf_range(68.0, 95.0)
		else:
			active_threat["timer"] = float(active_threat["timer"]) - delta
			if _galaxy_overlay.visible:
				_sync_galaxy_map_state()
			if float(active_threat["timer"]) <= 0.0:
				_resolve_galaxy_threat(false)

	# 定时刷新星际市场行情
	market_timer -= delta
	if market_timer <= 0.0:
		market_timer = 45.0
		_refresh_market_prices()
		if _trade_overlay.visible:
			_rebuild_trade_rows()

	_update_build_preview()
	_animate_buildings(delta)
	base_net.update_network(delta, rate_energy < 0.0 and energy < 1.0)

	if solar_flare_timer > 0.0:
		solar_flare_timer = max(0.0, solar_flare_timer - delta)
		if solar_flare_timer <= 0.0:
			_recalc_rates()
			_show_toast("恒星耀斑结束，能源恢复常态产出。", Color("#94a3b8"))

	credits = max(0.0, credits + rate_credits * delta)
	energy = max(0.0, energy + rate_energy * delta)
	minerals = max(0.0, minerals + rate_minerals * delta)
	oxygen = max(0.0, oxygen + rate_oxygen * delta)
	biomass = max(0.0, biomass + rate_biomass * delta)
	specialty = max(0.0, specialty + rate_specialty * delta)

	var progress: float = _get_terra_progress()
	var atmo: float = clampf(oxygen / (TARGET_OXYGEN * 0.65), 0.0, 1.0)
	var water: float = clampf((0.88 if ocean_surface_applied else 0.0) + water_bonus, 0.0, 1.0)
	var green: float = 1.0 if flora_surface_applied else clampf(biomass / (TARGET_BIOMASS * 2.5), 0.0, 0.35)
	var bio_scale: float = _get_oxygen_bio_scale()
	world.update_terra_visuals(delta, atmo, water, green, bio_scale)

	# 氧气越多，动植物体型越大（平滑实时成长）
	for a in animals:
		if is_instance_valid(a["node"]):
			a["node"].target_growth_scale = bio_scale
	for b in buildings:
		if b["id"] == "biodome" and is_instance_valid(b["node"]):
			var b_node: Node3D = b["node"]
			var flora: Node3D = b_node.get_node_or_null("FloraGroup") as Node3D
			if flora != null:
				var f_s: float = clampf(0.75 + (bio_scale - 0.85) * 0.48, 0.75, 1.68)
				flora.scale = flora.scale.lerp(Vector3(f_s, f_s, f_s), min(1.0, delta * 2.2))

	var stage: Dictionary = GameData.get_stage_info(progress)
	if stage["name"] != last_stage_name:
		last_stage_name = stage["name"]
		SfxManager.play_milestone()
		_show_toast("★ 星球演化至新阶段：【%s】%s" % [stage["name"], stage["subtitle"]], Color("#34d399"))
		if progress >= 1.0 and not victory_shown:
			victory_shown = true
			_open_victory_panel()

	if active_event.is_empty() and not _victory_overlay.visible:
		event_timer -= delta
		if event_timer <= 0.0:
			_trigger_random_event()
			event_timer = randf_range(50.0, 75.0)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast_panel.modulate.a = clampf(_toast_timer / 0.6, 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	save_timer -= delta
	if save_timer <= 0.0:
		save_timer = 15.0
		_save_game()

	_refresh_ui()

func _update_camera(delta: float) -> void:
	if in_ship_cutscene:
		# 电影级发射/着陆仰拍跟踪镜头
		var up_s: Vector3 = starship.home_dir
		var b_s: Basis = PlanetWorld.make_surface_basis(up_s, Vector3.UP)
		var base_surf: Vector3 = world.get_exact_surface_point(up_s)
		var cam_pos: Vector3 = base_surf + b_s.x * 22.0 + b_s.z * 26.0 + up_s * 12.0
		camera.global_position = camera.global_position.lerp(cam_pos, min(1.0, delta * 5.0))
		camera.look_at(starship.global_position + up_s * 5.5, up_s)
		return

	if in_station:
		# 空间站大厅内部第三人称自由漫步相机（随人物朝向柔和自动跟随！）
		var up_in := Vector3.UP
		if not _rmb_dragging and astronaut.is_moving_horizontally():
			surface_cam_yaw = lerp_angle(surface_cam_yaw, astronaut.get_model_yaw(), min(1.0, delta * 2.4))
		var yaw_rot := Basis(up_in, surface_cam_yaw)
		var back_dir: Vector3 = (yaw_rot * Vector3.BACK).normalized()
		var look_target: Vector3 = astronaut.global_position + Vector3(0, 1.55, 0)
		var desired_pos: Vector3 = look_target + back_dir * (surface_cam_dist * cos(surface_cam_pitch)) + up_in * (surface_cam_dist * sin(surface_cam_pitch))
		desired_pos.y = clampf(desired_pos.y, station_interior.global_position.y + 1.2, station_interior.global_position.y + 6.4)
		camera.global_position = camera.global_position.lerp(desired_pos, min(1.0, delta * 10.0))
		camera.look_at(look_target, up_in)
		astronaut.camera_ref_basis = camera.global_transform.basis
		return

	if cam_mode == CameraMode.ASTRONAUT:
		var actor: Node3D = rover if driving_rover else astronaut
		var up_dir: Vector3 = actor.global_position.normalized()
		var base_b: Basis = actor.global_transform.basis
		if not _rmb_dragging:
			if driving_rover:
				surface_cam_yaw = lerp_angle(surface_cam_yaw, 0.0, min(1.0, delta * 3.8))
			elif astronaut.is_moving_horizontally():
				# 镜头柔和自动随人物奔跑朝向转动，随时仍可右键自由环视！
				surface_cam_yaw = lerp_angle(surface_cam_yaw, astronaut.get_model_yaw(), min(1.0, delta * 2.2))
		var yaw_rot: Basis = Basis(up_dir, surface_cam_yaw)
		var back_dir: Vector3 = (yaw_rot * base_b.z).normalized()

		var look_target: Vector3 = actor.global_position + up_dir * 1.65
		var desired_pos: Vector3 = look_target + back_dir * (surface_cam_dist * cos(surface_cam_pitch)) + up_dir * (surface_cam_dist * sin(surface_cam_pitch))
		camera.global_position = camera.global_position.lerp(desired_pos, min(1.0, delta * 9.0))
		camera.look_at(look_target, up_dir)
		astronaut.camera_ref_basis = camera.global_transform.basis
	else:
		# 太空轨道上帝视角：按离地高度自适应旋转速度（低轨精细规划基地，高轨环绕整颗巨星！）
		var alt_ratio: float = clampf((orbit_dist - PlanetWorld.PLANET_RADIUS) / 850.0, 0.04, 1.5)
		var rot_spd: float = 0.85 * alt_ratio
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			orbit_yaw -= rot_spd * delta
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			orbit_yaw += rot_spd * delta
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			orbit_pitch = clampf(orbit_pitch + rot_spd * 0.85 * delta, -1.52, 1.52)
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			orbit_pitch = clampf(orbit_pitch - rot_spd * 0.85 * delta, -1.52, 1.52)

		var orbit_dir := Vector3(
			cos(orbit_pitch) * sin(orbit_yaw),
			sin(orbit_pitch),
			cos(orbit_pitch) * cos(orbit_yaw)
		).normalized()
		var desired_pos: Vector3 = orbit_dir * orbit_dist
		camera.global_position = camera.global_position.lerp(desired_pos, min(1.0, delta * 7.5))
		camera.look_at(Vector3.ZERO, Vector3.UP)

func _raycast_mouse(screen_pos: Vector2) -> Dictionary:
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + camera.project_ray_normal(screen_pos) * 3200.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [astronaut.get_rid(), rover.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _update_build_preview() -> void:
	if (selected_build_id == "" and not road_build_mode) or _preview_node == null:
		return
	var hit: Dictionary = _raycast_mouse(get_viewport().get_mouse_position())
	if hit.is_empty():
		_preview_node.visible = false
		_preview_valid = false
		return

	var pos: Vector3 = hit["position"]
	var dir: Vector3 = pos.normalized()
	var surf_pos: Vector3 = world.get_surface_point(dir)
	_preview_pos = surf_pos

	var base_b: Basis = PlanetWorld.make_surface_basis(dir, Vector3.FORWARD)
	base_b = base_b.rotated(dir, float(build_rot_steps) * (PI * 0.5))
	_preview_node.visible = true
	_preview_node.position = surf_pos
	_preview_node.basis = base_b

	var valid: bool = world.is_buildable(surf_pos)
	for b in buildings:
		if surf_pos.distance_to(b["pos"]) < 4.5:
			valid = false
			break
	if road_build_mode and base_net.has_road_near(surf_pos, 3.3):
		valid = false
	if cam_mode == CameraMode.ASTRONAUT:
		var actor_pos: Vector3 = rover.global_position if driving_rover else astronaut.global_position
		if surf_pos.distance_to(actor_pos) > 22.0:
			valid = false
	_preview_valid = valid

	var tint: Color = Color(0.2, 0.95, 0.6, 0.45) if valid else Color(0.98, 0.25, 0.35, 0.50)
	for c in _preview_node.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = c.material_override
			m.albedo_color = tint
			m.emission = tint

func _handle_world_left_click(screen_pos: Vector2) -> void:
	if road_build_mode:
		if _preview_valid:
			if minerals >= 5.0:
				minerals -= 5.0
				base_net.place_road(_preview_pos, -camera.global_transform.basis.z)
				SfxManager.play_build()
				_save_game()
			else:
				SfxManager.play_error()
				_show_toast("铺设道路需要 ⛏️5 钛矿！", Color("#f43f5e"))
		else:
			SfxManager.play_error()
		return

	if selected_build_id != "":
		if _preview_valid:
			_try_build_at(_preview_pos, selected_build_id, build_rot_steps)
		else:
			SfxManager.play_error()
			_show_toast("此处无法建造（请避开深海、已有设施或过远位置，或按 Tab 进入太空上帝视角）。", Color("#f43f5e"))
		return

	var hit: Dictionary = _raycast_mouse(screen_pos)
	if hit.is_empty():
		_selected_building_idx = -1
		_update_slot_panel()
		return

	var col: Object = hit["collider"]
	var ore: Dictionary = world.find_ore_by_collider(col)
	if not ore.is_empty():
		if cam_mode == CameraMode.ASTRONAUT and not driving_rover:
			if astronaut.global_position.distance_to(ore["pos"]) <= 9.5:
				_execute_mine_ore(ore)
			else:
				_show_toast("距离矿脉太远！请走近后按 E 或点击采集。", Color("#fbbf24"))
		else:
			_show_toast("手动采矿请切换到地面宇航员视角（或开行星车靠近自动采矿）。", Color("#38bdf8"))
		return

	for i in range(buildings.size()):
		var b: Dictionary = buildings[i]
		if is_instance_valid(b["node"]):
			var b_node: Node3D = b["node"]
			var hb: Node = b_node.get_node_or_null("HitBody")
			if hb == col:
				_selected_building_idx = i
				SfxManager.play_click()
				_update_slot_panel()
				return

	_selected_building_idx = -1
	_update_slot_panel()

func _try_astronaut_mine_nearest() -> void:
	var ore: Dictionary = world.find_nearest_ore(astronaut.global_position, 6.8)
	if ore.is_empty():
		_show_toast("附近没有可采集的矿脉或蓝晶，请走近发光矿脉按 E。", Color("#94a3b8"))
		return
	_execute_mine_ore(ore)

func _execute_mine_ore(ore: Dictionary) -> void:
	if _mine_cd > 0.0:
		return
	_mine_cd = 0.28
	astronaut.fire_mining_beam(ore["pos"])
	var res: Dictionary = world.harvest_ore(ore)
	var mult: float = 1.0 + prestige_bonus
	var dm: float = float(res["minerals"]) * mult
	var de: float = float(res["energy"]) * mult
	var ds: float = float(res.get("specialty", 0.0)) * mult
	minerals += dm
	energy += de
	specialty += ds
	SfxManager.play_mine()
	if bool(res.get("is_specialty", false)):
		var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
		_show_toast("💎 采集本星特产【%s】+%d！（附带 ⚡+%d ⛏️+%d）" % [spec_cfg["name"], int(round(ds)), int(round(de)), int(round(dm))], spec_cfg["color"])
	elif res["is_crystal"]:
		_show_toast("采集蓝晶矿簇：⚡+%d 能源，⛏️+%d 钛矿" % [int(round(de)), int(round(dm))], Color("#38bdf8"))
	else:
		_show_toast("采集富钛矿脉：⛏️+%d 钛矿" % int(round(dm)), Color("#fbbf24"))

func _try_build_at(world_pos: Vector3, bid: String, rot_steps: int) -> void:
	var cfg: Dictionary = GameData.BUILDINGS[bid]
	if _get_terra_progress() < float(cfg["unlock_progress"]):
		SfxManager.play_error()
		_show_toast("改造度达到 %d%% 解锁【%s】" % [int(cfg["unlock_progress"] * 100), cfg["name"]], Color("#f43f5e"))
		return
	var cm: float = float(cfg["cost_minerals"])
	var ce: float = float(cfg["cost_energy"])
	if minerals < cm or energy < ce:
		SfxManager.play_error()
		_show_toast("资源不足！需要 ⛏️%d 钛矿 / ⚡%d 能源" % [int(cm), int(ce)], Color("#f43f5e"))
		return

	minerals -= cm
	energy -= ce
	_spawn_building_instance(world_pos.normalized(), bid, 1, rot_steps)
	base_net.rebuild_power_lines(buildings)
	SfxManager.play_build()
	_recalc_rates()
	_save_game()
	if bid == "drill":
		var crater: Dictionary = world.get_crater_at(world_pos)
		if not crater.is_empty():
			if bool(crater.get("is_specialty", false)):
				var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
				_show_toast("💎 已在【%s】部署自动采矿机！开始全自动开采本星特产【%s】！" % [crater["name"], spec_cfg["name"]], spec_cfg["color"])
			elif bool(crater["is_crystal"]):
				_show_toast("★ 已在【%s】部署自动采矿机！钛矿产出 x2.5 + 额外蓝晶供能！" % crater["name"], Color("#38bdf8"))
			else:
				_show_toast("★ 已在【%s】部署自动采矿机！触发富矿脉 x2.5 超高速自动采矿！" % crater["name"], Color("#fde047"))

func _spawn_building_instance(dir: Vector3, bid: String, level: int, rot_steps: int, replace_idx: int = -1) -> void:
	var n_dir: Vector3 = dir.normalized()
	var surf_pos: Vector3 = world.get_surface_point(n_dir) - n_dir * 0.12
	var node: Node3D = BuildingFactory.create_building(bid, level)
	node.position = surf_pos
	var b_basis: Basis = PlanetWorld.make_surface_basis(n_dir, Vector3.FORWARD)
	node.basis = b_basis.rotated(n_dir, float(rot_steps) * (PI * 0.5))
	_buildings_root.add_child(node)

	var entry: Dictionary = {
		"id": bid,
		"level": level,
		"rot": rot_steps,
		"dir": n_dir,
		"pos": surf_pos,
		"crater": world.get_crater_at(surf_pos),
		"node": node
	}
	if replace_idx >= 0 and replace_idx < buildings.size():
		if is_instance_valid(buildings[replace_idx]["node"]):
			buildings[replace_idx]["node"].queue_free()
		buildings[replace_idx] = entry
	else:
		buildings.append(entry)

func _animate_buildings(delta: float) -> void:
	for i in range(buildings.size()):
		var b: Dictionary = buildings[i]
		if not is_instance_valid(b["node"]):
			continue
		var b_node: Node3D = b["node"]
		var anim: Node3D = b_node.get_node_or_null("AnimPart") as Node3D
		if anim == null:
			continue
		match b["id"]:
			"solar":
				anim.rotation.y = sin(_time * 0.5 + float(i)) * 0.25
			"drill":
				anim.position.y = 1.65 + sin(_time * 9.0 + float(i)) * 0.22
			"oxygen":
				anim.rotation.y += delta * 4.5
			"thermal":
				var s: float = 0.92 + 0.14 * sin(_time * 3.8 + float(i))
				anim.scale = Vector3(s, s, s)
			"biodome":
				anim.rotation.y += delta * 0.8
			"orbital":
				anim.rotation.y += delta * 1.6
				anim.position.y = 3.65 + sin(_time * 2.4) * 0.18
			"resort":
				anim.rotation.y += delta * 1.2
			"tradeport":
				anim.rotation.y += delta * 2.4

func _on_build_card_pressed(bid: String) -> void:
	var cfg: Dictionary = GameData.BUILDINGS[bid]
	if _get_terra_progress() < float(cfg["unlock_progress"]):
		SfxManager.play_error()
		_show_toast("改造度达到 %d%% 解锁【%s】" % [int(cfg["unlock_progress"] * 100), cfg["name"]], Color("#f43f5e"))
		return
	if selected_build_id == bid:
		_cancel_build_mode()
		return
	road_build_mode = false
	selected_build_id = bid
	if _preview_node != null:
		_preview_node.queue_free()
	_preview_node = BuildingFactory.create_preview_mesh(bid)
	add_child(_preview_node)
	SfxManager.play_click()
	_show_toast("建造模式：【%s】— 左键放置在星球表面，R 旋转，右键取消" % cfg["name"], cfg["color"])

func _on_road_button_pressed() -> void:
	if road_build_mode:
		_cancel_build_mode()
		return
	selected_build_id = ""
	road_build_mode = true
	if _preview_node != null:
		_preview_node.queue_free()
	_preview_node = Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.85, 0.16, 3.85)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.9, 1.0, 0.48)
	m.emission_enabled = true
	m.emission = Color("#38bdf8")
	m.emission_energy_multiplier = 1.6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.position.y = 0.08
	_preview_node.add_child(mi)
	add_child(_preview_node)
	SfxManager.play_click()
	_show_toast("道路铺设模式（⛏️5/格）：左键在球面连续铺路（移速 +35%），右键取消", Color("#38bdf8"))

func _cancel_build_mode() -> void:
	selected_build_id = ""
	road_build_mode = false
	if _preview_node != null:
		_preview_node.queue_free()
		_preview_node = null

func _on_upgrade_pressed() -> void:
	if _selected_building_idx < 0 or _selected_building_idx >= buildings.size():
		return
	var b: Dictionary = buildings[_selected_building_idx]
	var cfg: Dictionary = GameData.BUILDINGS[b["id"]]
	var lv: int = int(b["level"])
	if lv >= int(cfg["max_level"]):
		return
	var cost: Dictionary = GameData.get_upgrade_cost(b["id"], lv)
	if minerals < cost["minerals"] or energy < cost["energy"]:
		SfxManager.play_error()
		_show_toast("升级资源不足！需要 ⛏️%d / ⚡%d" % [cost["minerals"], cost["energy"]], Color("#f43f5e"))
		return
	minerals -= float(cost["minerals"])
	energy -= float(cost["energy"])
	_spawn_building_instance(b["dir"], b["id"], lv + 1, int(b["rot"]), _selected_building_idx)
	base_net.rebuild_power_lines(buildings)
	SfxManager.play_upgrade()
	_recalc_rates()
	_update_slot_panel()
	_save_game()

func _on_demolish_pressed() -> void:
	if _selected_building_idx < 0 or _selected_building_idx >= buildings.size():
		return
	var b: Dictionary = buildings[_selected_building_idx]
	var cfg: Dictionary = GameData.BUILDINGS[b["id"]]
	var refund: int = int(round(float(cfg["cost_minerals"]) * 0.6 * float(b["level"])))
	minerals += float(refund)
	if is_instance_valid(b["node"]):
		b["node"].queue_free()
	buildings.remove_at(_selected_building_idx)
	_selected_building_idx = -1
	base_net.rebuild_power_lines(buildings)
	SfxManager.play_demolish()
	_show_toast("已拆除【%s】，回收 ⛏️%d 钛矿" % [cfg["name"], refund], Color("#fb923c"))
	_recalc_rates()
	_update_slot_panel()
	_save_game()

func _get_terra_progress() -> float:
	var ox_p: float = clampf(oxygen / TARGET_OXYGEN, 0.0, 1.0)
	var bio_p: float = clampf(biomass / TARGET_BIOMASS, 0.0, 1.0)
	return clampf(ox_p * 0.48 + bio_p * 0.52, 0.0, 1.0)

func _get_oxygen_bio_scale() -> float:
	var atmo_cfg: Dictionary = GameData.get_atmosphere(active_atmosphere)
	var max_s: float = float(atmo_cfg.get("max_size", 2.15))
	var ratio: float = clampf(oxygen / 900.0, 0.0, 1.0)
	return lerpf(0.85, max_s, ratio)

func _recalc_rates() -> void:
	var e_gen: float = 0.0
	var e_use: float = 0.0
	var m_gen: float = 0.0
	var o_gen: float = 0.0
	var b_gen: float = 0.0
	var s_gen: float = 0.0
	var c_gen: float = 0.0
	var lab_bonus: float = 0.0
	var drone_total: int = 0
	var bio_scale: float = _get_oxygen_bio_scale()

	for b in buildings:
		var cfg: Dictionary = GameData.BUILDINGS[b["id"]]
		var mult: float = GameData.get_level_multiplier(int(b["level"]))
		var pe: float = float(cfg["prod_energy"]) * mult
		var pm: float = float(cfg["prod_minerals"]) * mult
		# 深层采矿机建在富矿陨石坑内：特产坑自动采特产、蓝晶坑抽能、富钛坑 x2.5！
		if b["id"] == "drill":
			var crater: Dictionary = b.get("crater", {})
			if not crater.is_empty():
				if bool(crater.get("is_specialty", false)):
					s_gen += 1.8 * mult
					pm *= 1.5
				elif bool(crater.get("is_crystal", false)):
					pm *= 2.5
					pe += 6.0 * mult
				else:
					pm *= 2.5
		if pe >= 0.0:
			e_gen += pe
		else:
			e_use += absf(pe)
		m_gen += pm
		o_gen += float(cfg["prod_oxygen"]) * mult
		b_gen += float(cfg["prod_biomass"]) * mult
		if cfg.has("prod_credits"):
			var pc: float = float(cfg["prod_credits"]) * mult
			if b["id"] == "resort":
				pc += float(animals.size()) * 3.0 * bio_scale * mult
			c_gen += pc
		if cfg.has("efficiency_bonus"):
			lab_bonus += float(cfg["efficiency_bonus"]) * float(b["level"])
			drone_total += int(b["level"])

	# ☀️ 恒星戴森环能源收集与并网售电收益
	e_gen += float(dyson_nodes) * 15.0
	c_gen += float(dyson_nodes) * 350000.0
	world.set_dyson_nodes(dyson_nodes)

	# 🪐 其他星球殖民开发收益
	for col_cfg in GameData.COLONY_PLANETS:
		var lv: int = int(colony_levels.get(col_cfg["id"], 0))
		if lv > 0:
			c_gen += float(col_cfg["credits_per_lv"]) * float(lv)
			m_gen += float(col_cfg["minerals_per_lv"]) * float(lv)
			e_gen += float(col_cfg["energy_per_lv"]) * float(lv)

	if solar_flare_timer > 0.0:
		e_gen *= 2.0

	var atmo_cfg: Dictionary = GameData.get_atmosphere(active_atmosphere)
	var total_mult: float = 1.0 + lab_bonus + prestige_bonus
	var net_e: float = e_gen * total_mult * float(atmo_cfg["energy_mult"]) - e_use
	var power_factor: float = 0.55 if (net_e < 0.0 and energy <= 0.5) else 1.0

	rate_credits = c_gen * total_mult * power_factor
	rate_energy = net_e
	rate_minerals = m_gen * total_mult * power_factor
	rate_oxygen = o_gen * total_mult * power_factor * float(atmo_cfg["ox_mult"])
	rate_biomass = b_gen * total_mult * power_factor * float(atmo_cfg["bio_mult"])
	rate_specialty = s_gen * total_mult * power_factor
	world.set_drone_count(drone_total)

func _on_catalyze_pressed() -> void:
	var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
	if specialty < 15.0:
		SfxManager.play_error()
		_show_toast("需要 💎15 单位【%s】才可启动星球特产催化！" % spec_cfg["name"], Color("#f43f5e"))
		return
	specialty -= 15.0
	oxygen += 120.0
	biomass += 100.0
	energy += 45.0
	SfxManager.play_milestone()
	_show_toast("★ 释放【%s】高能催化！💨+120 氧气，🌿+100 生态，⚡+45 能源！" % spec_cfg["name"], spec_cfg["color"])
	_save_game()

func _trigger_random_event() -> void:
	active_event = GameData.EVENTS[randi() % GameData.EVENTS.size()]
	_event_title.text = "◈ 星际讯号：" + active_event["title"]
	_event_desc.text = active_event["desc"]
	_event_btn_a.text = active_event["choice_a"]
	_event_btn_b.text = active_event["choice_b"]
	_event_overlay.visible = true
	SfxManager.play_event()

func _on_event_choice(choice: int) -> void:
	if active_event.is_empty():
		return
	match active_event["id"]:
		"solar_flare":
			if choice == 0:
				solar_flare_timer = 20.0
				_recalc_rates()
				_show_toast("⚡ 恒星耀斑吸收中！能源产出翻倍 20 秒！", Color("#fde047"))
			else:
				minerals += 45.0
				_show_toast("护盾稳态运行，回收 ⛏️45 钛矿。", Color("#38bdf8"))
		"ancient_probe":
			if choice == 0:
				oxygen += 80.0
				biomass += 60.0
				_show_toast("解析成功！💨+80 氧气，🌿+60 生态！", Color("#34d399"))
			else:
				minerals += 120.0
				energy += 40.0
				_show_toast("拆解完成！⛏️+120 钛矿，⚡+40 能源！", Color("#f59e0b"))
		"ice_comet":
			if choice == 0:
				biomass += 110.0
				oxygen += 40.0
				_show_toast("彗星降雨滋润地表！🌿+110 生态，💨+40 氧气！", Color("#34d399"))
			else:
				energy += 90.0
				minerals += 50.0
				_show_toast("冰核发电完成！⚡+90 能源，⛏️+50 钛矿！", Color("#38bdf8"))
		"meteor_vein":
			if choice == 0 and energy >= 25.0:
				energy -= 25.0
				minerals += 150.0
				_show_toast("牵引光束大丰收！⛏️+150 钛矿！", Color("#fde047"))
			else:
				minerals += 55.0
				_show_toast("保守拦截成功，获得 ⛏️+55 钛矿。", Color("#38bdf8"))
	active_event = {}
	_event_overlay.visible = false
	SfxManager.play_upgrade()
	_save_game()

func _open_victory_panel() -> void:
	_victory_desc.text = "恭喜总工程师！\n你已成功将整颗 3D 星球 KEPLER-%02d 改造为生机勃勃的【星核花园】！\n\n你可以继续留在这颗星球上自由扩建，或跃迁至下一颗荒芜星球（永久获得 +25% 产出加成）。" % planet_index
	_victory_overlay.visible = true

func _warp_to_next_planet() -> void:
	planet_index += 1
	prestige_bonus += 0.25
	planet_seed = randf_range(1.0, 99.0)
	_reset_planet()
	_victory_overlay.visible = false
	SfxManager.play_milestone()
	_show_toast("★ 已跃迁至新星球 KEPLER-%02d！永久加成 +%d%%" % [planet_index, int(prestige_bonus * 100)], Color("#a78bfa"))
	_save_game()

func _reset_planet() -> void:
	energy = 40.0
	minerals = 75.0
	oxygen = 0.0
	biomass = 0.0
	specialty = 0.0
	water_bonus = 0.0
	flora_surface_applied = false
	ocean_surface_applied = false
	_ocean_fish_spawned = false
	endgame_home_built = false
	endgame_home.clear_endgame()
	solar_flare_timer = 0.0
	victory_shown = false
	last_stage_name = "荒芜死星"
	_cancel_build_mode()
	_selected_building_idx = -1
	for b in buildings:
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	buildings.clear()
	for a in animals:
		if is_instance_valid(a["node"]):
			a["node"].queue_free()
	animals.clear()
	base_net.clear_all()
	world.reset_world_seed(planet_seed, planet_index)
	driving_rover = false
	in_station = false
	in_ship_cutscene = false
	astronaut.interior_mode = false
	rover.is_driven = false
	astronaut.visible = true
	astronaut.active_control = (cam_mode == CameraMode.ASTRONAUT)
	_place_actors_at_north_pole()
	_recalc_rates()
	_update_slot_panel()

func _show_toast(msg: String, color: Color) -> void:
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", color)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = 4.5

func _update_slot_panel() -> void:
	if _selected_building_idx < 0 or _selected_building_idx >= buildings.size():
		_slot_panel.visible = false
		return
	var b: Dictionary = buildings[_selected_building_idx]
	var cfg: Dictionary = GameData.BUILDINGS[b["id"]]
	var lv: int = int(b["level"])
	var max_lv: int = int(cfg["max_level"])
	var mult: float = GameData.get_level_multiplier(lv)

	_slot_title.text = "%s  Lv.%d" % [cfg["name"], lv]
	_slot_title.add_theme_color_override("font_color", cfg["color"])
	_slot_desc.text = cfg["desc"]

	var lines: Array[String] = []
	var eff_e: float = float(cfg["prod_energy"]) * mult
	var eff_m: float = float(cfg["prod_minerals"]) * mult
	if b["id"] == "drill":
		var crater: Dictionary = b.get("crater", {})
		if not crater.is_empty():
			if bool(crater.get("is_specialty", false)):
				var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
				eff_m *= 1.5
				lines.append("💎 特产开采：%s" % crater["name"])
				lines.append("💎 %s: +%.1f/s" % [spec_cfg["name"], 1.8 * mult])
			elif bool(crater.get("is_crystal", false)):
				eff_m *= 2.5
				eff_e += 6.0 * mult
				lines.append("★ 富矿加成：%s (x2.5 + 抽能)" % crater["name"])
			else:
				eff_m *= 2.5
				lines.append("★ 富矿加成：%s (自动采矿 x2.5)" % crater["name"])
		else:
			lines.append("提示：建在光柱矿坑内可享 2.5x/特产自动开采")
	if eff_e != 0.0:
		lines.append("⚡ 能源: %+.1f/s" % eff_e)
	if eff_m != 0.0:
		lines.append("⛏️ 钛矿: %+.1f/s" % eff_m)
	if cfg["prod_oxygen"] != 0.0:
		lines.append("💨 氧气: %+.1f/s" % (float(cfg["prod_oxygen"]) * mult))
	if cfg["prod_biomass"] != 0.0:
		lines.append("🌿 生态: %+.1f/s" % (float(cfg["prod_biomass"]) * mult))
	if cfg.has("prod_credits"):
		var pc_show: float = float(cfg["prod_credits"]) * mult
		if b["id"] == "resort":
			pc_show += float(animals.size()) * 3.0 * _get_oxygen_bio_scale() * mult
			lines.append("🐾 观光加成: %d只动物 (x%.2f体型)" % [animals.size(), _get_oxygen_bio_scale()])
		lines.append("💰 星币收益: +%.1f/s" % pc_show)
	if cfg.has("efficiency_bonus"):
		lines.append("✨ 全星效率: +%d%%" % int(float(cfg["efficiency_bonus"]) * lv * 100))
	_slot_stats.text = "\n".join(lines)

	if lv >= max_lv:
		_btn_upgrade.text = "已达最高等级"
		_btn_upgrade.disabled = true
	else:
		var cost: Dictionary = GameData.get_upgrade_cost(b["id"], lv)
		_btn_upgrade.text = "升级 Lv.%d (⛏️%d ⚡%d)" % [lv + 1, cost["minerals"], cost["energy"]]
		_btn_upgrade.disabled = (minerals < cost["minerals"] or energy < cost["energy"])

	var refund: int = int(round(float(cfg["cost_minerals"]) * 0.6 * float(lv)))
	_btn_demolish.text = "拆除回收 (+%d 钛矿)" % refund
	_slot_panel.visible = true

func _refresh_ui() -> void:
	_lbl_credits.text = "💰 %s (+%s/s)" % [_fmt_big(credits), _fmt_big(rate_credits)] if rate_credits > 0.0 else ("💰 %s" % _fmt_big(credits))
	if _btn_galaxy != null:
		if not active_threat.is_empty():
			_btn_galaxy.text = "⚠️ 危险 %ds (O)" % int(ceil(float(active_threat["timer"])))
			_btn_galaxy.modulate = Color(1.3, 0.55, 0.55, 1.0)
		else:
			_btn_galaxy.text = "☀️ 星系/防御 (O)"
			_btn_galaxy.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_lbl_energy.text = "⚡ %d (%+.1f/s)" % [int(energy), rate_energy]
	_lbl_energy.add_theme_color_override("font_color", Color("#f43f5e") if (rate_energy < 0.0 and energy < 1.0) else Color("#38bdf8"))
	_lbl_minerals.text = "⛏️ %d (%+.1f/s)" % [int(minerals), rate_minerals]
	_lbl_oxygen.text = "💨 %d (%+.1f/s)" % [int(oxygen), rate_oxygen]
	_lbl_biomass.text = "🌿 %d (%+.1f/s)" % [int(biomass), rate_biomass]
	var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
	_lbl_specialty.text = "💎 %s %d (%+.1f/s)" % [spec_cfg["name"], int(specialty), rate_specialty]
	_lbl_specialty.add_theme_color_override("font_color", spec_cfg["color"])
	_btn_catalyze.disabled = specialty < 15.0
	_btn_catalyze.modulate = Color(1.15, 1.15, 1.15, 1.0) if specialty >= 15.0 else Color(0.65, 0.65, 0.72, 0.75)

	var progress: float = _get_terra_progress()
	var stage: Dictionary = GameData.get_stage_info(progress)
	var actor_pos: Vector3 = rover.global_position if driving_rover else astronaut.global_position
	var sun_el: float = world.get_sun_elevation_at(actor_pos)
	var day_txt: String = "☀ 白昼" if sun_el > 0.12 else ("🌇 晨昏" if sun_el > -0.10 else "🌙 黑夜")
	_lbl_planet_title.text = "KEPLER-%02d · %s" % [planet_index, day_txt]
	_lbl_stage.text = "阶段：%s" % stage["name"]
	_progress_bar.value = progress * 100.0
	_lbl_progress_pct.text = "%.1f%%" % (progress * 100.0)

	if in_ship_cutscene:
		_lbl_hint.text = "🚀 星舰自动航行过场动画中，请欣赏发射/着陆奇观..."
	elif in_station:
		_lbl_hint.text = "🛰️ 轨道空间站交易大厅：WASD 自由走动 · 走近前方绿色全息台按 E 买卖物资 · 走近后方蓝门按 G 返回星球"
	elif cam_mode == CameraMode.ASTRONAUT:
		if driving_rover:
			_lbl_hint.text = "🚙 球面飙车中：W/S 加速 · A/D 转向 · Shift 氮气加速 · 靠近矿脉自动采集 · F 下车 · Tab 太空视角"
		else:
			_lbl_hint.text = "🧑‍🚀 探索：WASD 跑 · E 采矿 · F 行星车 · G 乘星舰去空间站 · I 投放水/动物 · C 换角色 · Tab 太空视角"
	else:
		_lbl_hint.text = "🛸 太空上帝视角：WASD/右键 环绕星球 · 滚轮缩放 · T 调自转速 · 1~6 建造 · 7 铺路 · Tab 返回"

	if _btn_road != null:
		_btn_road.modulate = Color(1.25, 1.25, 1.25, 1.0) if road_build_mode else Color(1.0, 1.0, 1.0, 1.0)

	for i in range(GameData.BUILDING_ORDER.size()):
		var bid: String = GameData.BUILDING_ORDER[i]
		var btn: Button = _build_buttons[bid]
		var cfg: Dictionary = GameData.BUILDINGS[bid]
		var unlocked: bool = progress >= float(cfg["unlock_progress"])
		var can_afford: bool = minerals >= float(cfg["cost_minerals"]) and energy >= float(cfg["cost_energy"])
		if not unlocked:
			btn.text = "[%d] %s\n🔒 需改造 %d%%" % [i + 1, cfg["name"], int(cfg["unlock_progress"] * 100)]
			btn.modulate = Color(0.55, 0.6, 0.7, 0.72)
		else:
			var cost_txt: String = "⛏️%d" % int(cfg["cost_minerals"])
			if int(cfg["cost_energy"]) > 0:
				cost_txt += " ⚡%d" % int(cfg["cost_energy"])
			btn.text = "[%d] %s\n%s" % [i + 1, cfg["name"], cost_txt]
			if selected_build_id == bid:
				btn.modulate = Color(1.25, 1.25, 1.25, 1.0)
			elif can_afford:
				btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
			else:
				btn.modulate = Color(0.72, 0.74, 0.80, 0.85)

	if _slot_panel.visible:
		_update_slot_panel()

func _get_slot_path(slot_id: String) -> String:
	if slot_id == "auto":
		return SAVE_PATH
	return "user://terracore3d_save_%s.json" % slot_id

func _build_save_payload() -> Dictionary:
	var b_list: Array = []
	for b in buildings:
		var d: Vector3 = b["dir"]
		b_list.append({"dx": d.x, "dy": d.y, "dz": d.z, "id": b["id"], "level": b["level"], "rot": b["rot"]})
	var r_list: Array = []
	for r in base_net.roads:
		var d: Vector3 = r["dir"]
		r_list.append({"dx": d.x, "dy": d.y, "dz": d.z})
	var a_list: Array = []
	for a in animals:
		if is_instance_valid(a["node"]):
			var n: Node3D = a["node"]
			var d: Vector3 = n.global_position.normalized()
			var is_f: bool = bool(n.get("is_fish"))
			var cat: String = String(n.get("animal_category"))
			if not is_f:
				a_list.append({"dx": d.x, "dy": d.y, "dz": d.z, "cat": cat})
	var astro_d: Vector3 = astronaut.global_position.normalized()
	var rover_d: Vector3 = rover.global_position.normalized()
	return {
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"terra_pct": int(_get_terra_progress() * 100.0),
		"credits": credits,
		"energy": energy,
		"minerals": minerals,
		"oxygen": oxygen,
		"biomass": biomass,
		"specialty": specialty,
		"water_bonus": water_bonus,
		"flora_surface_applied": flora_surface_applied,
		"ocean_surface_applied": ocean_surface_applied,
		"endgame_home_built": endgame_home_built,
		"active_atmosphere": active_atmosphere,
		"unlocked_atmospheres": unlocked_atmospheres,
		"dyson_nodes": dyson_nodes,
		"colony_levels": colony_levels,
		"weapon_levels": weapon_levels,
		"cargo_items": cargo_items,
		"cargo_specialties": cargo_specialties,
		"planet_index": planet_index,
		"prestige_bonus": prestige_bonus,
		"planet_seed": planet_seed,
		"victory_shown": victory_shown,
		"astro_dir": {"dx": astro_d.x, "dy": astro_d.y, "dz": astro_d.z},
		"rover_dir": {"dx": rover_d.x, "dy": rover_d.y, "dz": rover_d.z},
		"buildings": b_list,
		"roads": r_list,
		"animals": a_list
	}

func _save_game() -> void:
	if demo_mode:
		return
	_save_to_slot("auto", false)

func _save_to_slot(slot_id: String, show_feedback: bool = true) -> void:
	if slot_id != "auto":
		demo_mode = false # 手动存盘后退出只读预览模式，正常延续进度
	var payload: Dictionary = _build_save_payload()
	var path: String = _get_slot_path(slot_id)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()
		if show_feedback:
			SfxManager.play_upgrade()
			var label_map := {"auto": "自动存档", "slot_1": "手动存档 1", "slot_2": "手动存档 2", "slot_3": "手动存档 3"}
			_show_toast("💾 已成功保存至【%s】！（进度 %d%% · 💰%s）" % [label_map.get(slot_id, slot_id), int(payload["terra_pct"]), _fmt_big(credits)], Color("#34d399"))
			if _save_overlay != null and _save_overlay.visible:
				_rebuild_save_rows()
	elif show_feedback:
		SfxManager.play_error()
		_show_toast("存档写入失败，请检查磁盘权限。", Color("#f43f5e"))

func _clear_current_world_entities() -> void:
	for b in buildings:
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	buildings.clear()
	base_net.clear_all()
	for a in animals:
		if is_instance_valid(a["node"]):
			a["node"].queue_free()
	animals.clear()
	_ocean_fish_spawned = false
	endgame_home.clear_endgame()
	_selected_building_idx = -1
	_cancel_build_mode()
	active_threat.clear()
	active_event.clear()

func _load_game() -> void:
	_load_from_slot("auto", true)

func _load_from_slot(slot_id: String, silent_if_missing: bool = false) -> void:
	var path: String = _get_slot_path(slot_id)
	if not FileAccess.file_exists(path):
		if not silent_if_missing:
			SfxManager.play_error()
			_show_toast("该存档槽位为空，请先按 F5 或点击保存按钮创建存档！", Color("#fbbf24"))
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	demo_mode = false
	in_station = false
	driving_rover = false
	astronaut.interior_mode = false
	astronaut.visible = true
	astronaut.active_control = true
	rover.is_driven = false
	_clear_current_world_entities()

	credits = float(parsed.get("credits", 1500000.0))
	energy = float(parsed.get("energy", 40.0))
	minerals = float(parsed.get("minerals", 75.0))
	oxygen = float(parsed.get("oxygen", 0.0))
	biomass = float(parsed.get("biomass", 0.0))
	specialty = float(parsed.get("specialty", 0.0))
	water_bonus = float(parsed.get("water_bonus", 0.0))
	flora_surface_applied = bool(parsed.get("flora_surface_applied", false))
	ocean_surface_applied = bool(parsed.get("ocean_surface_applied", false))
	endgame_home_built = bool(parsed.get("endgame_home_built", false))
	active_atmosphere = String(parsed.get("active_atmosphere", "nitrogen_oxygen"))
	var saved_atmos = parsed.get("unlocked_atmospheres", ["nitrogen_oxygen"])
	if typeof(saved_atmos) == TYPE_ARRAY and not saved_atmos.is_empty():
		unlocked_atmospheres = saved_atmos
	dyson_nodes = int(parsed.get("dyson_nodes", 0))
	var saved_cols = parsed.get("colony_levels", {})
	if typeof(saved_cols) == TYPE_DICTIONARY:
		for k in colony_levels.keys():
			colony_levels[k] = int(saved_cols.get(k, 0))
	var saved_weaps = parsed.get("weapon_levels", {})
	if typeof(saved_weaps) == TYPE_DICTIONARY:
		for k in weapon_levels.keys():
			weapon_levels[k] = int(saved_weaps.get(k, 0))
	var saved_items = parsed.get("cargo_items", {})
	if typeof(saved_items) == TYPE_DICTIONARY:
		for k in cargo_items.keys():
			cargo_items[k] = int(saved_items.get(k, 0))
	var saved_cargo = parsed.get("cargo_specialties", {})
	if typeof(saved_cargo) == TYPE_DICTIONARY:
		for k in cargo_specialties.keys():
			cargo_specialties[k] = int(saved_cargo.get(k, 0))
	planet_index = int(parsed.get("planet_index", 1))
	prestige_bonus = float(parsed.get("prestige_bonus", 0.0))
	planet_seed = float(parsed.get("planet_seed", 20.26))
	victory_shown = bool(parsed.get("victory_shown", false))

	world.reset_world_seed(planet_seed, planet_index)
	world.set_atmosphere_type(active_atmosphere)
	world.set_dyson_nodes(dyson_nodes)

	if endgame_home_built:
		endgame_home.build_home_and_monorail(PlanetWorld.LANDING_DIR)

	var b_list = parsed.get("buildings", [])
	if typeof(b_list) == TYPE_ARRAY:
		for item in b_list:
			if typeof(item) == TYPE_DICTIONARY and GameData.BUILDINGS.has(item.get("id", "")):
				var d := Vector3(float(item["dx"]), float(item["dy"]), float(item["dz"])).normalized()
				_spawn_building_instance(d, item["id"], int(item.get("level", 1)), int(item.get("rot", 0)))
	var r_list = parsed.get("roads", [])
	if typeof(r_list) == TYPE_ARRAY:
		for r_item in r_list:
			if typeof(r_item) == TYPE_DICTIONARY:
				var d := Vector3(float(r_item["dx"]), float(r_item["dy"]), float(r_item["dz"])).normalized()
				base_net.place_road(world.get_surface_point(d))
	var a_list = parsed.get("animals", [])
	if typeof(a_list) == TYPE_ARRAY:
		for a_item in a_list:
			if typeof(a_item) == TYPE_DICTIONARY:
				var d := Vector3(float(a_item["dx"]), float(a_item["dy"]), float(a_item["dz"])).normalized()
				var cat: String = String(a_item.get("cat", ""))
				_spawn_planet_animal(d, cat)
	if ocean_surface_applied:
		_spawn_ocean_fish_school()

	var ad = parsed.get("astro_dir", {})
	if typeof(ad) == TYPE_DICTIONARY and ad.has("dx"):
		var adir := Vector3(float(ad["dx"]), float(ad["dy"]), float(ad["dz"])).normalized()
		astronaut.global_position = world.get_exact_surface_point(adir)
		astronaut.basis = PlanetWorld.make_surface_basis(adir, Vector3.UP)
	var rd = parsed.get("rover_dir", {})
	if typeof(rd) == TYPE_DICTIONARY and rd.has("dx"):
		var rdir := Vector3(float(rd["dx"]), float(rd["dy"]), float(rd["dz"])).normalized()
		rover.global_position = world.get_exact_surface_point(rdir)
		rover.basis = PlanetWorld.make_surface_basis(rdir, Vector3.UP)

	base_net.rebuild_power_lines(buildings)
	_recalc_rates()
	_refresh_ui()
	last_stage_name = GameData.get_stage_info(_get_terra_progress())["name"]
	if not silent_if_missing:
		if _save_overlay != null:
			_save_overlay.visible = false
		SfxManager.play_milestone()
		var label_map := {"auto": "自动存档", "slot_1": "手动存档 1", "slot_2": "手动存档 2", "slot_3": "手动存档 3"}
		_show_toast("📂 已成功读取【%s】！（进度 %d%% · 💰%s）" % [label_map.get(slot_id, slot_id), int(_get_terra_progress() * 100.0), _fmt_big(credits)], Color("#38bdf8"))

func _delete_save_slot(slot_id: String) -> void:
	var path: String = _get_slot_path(slot_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		SfxManager.play_click()
		_show_toast("🗑️ 已删除该存档槽位。", Color("#94a3b8"))
		if _save_overlay != null and _save_overlay.visible:
			_rebuild_save_rows()

# ==============================================================================
# 科幻玻璃态 HUD 构建
# ==============================================================================
func _make_glass_style(border_color: Color = Color(0.22, 0.74, 0.97, 0.42), bg_color: Color = Color(0.04, 0.08, 0.16, 0.80), radius: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _build_ui() -> void:
	var top_bar := PanelContainer.new()
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 10
	top_bar.offset_bottom = 78
	top_bar.add_theme_stylebox_override("panel", _make_glass_style())
	ui_root.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 14)
	top_bar.add_child(top_hbox)

	var res_box := HBoxContainer.new()
	res_box.add_theme_constant_override("separation", 14)
	res_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(res_box)

	_lbl_credits = _create_res_label(Color("#fde047"))
	_lbl_energy = _create_res_label(Color("#38bdf8"))
	_lbl_minerals = _create_res_label(Color("#fbbf24"))
	_lbl_oxygen = _create_res_label(Color("#22d3ee"))
	_lbl_biomass = _create_res_label(Color("#34d399"))
	_lbl_specialty = _create_res_label(Color("#c084fc"))
	res_box.add_child(_lbl_credits)
	res_box.add_child(_lbl_energy)
	res_box.add_child(_lbl_minerals)
	res_box.add_child(_lbl_oxygen)
	res_box.add_child(_lbl_biomass)
	res_box.add_child(_lbl_specialty)

	_btn_catalyze = Button.new()
	_btn_catalyze.text = "💎 催化 (15)"
	_btn_catalyze.tooltip_text = "消耗 15 单位本星特产稀有矿物，爆发 +120 氧气、+100 生态、+45 能源"
	_btn_catalyze.custom_minimum_size = Vector2(96, 34)
	_btn_catalyze.add_theme_stylebox_override("normal", _make_glass_style(Color("#c084fc"), Color(0.20, 0.08, 0.30, 0.9), 8))
	_btn_catalyze.pressed.connect(_on_catalyze_pressed)
	top_hbox.add_child(_btn_catalyze)

	_btn_deploy_cargo = Button.new()
	_btn_deploy_cargo.text = "🎒 投放/大气 (I)"
	_btn_deploy_cargo.tooltip_text = "打开货舱投放与大气改造面板：投放水/动物、花星币更换星球大气结构"
	_btn_deploy_cargo.custom_minimum_size = Vector2(124, 34)
	_btn_deploy_cargo.add_theme_stylebox_override("normal", _make_glass_style(Color("#38bdf8"), Color(0.08, 0.16, 0.28, 0.9), 8))
	_btn_deploy_cargo.pressed.connect(_open_deploy_panel)
	top_hbox.add_child(_btn_deploy_cargo)

	_btn_galaxy = Button.new()
	_btn_galaxy.text = "☀️ 星系开发 (O)"
	_btn_galaxy.tooltip_text = "恒星戴森环能源收集与其他星球殖民开发（核心星币与跨星物资收益）"
	_btn_galaxy.custom_minimum_size = Vector2(126, 34)
	_btn_galaxy.add_theme_stylebox_override("normal", _make_glass_style(Color("#fde047"), Color(0.24, 0.16, 0.05, 0.92), 8))
	_btn_galaxy.pressed.connect(_open_galaxy_panel)
	top_hbox.add_child(_btn_galaxy)

	_btn_save_menu = Button.new()
	_btn_save_menu.text = "💾 存档 (K)"
	_btn_save_menu.tooltip_text = "打开多槽位存档/读档管理面板（快捷键：K 打开面板，F5 快速存档，F8 快速读档）"
	_btn_save_menu.custom_minimum_size = Vector2(102, 34)
	_btn_save_menu.add_theme_stylebox_override("normal", _make_glass_style(Color("#34d399"), Color(0.06, 0.22, 0.16, 0.92), 8))
	_btn_save_menu.pressed.connect(_open_save_panel)
	top_hbox.add_child(_btn_save_menu)

	var prog_vbox := VBoxContainer.new()
	prog_vbox.custom_minimum_size = Vector2(235, 0)
	prog_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_child(prog_vbox)

	var prog_head := HBoxContainer.new()
	prog_vbox.add_child(prog_head)
	_lbl_planet_title = Label.new()
	_lbl_planet_title.add_theme_font_size_override("font_size", 13)
	prog_head.add_child(_lbl_planet_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_head.add_child(sp)
	_lbl_stage = Label.new()
	_lbl_stage.add_theme_font_size_override("font_size", 13)
	_lbl_stage.add_theme_color_override("font_color", Color("#34d399"))
	prog_head.add_child(_lbl_stage)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 6)
	prog_vbox.add_child(bar_row)
	_progress_bar = ProgressBar.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size = Vector2(0, 12)
	_progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.1, 0.16, 0.28, 0.9)
	bar_bg.set_corner_radius_all(6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("#22d3ee")
	bar_fill.set_corner_radius_all(6)
	_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	bar_row.add_child(_progress_bar)
	_lbl_progress_pct = Label.new()
	_lbl_progress_pct.custom_minimum_size = Vector2(44, 0)
	_lbl_progress_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_progress_pct.add_theme_font_size_override("font_size", 12)
	bar_row.add_child(_lbl_progress_pct)

	_btn_mode = Button.new()
	_btn_mode.text = "🛸 太空上帝视角 (Tab)"
	_btn_mode.custom_minimum_size = Vector2(166, 36)
	_btn_mode.add_theme_stylebox_override("normal", _make_glass_style(Color("#a78bfa"), Color(0.16, 0.10, 0.30, 0.9), 8))
	_btn_mode.pressed.connect(_toggle_camera_mode)
	top_hbox.add_child(_btn_mode)

	_btn_mute = Button.new()
	_btn_mute.text = "🔊"
	_btn_mute.custom_minimum_size = Vector2(40, 36)
	_btn_mute.pressed.connect(func():
		SfxManager.set_muted(not SfxManager.is_muted())
		_btn_mute.text = "🔇" if SfxManager.is_muted() else "🔊"
	)
	top_hbox.add_child(_btn_mute)

	var btn_reset := Button.new()
	btn_reset.text = "⟳"
	btn_reset.tooltip_text = "重置当前星球"
	btn_reset.custom_minimum_size = Vector2(40, 36)
	btn_reset.pressed.connect(func():
		SfxManager.play_click()
		planet_seed = randf_range(1.0, 99.0)
		_reset_planet()
		_save_game()
		_show_toast("已重新生成 3D 球形星球地貌并重置进度。", Color("#fbbf24"))
	)
	top_hbox.add_child(btn_reset)

	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -330
	_toast_panel.offset_right = 330
	_toast_panel.offset_top = 88
	_toast_panel.offset_bottom = 128
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.25, 0.85, 0.95, 0.5), Color(0.03, 0.08, 0.15, 0.88), 18))
	_toast_panel.visible = false
	ui_root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_panel.add_child(_toast_label)

	_slot_panel = PanelContainer.new()
	_slot_panel.anchor_left = 1.0
	_slot_panel.anchor_right = 1.0
	_slot_panel.anchor_top = 0.5
	_slot_panel.anchor_bottom = 0.5
	_slot_panel.offset_left = -266
	_slot_panel.offset_right = -16
	_slot_panel.offset_top = -125
	_slot_panel.offset_bottom = 125
	_slot_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.98, 0.80, 0.25, 0.55)))
	_slot_panel.visible = false
	ui_root.add_child(_slot_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_slot_panel.add_child(sv)
	_slot_title = Label.new()
	_slot_title.add_theme_font_size_override("font_size", 18)
	sv.add_child(_slot_title)
	_slot_desc = Label.new()
	_slot_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slot_desc.add_theme_font_size_override("font_size", 13)
	_slot_desc.add_theme_color_override("font_color", Color("#cbd5e1"))
	sv.add_child(_slot_desc)
	_slot_stats = Label.new()
	_slot_stats.add_theme_font_size_override("font_size", 14)
	_slot_stats.add_theme_color_override("font_color", Color("#7dd3fc"))
	sv.add_child(_slot_stats)
	_btn_upgrade = Button.new()
	_btn_upgrade.custom_minimum_size = Vector2(0, 36)
	_btn_upgrade.pressed.connect(_on_upgrade_pressed)
	sv.add_child(_btn_upgrade)
	_btn_demolish = Button.new()
	_btn_demolish.custom_minimum_size = Vector2(0, 32)
	_btn_demolish.pressed.connect(_on_demolish_pressed)
	sv.add_child(_btn_demolish)

	var bottom_wrap := VBoxContainer.new()
	bottom_wrap.anchor_left = 0.5
	bottom_wrap.anchor_right = 0.5
	bottom_wrap.anchor_top = 1.0
	bottom_wrap.anchor_bottom = 1.0
	bottom_wrap.offset_left = -560
	bottom_wrap.offset_right = 560
	bottom_wrap.offset_top = -112
	bottom_wrap.offset_bottom = -10
	bottom_wrap.add_theme_constant_override("separation", 5)
	ui_root.add_child(bottom_wrap)

	_lbl_hint = Label.new()
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hint.add_theme_font_size_override("font_size", 13)
	_lbl_hint.add_theme_color_override("font_color", Color("#e2e8f0"))
	bottom_wrap.add_child(_lbl_hint)

	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", _make_glass_style(Color(0.22, 0.74, 0.97, 0.38), Color(0.04, 0.08, 0.16, 0.84), 14))
	bottom_wrap.add_child(dock)

	var dock_hbox := HBoxContainer.new()
	dock_hbox.add_theme_constant_override("separation", 10)
	dock_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_child(dock_hbox)

	for bid in GameData.BUILDING_ORDER:
		var cfg: Dictionary = GameData.BUILDINGS[bid]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(142, 56)
		btn.tooltip_text = "%s\n%s" % [cfg["name"], cfg["desc"]]
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_stylebox_override("normal", _make_glass_style(cfg["color"], Color(0.07, 0.13, 0.24, 0.92), 10))
		btn.add_theme_stylebox_override("hover", _make_glass_style(cfg["accent"], Color(0.11, 0.20, 0.34, 0.96), 10))
		btn.pressed.connect(_on_build_card_pressed.bind(bid))
		dock_hbox.add_child(btn)
		_build_buttons[bid] = btn

	_btn_road = Button.new()
	_btn_road.text = "[7] 基地道路\n⛏️5 (移速+35%)"
	_btn_road.custom_minimum_size = Vector2(138, 56)
	_btn_road.tooltip_text = "铺设发光科幻合金道路，宇航员与行星车在道路上移速 +35%"
	_btn_road.add_theme_font_size_override("font_size", 13)
	_btn_road.add_theme_stylebox_override("normal", _make_glass_style(Color("#38bdf8"), Color(0.08, 0.15, 0.24, 0.92), 10))
	_btn_road.add_theme_stylebox_override("hover", _make_glass_style(Color("#7dd3fc"), Color(0.12, 0.22, 0.34, 0.96), 10))
	_btn_road.pressed.connect(_on_road_button_pressed)
	dock_hbox.add_child(_btn_road)

	_event_overlay = ColorRect.new()
	_event_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_event_overlay.color = Color(0.01, 0.03, 0.08, 0.70)
	_event_overlay.visible = false
	ui_root.add_child(_event_overlay)

	var ev_panel := PanelContainer.new()
	ev_panel.anchor_left = 0.5
	ev_panel.anchor_right = 0.5
	ev_panel.anchor_top = 0.5
	ev_panel.anchor_bottom = 0.5
	ev_panel.offset_left = -240
	ev_panel.offset_right = 240
	ev_panel.offset_top = -130
	ev_panel.offset_bottom = 130
	ev_panel.add_theme_stylebox_override("panel", _make_glass_style(Color("#38bdf8"), Color(0.04, 0.09, 0.18, 0.96), 16))
	_event_overlay.add_child(ev_panel)

	var ev_v := VBoxContainer.new()
	ev_v.add_theme_constant_override("separation", 14)
	ev_panel.add_child(ev_v)
	_event_title = Label.new()
	_event_title.add_theme_font_size_override("font_size", 19)
	_event_title.add_theme_color_override("font_color", Color("#7dd3fc"))
	ev_v.add_child(_event_title)
	_event_desc = Label.new()
	_event_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ev_v.add_child(_event_desc)
	_event_btn_a = Button.new()
	_event_btn_a.custom_minimum_size = Vector2(0, 38)
	_event_btn_a.pressed.connect(_on_event_choice.bind(0))
	ev_v.add_child(_event_btn_a)
	_event_btn_b = Button.new()
	_event_btn_b.custom_minimum_size = Vector2(0, 38)
	_event_btn_b.pressed.connect(_on_event_choice.bind(1))
	ev_v.add_child(_event_btn_b)

	_victory_overlay = ColorRect.new()
	_victory_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.color = Color(0.01, 0.04, 0.09, 0.76)
	_victory_overlay.visible = false
	ui_root.add_child(_victory_overlay)

	var vic_panel := PanelContainer.new()
	vic_panel.anchor_left = 0.5
	vic_panel.anchor_right = 0.5
	vic_panel.anchor_top = 0.5
	vic_panel.anchor_bottom = 0.5
	vic_panel.offset_left = -250
	vic_panel.offset_right = 250
	vic_panel.offset_top = -140
	vic_panel.offset_bottom = 140
	vic_panel.add_theme_stylebox_override("panel", _make_glass_style(Color("#34d399"), Color(0.04, 0.10, 0.16, 0.96), 16))
	_victory_overlay.add_child(vic_panel)

	var vic_v := VBoxContainer.new()
	vic_v.add_theme_constant_override("separation", 14)
	vic_panel.add_child(vic_v)
	var vic_title := Label.new()
	vic_title.text = "★ 星球改造达成 100%！"
	vic_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vic_title.add_theme_font_size_override("font_size", 22)
	vic_title.add_theme_color_override("font_color", Color("#34d399"))
	vic_v.add_child(vic_title)
	_victory_desc = Label.new()
	_victory_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_victory_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vic_v.add_child(_victory_desc)

	var vic_row := HBoxContainer.new()
	vic_row.add_theme_constant_override("separation", 12)
	vic_v.add_child(vic_row)
	var btn_stay := Button.new()
	btn_stay.text = "🏡 建成观光轨道与专属别墅！"
	btn_stay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_stay.custom_minimum_size = Vector2(0, 40)
	btn_stay.pressed.connect(func():
		_build_endgame_home_now()
		_victory_overlay.visible = false
	)
	vic_row.add_child(btn_stay)
	var btn_warp := Button.new()
	btn_warp.text = "🚀 跃迁至新星球 (+25%)"
	btn_warp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_warp.custom_minimum_size = Vector2(0, 40)
	btn_warp.pressed.connect(_warp_to_next_planet)
	vic_row.add_child(btn_warp)

	# 轨道空间站 · 跨星球物资交易所弹窗、货舱投放面板 & 星系开发指挥台
	_build_trade_overlay()
	_build_deploy_overlay()
	_build_galaxy_overlay()
	_build_save_overlay()

func _refresh_market_prices() -> void:
	var base := {
		"water_tank": 3600000.0,
		"animal_pod": 4800000.0,
		"minerals": 35000.0,
		"energy": 28000.0,
		"oxygen_tank": 4200000.0,
		"bio_pod": 5200000.0,
		"void_amethyst": 580000.0,
		"solar_ruby": 620000.0,
		"astral_emerald": 660000.0,
		"cryo_sapphire": 560000.0
	}
	for k in base.keys():
		var mult: float = randf_range(0.82, 1.28)
		market_prices[k] = max(1, int(round(float(base[k]) * mult)))
		market_trends[k] = mult

func _open_trade_market() -> void:
	SfxManager.play_event()
	_rebuild_trade_rows()
	_trade_overlay.visible = true

func _build_trade_overlay() -> void:
	_trade_overlay = ColorRect.new()
	_trade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trade_overlay.color = Color(0.01, 0.03, 0.08, 0.78)
	_trade_overlay.visible = false
	ui_root.add_child(_trade_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -270
	panel.offset_bottom = 270
	panel.add_theme_stylebox_override("panel", _make_glass_style(Color("#34d399"), Color(0.03, 0.07, 0.14, 0.96), 16))
	_trade_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)
	var title := Label.new()
	title.text = "🛰️ 轨道空间站 · 跨星球物资交易所"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#34d399"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	_trade_credits_lbl = Label.new()
	_trade_credits_lbl.add_theme_font_size_override("font_size", 17)
	_trade_credits_lbl.add_theme_color_override("font_color", Color("#fde047"))
	head.add_child(_trade_credits_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_trade_rows_box = VBoxContainer.new()
	_trade_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_rows_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_trade_rows_box)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vbox.add_child(foot)

	var btn_home := Button.new()
	btn_home.text = "🚀 乘星舰返回星球（播放着陆动画）"
	btn_home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_home.custom_minimum_size = Vector2(0, 38)
	btn_home.pressed.connect(_start_return_to_planet)
	foot.add_child(btn_home)

	var btn_close := Button.new()
	btn_close.text = "继续在空间站大厅逛逛 (Esc)"
	btn_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_close.custom_minimum_size = Vector2(0, 38)
	btn_close.pressed.connect(func():
		SfxManager.play_click()
		_trade_overlay.visible = false
	)
	foot.add_child(btn_close)

func _rebuild_trade_rows() -> void:
	for c in _trade_rows_box.get_children():
		c.queue_free()
	_trade_credits_lbl.text = "💰 星币: %s" % _fmt_big(credits)

	var cur_spec: Dictionary = GameData.get_planet_specialty(planet_index)
	var items: Array = [
		{"key": "water_tank", "label": "💧 冰晶净水舱 (每批 5 舱 · 满 %d 舱铺展海洋)" % WATER_THRESHOLD, "qty": 5, "owned": int(cargo_items["water_tank"]), "col": Color("#38bdf8")},
		{"key": "bio_pod", "label": "🌿 生态植物舱 (每批 5 舱 · 满 %d 舱覆盖绿洲)" % FLORA_THRESHOLD, "qty": 5, "owned": int(cargo_items["bio_pod"]), "col": Color("#34d399")},
		{"key": "animal_pod", "label": "🐾 外星动物舱 (每批 5 舱 · 满 %d 舱释放兽群)" % ANIMAL_THRESHOLD, "qty": 5, "owned": int(cargo_items["animal_pod"]), "col": Color("#f472b6")},
		{"key": "oxygen_tank", "label": "💨 液态氧罐 (每批 1 罐 · 释放 +60 氧)", "qty": 1, "owned": int(cargo_items["oxygen_tank"]), "col": Color("#22d3ee")},
		{"key": "minerals", "label": "⛏️ 钛矿建材 (每批 50)", "qty": 50, "owned": int(minerals), "col": Color("#fbbf24")},
		{"key": "energy", "label": "⚡ 高能电池 (每批 50)", "qty": 50, "owned": int(energy), "col": Color("#7dd3fc")}
	]
	for sp in GameData.SPECIALTY_ORES:
		var is_local: bool = (sp["id"] == cur_spec["id"])
		var own_cnt: int = int(specialty) if is_local else int(cargo_specialties.get(sp["id"], 0))
		var tag: String = " [本星特产]" if is_local else " [外星特产]"
		items.append({
			"key": sp["id"],
			"label": "💎 %s%s (每批 5)" % [sp["name"], tag],
			"qty": 5,
			"owned": own_cnt,
			"col": sp["color"]
		})

	for it in items:
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.25, 0.45, 0.65, 0.35), Color(0.06, 0.11, 0.20, 0.9), 8))
		_trade_rows_box.add_child(row_panel)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row_panel.add_child(h)

		var lbl := Label.new()
		var unit_p: int = int(market_prices.get(it["key"], 10))
		var tr: float = float(market_trends.get(it["key"], 1.0))
		var trend_txt: String = " ↑" if tr > 1.08 else (" ↓" if tr < 0.92 else " ·")
		var total_buy: int = unit_p * int(it["qty"])
		var total_sell: int = int(round(float(total_buy) * 0.85))
		lbl.text = "%s  |  货舱: %d  |  💰%s%s" % [it["label"], int(it["owned"]), _fmt_big(total_buy), trend_txt]
		lbl.add_theme_color_override("font_color", it["col"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(lbl)

		var b_buy := Button.new()
		b_buy.text = "买入 (💰%s)" % _fmt_big(total_buy)
		b_buy.custom_minimum_size = Vector2(126, 32)
		b_buy.disabled = credits < total_buy
		b_buy.pressed.connect(_trade_execute.bind(it["key"], int(it["qty"]), total_buy, true))
		h.add_child(b_buy)

		var b_sell := Button.new()
		b_sell.text = "卖出 (+💰%s)" % _fmt_big(total_sell)
		b_sell.custom_minimum_size = Vector2(126, 32)
		b_sell.disabled = int(it["owned"]) < int(it["qty"])
		b_sell.pressed.connect(_trade_execute.bind(it["key"], int(it["qty"]), total_sell, false))
		h.add_child(b_sell)

func _trade_execute(key: String, qty: int, price: int, is_buy: bool) -> void:
	var cur_spec_id: String = GameData.get_planet_specialty(planet_index)["id"]
	if is_buy:
		if credits < price:
			SfxManager.play_error()
			return
		credits -= float(price)
		if cargo_items.has(key):
			cargo_items[key] = int(cargo_items[key]) + qty
		elif key == "minerals":
			minerals += float(qty)
		elif key == "energy":
			energy += float(qty)
		elif key == cur_spec_id:
			specialty += float(qty)
		else:
			cargo_specialties[key] = int(cargo_specialties.get(key, 0)) + qty
	else:
		var ok: bool = false
		if cargo_items.has(key):
			if int(cargo_items[key]) >= qty: cargo_items[key] = int(cargo_items[key]) - qty; ok = true
		elif key == "minerals":
			if minerals >= qty: minerals -= qty; ok = true
		elif key == "energy":
			if energy >= qty: energy -= qty; ok = true
		elif key == cur_spec_id:
			if specialty >= qty: specialty -= qty; ok = true
		elif int(cargo_specialties.get(key, 0)) >= qty:
			cargo_specialties[key] = int(cargo_specialties[key]) - qty
			ok = true
		if not ok:
			SfxManager.play_error()
			return
		credits += float(price)

	SfxManager.play_upgrade()
	_rebuild_trade_rows()
	_save_game()

# ==============================================================================
# 星球货舱投放面板（将空间站买回来的水、动物与外星物资加到星球上！）
# ==============================================================================
func _open_deploy_panel() -> void:
	if in_station:
		_show_toast("请先乘星舰返回星球表面，再投放水与动物到星球上！", Color("#fbbf24"))
		return
	SfxManager.play_click()
	_rebuild_deploy_rows()
	_deploy_overlay.visible = true

func _build_deploy_overlay() -> void:
	_deploy_overlay = ColorRect.new()
	_deploy_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_deploy_overlay.color = Color(0.01, 0.03, 0.08, 0.72)
	_deploy_overlay.visible = false
	ui_root.add_child(_deploy_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_top = -230
	panel.offset_bottom = 230
	panel.add_theme_stylebox_override("panel", _make_glass_style(Color("#38bdf8"), Color(0.03, 0.07, 0.14, 0.96), 16))
	_deploy_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "🎒 星球物资投放 · 🌌 大气结构工程"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#38bdf8"))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "投放从空间站买回的水与动物，或花星币更换星球大气结构（氧气越多，动植物体型越大！）"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("#94a3b8"))
	vbox.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_deploy_rows_box = VBoxContainer.new()
	_deploy_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deploy_rows_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_deploy_rows_box)

	var btn_close := Button.new()
	btn_close.text = "关闭货舱面板 (I / Esc)"
	btn_close.custom_minimum_size = Vector2(0, 36)
	btn_close.pressed.connect(func():
		SfxManager.play_click()
		_deploy_overlay.visible = false
	)
	vbox.add_child(btn_close)

func _rebuild_deploy_rows() -> void:
	for c in _deploy_rows_box.get_children():
		c.queue_free()

	var entries := [
		{
			"key": "water_tank",
			"name": "💧 水仓库（%d / %d 舱）" % [int(cargo_items["water_tank"]), WATER_THRESHOLD],
			"desc": "【已形成全球海洋】可继续注水强化" if ocean_surface_applied else "仓库攒满 %d 舱后，可铺展全球蔚蓝海洋、彻底更换星球水体面貌！" % WATER_THRESHOLD,
			"btn": "铺展全球海洋" if not ocean_surface_applied else "追加注水",
			"cnt": int(cargo_items["water_tank"]),
			"req": WATER_THRESHOLD,
			"col": Color("#38bdf8")
		},
		{
			"key": "bio_pod",
			"name": "🌿 植物仓库（%d / %d 舱）" % [int(cargo_items["bio_pod"]), FLORA_THRESHOLD],
			"desc": "【已覆盖绿洲地貌】可继续强化生态" if flora_surface_applied else "仓库攒满 %d 舱后，可将荒漠地表更换为生机勃勃的翠绿大陆面貌！" % FLORA_THRESHOLD,
			"btn": "覆盖绿洲地貌" if not flora_surface_applied else "强化植被",
			"cnt": int(cargo_items["bio_pod"]),
			"req": FLORA_THRESHOLD,
			"col": Color("#34d399")
		},
		{
			"key": "animal_pod",
			"name": "🐾 动物仓库（%d / %d 舱）" % [int(cargo_items["animal_pod"]), ANIMAL_THRESHOLD],
			"desc": "仓库攒满 %d 舱后，可在星球表面投放 6 只自主漫步的 3D 外星兽群！（当前：%d 只）" % [ANIMAL_THRESHOLD, animals.size()],
			"btn": "释放星际兽群",
			"cnt": int(cargo_items["animal_pod"]),
			"req": ANIMAL_THRESHOLD,
			"col": Color("#f472b6")
		},
		{
			"key": "oxygen_tank",
			"name": "💨 液态氧罐（库存: %d）" % int(cargo_items["oxygen_tank"]),
			"desc": "向星球大气释放高压氧气 (+60 氧气，提升动植物体型)",
			"btn": "释放氧气",
			"cnt": int(cargo_items["oxygen_tank"]),
			"req": 1,
			"col": Color("#22d3ee")
		}
	]
	for sp in GameData.SPECIALTY_ORES:
		var sid: String = sp["id"]
		if int(cargo_specialties.get(sid, 0)) > 0:
			entries.append({
				"key": "spec_" + sid,
				"name": "💎 外星特产·%s（库存: %d）" % [sp["name"], int(cargo_specialties[sid])],
				"desc": "消耗 5 单位催化星球（+90 氧气 +80 生态）",
				"btn": "催化星球",
				"cnt": int(cargo_specialties[sid]),
				"req": 5,
				"col": sp["color"]
			})

	for e in entries:
		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", _make_glass_style(Color(0.25, 0.45, 0.65, 0.35), Color(0.06, 0.11, 0.20, 0.9), 8))
		_deploy_rows_box.add_child(rp)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		rp.add_child(h)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)

		var l1 := Label.new()
		l1.text = e["name"]
		l1.add_theme_color_override("font_color", e["col"])
		l1.add_theme_font_size_override("font_size", 15)
		v.add_child(l1)

		var l2 := Label.new()
		l2.text = e["desc"]
		l2.add_theme_color_override("font_color", Color("#cbd5e1"))
		l2.add_theme_font_size_override("font_size", 12)
		v.add_child(l2)

		var btn := Button.new()
		var req: int = int(e["req"])
		btn.text = e["btn"] if int(e["cnt"]) >= req else ("差 %d 舱达标" % (req - int(e["cnt"])))
		btn.custom_minimum_size = Vector2(124, 36)
		btn.disabled = int(e["cnt"]) < req
		btn.pressed.connect(_deploy_item_to_planet.bind(e["key"]))
		h.add_child(btn)

	# 分隔标题：🌌 花钱更换星球大气结构 + 实时含氧生物体型显示
	var atmo_head := Label.new()
	atmo_head.text = "── 🌌 星球大气结构改造（💰 星币: %s · 当前含氧动植物体型: %.2fx）──" % [_fmt_big(credits), _get_oxygen_bio_scale()]
	atmo_head.add_theme_color_override("font_color", Color("#fde047"))
	atmo_head.add_theme_font_size_override("font_size", 14)
	_deploy_rows_box.add_child(atmo_head)

	for a_cfg in GameData.ATMOSPHERES:
		var aid: String = a_cfg["id"]
		var is_cur: bool = (aid == active_atmosphere)
		var is_unlocked: bool = unlocked_atmospheres.has(aid)
		var cost: int = int(a_cfg["cost"])

		var ap := PanelContainer.new()
		var border_c: Color = a_cfg["color"] if is_cur else Color(0.25, 0.45, 0.65, 0.35)
		ap.add_theme_stylebox_override("panel", _make_glass_style(border_c, Color(0.06, 0.11, 0.20, 0.92), 8))
		_deploy_rows_box.add_child(ap)

		var ah := HBoxContainer.new()
		ah.add_theme_constant_override("separation", 10)
		ap.add_child(ah)

		var av := VBoxContainer.new()
		av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ah.add_child(av)

		var al1 := Label.new()
		al1.text = "%s%s" % [a_cfg["name"], "  [当前生效]" if is_cur else ""]
		al1.add_theme_color_override("font_color", a_cfg["color"])
		al1.add_theme_font_size_override("font_size", 15)
		av.add_child(al1)

		var al2 := Label.new()
		al2.text = a_cfg["desc"]
		al2.add_theme_color_override("font_color", Color("#cbd5e1"))
		al2.add_theme_font_size_override("font_size", 12)
		av.add_child(al2)

		var abtn := Button.new()
		abtn.custom_minimum_size = Vector2(118, 36)
		if is_cur:
			abtn.text = "已启用"
			abtn.disabled = true
		elif is_unlocked:
			abtn.text = "免费切换"
			abtn.pressed.connect(_select_or_buy_atmosphere.bind(aid))
		else:
			abtn.text = "更换 (💰%s)" % _fmt_big(cost)
			abtn.disabled = credits < cost
			abtn.pressed.connect(_select_or_buy_atmosphere.bind(aid))
		ah.add_child(abtn)

	# 🏡 主星 100% 终局家园工程：高空观光轨道 + 专属别墅与生活工具
	var home_sep := Label.new()
	home_sep.text = "── 🏡 主星终局家园（完成主星 100% 开发后解锁）──"
	home_sep.add_theme_color_override("font_color", Color("#f472b6"))
	home_sep.add_theme_font_size_override("font_size", 14)
	_deploy_rows_box.add_child(home_sep)

	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", _make_glass_style(Color("#f472b6"), Color(0.10, 0.06, 0.16, 0.94), 8))
	_deploy_rows_box.add_child(hp)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	hp.add_child(hh)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(hv)
	var hl1 := Label.new()
	hl1.text = "🎡 环星高空观光轨道 + 🏡 专属科幻别墅与生活工具"
	hl1.add_theme_color_override("font_color", Color("#fbcfe8"))
	hl1.add_theme_font_size_override("font_size", 15)
	hv.add_child(hl1)
	var hl2 := Label.new()
	hl2.text = "已建成！走近别墅庭院的咖啡桌、望远镜、休息舱、水培菜园按 E 键即可互动！" if endgame_home_built else "包含 3 列全景磁悬浮观光列车、双层暖光星景别墅与 4 件可互动生活工具（需主星改造度 100%）。"
	hl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hl2.add_theme_color_override("font_color", Color("#cbd5e1"))
	hl2.add_theme_font_size_override("font_size", 12)
	hv.add_child(hl2)
	var hbtn := Button.new()
	hbtn.custom_minimum_size = Vector2(126, 38)
	if endgame_home_built:
		hbtn.text = "★ 已落成"
		hbtn.disabled = true
	else:
		var ready_100: bool = _get_terra_progress() >= 0.999
		hbtn.text = "立即建成！" if ready_100 else ("需改造 100%%\n(当前 %.0f%%)" % (_get_terra_progress() * 100.0))
		hbtn.disabled = not ready_100
		hbtn.pressed.connect(_build_endgame_home_now)
	hh.add_child(hbtn)

func _build_endgame_home_now() -> void:
	if endgame_home_built:
		return
	endgame_home_built = true
	endgame_home.build_home_and_monorail(PlanetWorld.LANDING_DIR)
	SfxManager.play_milestone()
	_show_toast("🏡 恭喜落成！高空磁悬浮观光轨道、专属科幻别墅与生活工具庭院已建成，快去庭院按 E 互动体验吧！", Color("#f472b6"))
	if _deploy_overlay.visible:
		_rebuild_deploy_rows()
	_save_game()

func _use_living_tool(tool: Dictionary) -> void:
	match tool["id"]:
		"coffee":
			energy += 30.0
			SfxManager.play_upgrade()
			_show_toast("☕ 你在露台喝了一杯现磨星际拿铁，惬意无比！（⚡+30 能源）", Color("#fde68a"))
		"telescope":
			SfxManager.play_event()
			_show_toast("🔭 透过天文望远镜仰望璀璨星河与自己的恒星戴森环，宇宙如此壮美！", Color("#7dd3fc"))
		"bed":
			world.planet_spin_angle = wrapf(world.planet_spin_angle + PI * 0.65, 0.0, TAU)
			SfxManager.play_milestone()
			_show_toast("🛏️ 在温暖的星球别墅里美美睡了一觉，时间流逝迎来了崭新的星辰天光！", Color("#38bdf8"))
		"garden":
			biomass += 20.0
			SfxManager.play_upgrade()
			_show_toast("🌱 照料了庭院水培蔬菜并在暖炉旁烤火，感受着家的温暖！（🌿+20 生态）", Color("#34d399"))

func _select_or_buy_atmosphere(atmo_id: String) -> void:
	var cfg: Dictionary = GameData.get_atmosphere(atmo_id)
	if not unlocked_atmospheres.has(atmo_id):
		var cost: int = int(cfg["cost"])
		if credits < cost:
			SfxManager.play_error()
			return
		credits -= float(cost)
		unlocked_atmospheres.append(atmo_id)
	active_atmosphere = atmo_id
	world.set_atmosphere_type(atmo_id)
	_recalc_rates()
	SfxManager.play_milestone()
	_show_toast("🌌 星球大气已更换为【%s】！%s" % [cfg["name"], cfg["desc"]], cfg["color"])
	_rebuild_deploy_rows()
	_save_game()

func _deploy_item_to_planet(key: String) -> void:
	match key:
		"water_tank":
			if int(cargo_items["water_tank"]) < WATER_THRESHOLD: return
			cargo_items["water_tank"] = int(cargo_items["water_tank"]) - WATER_THRESHOLD
			ocean_surface_applied = true
			water_bonus = min(1.0, water_bonus + 0.12)
			oxygen += 120.0
			biomass += 90.0
			_spawn_ocean_fish_school()
			SfxManager.play_milestone()
			_show_toast("🌊 星球面貌焕新！全球蔚蓝海洋已铺展成型，海底水草藻类与 3D 鱼群开始繁衍（💨+120 氧 🌿+90 生态）！", Color("#38bdf8"))
		"bio_pod":
			if int(cargo_items["bio_pod"]) < FLORA_THRESHOLD: return
			cargo_items["bio_pod"] = int(cargo_items["bio_pod"]) - FLORA_THRESHOLD
			flora_surface_applied = true
			biomass += 160.0
			oxygen += 80.0
			SfxManager.play_milestone()
			_show_toast("🌿 星球面貌焕新！真实 3D 橡树、松树、草丛与灌木已覆盖星球大陆（🌿+160 生态 💨+80 氧）！", Color("#34d399"))
		"animal_pod":
			if int(cargo_items["animal_pod"]) < ANIMAL_THRESHOLD: return
			cargo_items["animal_pod"] = int(cargo_items["animal_pod"]) - ANIMAL_THRESHOLD
			var actor: Node3D = rover if driving_rover else astronaut
			var cats: Array[String] = ["small", "small", "medium", "medium", "large", "large", "bird", "bird"]
			for k in range(cats.size()):
				var ang: float = float(k) * (TAU / float(cats.size()))
				var offset_v: Vector3 = (actor.global_transform.basis.x * cos(ang) + actor.global_transform.basis.z * sin(ang)) * randf_range(6.0, 22.0)
				var spawn_dir: Vector3 = (actor.global_position + offset_v).normalized()
				_spawn_planet_animal(spawn_dir, cats[k])
			# 同时在星球全球各大地貌分布投放额外野生动物群
			_spawn_global_ecosystem_animals(12)
			biomass += 120.0
			_recalc_rates()
			SfxManager.play_milestone()
			_show_toast("🐾 星球生态大爆发！小型、中型、大型动物与飞禽已分布于全球森林、草原与海岸（当前总数：%d 只）！" % animals.size(), Color("#f472b6"))
		"oxygen_tank":
			if int(cargo_items["oxygen_tank"]) <= 0: return
			cargo_items["oxygen_tank"] = int(cargo_items["oxygen_tank"]) - 1
			oxygen += 60.0
			SfxManager.play_upgrade()
			_show_toast("💨 已释放液态氧罐！💨+60 氧气！", Color("#22d3ee"))
		_:
			if key.begins_with("spec_"):
				var sid: String = key.substr(5)
				if int(cargo_specialties.get(sid, 0)) < 5: return
				cargo_specialties[sid] = int(cargo_specialties[sid]) - 5
				oxygen += 90.0
				biomass += 80.0
				SfxManager.play_milestone()
				_show_toast("💎 释放外星特产催化成功！💨+90 氧气，🌿+80 生态！", Color("#c084fc"))
	_rebuild_deploy_rows()
	_save_game()

func _spawn_planet_animal(dir: Vector3, category: String = "") -> void:
	var animal := Node3D.new()
	animal.set_script(PlanetAnimalScript)
	animal.world_ref = world
	animal.animal_category = category
	if category == "bird":
		animal.is_bird = true
	var n_dir: Vector3 = dir.normalized()
	if category == "bird":
		animal.position = n_dir * (world.get_surface_radius(n_dir) + randf_range(10.0, 20.0))
	else:
		animal.position = world.get_exact_surface_point(n_dir)
	animal.basis = PlanetWorld.make_surface_basis(n_dir, Vector3.UP)
	_animals_root.add_child(animal)
	animals.append({"dir": n_dir, "node": animal})

## 在全球各地（森林/草原/高山/海岸）分布投放小型、中型、大型动物与飞禽
func _spawn_global_ecosystem_animals(extra_count: int = 30) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202699 + animals.size()
	var land_cats: Array[String] = ["small", "medium", "large", "bird"]
	var placed: int = 0
	for attempt in range(extra_count * 6):
		if placed >= extra_count:
			break
		var dir: Vector3
		if placed < int(extra_count * 0.45):
			# 近中距各地（28m~190m 森林、草原、海岸）
			var ang: float = rng.randf_range(0.0, TAU)
			var dm: float = rng.randf_range(28.0, 190.0)
			dir = Vector3(cos(ang) * dm, sin(ang) * dm, PlanetWorld.PLANET_RADIUS).normalized()
		else:
			# 全球各大洲随机分布
			dir = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var cat: String = land_cats[placed % land_cats.size()]
		var surf_r: float = world.get_surface_radius(dir)
		if cat != "bird" and surf_r < PlanetWorld.PLANET_RADIUS - 0.1:
			continue # 陆地动物仅投放在陆地上
		_spawn_planet_animal(dir, cat)
		placed += 1

## 在全球海洋与东南景观海湾中投放严格水下游动的真实 3D 小/中/大型鱼群（BarramundiFish.glb）
func _spawn_ocean_fish_school() -> void:
	if _ocean_fish_spawned:
		return
	_ocean_fish_spawned = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 202608
	var fish_cats: Array[String] = ["fish_small", "fish_medium", "fish_large"]
	var bay_dir: Vector3 = world.get_scenic_bay_dir()
	var bay_b: Basis = PlanetWorld.make_surface_basis(bay_dir, Vector3.UP)
	var spawned: int = 0
	for attempt in range(360):
		if spawned >= 24:
			break
		var dir: Vector3
		if spawned < 8 and attempt < 60:
			# 优先在东南景观海湾（距基地 78m）投放 8 条小/中/大型鱼群，走近海湾立即可见水下游鱼！
			var a: float = rng.randf_range(0.0, TAU)
			var rm: float = sqrt(rng.randf()) * 20.0
			dir = (bay_dir * PlanetWorld.PLANET_RADIUS + (bay_b.x * cos(a) + bay_b.z * sin(a)) * rm).normalized()
		elif attempt < 180:
			var ang: float = rng.randf_range(0.0, TAU)
			var dm: float = rng.randf_range(95.0, 320.0)
			dir = Vector3(cos(ang) * dm, sin(ang) * dm, PlanetWorld.PLANET_RADIUS).normalized()
		else:
			dir = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var surf_r: float = world.get_surface_radius(dir)
		if surf_r >= PlanetWorld.PLANET_RADIUS - 2.3:
			continue # 仅在深水海域投放
		var fish := Node3D.new()
		fish.set_script(PlanetAnimalScript)
		fish.world_ref = world
		fish.is_fish = true
		fish.animal_category = fish_cats[spawned % fish_cats.size()]
		fish.fish_swim_radius = lerpf(surf_r + 0.65, PlanetWorld.PLANET_RADIUS - 1.45, rng.randf_range(0.25, 0.75))
		fish.position = dir * fish.fish_swim_radius
		fish.basis = PlanetWorld.make_surface_basis(dir, Vector3.UP)
		_animals_root.add_child(fish)
		animals.append({"dir": dir, "node": fish})
		spawned += 1

## 🎬 一键构建 100% 终局满开发演示场景（不覆盖玩家正常存档）
func _apply_demo_endgame_showcase() -> void:
	demo_mode = true
	credits = 185000000.0
	energy = 860.0
	minerals = 2400.0
	oxygen = 880.0
	biomass = 720.0
	specialty = 65.0
	water_bonus = 0.25
	ocean_surface_applied = true
	flora_surface_applied = true
	victory_shown = true
	active_atmosphere = "hyper_oxygen"
	unlocked_atmospheres = ["nitrogen_oxygen", "hyper_oxygen", "xenon_aurora", "amber_greenhouse"]
	world.set_atmosphere_type(active_atmosphere)

	dyson_nodes = 16
	world.set_dyson_nodes(dyson_nodes)
	colony_levels = {"vulcan": 5, "glacies": 5, "aether": 4, "gaia": 5}
	weapon_levels = {"laser_grid": 5, "missile_silo": 4, "plasma_shield": 4, "stellar_railgun": 3}
	cargo_items = {"water_tank": 60, "animal_pod": 35, "oxygen_tank": 8, "bio_pod": 45}

	# 沿赤道着陆基地环绕布设整片科幻设施 + 合金道路 + 发光电网
	var base_b: Basis = PlanetWorld.make_surface_basis(PlanetWorld.LANDING_DIR, Vector3.UP)
	var layout := [
		["solar",   14.0, -10.0, 3],
		["solar",   18.0,  -4.0, 3],
		["drill",   18.0,   5.0, 3],
		["oxygen", -16.0, -10.0, 3],
		["thermal",-18.0,   4.0, 3],
		["biodome", 10.0,  14.0, 3],
		["biodome",-10.0,  14.0, 3],
		["orbital",  0.0,  18.0, 3]
	]
	for item in layout:
		var d: Vector3 = (PlanetWorld.LANDING_DIR * PlanetWorld.PLANET_RADIUS + base_b.x * float(item[1]) + base_b.z * float(item[2])).normalized()
		_spawn_building_instance(d, item[0], int(item[3]), 0)

	# 铺设门前科幻合金主干道
	for rz in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0]:
		var rd: Vector3 = (PlanetWorld.LANDING_DIR * PlanetWorld.PLANET_RADIUS + base_b.z * rz).normalized()
		base_net.place_road(world.get_exact_surface_point(rd), base_b.z)

	# 落成终局高空磁悬浮观光轨道 + 双层科幻别墅 + 4 件可互动生活工具
	endgame_home_built = true
	endgame_home.build_home_and_monorail(PlanetWorld.LANDING_DIR)

	# 近景投放小型、中型、大型动物与空中飞禽 + 全球各地生态分布 + 海洋水下鱼群
	var demo_near_cats: Array[String] = ["small", "small", "medium", "medium", "large", "large", "bird", "bird"]
	for k in range(demo_near_cats.size()):
		var a: float = float(k) * (TAU / float(demo_near_cats.size())) + 0.2
		var ad: Vector3 = (PlanetWorld.LANDING_DIR * PlanetWorld.PLANET_RADIUS + (base_b.x * cos(a) + base_b.z * sin(a)) * 13.5).normalized()
		_spawn_planet_animal(ad, demo_near_cats[k])
	_spawn_global_ecosystem_animals(34)
	_spawn_ocean_fish_school()

	last_stage_name = GameData.get_stage_info(1.0)["name"]

# ==============================================================================
# 🌌 写实 3D 恒星系操作终端：3D 星系总览 ↔ 点开天体近景特写 + 开发进度条（按 O 打开）
# ==============================================================================
func _open_galaxy_panel() -> void:
	SfxManager.play_click()
	_galaxy_inspecting = false
	if _galaxy_3d != null:
		_galaxy_3d.set_inspect_mode(false, _galaxy_selected_body)
	_sync_galaxy_map_state()
	_rebuild_galaxy_rows()
	_galaxy_overlay.visible = true

func _sync_galaxy_map_state() -> void:
	if _galaxy_3d == null:
		return
	var t_active: bool = not active_threat.is_empty()
	var t_prog: float = 0.0
	if t_active:
		t_prog = 1.0 - clampf(float(active_threat["timer"]) / max(1.0, float(active_threat["max_time"])), 0.0, 1.0)
	_galaxy_3d.sync_state(dyson_nodes, colony_levels, GameData.get_atmosphere(active_atmosphere)["color"], weapon_levels, t_active, t_prog)

func _get_defense_power(threat_type: String = "") -> int:
	var total: float = 0.0
	for w in GameData.DEFENSE_WEAPONS:
		var lv: int = int(weapon_levels.get(w["id"], 0))
		if lv <= 0:
			continue
		var p: float = float(w["power_per_lv"]) * float(lv)
		if threat_type != "" and (w["counter"] == threat_type or w["counter"] == "all"):
			p *= 1.5
		total += p
	return int(round(total))

func _spawn_galaxy_threat() -> void:
	var base_t: Dictionary = GameData.GALAXY_THREATS[randi() % GameData.GALAXY_THREATS.size()]
	var scale_f: float = 1.0 + _get_terra_progress() * 1.2 + float(dyson_nodes) * 0.08
	var pwr: int = int(round(float(base_t["base_power"]) * scale_f))
	active_threat = {
		"type": base_t["type"],
		"name": base_t["name"],
		"power": pwr,
		"timer": 38.0,
		"max_time": 38.0,
		"reward_credits": int(round(float(base_t["reward_credits"]) * scale_f)),
		"reward_minerals": int(round(float(base_t["reward_minerals"]) * scale_f))
	}
	SfxManager.play_error()
	_show_toast("⚠️ 深空雷达警报：【%s】(强度 %d) 预计 38 秒后抵达！按 O 打开星系防御拦截！" % [active_threat["name"], pwr], Color("#f43f5e"))
	if _galaxy_overlay.visible:
		_rebuild_galaxy_rows()

func _resolve_galaxy_threat(manual_fire: bool) -> void:
	if active_threat.is_empty():
		return
	var t_name: String = active_threat["name"]
	var t_power: int = int(active_threat["power"])
	var my_power: int = _get_defense_power(active_threat["type"])
	if _galaxy_3d != null:
		_galaxy_3d.trigger_weapon_salvo()

	if my_power >= t_power:
		SfxManager.play_milestone()
		_show_toast("🛡️ 星系防卫网已完美拦截【%s】，星系设施与资源安然无恙！" % t_name, Color("#34d399"))
	elif manual_fire:
		SfxManager.play_error()
		_show_toast("火力不足（当前战力 %d / 需 %d）！请先升级星系防御武器再拦截！" % [my_power, t_power], Color("#fbbf24"))
		return
	else:
		# 防御不足但护盾减伤，仅损失少量星币与能源，不毁建筑
		var shield_lv: int = int(weapon_levels.get("plasma_shield", 0))
		var dmg_ratio: float = max(0.25, 1.0 - float(shield_lv) * 0.14)
		var loss_c: int = int(round(min(credits * 0.18, 160.0) * dmg_ratio))
		var loss_e: int = int(round(min(energy * 0.25, 35.0) * dmg_ratio))
		credits = max(0.0, credits - float(loss_c))
		energy = max(0.0, energy - float(loss_e))
		SfxManager.play_demolish()
		_show_toast("⚠️ 防御不足！星系遭【%s】冲击，损失 💰%d 星币 ⚡%d 能源（建议按 O 建造轨道武器）" % [t_name, loss_c, loss_e], Color("#f43f5e"))

	active_threat = {}
	_sync_galaxy_map_state()
	if _galaxy_overlay.visible:
		_rebuild_galaxy_rows()
	_save_game()

func _build_galaxy_overlay() -> void:
	_galaxy_overlay = ColorRect.new()
	_galaxy_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_galaxy_overlay.color = Color(0.01, 0.02, 0.06, 0.86)
	_galaxy_overlay.visible = false
	ui_root.add_child(_galaxy_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -560
	panel.offset_right = 560
	panel.offset_top = -320
	panel.offset_bottom = 320
	panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.22, 0.78, 1.0, 0.55), Color(0.02, 0.05, 0.11, 0.98), 16))
	_galaxy_overlay.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var head := HBoxContainer.new()
	root_v.add_child(head)
	var title := Label.new()
	title.text = "🌌 KEPLER 恒星系 3D 全息指挥终端  —  右键旋转 · 滚轮缩放 · 单击选中 · 双击近景特写"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#7dd3fc"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "✕ 关闭 (O)"
	btn_close.custom_minimum_size = Vector2(96, 32)
	btn_close.pressed.connect(func():
		SfxManager.play_click()
		_galaxy_overlay.visible = false
	)
	head.add_child(btn_close)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root_v.add_child(split)

	# 左侧：真正的 3D 写实星系 SubViewportContainer
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_stretch_ratio = 1.75
	map_frame.add_theme_stylebox_override("panel", _make_glass_style(Color(0.22, 0.72, 1.0, 0.45), Color(0.01, 0.02, 0.05, 1.0), 12))
	split.add_child(map_frame)

	_galaxy_3d = SubViewportContainer.new()
	_galaxy_3d.set_script(Galaxy3DScript)
	_galaxy_3d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_galaxy_3d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_galaxy_3d.body_selected.connect(func(bid: String):
		_galaxy_selected_body = bid
		SfxManager.play_click()
		_rebuild_galaxy_rows()
	)
	_galaxy_3d.body_inspected.connect(func(bid: String):
		_galaxy_selected_body = bid
		_galaxy_inspecting = true
		SfxManager.play_event()
		_rebuild_galaxy_rows()
	)
	map_frame.add_child(_galaxy_3d)

	# 右侧：天体详情、开发进度条与操控区
	var detail_frame := PanelContainer.new()
	detail_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_frame.size_flags_stretch_ratio = 1.0
	detail_frame.add_theme_stylebox_override("panel", _make_glass_style(Color(0.30, 0.58, 0.90, 0.42), Color(0.04, 0.08, 0.15, 0.96), 12))
	split.add_child(detail_frame)

	_galaxy_detail_box = VBoxContainer.new()
	_galaxy_detail_box.add_theme_constant_override("separation", 10)
	detail_frame.add_child(_galaxy_detail_box)

func _add_dev_progress_bar(parent: VBoxContainer, pct: float, bar_color: Color, stage_text: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl_s := Label.new()
	lbl_s.text = "开发进度：%s" % stage_text
	lbl_s.add_theme_font_size_override("font_size", 13)
	lbl_s.add_theme_color_override("font_color", bar_color)
	lbl_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl_s)

	var lbl_p := Label.new()
	lbl_p.text = "%.0f%%" % pct
	lbl_p.add_theme_font_size_override("font_size", 13)
	lbl_p.add_theme_color_override("font_color", Color("#f8fafc"))
	row.add_child(lbl_p)

	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, 14)
	pb.show_percentage = false
	pb.value = pct
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.14, 0.24, 0.95)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = bar_color
	fill.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	parent.add_child(pb)

func _rebuild_galaxy_rows() -> void:
	_sync_galaxy_map_state()
	for c in _galaxy_detail_box.get_children():
		c.queue_free()

	# 顶部模式标签切换：[🪐 天体开发] vs [🛡️ 星系防御武器]
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	_galaxy_detail_box.add_child(tab_row)

	var btn_tab_dev := Button.new()
	btn_tab_dev.text = "🪐 天体开发"
	btn_tab_dev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_tab_dev.disabled = not _galaxy_tab_defense
	btn_tab_dev.pressed.connect(func():
		_galaxy_tab_defense = false
		SfxManager.play_click()
		_rebuild_galaxy_rows()
	)
	tab_row.add_child(btn_tab_dev)

	var btn_tab_def := Button.new()
	btn_tab_def.text = "🛡️ 防御武器 (%d)" % _get_defense_power() if active_threat.is_empty() else "⚠️ 拦截威胁！"
	btn_tab_def.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_tab_def.disabled = _galaxy_tab_defense
	btn_tab_def.pressed.connect(func():
		_galaxy_tab_defense = true
		SfxManager.play_click()
		_rebuild_galaxy_rows()
	)
	tab_row.add_child(btn_tab_def)

	# 顶部星系经济与视角切换按钮
	var top_r := HBoxContainer.new()
	_galaxy_detail_box.add_child(top_r)
	var sum_lbl := Label.new()
	sum_lbl.text = "💰 %s  (+%s/s)" % [_fmt_big(credits), _fmt_big(rate_credits)]
	sum_lbl.add_theme_color_override("font_color", Color("#fde047"))
	sum_lbl.add_theme_font_size_override("font_size", 14)
	sum_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(sum_lbl)

	var btn_view := Button.new()
	btn_view.custom_minimum_size = Vector2(124, 28)
	if _galaxy_inspecting:
		btn_view.text = "← 返回星系总览"
		btn_view.pressed.connect(func():
			_galaxy_inspecting = false
			_galaxy_3d.set_inspect_mode(false)
			SfxManager.play_click()
			_rebuild_galaxy_rows()
		)
	else:
		btn_view.text = "🔍 点开近景查看"
		btn_view.pressed.connect(func():
			_galaxy_inspecting = true
			_galaxy_3d.set_inspect_mode(true, _galaxy_selected_body)
			SfxManager.play_event()
			_rebuild_galaxy_rows()
		)
	top_r.add_child(btn_view)

	_galaxy_detail_box.add_child(HSeparator.new())

	if _galaxy_tab_defense:
		_build_defense_tab_ui()
		return

	if _galaxy_selected_body == "sun":
		var d_cost: Dictionary = GameData.get_dyson_node_cost(dyson_nodes)
		var pct: float = (float(dyson_nodes) / float(MAX_DYSON_NODES)) * 100.0
		var st_name: String = "未启动" if dyson_nodes == 0 else ("第一戴森环" if dyson_nodes < 5 else ("双层戴森环" if dyson_nodes < 12 else ("三层戴森球" if dyson_nodes < 20 else "恒星戴森球圆满")))

		var t1 := Label.new()
		t1.text = "☀️ 主恒星 · 戴森能源收集"
		t1.add_theme_font_size_override("font_size", 19)
		t1.add_theme_color_override("font_color", Color("#fde047"))
		_galaxy_detail_box.add_child(t1)

		_add_dev_progress_bar(_galaxy_detail_box, pct, Color("#fde047"), "%s (%d/%d)" % [st_name, dyson_nodes, MAX_DYSON_NODES])

		var t2 := Label.new()
		t2.text = "单节点收益：💰+35万/s · ⚡+15 能源/s\n当前恒星总产出：💰+%s/s · ⚡+%d/s\n\n点开近景可 360° 观测恒星日冕与逐层建起的 3D 黄金戴森收集环！" % [_fmt_big(dyson_nodes * 350000.0), dyson_nodes * 15]
		t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t2.add_theme_color_override("font_color", Color("#cbd5e1"))
		t2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_galaxy_detail_box.add_child(t2)

		var dbtn := Button.new()
		dbtn.custom_minimum_size = Vector2(0, 44)
		if dyson_nodes >= MAX_DYSON_NODES:
			dbtn.text = "★ 恒星戴森球开发 100%"
			dbtn.disabled = true
		else:
			dbtn.text = "☀️ 发射戴森节点 (💰%s · ⛏️%d)" % [_fmt_big(d_cost["credits"]), d_cost["minerals"]]
			dbtn.disabled = (credits < d_cost["credits"] or minerals < d_cost["minerals"])
			dbtn.pressed.connect(_on_launch_dyson_node)
		_galaxy_detail_box.add_child(dbtn)

	elif _galaxy_selected_body == "home":
		var atmo_cfg: Dictionary = GameData.get_atmosphere(active_atmosphere)
		var spec_cfg: Dictionary = GameData.get_planet_specialty(planet_index)
		var pct: float = _get_terra_progress() * 100.0

		var t1 := Label.new()
		t1.text = "★ 主星 · KEPLER-%02d" % planet_index
		t1.add_theme_font_size_override("font_size", 19)
		t1.add_theme_color_override("font_color", atmo_cfg["color"])
		_galaxy_detail_box.add_child(t1)

		_add_dev_progress_bar(_galaxy_detail_box, pct, atmo_cfg["color"], GameData.get_stage_info(_get_terra_progress())["name"])

		var t2 := Label.new()
		t2.text = "大气结构：%s\n本星特产：💎 %s\n星球动物：%d 只（含氧体型 %.2fx）\n\n所有已开发外星的星币收益与水/植物/动物空投都将自动汇入主星！" % [
			atmo_cfg["name"], spec_cfg["name"], animals.size(), _get_oxygen_bio_scale()
		]
		t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t2.add_theme_color_override("font_color", Color("#cbd5e1"))
		t2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_galaxy_detail_box.add_child(t2)

		var btn_dep := Button.new()
		btn_dep.text = "🎒 打开主星货舱与大气面板"
		btn_dep.custom_minimum_size = Vector2(0, 42)
		btn_dep.pressed.connect(func():
			_galaxy_overlay.visible = false
			_open_deploy_panel()
		)
		_galaxy_detail_box.add_child(btn_dep)

	else:
		var stage_names := ["未勘探", "前哨着陆", "轨道矿网", "自动精炼", "航运枢纽", "全面开发"]
		for col_cfg in GameData.COLONY_PLANETS:
			if col_cfg["id"] == _galaxy_selected_body:
				var cid: String = col_cfg["id"]
				var lv: int = int(colony_levels.get(cid, 0))
				var cost: int = GameData.get_colony_upgrade_cost(col_cfg, lv)
				var pct: float = float(lv) * 20.0

				var t1 := Label.new()
				t1.text = col_cfg["name"]
				t1.add_theme_font_size_override("font_size", 19)
				t1.add_theme_color_override("font_color", col_cfg["color"])
				_galaxy_detail_box.add_child(t1)

				_add_dev_progress_bar(_galaxy_detail_box, pct, col_cfg["color"], "%s (Lv.%d/5)" % [stage_names[clampi(lv, 0, 5)], lv])

				var t2 := Label.new()
				t2.text = "当前星币收益：💰+%s/s\n轨道设施：%d 座自动化轨道站\n\n%s" % [_fmt_big(float(col_cfg["credits_per_lv"]) * float(lv)), lv, col_cfg["desc"]]
				t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				t2.add_theme_color_override("font_color", Color("#cbd5e1"))
				t2.size_flags_vertical = Control.SIZE_EXPAND_FILL
				_galaxy_detail_box.add_child(t2)

				var cbtn := Button.new()
				cbtn.custom_minimum_size = Vector2(0, 44)
				if lv >= 5:
					cbtn.text = "★ 该星球开发已达 100%"
					cbtn.disabled = true
				else:
					cbtn.text = ("🚀 投资建立前哨站 (💰%s)" % _fmt_big(cost)) if lv == 0 else ("⬆️ 推进开发至 %d%% (💰%s)" % [(lv + 1) * 20, _fmt_big(cost)])
					cbtn.disabled = credits < cost
					cbtn.pressed.connect(_on_upgrade_colony.bind(cid))
				_galaxy_detail_box.add_child(cbtn)
				break

	# 底部天体总览快速切换列表（实时显示每颗星球的开发进度%）
	_galaxy_detail_box.add_child(HSeparator.new())
	var qgrid := GridContainer.new()
	qgrid.columns = 3
	qgrid.add_theme_constant_override("h_separation", 6)
	qgrid.add_theme_constant_override("v_separation", 6)
	_galaxy_detail_box.add_child(qgrid)
	var quick_list := [
		["sun", "☀️ 恒星 %d%%" % int(float(dyson_nodes) / float(MAX_DYSON_NODES) * 100.0)],
		["home", "★ 主星 %d%%" % int(_get_terra_progress() * 100.0)],
		["vulcan", "🔥 熔岩 %d%%" % (int(colony_levels.get("vulcan", 0)) * 20)],
		["glacies", "❄️ 水星 %d%%" % (int(colony_levels.get("glacies", 0)) * 20)],
		["aether", "🟣 气巨 %d%%" % (int(colony_levels.get("aether", 0)) * 20)],
		["gaia", "🌿 生态 %d%%" % (int(colony_levels.get("gaia", 0)) * 20)]
	]
	for q in quick_list:
		var qb := Button.new()
		qb.text = q[1]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.add_theme_font_size_override("font_size", 11)
		qb.pressed.connect(func():
			_galaxy_selected_body = q[0]
			if _galaxy_inspecting:
				_galaxy_3d.set_inspect_mode(true, q[0])
			SfxManager.play_click()
			_rebuild_galaxy_rows()
		)
		qgrid.add_child(qb)

func _on_launch_dyson_node() -> void:
	if dyson_nodes >= MAX_DYSON_NODES:
		return
	var cost: Dictionary = GameData.get_dyson_node_cost(dyson_nodes)
	if credits < cost["credits"] or minerals < cost["minerals"]:
		SfxManager.play_error()
		return
	credits -= float(cost["credits"])
	minerals -= float(cost["minerals"])
	dyson_nodes += 1
	_recalc_rates()
	SfxManager.play_milestone()
	_show_toast("☀️ 第 %d 座戴森光帆节点已入轨！抬头看太阳周围已亮起黄金戴森环（💰+35万/s ⚡+15/s）！" % dyson_nodes, Color("#fde047"))
	_rebuild_galaxy_rows()
	_save_game()

func _on_upgrade_colony(cid: String) -> void:
	for col_cfg in GameData.COLONY_PLANETS:
		if col_cfg["id"] == cid:
			var lv: int = int(colony_levels.get(cid, 0))
			if lv >= 5:
				return
			var cost: int = GameData.get_colony_upgrade_cost(col_cfg, lv)
			if credits < cost:
				SfxManager.play_error()
				return
			credits -= float(cost)
			colony_levels[cid] = lv + 1
			_recalc_rates()
			SfxManager.play_milestone()
			_show_toast("🪐 【%s】已升级至 Lv.%d！星际航线收益大幅飙升！" % [col_cfg["name"], lv + 1], col_cfg["color"])
			_rebuild_galaxy_rows()
			_save_game()
			return

func _build_defense_tab_ui() -> void:
	# 1. 深空雷达当前威胁警报卡片
	if not active_threat.is_empty():
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", _make_glass_style(Color("#f43f5e"), Color(0.24, 0.05, 0.08, 0.94), 8))
		_galaxy_detail_box.add_child(tp)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 6)
		tp.add_child(tv)
		var eff_pwr: int = _get_defense_power(active_threat["type"])
		var tl := Label.new()
		tl.text = "⚠️ 来袭：%s\n威胁强度：%d  |  我方有效火力：%d" % [active_threat["name"], int(active_threat["power"]), eff_pwr]
		tl.add_theme_color_override("font_color", Color("#fda4af"))
		tl.add_theme_font_size_override("font_size", 13)
		tv.add_child(tl)

		var fbtn := Button.new()
		fbtn.text = "🔥 全武器齐射拦截！"
		fbtn.custom_minimum_size = Vector2(0, 34)
		fbtn.pressed.connect(_resolve_galaxy_threat.bind(true))
		tv.add_child(fbtn)
	else:
		var ok_lbl := Label.new()
		if dyson_nodes < 1:
			ok_lbl.text = "🛡️ 星系静默安全期（开发恒星戴森工程后将开始出现深空危险）"
		else:
			ok_lbl.text = "🛡️ 深空雷达正常：暂无迫近威胁（基础总战力：%d）" % _get_defense_power()
		ok_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ok_lbl.add_theme_color_override("font_color", Color("#34d399"))
		ok_lbl.add_theme_font_size_override("font_size", 12)
		_galaxy_detail_box.add_child(ok_lbl)

	# 2. 4 种科幻轨道防御武器升级列表
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_galaxy_detail_box.add_child(scroll)

	var wbox := VBoxContainer.new()
	wbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wbox.add_theme_constant_override("separation", 8)
	scroll.add_child(wbox)

	for w in GameData.DEFENSE_WEAPONS:
		var wid: String = w["id"]
		var lv: int = int(weapon_levels.get(wid, 0))
		var cost: int = GameData.get_weapon_upgrade_cost(w, lv)

		var wp := PanelContainer.new()
		wp.add_theme_stylebox_override("panel", _make_glass_style(w["color"], Color(0.05, 0.10, 0.18, 0.94), 8))
		wbox.add_child(wp)

		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 4)
		wp.add_child(wv)

		var wh := HBoxContainer.new()
		wv.add_child(wh)
		var wl1 := Label.new()
		wl1.text = "%s  Lv.%d/5" % [w["name"], lv]
		wl1.add_theme_color_override("font_color", w["color"])
		wl1.add_theme_font_size_override("font_size", 14)
		wl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wh.add_child(wl1)

		var wbtn := Button.new()
		wbtn.custom_minimum_size = Vector2(126, 28)
		if lv >= 5:
			wbtn.text = "已满级"
			wbtn.disabled = true
		else:
			wbtn.text = ("部署 💰%s" if lv == 0 else "升级 💰%s") % _fmt_big(cost)
			wbtn.disabled = credits < cost
			wbtn.pressed.connect(_on_upgrade_weapon.bind(wid))
		wh.add_child(wbtn)

		var wl2 := Label.new()
		wl2.text = "火力 +%d | %s" % [int(w["power_per_lv"]) * max(1, lv), w["desc"]]
		wl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl2.add_theme_color_override("font_color", Color("#cbd5e1"))
		wl2.add_theme_font_size_override("font_size", 11)
		wv.add_child(wl2)

func _fmt_big(v: float) -> String:
	if v >= 100000000.0:
		return "%.2f亿" % (v / 100000000.0)
	if v >= 10000.0:
		return "%.0f万" % (v / 10000.0)
	return "%d" % int(v)

func _on_upgrade_weapon(wid: String) -> void:
	for w in GameData.DEFENSE_WEAPONS:
		if w["id"] == wid:
			var lv: int = int(weapon_levels.get(wid, 0))
			if lv >= 5:
				return
			var cost: int = GameData.get_weapon_upgrade_cost(w, lv)
			if credits < cost:
				SfxManager.play_error()
				return
			credits -= float(cost)
			weapon_levels[wid] = lv + 1
			_sync_galaxy_map_state()
			SfxManager.play_upgrade()
			_show_toast("🛡️ 已部署/升级【%s】至 Lv.%d！星系防卫火力提升至 %d！" % [w["name"], lv + 1, _get_defense_power()], w["color"])
			_rebuild_galaxy_rows()
			_save_game()
			return

func _create_res_label(color: Color) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", color)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lbl

# ==============================================================================
# 💾 多槽位手动/自动存档管理面板（按 K 打开，F5 快速存档，F8 快速读档）
# ==============================================================================
func _build_save_overlay() -> void:
	_save_overlay = ColorRect.new()
	_save_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_overlay.color = Color(0.02, 0.04, 0.09, 0.78)
	_save_overlay.visible = false
	ui_root.add_child(_save_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -360
	panel.offset_right = 360
	panel.offset_top = -255
	panel.offset_bottom = 255
	panel.add_theme_stylebox_override("panel", _make_glass_style(Color("#34d399"), Color(0.04, 0.09, 0.16, 0.96), 14))
	_save_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "💾 存档与读档管理（F5 快速存档 · F8 快速读档）"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#34d399"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕ 关闭 (K)"
	close_btn.custom_minimum_size = Vector2(96, 32)
	close_btn.pressed.connect(func():
		SfxManager.play_click()
		_save_overlay.visible = false
	)
	header.add_child(close_btn)

	vbox.add_child(HSeparator.new())

	_save_rows_box = VBoxContainer.new()
	_save_rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_save_rows_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_save_rows_box)

	var footer := Label.new()
	footer.text = "存档目录：%s" % ProjectSettings.globalize_path("user://")
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color("#94a3b8"))
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(footer)

func _open_save_panel() -> void:
	SfxManager.play_click()
	_rebuild_save_rows()
	_save_overlay.visible = true

func _rebuild_save_rows() -> void:
	for c in _save_rows_box.get_children():
		c.queue_free()

	var slots := [
		{"id": "auto",   "name": "🔄 自动存档（每 15 秒自动保存）", "color": Color("#38bdf8"), "allow_manual_save": false},
		{"id": "slot_1", "name": "💾 手动存档 1（F5 / F8 快捷槽）", "color": Color("#34d399"), "allow_manual_save": true},
		{"id": "slot_2", "name": "💾 手动存档 2", "color": Color("#fde047"), "allow_manual_save": true},
		{"id": "slot_3", "name": "💾 手动存档 3", "color": Color("#c084fc"), "allow_manual_save": true}
	]

	for s in slots:
		var sid: String = s["id"]
		var path: String = _get_slot_path(sid)
		var exists: bool = FileAccess.file_exists(path)
		var meta_text: String = "空槽位 — 尚未保存进度"
		if exists:
			var f := FileAccess.open(path, FileAccess.READ)
			if f != null:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if typeof(parsed) == TYPE_DICTIONARY:
					var dt: String = String(parsed.get("saved_at", "未知时间"))
					var p_idx: int = int(parsed.get("planet_index", 1))
					var pct: int = int(parsed.get("terra_pct", 0))
					var cr: float = float(parsed.get("credits", 0.0))
					var dn: int = int(parsed.get("dyson_nodes", 0))
					var bc: int = (parsed.get("buildings", []) as Array).size() if typeof(parsed.get("buildings", [])) == TYPE_ARRAY else 0
					meta_text = "时间：%s  |  第 %d 颗星球 · 改造 %d%%\n💰 %s  |  ☀️ 戴森 %d  |  🏗️ 建筑 %d" % [dt, p_idx, pct, _fmt_big(cr), dn, bc]

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_glass_style(s["color"], Color(0.06, 0.12, 0.22, 0.94), 10))
		_save_rows_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var l1 := Label.new()
		l1.text = s["name"]
		l1.add_theme_font_size_override("font_size", 15)
		l1.add_theme_color_override("font_color", s["color"])
		info.add_child(l1)

		var l2 := Label.new()
		l2.text = meta_text
		l2.add_theme_font_size_override("font_size", 12)
		l2.add_theme_color_override("font_color", Color("#cbd5e1") if exists else Color("#64748b"))
		info.add_child(l2)

		var btns := HBoxContainer.new()
		btns.add_theme_constant_override("separation", 6)
		btns.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(btns)

		if bool(s["allow_manual_save"]):
			var btn_save := Button.new()
			btn_save.text = "💾 保存"
			btn_save.custom_minimum_size = Vector2(76, 36)
			btn_save.pressed.connect(_save_to_slot.bind(sid, true))
			btns.add_child(btn_save)

		var btn_load := Button.new()
		btn_load.text = "📂 读取"
		btn_load.custom_minimum_size = Vector2(76, 36)
		btn_load.disabled = not exists
		btn_load.pressed.connect(_load_from_slot.bind(sid, false))
		btns.add_child(btn_load)

		var btn_del := Button.new()
		btn_del.text = "🗑️"
		btn_del.tooltip_text = "删除此存档"
		btn_del.custom_minimum_size = Vector2(40, 36)
		btn_del.disabled = not exists
		btn_del.pressed.connect(_delete_save_slot.bind(sid))
		btns.add_child(btn_del)
