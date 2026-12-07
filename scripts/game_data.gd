extends RefCounted

## 建筑静态配置表
const BUILDINGS: Dictionary = {
	"solar": {
		"id": "solar",
		"name": "太阳能阵列",
		"short": "光能",
		"desc": "展开光伏翼板，将恒星辐射转化为稳定能源。",
		"color": Color("#38bdf8"),
		"accent": Color("#fde047"),
		"cost_minerals": 20,
		"cost_energy": 0,
		"prod_energy": 4.5,
		"prod_minerals": 0.0,
		"prod_oxygen": 0.0,
		"prod_biomass": 0.0,
		"unlock_progress": 0.0,
		"max_level": 3
	},
	"drill": {
		"id": "drill",
		"name": "深层采矿机",
		"short": "采矿",
		"desc": "激光钻探地壳，源源不断提取稀有钛矿。",
		"color": Color("#f59e0b"),
		"accent": Color("#fb923c"),
		"cost_minerals": 25,
		"cost_energy": 5,
		"prod_energy": -1.5,
		"prod_minerals": 4.2,
		"prod_oxygen": 0.0,
		"prod_biomass": 0.0,
		"unlock_progress": 0.0,
		"max_level": 3
	},
	"oxygen": {
		"id": "oxygen",
		"name": "大气制氧塔",
		"short": "制氧",
		"desc": "电解岩石氧化物，逐步编织蔚蓝大气层。",
		"color": Color("#22d3ee"),
		"accent": Color("#a5f3fc"),
		"cost_minerals": 40,
		"cost_energy": 10,
		"prod_energy": -2.2,
		"prod_minerals": 0.0,
		"prod_oxygen": 3.5,
		"prod_biomass": 0.0,
		"unlock_progress": 0.0,
		"max_level": 3
	},
	"thermal": {
		"id": "thermal",
		"name": "地热融冰站",
		"short": "融冰",
		"desc": "激活地幔热流，融化极地冻土，催生液态海洋。",
		"color": Color("#f43f5e"),
		"accent": Color("#fda4af"),
		"cost_minerals": 75,
		"cost_energy": 20,
		"prod_energy": 1.0,
		"prod_minerals": 0.0,
		"prod_oxygen": 2.4,
		"prod_biomass": 1.8,
		"unlock_progress": 0.12,
		"max_level": 3
	},
	"biodome": {
		"id": "biodome",
		"name": "生态穹顶",
		"short": "生态",
		"desc": "培育耐辐射绿藻与森林，让荒漠蔓延成生机绿洲。",
		"color": Color("#34d399"),
		"accent": Color("#a7f3d0"),
		"cost_minerals": 110,
		"cost_energy": 30,
		"prod_energy": -2.8,
		"prod_minerals": 0.0,
		"prod_oxygen": 2.0,
		"prod_biomass": 5.0,
		"unlock_progress": 0.25,
		"max_level": 3
	},
	"orbital": {
		"id": "orbital",
		"name": "量子科研站",
		"short": "科研",
		"desc": "部署轨道巡航无人机，提升全星球 +18% 综合产出效率。",
		"color": Color("#a78bfa"),
		"accent": Color("#e9d5ff"),
		"cost_minerals": 160,
		"cost_energy": 50,
		"prod_energy": -3.5,
		"prod_minerals": 2.0,
		"prod_oxygen": 1.8,
		"prod_biomass": 2.2,
		"efficiency_bonus": 0.18,
		"unlock_progress": 0.40,
		"max_level": 3
	}
}

const BUILDING_ORDER: Array[String] = [
	"solar", "drill", "oxygen", "thermal", "biodome", "orbital"
]

## 各星球专属特产稀有矿物库（随星球编号轮换，跃迁新星球可发现新特产）
const SPECIALTY_ORES: Array[Dictionary] = [
	{
		"id": "void_amethyst",
		"name": "虚空紫晶",
		"color": Color("#c084fc"),
		"bright": Color("#f3e8ff"),
		"desc": "KEPLER 星域罕见的量子谐振紫晶，可驱动全星超频催化。"
	},
	{
		"id": "solar_ruby",
		"name": "炎核红钻",
		"color": Color("#fb7185"),
		"bright": Color("#ffe4e6"),
		"desc": "地幔高压结晶形成的赤红火钻，蕴含惊人热能与催化活性。"
	},
	{
		"id": "astral_emerald",
		"name": "翡翠星髓",
		"color": Color("#34d399"),
		"bright": Color("#d1fae5"),
		"desc": "富含稀有有机催化剂的荧光星髓，能极大加速生态演化。"
	},
	{
		"id": "cryo_sapphire",
		"name": "极光寒晶",
		"color": Color("#38bdf8"),
		"bright": Color("#e0f2fe"),
		"desc": "低温超导星际蓝钻，可释放高纯度电离氧与超导能流。"
	}
]

static func get_planet_specialty(p_index: int) -> Dictionary:
	return SPECIALTY_ORES[(max(1, p_index) - 1) % SPECIALTY_ORES.size()]

