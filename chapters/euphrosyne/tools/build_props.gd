extends SceneTree
## Сборщик мелких предметов деревни: стопки плинфы у стройки и огород у храма.
##
##   GODOT --headless --path . --script res://chapters/euphrosyne/tools/build_props.gd -- textures
##   GODOT --headless --path . --import
##   GODOT --headless --path . --script res://chapters/euphrosyne/tools/build_props.gd -- models
##
## Перезаписывает props/textures/*.png, props/*.res, props/*.tres и props/garden.tscn.

const DIR := "res://chapters/euphrosyne/props/"
const SOIL := "res://chapters/marina/textures/soil_%s.png"

var rng := RandomNumberGenerator.new()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if "textures" in args:
		_textures()
	elif "models" in args:
		_models()
	else:
		print("Укажите после «--»: textures или models")
	quit()


# ================================================================== текстуры
func _noise(seed_value: int, frequency: float, octaves := 4, type := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	n.fractal_octaves = octaves
	n.noise_type = type
	return n


func _textures() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "textures")
	_clay()
	_leaf("leaf_cabbage", Color(0.33, 0.50, 0.27), Color(0.50, 0.65, 0.36), Color(0.83, 0.88, 0.66), 1.0)
	_leaf("leaf_beet", Color(0.20, 0.36, 0.15), Color(0.30, 0.46, 0.19), Color(0.55, 0.13, 0.20), 0.7)


## Обожжённая глина: светлый множитель к цвету кирпича и рельеф с порами.
func _clay() -> void:
	const N := 512
	var big := _noise(11, 0.008).get_seamless_image(N, N)
	var fine := _noise(12, 0.06, 3).get_seamless_image(N, N)
	var pores := _noise(13, 0.045, 2, FastNoiseLite.TYPE_CELLULAR).get_seamless_image(N, N)
	var color := Image.create(N, N, false, Image.FORMAT_RGB8)
	var height := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var b := big.get_pixel(x, y).r
			var f := fine.get_pixel(x, y).r
			var pit := smoothstep(0.80, 0.97, pores.get_pixel(x, y).r) * smoothstep(0.45, 0.7, b)
			var v := 0.72 + 0.22 * b + 0.16 * (f - 0.5) - 0.28 * pit
			var ash := smoothstep(0.62, 0.9, b) * 0.10
			color.set_pixel(x, y, Color(v + ash, v + ash * 1.1, v + ash * 1.3))
			var h := 0.5 + 0.35 * (f - 0.5) + 0.2 * (b - 0.5) - 0.45 * pit
			height.set_pixel(x, y, Color(h, h, h))
	color.save_png(DIR + "textures/clay_albedo.png")
	height.bump_map_to_normal_map(3.0)
	height.save_png(DIR + "textures/clay_normal.png")


## Лист: u — поперёк, v — от черешка к кончику. Жилки светлые, между ними лист выпуклый.
func _leaf(nm: String, edge: Color, heart: Color, vein: Color, width: float) -> void:
	const N := 512
	var mottle := _noise(21, 0.012)
	var color := Image.create(N, N, false, Image.FORMAT_RGB8)
	var height := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var v := float(y) / N
			var side := float(x) / N * 2.0 - 1.0
			var u := absf(side)
			var wobble := mottle.get_noise_2d(x, y)
			var mid := 1.0 - smoothstep(0.0, lerpf(0.11, 0.015, v) * width, u)
			# Боковые жилки уходят от средней вверх и к краю.
			var t := (v - u * 0.42 + 0.05 * wobble + (0.04 if side > 0.0 else 0.0)) * 8.0
			var rib := absf(fposmod(t, 1.0) - 0.5) * 2.0
			var branch := smoothstep(0.86, 0.99, rib) * (1.0 - smoothstep(0.55, 0.98, u)) * smoothstep(0.0, 0.03, v)
			var t2 := (v * 1.3 + u * 1.7 + 0.12 * wobble) * 15.0
			var net := smoothstep(0.9, 1.0, absf(fposmod(t2, 1.0) - 0.5) * 2.0) * 0.28 * (1.0 - u * 0.6)
			var line := clampf(maxf(mid, maxf(branch * 0.75, net)), 0.0, 1.0)
			var base := heart.lerp(edge, clampf(u * 0.75 + v * 0.35 + wobble * 0.35, 0.0, 1.0))
			base = base.darkened(0.12 * (1.0 - rib) * (1.0 - u)).lightened(maxf(0.0, wobble) * 0.08)
			color.set_pixel(x, y, base.lerp(vein, line * 0.85))
			var h := 0.45 + 0.12 * sin(rib * PI * 0.5) * (1.0 - u) + 0.3 * line + 0.06 * wobble
			height.set_pixel(x, y, Color(h, h, h))
	color.save_png(DIR + "textures/%s.png" % nm)
	height.bump_map_to_normal_map(4.0)
	height.save_png(DIR + "textures/%s_normal.png" % nm)


