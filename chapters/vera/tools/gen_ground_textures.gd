extends SceneTree
## Рисует бесшовные текстуры пола (брусчатка, тротуарные плиты, грунт):
## цвет, нормали и шероховатость в chapters/vera/textures/.
## Запуск: godot --headless --path . --script res://chapters/vera/tools/gen_ground_textures.gd

const S := 1024            # пикселей на 4 м
const OUT := "res://chapters/vera/textures/"

var rng := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	rng.seed = 1941
	_cobble()
	_slabs()
	_dirt()
	quit()


func _noise(seed_: int, freq: float, octaves := 4) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = octaves
	var img := n.get_seamless_image(S, S)
	img.convert(Image.FORMAT_L8)
	return img.get_data()


## Камни рядами: rows рядов, в ряду камни шириной wmin..wmax, шов gap пикселей.
## Возвращает на каждый пиксель номер камня и расстояние до его края.
func _bricks(rows: int, wmin: int, wmax: int, gap: float, round_r: float, wobble: float) -> Array:
	var id := PackedInt32Array()
	var edge := PackedFloat32Array()
	id.resize(S * S)
	edge.resize(S * S)
	var wx := _noise(11, 0.018, 3)
	var wy := _noise(12, 0.018, 3)
	var rh := float(S) / rows
	var layout: Array = []
	var next := 0
	for r in rows:
		var widths: Array = []
		var sum := 0
		while sum < S:
			var w := rng.randi_range(wmin, wmax)
			widths.append(w)
			sum += w
		var k := float(S) / sum
		var starts := PackedFloat32Array()
		var x := 0.0
		for w in widths:
			starts.append(x)
			x += w * k
		starts.append(S)
		layout.append([starts, rng.randi_range(0, S - 1), next])
		next += widths.size()
	for y in S:
		for x in S:
			var i := y * S + x
			var px := fposmod(x + (wx[i] - 128) / 128.0 * wobble, S)
			var py := fposmod(y + (wy[i] - 128) / 128.0 * wobble, S)
			var r := mini(int(py / rh), rows - 1)
			var row: Array = layout[r]
			var starts: PackedFloat32Array = row[0]
			var u := fposmod(px + row[1], S)
			var c := starts.bsearch(u, false) - 1
			c = clampi(c, 0, starts.size() - 2)
			var hw := (starts[c + 1] - starts[c]) * 0.5
			var hh := rh * 0.5
			var dx := absf(u - (starts[c] + hw)) - (hw - gap - round_r)
			var dy := absf(py - (r * rh + hh)) - (hh - gap - round_r)
			# Расстояние внутрь камня (скруглённый прямоугольник).
			var d := round_r - (Vector2(maxf(dx, 0), maxf(dy, 0)).length() + minf(maxf(dx, dy), 0.0))
			id[i] = row[2] + c
			edge[i] = d
	return [id, edge, next]


func _cobble() -> void:
	var b := _bricks(26, 34, 68, 2.0, 12.0, 4.0)
	var id: PackedInt32Array = b[0]
	var edge: PackedFloat32Array = b[1]
	var tones: Array = []
	var tilts: Array = []
	var pal := [Color(0.36, 0.35, 0.34), Color(0.30, 0.30, 0.31), Color(0.41, 0.37, 0.33), Color(0.26, 0.25, 0.25), Color(0.38, 0.33, 0.31)]
	for i in b[2]:
		var c: Color = pal[rng.randi_range(0, pal.size() - 1)]
		tones.append(c * rng.randf_range(0.85, 1.15))
		tilts.append([rng.randf_range(-0.18, 0.18), rng.randf_range(0.8, 1.0)])
	var grain := _noise(21, 0.22)
	var big := _noise(22, 0.006, 3)
	var speck := _noise(23, 0.5, 1)
	var h := PackedFloat32Array()
	var col := PackedByteArray()
	var rough := PackedByteArray()
	h.resize(S * S)
	col.resize(S * S * 3)
	rough.resize(S * S)
	for i in S * S:
		var k: int = id[i]
		var t := clampf(edge[i] / 11.0, 0.0, 1.0)
		var gr := (grain[i] - 128) / 128.0
		var dirt := clampf((big[i] - 128) / 70.0, -1.0, 1.0)
		var c: Color
		var ro := 0.72
		if edge[i] > 0.0:
			var dome := sqrt(t * (2.0 - t))
			h[i] = dome * 9.0 * tilts[k][1] + gr * 1.6
			c = tones[k]
			c = c * (0.72 + 0.28 * dome + gr * 0.28)
			if speck[i] > 190:
				c = c.lightened(0.18)
			# Стёртые верхушки глаже и светлее.
			ro = lerpf(0.85, 0.55, dome)
		else:
			h[i] = gr * 2.0
			c = Color(0.12, 0.10, 0.08) * (1.0 + gr * 0.8)
			ro = 0.95
		if dirt > 0.0:
			c = c.lerp(Color(0.27, 0.22, 0.16), dirt * 0.35)
		_px(col, i, c)
		rough[i] = int(clampf(ro, 0, 1) * 255)
	_save("cobble", col, h, rough, 1.0)


