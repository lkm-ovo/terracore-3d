extends RefCounted

## 程序化 PBR 纹理工厂（内存生成，无需外部贴图文件）
static var _cache: Dictionary = {}

static func get_solar_panel_texture() -> ImageTexture:
	if _cache.has("solar"):
		return _cache["solar"]
	var w: int = 256
	var h: int = 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var col := Color("#072b52")
			# 细微硅片格纹
			if (x % 32) < 2 or (y % 64) < 2:
				col = Color("#64748b") # 银灰分隔边框
			elif (x % 8) == 0:
				col = Color("#0c4a82") # 细导电栅线
			elif (y % 32) == 16:
				col = Color("#38bdf8").darkened(0.35) # 汇流条
			else:
				var grad: float = float(x + y) / float(w + h)
				col = Color("#0a3b70").lerp(Color("#0d579c"), grad * 0.65)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache["solar"] = tex
	return tex

static func get_tech_panel_texture(base_col: Color = Color("#334155")) -> ImageTexture:
	var key := "tech_" + base_col.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var w: int = 128
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c := base_col
			# 装甲板接缝
			if x == 0 or y == 0 or x == 64 or y == 64:
				c = base_col.darkened(0.45)
			elif x == 1 or y == 1 or x == 65 or y == 65:
				c = base_col.lightened(0.16)
			# 角落铆钉
			elif ((x == 6 or x == 58 or x == 70 or x == 122) and (y == 6 or y == 58 or y == 70 or y == 122)):
				c = base_col.lightened(0.35)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

static func get_hazard_stripe_texture() -> ImageTexture:
	if _cache.has("hazard"):
		return _cache["hazard"]
	var w: int = 128
	var h: int = 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var stripe: int = int(floor(float(x + y) / 16.0)) % 2
			img.set_pixel(x, y, Color("#eab308") if stripe == 0 else Color("#18181b"))
	var tex := ImageTexture.create_from_image(img)
	_cache["hazard"] = tex
	return tex

static func get_terrain_albedo_texture() -> ImageTexture:
	if _cache.has("terrain_albedo"):
		return _cache["terrain_albedo"]
	var n_coarse := FastNoiseLite.new()
	n_coarse.seed = 404
	n_coarse.frequency = 0.025
	n_coarse.fractal_octaves = 4
	var n_grit := FastNoiseLite.new()
	n_grit.seed = 808
	n_grit.frequency = 0.22
	n_grit.fractal_octaves = 2
	var sz: int = 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var c1: float = n_coarse.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var c2: float = n_grit.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v: float = lerpf(0.66, 1.0, c1 * 0.65 + c2 * 0.35)
			img.set_pixel(x, y, Color(v, v * 0.98, v * 0.96, 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["terrain_albedo"] = tex
	return tex

static func get_terrain_normal_texture() -> ImageTexture:
	if _cache.has("terrain_normal"):
		return _cache["terrain_normal"]
	var n_coarse := FastNoiseLite.new()
	n_coarse.seed = 404
	n_coarse.frequency = 0.03
	n_coarse.fractal_octaves = 3
	var n_grit := FastNoiseLite.new()
	n_grit.seed = 808
	n_grit.frequency = 0.20
	n_grit.fractal_octaves = 2
	var sz: int = 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var hL: float = n_coarse.get_noise_2d(float(x - 1), float(y)) * 0.65 + n_grit.get_noise_2d(float(x - 1), float(y)) * 0.35
			var hR: float = n_coarse.get_noise_2d(float(x + 1), float(y)) * 0.65 + n_grit.get_noise_2d(float(x + 1), float(y)) * 0.35
			var hD: float = n_coarse.get_noise_2d(float(x), float(y - 1)) * 0.65 + n_grit.get_noise_2d(float(x), float(y - 1)) * 0.35
			var hU: float = n_coarse.get_noise_2d(float(x), float(y + 1)) * 0.65 + n_grit.get_noise_2d(float(x), float(y + 1)) * 0.35
			var n := Vector3((hL - hR) * 1.45, (hD - hU) * 1.45, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["terrain_normal"] = tex
	return tex