## 可购买更换的星球大气结构配方
const ATMOSPHERES: Array[Dictionary] = [
	{
		"id": "nitrogen_oxygen",
		"name": "氮氧宜居大气",
		"cost": 0,
		"color": Color("#38bdf8"),
		"ambient": Color("#4a6b94"),
		"sun_tint": Color("#fff5e4"),
		"ox_mult": 1.0,
		"bio_mult": 1.0,
		"energy_mult": 1.0,
		"max_size": 2.15,
		"desc": "均衡清澈的蔚蓝大气，标准宜居环境。"
	},
	{
		"id": "hyper_oxygen",
		"name": "高氧巨兽大气",
		"cost": 16000000,
		"color": Color("#2dd4bf"),
		"ambient": Color("#2a756c"),
		"sun_tint": Color("#e0fff4"),
		"ox_mult": 1.60,
		"bio_mult": 1.15,
		"energy_mult": 1.0,
		"max_size": 2.85,
		"desc": "氧气产出 +60%！超高含氧量让动植物突破上限长成巨兽！"
	},
	{
		"id": "xenon_aurora",
		"name": "紫晶氙气极光大气",
		"cost": 22000000,
		"color": Color("#c084fc"),
		"ambient": Color("#553c7a"),
		"sun_tint": Color("#f3e8ff"),
		"ox_mult": 1.05,
		"bio_mult": 1.10,
		"energy_mult": 1.45,
		"max_size": 2.30,
		"desc": "全星能源与综合效率 +45%，呈现梦幻紫罗兰极光！"
	},
	{
		"id": "amber_greenhouse",
		"name": "金霞温室大气",
		"cost": 12000000,
		"color": Color("#fb923c"),
		"ambient": Color("#7c4a32"),
		"sun_tint": Color("#ffedd5"),
		"ox_mult": 1.15,
		"bio_mult": 1.50,
		"energy_mult": 1.05,
		"max_size": 2.35,
		"desc": "强温室效应使生态演化 +50%，呈现壮丽金橙星霞！"
	}
]

static func get_atmosphere(atmo_id: String) -> Dictionary:
	for a in ATMOSPHERES:
		if a["id"] == atmo_id:
			return a
	return ATMOSPHERES[0]

## 其他星球殖民开发项目（中后期核心星币与自动化跨星物资收益）
const COLONY_PLANETS: Array[Dictionary] = [
	{
		"id": "vulcan",
		"name": "🔥 熔岩矿星 · VULCAN-IV",
		"color": Color("#fb7185"),
		"base_cost": 7500000,
		"credits_per_lv": 450000.0,
		"minerals_per_lv": 8.0,
		"energy_per_lv": 0.0,
		"airdrop": "",
		"desc": "重金属与炎核矿脉星：每级产出 💰+45万/s，⛏️+8 钛矿/s。"
	},
	{
		"id": "glacies",
		"name": "❄️ 冰封水星 · GLACIES-IX",
		"color": Color("#38bdf8"),
		"base_cost": 14000000,
		"credits_per_lv": 750000.0,
		"minerals_per_lv": 0.0,
		"energy_per_lv": 0.0,
		"airdrop": "water_tank",
		"desc": "冰川海洋开发站：每级产出 💰+75万/s，每 30 秒空投 💧 净水舱进仓库！"
	},
	{
		"id": "aether",
		"name": "🟣 气态巨星 · AETHER-VII",
		"color": Color("#c084fc"),
		"base_cost": 24000000,
		"credits_per_lv": 1400000.0,
		"minerals_per_lv": 0.0,
		"energy_per_lv": 30.0,
		"airdrop": "",
		"desc": "高空氦-3 聚变采集站：每级产出 💰+140万/s，⚡+30 能源/s。"
	},
	{
		"id": "gaia",
		"name": "🌿 远古生态星 · GAIA-PRIME",
		"color": Color("#34d399"),
		"base_cost": 38000000,
		"credits_per_lv": 2400000.0,
		"minerals_per_lv": 0.0,
		"energy_per_lv": 0.0,
		"airdrop": "bio_animal",
		"desc": "跨星生物繁育基地：每级产出 💰+240万/s，每 30 秒空投 🌿植物 与 🐾动物 进仓库！"
	}
]

static func get_colony_upgrade_cost(cfg: Dictionary, cur_lv: int) -> int:
	return int(round(float(cfg["base_cost"]) * pow(1.65, cur_lv)))

static func get_dyson_node_cost(cur_nodes: int) -> Dictionary:
	var mult: float = pow(1.22, cur_nodes)
	return {
		"credits": int(round(3200000.0 * mult)),
		"minerals": int(round(120.0 * mult))
	}