# ================================================================== материалы
func _material(nm: String, albedo: String, normal: String, rough: float, setup := Callable()) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = nm
	m.albedo_texture = load(albedo)
	m.normal_enabled = true
	m.normal_texture = load(normal)
	m.roughness = rough
	m.metallic_specular = 0.3
	if setup.is_valid():
		setup.call(m)
	ResourceSaver.save(m, DIR + nm + ".tres")
	m.take_over_path(DIR + nm + ".tres")
	return m


func _tinted(m: StandardMaterial3D) -> void:
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true


func _models() -> void:
	var clay := _material("plinfa", DIR + "textures/clay_albedo.png", DIR + "textures/clay_normal.png", 0.92, func(m: StandardMaterial3D) -> void:
		_tinted(m)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.6)
	var bark := _material("wattle", DIR + "textures/clay_albedo.png", DIR + "textures/clay_normal.png", 0.95, func(m: StandardMaterial3D) -> void:
		_tinted(m)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(5, 9, 5))
	var soil := _material("garden_soil", SOIL % "albedo", SOIL % "normal", 0.97, func(m: StandardMaterial3D) -> void:
		_tinted(m)
		m.albedo_color = Color(1.35, 1.3, 1.22)
		m.normal_scale = 1.6)
	var leafy := func(m: StandardMaterial3D) -> void:
		_tinted(m)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = Color(0.16, 0.22, 0.06)
	var cabbage := _material("leaf_cabbage", DIR + "textures/leaf_cabbage.png", DIR + "textures/leaf_cabbage_normal.png", 0.62, leafy)
	var beet := _material("leaf_beet", DIR + "textures/leaf_beet.png", DIR + "textures/leaf_beet_normal.png", 0.6, leafy)

	rng.seed = 1161   # год, которым подписан крест Евфросинии
	_save_mesh("plinfa_stack_a", [[_stack(10, 0), clay]])
	_save_mesh("plinfa_stack_b", [[_stack(12, 0), clay]])
	_save_mesh("plinfa_stack_c", [[_stack(5, 3), clay]])
	_save_mesh("plinfa_loose", [[_loose(), clay]])
	var heads: Array[Mesh] = []
	for i in 3:
		heads.append(_save_mesh("cabbage_%s" % "abc"[i], [[_cabbage(), cabbage]]))
	var beets: Array[Mesh] = []
	for i in 2:
		beets.append(_save_mesh("beet_%s" % "ab"[i], [[_beet(), beet]]))
	var onions: Array[Mesh] = []
	for i in 2:
		onions.append(_save_mesh("onion_%s" % "ab"[i], [[_onion(), bark]]))
	var mounds: Array[Mesh] = [_save_mesh("garden_bed_a", [[_mound(1), soil]]), _save_mesh("garden_bed_b", [[_mound(2), soil]])]
	var fence := _save_mesh("garden_wattle", [[_wattle(), bark]])
	_garden(mounds, heads, beets, onions, fence)


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _save_mesh(nm: String, surfaces: Array) -> Mesh:
	var source := ImporterMesh.new()
	var tris := 0
	for pair: Array in surfaces:
		var st: SurfaceTool = pair[0]
		st.index()
		var m: BaseMaterial3D = pair[1]
		if not m.uv1_triplanar:
			st.generate_tangents()
		var arrays := st.commit_to_arrays()
		tris += arrays[Mesh.ARRAY_INDEX].size() / 3
		source.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, m, m.resource_name)
	source.generate_lods(60.0, 25.0, [])
	var mesh := source.get_mesh()
	mesh.resource_name = nm
	var path := DIR + nm + ".res"
	var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
	mesh.take_over_path(path)
	print("%-16s треугольников %5d  размер %.2v" % [nm, tris, mesh.get_aabb().size])
	return mesh