func _slabs() -> void:
	var b := _bricks(8, 120, 200, 2.0, 5.0, 1.5)
	var id: PackedInt32Array = b[0]
	var edge: PackedFloat32Array = b[1]
	var tones: Array = []
	for i in b[2]:
		tones.append(Color(0.50, 0.48, 0.44) * rng.randf_range(0.82, 1.1))
	var grain := _noise(31, 0.25)
	var big := _noise(32, 0.008, 4)
	var crack := FastNoiseLite.new()
	crack.seed = 33
	crack.noise_type = FastNoiseLite.TYPE_CELLULAR
	crack.frequency = 0.008
	crack.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	crack.domain_warp_enabled = true
	crack.domain_warp_amplitude = 18.0
	var ci := crack.get_seamless_image(S, S, false, false, 0.1, false)
	ci.convert(Image.FORMAT_L8)
	var cd := ci.get_data()
	var h := PackedFloat32Array()
	var col := PackedByteArray()
	var rough := PackedByteArray()
	h.resize(S * S)
	col.resize(S * S * 3)
	rough.resize(S * S)
	for i in S * S:
		var gr := (grain[i] - 128) / 128.0
		var dirt := clampf((big[i] - 128) / 60.0, -1.0, 1.0)
		var c: Color
		if edge[i] > 0.0:
			var t := clampf(edge[i] / 5.0, 0.0, 1.0)
			h[i] = t * 3.5 + gr * 1.0
			c = tones[id[i]] * (0.86 + 0.14 * t + gr * 0.2)
			# Трещины — только на части плит.
			if cd[i] < 7 and (id[i] % 3) == 0:
				h[i] -= 2.5
				c = c.darkened(0.45)
		else:
			h[i] = gr
			c = Color(0.16, 0.14, 0.11) * (1.0 + gr * 0.6)
		c = c.lerp(Color(0.28, 0.24, 0.18), maxf(dirt, 0.0) * 0.4)
		_px(col, i, c)
		rough[i] = 225
	_save("slabs", col, h, rough, 1.0)


func _dirt() -> void:
	var grain := _noise(41, 0.18, 4)
	var big := _noise(42, 0.005, 4)
	var mid := _noise(43, 0.025, 4)
	var h := PackedFloat32Array()
	var col := PackedByteArray()
	var rough := PackedByteArray()
	h.resize(S * S)
	col.resize(S * S * 3)
	rough.resize(S * S)
	for i in S * S:
		var gr := (grain[i] - 128) / 128.0
		var m := (mid[i] - 128) / 128.0
		var c := Color(0.25, 0.21, 0.16).lerp(Color(0.34, 0.31, 0.26), clampf((big[i] - 100) / 56.0, 0.0, 1.0))
		c = c * (1.0 + gr * 0.45 + m * 0.3)
		h[i] = gr * 3.0 + m * 5.0
		_px(col, i, c)
		rough[i] = 240
	# Камешки и щебень.
	for p in 5200:
		var cx := rng.randi_range(0, S - 1)
		var cy := rng.randi_range(0, S - 1)
		var rx := rng.randf_range(1.5, 5.0) if p % 40 != 0 else rng.randf_range(7.0, 14.0)
		var ry := rx * rng.randf_range(0.6, 1.0)
		var tone := Color(0.42, 0.40, 0.37) * rng.randf_range(0.6, 1.25)
		if p % 9 == 0:
			tone = Color(0.45, 0.24, 0.18) * rng.randf_range(0.8, 1.1)   # кирпичная крошка
		var ex := int(rx) + 1
		var ey := int(ry) + 1
		for dy in range(-ey, ey + 1):
			for dx in range(-ex, ex + 1):
				var q := Vector2(dx / rx, dy / ry).length_squared()
				if q >= 1.0:
					continue
				var i := posmod(cy + dy, S) * S + posmod(cx + dx, S)
				var top := sqrt(1.0 - q)
				h[i] = maxf(h[i], top * ry * 1.3)
				_px(col, i, tone * (0.65 + 0.35 * top))
	_save("dirt", col, h, rough, 0.8)


func _px(col: PackedByteArray, i: int, c: Color) -> void:
	col[i * 3] = int(clampf(c.r, 0, 1) * 255)
	col[i * 3 + 1] = int(clampf(c.g, 0, 1) * 255)
	col[i * 3 + 2] = int(clampf(c.b, 0, 1) * 255)


func _save(nm: String, col: PackedByteArray, h: PackedFloat32Array, rough: PackedByteArray, strength: float) -> void:
	var nrm := PackedByteArray()
	nrm.resize(S * S * 3)
	for y in S:
		for x in S:
			var dx := h[y * S + (x + 1) % S] - h[y * S + (x + S - 1) % S]
			var dy := h[((y + 1) % S) * S + x] - h[((y + S - 1) % S) * S + x]
			var n := Vector3(-dx * 0.5 * strength, dy * 0.5 * strength, 1.0).normalized()
			_px(nrm, y * S + x, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	Image.create_from_data(S, S, false, Image.FORMAT_RGB8, col).save_png(OUT + nm + "_albedo.png")
	Image.create_from_data(S, S, false, Image.FORMAT_RGB8, nrm).save_png(OUT + nm + "_normal.png")
	Image.create_from_data(S, S, false, Image.FORMAT_L8, rough).save_png(OUT + nm + "_rough.png")
	print("saved ", nm)