## 🛡️ 星系轨道防御武器库（用于预防与拦截深空危险）
const DEFENSE_WEAPONS: Array[Dictionary] = [
	{
		"id": "laser_grid",
		"name": "⚡ 轨道激光防卫阵",
		"color": Color("#38bdf8"),
		"base_cost": 14000000,
		"power_per_lv": 35,
		"counter": "asteroid",
		"desc": "高精度点防御激光网络，对【陨石群撞击】造成 1.5x 克制拦截伤害！"
	},
	{
		"id": "missile_silo",
		"name": "🚀 星际聚变导弹井",
		"color": Color("#fb923c"),
		"base_cost": 24000000,
		"power_per_lv": 65,
		"counter": "pirate",
		"desc": "远程追踪聚变导弹阵，对【星际海盗舰队】造成 1.5x 克制打击！"
	},
	{
		"id": "plasma_shield",
		"name": "🛡️ 引力偏导护盾塔",
		"color": Color("#34d399"),
		"base_cost": 36000000,
		"power_per_lv": 90,
		"counter": "storm",
		"desc": "全星系行星护盾矩阵，对【致命太阳风暴】拥有 1.5x 防护并大幅减伤！"
	},
	{
		"id": "stellar_railgun",
		"name": "☄️ 恒星电磁轨道炮",
		"color": Color("#c084fc"),
		"base_cost": 60000000,
		"power_per_lv": 170,
		"counter": "all",
		"desc": "终极超远程重武器！发射贯通星系的磁轨光束，全类型威胁通杀！"
	}
]

const GALAXY_THREATS: Array[Dictionary] = [
	{"type": "asteroid", "name": "☄️ 高速巨型陨石群", "base_power": 50, "reward_credits": 240, "reward_minerals": 95},
	{"type": "pirate",   "name": "🏴‍☠️ 星际海盗掠夺舰队", "base_power": 85, "reward_credits": 420, "reward_minerals": 60},
	{"type": "storm",    "name": "⚡ 致命高能磁暴脉冲", "base_power": 115, "reward_credits": 320, "reward_minerals": 50}
]

static func get_weapon_upgrade_cost(cfg: Dictionary, cur_lv: int) -> int:
	return int(round(float(cfg["base_cost"]) * pow(1.62, cur_lv)))

## 星球改造里程碑阶段
const STAGES: Array[Dictionary] = [
	{"threshold": 0.00, "name": "荒芜死星", "subtitle": "无大气 · 冰冷岩壳 · 仅存矿脉"},
	{"threshold": 0.20, "name": "稀薄大气", "subtitle": "电离层初现 · 淡蓝气晕包裹星体"},
	{"threshold": 0.45, "name": "液态海洋", "subtitle": "冰盖融化 · 蔚蓝海盆与流动云带形成"},
	{"threshold": 0.75, "name": "宜居星域", "subtitle": "大气稳定 · 蔚蓝海盆与宜居生态圈建立"},
	{"threshold": 1.00, "name": "星核明珠", "subtitle": "完美宜居星球 · 科幻基地与大气光环闪耀"}
]

## 星际随机事件库
const EVENTS: Array[Dictionary] = [
	{
		"id": "solar_flare",
		"title": "恒星耀斑过境",
		"desc": "近轨恒星释放温和的高能粒子流，所有太阳能与能源设施将在 20 秒内发电翻倍！",
		"choice_a": "全功率吸收 (+100% 能源 20秒)",
		"choice_b": "偏转护盾稳态运行 (+45 钛矿)"
	},
	{
		"id": "ancient_probe",
		"title": "发现远古先行者信标",
		"desc": "轨道雷达在陨石带捕获了一枚沉睡千年的外星生态胶囊。",
		"choice_a": "解析生态基因 (+80 氧气, +60 生态)",
		"choice_b": "拆解稀有合金 (+120 钛矿, +40 能源)"
	},
	{
		"id": "ice_comet",
		"title": "富水彗星擦轨",
		"desc": "一颗富含冰晶与氨水的彗星正掠过星球引力井，可以引导其进入大气层。",
		"choice_a": "引导降落增雨 (+110 生态, +40 氧气)",
		"choice_b": "捕获冰核发电 (+90 能源, +50 钛矿)"
	},
	{
		"id": "meteor_vein",
		"title": "富钛流星群坠落",
		"desc": "密集的金属陨石雨即将掠过同步轨道，是否启动自动牵引光束？",
		"choice_a": "消耗 25 能源牵引 (+150 钛矿)",
		"choice_b": "保守拦截 (+55 钛矿)"
	}
]

static func get_upgrade_cost(building_id: String, current_level: int) -> Dictionary:
	var cfg: Dictionary = BUILDINGS[building_id]
	var mult: float = pow(1.85, current_level)
	return {
		"minerals": int(round(cfg["cost_minerals"] * mult)),
		"energy": int(round(max(10.0, cfg["cost_energy"] * mult + 10.0 * current_level)))
	}

static func get_level_multiplier(level: int) -> float:
	return 1.0 + (level - 1) * 0.65

static func get_stage_info(progress: float) -> Dictionary:
	var current: Dictionary = STAGES[0]
	for stage in STAGES:
		if progress >= stage["threshold"]:
			current = stage
	return current