# ==================================================================== плинфа
const BRICK := Vector3(0.292, 0.041, 0.192)
const FIRED := [Color(0.66, 0.38, 0.28), Color(0.72, 0.45, 0.33), Color(0.58, 0.32, 0.24), Color(0.76, 0.52, 0.39), Color(0.63, 0.36, 0.25)]


## Кирпич ручной формовки: фаски, слегка гуляющие углы, иногда скол.
func _brick(st: SurfaceTool, xf: Transform3D, size := BRICK) -> void:
	var color: Color = FIRED[rng.randi() % FIRED.size()]
	color = color.lightened(rng.randf_range(0.0, 0.07)).darkened(rng.randf_range(0.0, 0.14))
	if rng.randf() < 0.07:
		color = Color(0.40, 0.25, 0.21)     # пережог
	st.set_color(color)
	var h := size * 0.5
	var corner := {}
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				var p := s * h + Vector3(rng.randfn(0, 0.0022), rng.randfn(0, 0.0012), rng.randfn(0, 0.0022))
				var b := rng.randf_range(0.004, 0.0075)
				if rng.randf() < 0.1:
					b *= rng.randf_range(1.8, 2.6)
				b = minf(b, h.y * 0.8)
				corner[s] = [p - Vector3(0, y, z) * b, p - Vector3(x, 0, z) * b, p - Vector3(x, y, 0) * b]
	var put := func(points: Array, normals: Array) -> void:
		var mid := Vector3.ZERO
		for n: Vector3 in normals:
			mid += n
		for t in range(1, points.size() - 1):
			var order := [0, t, t + 1]
			if (points[t] - points[0]).cross(points[t + 1] - points[0]).dot(mid) > 0.0:
				order = [0, t + 1, t]
			for i: int in order:
				st.set_normal((xf.basis * normals[i]).normalized())
				st.add_vertex(xf * points[i])
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var face := []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := n
				s[a1] = q.x
				s[a2] = q.y
				face.append(corner[s][axis])
			put.call(face, [n, n, n, n])
		# Фаски вдоль этой оси.
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var lo := Vector3.ZERO
				lo[axis] = -1.0
				lo[a1] = s1
				lo[a2] = s2
				var hi := lo
				hi[axis] = 1.0
				var n1 := Vector3.ZERO
				n1[a1] = s1
				var n2 := Vector3.ZERO
				n2[a2] = s2
				put.call([corner[lo][a1], corner[hi][a1], corner[hi][a2], corner[lo][a2]], [n1, n1, n2, n2])
	for s: Vector3 in corner:
		put.call(corner[s], [Vector3(s.x, 0, 0), Vector3(0, s.y, 0), Vector3(0, 0, s.z)])


## Стопка вперевязку: два ложком, три тычком, следующий ряд наоборот. 0,6 × 0,5 м.
func _stack(layers: int, extra: int) -> SurfaceTool:
	var st := _begin()
	for row in layers + (1 if extra > 0 else 0):
		var flip := -1.0 if row % 2 else 1.0
		var places: Array[Transform3D] = []
		for i in 2:
			places.append(Transform3D(Basis.IDENTITY, Vector3(-0.15 + 0.3 * i, 0, 0.15 * flip)))
		for i in 3:
			places.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.2 + 0.2 * i, 0, -0.1 * flip)))
		for k in places.size():
			if row == layers and k >= extra:
				break
			var xf := places[k]
			xf.basis = Basis(Vector3.UP, rng.randfn(0, 0.022)) * xf.basis
			xf.origin += Vector3(rng.randfn(0, 0.004), 0.022 + row * 0.0445, rng.randfn(0, 0.004))
			_brick(st, xf)
	return st


## Несколько кирпичей россыпью рядом со стопками.
func _loose() -> SurfaceTool:
	var st := _begin()
	for spec: Array in [[Vector3(0, 0.024, 0), 24.0, 0.0], [Vector3(0.08, 0.068, 0.03), -38.0, 4.0], [Vector3(0.42, 0.026, -0.12), 71.0, 2.0],
			[Vector3(-0.36, 0.024, 0.16), -12.0, 0.0], [Vector3(0.24, 0.024, 0.34), 102.0, -2.0]]:
		_brick(st, Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(spec[1]), deg_to_rad(spec[2]))), spec[0]))
	# Половинка.
	_brick(st, Transform3D(Basis(Vector3.UP, 0.7), Vector3(-0.12, 0.024, 0.42)), BRICK * Vector3(0.48, 1, 1))
	return st


# ==================================================================== огород
## Лист вдоль оси: направление меняется от rise.x к rise.y (градусы от горизонтали).
func _blade(st: SurfaceTool, azimuth: float, base: Vector2, length: float, width: float, rise: Array, cup: float, ruffle: float, tint: Color, tip := 0.55, cols := 8, rows := 8) -> void:
	var out := Vector3(cos(azimuth), 0, sin(azimuth))
	var across := Vector3(-out.z, 0, out.x)
	var phase := rng.randf() * TAU
	var lean := rng.randfn(0, 0.12)
	var grid: Array[PackedVector3Array] = []
	var spine := out * base.x + Vector3.UP * base.y
	for j in rows + 1:
		var v := float(j) / rows
		var at := v * (rise.size() - 1)
		var k := mini(int(at), rise.size() - 2)
		var angle := deg_to_rad(lerpf(rise[k], rise[k + 1], smoothstep(0.0, 1.0, at - k)))
		var along := (out * cos(angle) + Vector3.UP * sin(angle) + across * lean * v).normalized()
		if j > 0:
			spine += along * length / rows
		var inward := (Vector3.UP * cos(angle) - out * sin(angle)).normalized()
		var half := width * 0.5 * pow(sin(PI * pow(clampf(v * 0.94 + 0.035, 0.0, 1.0), tip)), 0.72)
		var line := PackedVector3Array()
		for i in cols + 1:
			var u := float(i) / cols * 2.0 - 1.0
			var rim := u * u * absf(u)
			var wave := sin(v * 17.0 + phase + u * 2.0) * ruffle * rim * smoothstep(0.1, 0.5, v)
			line.append(spine + across * u * half + inward * (cup * half * u * u + wave))
		grid.append(line)
	for j in rows:
		for i in cols:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var ii: int = i + q[0]
				var jj: int = j + q[1]
				var du := grid[jj][mini(ii + 1, cols)] - grid[jj][maxi(ii - 1, 0)]
				var dv := grid[mini(jj + 1, rows)][ii] - grid[maxi(jj - 1, 0)][ii]
				st.set_normal(dv.cross(du).normalized())
				st.set_color(tint)
				st.set_uv(Vector2(float(ii) / cols, float(jj) / rows))
				st.add_vertex(grid[jj][ii])


## Кочан: внутренние листья обнимают шар, наружные раскрыты и завёрнуты.
func _cabbage() -> SurfaceTool:
	var st := _begin()
	var turn := rng.randf() * TAU
	for i in 6:
		var pale := Color(1.12, 1.16, 1.0).lerp(Color.WHITE, float(i) / 6.0)
		_blade(st, turn + i * 2.399, Vector2(0.02, 0.02), rng.randf_range(0.36, 0.40), 0.30, [4.0, 72.0, 118.0, 188.0], 0.62, 0.004, pale, 0.8)
	for i in 5:
		_blade(st, turn + 0.5 + i * TAU / 5.0 + rng.randfn(0, 0.1), Vector2(0.03, 0.015), rng.randf_range(0.31, 0.35), 0.33, [6.0, 62.0, 88.0, 60.0], 0.42, 0.014, Color(0.96, 1.0, 0.94), 0.95)
	for i in 6:
		_blade(st, turn + 1.1 + i * TAU / 6.0 + rng.randfn(0, 0.14), Vector2(0.03, 0.01), rng.randf_range(0.31, 0.37), 0.32, [14.0, 40.0, 26.0, -22.0], 0.22, 0.021, Color(0.80, 0.88, 0.84), 1.05)
	return st


func _beet() -> SurfaceTool:
	var st := _begin()
	var turn := rng.randf() * TAU
	for i in 9:
		var old := float(i) / 9.0
		_blade(st, turn + i * 2.399, Vector2(0.012, 0.0), rng.randf_range(0.24, 0.33), rng.randf_range(0.085, 0.115), [82.0 - 22.0 * old, 68.0 - 30.0 * old, 30.0 - 60.0 * old], 0.25, 0.010, Color.WHITE.darkened(0.12 * old), 1.9, 6, 9)
	return st


## Лук: пучок трубчатых перьев, часть надломлена.
func _onion() -> SurfaceTool:
	var st := _begin()
	for i in 9:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var tall := rng.randf_range(0.2, 0.34)
		var spread := rng.randf_range(0.02, 0.10)
		var droop := rng.randf_range(0.0, 0.10) if i % 3 == 0 else 0.0
		var points: Array[Vector3] = []
		for k in 6:
			var t := k / 5.0
			points.append(out * (0.012 + spread * t * t) + Vector3.UP * (tall * t - droop * t * t * t))
		var green := Color(0.33, 0.50, 0.24).lerp(Color(0.46, 0.60, 0.28), rng.randf())
		_tube(st, points, 0.0075, 0.0015, 5, green.lightened(0.25), green)
	return st


func _tube(st: SurfaceTool, points: Array[Vector3], r0: float, r1: float, sides: int, c0: Color, c1: Color) -> void:
	var rings: Array = []
	for k in points.size():
		var t := float(k) / (points.size() - 1)
		var d := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK).normalized()
		var y := d.cross(x)
		var ring := []
		for s in sides:
			var n := x * cos(TAU * s / sides) + y * sin(TAU * s / sides)
			ring.append([points[k] + n * lerpf(r0, r1, t), n, c0.lerp(c1, smoothstep(0.0, 0.35, t))])
		rings.append(ring)
	for k in points.size() - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			for v: Array in [rings[k][s], rings[k + 1][s], rings[k + 1][s2], rings[k][s], rings[k + 1][s2], rings[k][s2]]:
				st.set_normal(v[1])
				st.set_color(v[2])
				st.add_vertex(v[0])
	for end: int in [0, points.size() - 1]:
		var out := (points[end] - points[1 if end == 0 else end - 1]).normalized()
		for s in range(1, sides - 1):
			var fan := [rings[end][0], rings[end][s], rings[end][s + 1]]
			if end == 0:
				fan.reverse()
			for v: Array in fan:
				st.set_normal(out)
				st.set_color(v[2].lightened(0.15))
				st.add_vertex(v[0])


const BED := Vector2(3.2, 0.92)


## Грядка: оплывший вал рыхлой земли.
func _mound(seed_value: int) -> SurfaceTool:
	var st := _begin()
	var lumps := _noise(seed_value, 3.2, 4)
	var rim := _noise(seed_value + 7, 1.4, 2)
	const NX := 72
	const NZ := 24
	var full := BED + Vector2(0.24, 0.24)
	var height := func(x: float, z: float) -> float:
		var q := Vector2(absf(x), absf(z)) - BED * 0.5 + Vector2(0.2, 0.2)
		var d := Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() - 0.2 + rim.get_noise_2d(x, z) * 0.05
		return -0.03 + 0.2 * smoothstep(0.1, -0.2, d) + lumps.get_noise_2d(x, z) * 0.035 * smoothstep(0.1, -0.06, d)
	for j in NZ:
		for i in NX:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var x: float = (float(i + q[0]) / NX - 0.5) * full.x
				var z: float = (float(j + q[1]) / NZ - 0.5) * full.y
				var y: float = height.call(x, z)
				const E := 0.02
				st.set_normal(Vector3(height.call(x - E, z) - height.call(x + E, z), E * 2.0, height.call(x, z - E) - height.call(x, z + E)).normalized())
				st.set_color(Color(1, 1, 1).darkened(clampf(0.28 - lumps.get_noise_2d(x, z) * 0.5, 0.0, 0.4)))
				st.set_uv(Vector2(x, z) / 1.1)
				st.add_vertex(Vector3(x, y, z))
	return st


const YARD := Rect2(-1.95, -1.4, 3.9, 2.8)
const GATE := Vector2(-0.45, 0.45)   ## проход в передней (+Z) стороне


## Плетень: колья и лоза, которая обходит их то спереди, то сзади.
func _wattle() -> SurfaceTool:
	var st := _begin()
	var a := YARD.position
	var b := YARD.end
	for run: Array in [[Vector2(GATE.y, b.y), b], [b, Vector2(b.x, a.y)], [Vector2(b.x, a.y), a], [a, Vector2(a.x, b.y)], [Vector2(a.x, b.y), Vector2(GATE.x, b.y)]]:
		var from: Vector2 = run[0]
		var to: Vector2 = run[1]
		var count := maxi(2, roundi(from.distance_to(to) / 0.3))
		var dir := (to - from).normalized()
		var side := Vector3(-dir.y, 0, dir.x)
		for i in count + 1:
			var p := from.lerp(to, float(i) / count)
			var tall := rng.randf_range(0.40, 0.50)
			var lean := Vector3(rng.randfn(0, 0.012), tall, rng.randfn(0, 0.012))
			var wood := Color(0.42, 0.32, 0.23).lerp(Color(0.52, 0.43, 0.33), rng.randf())
			var foot := Vector3(p.x, -0.04, p.y)
			_tube(st, [foot, foot + lean * 0.5, foot + lean] as Array[Vector3], rng.randf_range(0.016, 0.021), 0.014, 6, wood, wood)
		for row in 10:
			var shade := Color(0.46, 0.34, 0.22).lerp(Color(0.60, 0.49, 0.36), rng.randf())
			var y := 0.035 + row * 0.033
			var points: Array[Vector3] = []
			var steps := count * 4
			var over_a := rng.randf_range(0.02, 0.06)
			var over_b := rng.randf_range(0.02, 0.06)
			for k in steps + 1:
				var t := float(k) / steps
				var p := from.lerp(to, t)
				var weave := cos(t * count * PI) * (1.0 if row % 2 else -1.0) * 0.024
				var sag := sin(t * 9.0 + row * 2.1) * 0.005
				points.append(Vector3(p.x, y + sag, p.y) + side * weave)
			points[0] -= Vector3(dir.x, 0, dir.y) * over_a
			points[-1] += Vector3(dir.x, 0, dir.y) * over_b
			_tube(st, points, 0.0135, 0.010, 5, shade, shade.darkened(0.1))
	return st


## Сцена огорода: начало — середина участка на земле, проход смотрит в +Z.
func _garden(mounds: Array[Mesh], heads: Array[Mesh], beets: Array[Mesh], onions: Array[Mesh], fence: Mesh) -> void:
	var root := Node3D.new()
	root.name = "Garden"
	var add := func(parent: Node, node: Node, nm: String) -> Node:
		node.name = nm
		parent.add_child(node, true)
		node.owner = root
		return node
	var put := func(parent: Node, nm: String, mesh: Mesh, at: Vector3, yaw := 0.0, size := 1.0) -> void:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
		add.call(parent, node, nm)
	var rows := [-0.7, 0.7]
	put.call(root, "BedBack", mounds[0], Vector3(0, 0, rows[0]))
	put.call(root, "BedFront", mounds[1], Vector3(0, 0, rows[1]))
	put.call(root, "Wattle", fence, Vector3.ZERO)
	var plants: Node3D = add.call(root, Node3D.new(), "Plants")
	for i in 6:
		put.call(plants, "Cabbage", heads[i % 3], Vector3(-1.32 + 0.53 * i + rng.randfn(0, 0.02), 0.13, rows[0] + (0.11 if i % 2 else -0.11)), rng.randf() * TAU, rng.randf_range(0.9, 1.16))
	for i in 7:
		put.call(plants, "Beet", beets[i % 2], Vector3(-1.35 + 0.45 * i + rng.randfn(0, 0.02), 0.145, rows[1] - 0.19), rng.randf() * TAU, rng.randf_range(0.85, 1.2))
	for i in 11:
		put.call(plants, "Onion", onions[i % 2], Vector3(-1.4 + 0.28 * i + rng.randfn(0, 0.015), 0.14, rows[1] + 0.2), rng.randf() * TAU, rng.randf_range(0.85, 1.15))
	var body: StaticBody3D = add.call(root, StaticBody3D.new(), "Col")
	var shape: CollisionShape3D = add.call(body, CollisionShape3D.new(), "Shape")
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(YARD.size.x + 0.06, 0.5, YARD.size.y + 0.06)
	shape.position.y = 0.25
	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, DIR + "garden.tscn")
	root.free()
