extends Node3D
## Атмосфера войны вокруг Веры (только картинка, на игру не влияет):
##   * ветер и пыль на проспекте и в переулках;
##   * звенья самолётов над городом;
##   * столбы дыма и зарево пожаров за домами, на горизонте;
##   * далёкие зарницы;
##   * ночью — лучи зенитных прожекторов и трассеры в небе;
##   * огонь в окнах и на остовах: метки World/WarDressing/Fires и add_fire();
##   * обгоревшие машины: узлы с метой «burnt» темнеют до копоти.
##
## Яркость дыма идёт за временем суток: vera.gd зовёт set_night(0..1).

const FireFX := preload("res://vfx_baked/emberset/addons/emberset/effects/fire/campfire.tscn")

## Откуда поднимается дым: за крайними домами, со всех сторон.
const COLUMNS := [
	Vector3(-75, 0, -50), Vector3(-65, 0, 62), Vector3(28, 0, 82), Vector3(62, 0, -85),
	Vector3(118, 0, 92), Vector3(176, 0, -84), Vector3(228, 0, 86), Vector3(312, 0, -36), Vector3(318, 0, 52),
]
## Из каких столбов дыма ночью светит зарево.
const GLOWS := [0, 2, 3, 5, 7, 8]
const SEARCHLIGHTS := [Vector3(-60, 0, -70), Vector3(130, 0, 110), Vector3(300, 0, -70)]
const TRACER_POINTS := [Vector3(-40, 8, 95), Vector3(120, 8, -110), Vector3(280, 8, 70)]
const FLASH_GAP := Vector2(5.0, 13.0)     ## пауза между далёкими разрывами, с
const LIGHT_FADE := 55.0                  ## дальше этого огни не считают свет, м

## Обгоревшие копии материалов: исходный -> копия. Общие на все остовы и живут
## до выхода из игры, иначе при выгрузке сцены они пропадают раньше своих узлов.
static var _charred := {}

var level: Node
var night := 0.0           ## 0 — закат, 1 — ночь
var _lit: Array = []          # [материал, цвет днём, цвет ночью]
var _beams: Array = []
var _tracers: Array = []
var _glows: Array = []
var _flash: MeshInstance3D
var _flash_t := 4.0
var _tracer_t := 3.0
var _t := 0.0
var _soft: GradientTexture2D
const WIND := preload("res://vfx_baked/vefects/Vefects/Wind VFX/VFX/Particles/VFX_Wind_Flows_01.tscn")
const DUST := preload("res://vfx_baked/vefects/Vefects/Wind VFX/VFX/Particles/VFX_Wind_Dust_Specs_01.tscn")
const TREE_WIND := preload("res://chapters/euphrosyne/shaders/tree_wind.gdshader")
const ROUTES := [Vector3(1,0,1), Vector3(0,0,-1), Vector3(-1,0,0.65), Vector3(1,0,-0.75), Vector3(0,0,1)]
var flyby_count := 0
var _next_flyby := 60.0


func _ready() -> void:
	_soft = GradientTexture2D.new()
	_soft.width = 128
	_soft.height = 128
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.4, Color(1, 1, 1, 0.42))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	_soft.gradient = g
	_make_air()
	for i in COLUMNS.size():
		_column(COLUMNS[i], i)
	for i: int in GLOWS:
		_glows.append(_glow(COLUMNS[i] + Vector3(0, 12, 0), Vector2(95, 46), Color(1.0, 0.36, 0.1)))
	_flash = _glow(Vector3(0, 14, -120), Vector2(120, 70), Color(1.0, 0.75, 0.45))
	for p: Vector3 in SEARCHLIGHTS:
		_beams.append(_beam(p))
	for p: Vector3 in TRACER_POINTS:
		_tracers.append(_tracer(p))
	var dressing := level.get_node_or_null("World/WarDressing") if level else null
	if dressing:
		_sway(dressing.get_node("Trees"))
		for m in dressing.find_children("*", "Marker3D", true, false):
			if m.has_meta("fire"):
				add_fire((m as Node3D).global_position, float(m.get_meta("fire")), bool(m.get_meta("smoke", true)))
		for b in dressing.find_children("*", "Node3D", true, false):
			if b.has_meta("burnt"):
				char_model(b)
	set_night(night)


func set_night(t: float) -> void:
	night = t
	for e in _lit:
		(e[0] as BaseMaterial3D).albedo_color = (e[1] as Color).lerp(e[2], t)
	for b in _beams:
		b.visible = t > 0.4
	for q in _glows:
		q.visible = t > 0.02


# ---------------- каждый кадр ----------------

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	# Комната допроса стоит глубоко под городом — там всё это не нужно.
	var on := cam != null and cam.global_position.y > -60.0
	visible = on
	if not on:
		return
	_t += delta
	if _t >= _next_flyby and level.section not in ["bomb1", "bomb2", "car", "interro"]:
		_next_flyby += 60.0
		_flyby(cam.global_position)
	for i in _glows.size():
		var m := (_glows[i] as MeshInstance3D).material_override as StandardMaterial3D
		var k := 0.8 + 0.2 * sin(_t * (1.3 + i * 0.31) + i * 2.0) * sin(_t * 2.7 + i)
		m.albedo_color.a = 0.4 * k * night
	for i in _beams.size():
		var b := _beams[i] as Node3D
		b.rotation = Vector3(deg_to_rad(26.0 + 13.0 * sin(_t * 0.19 + i * 2.1)), _t * (0.11 if i % 2 else -0.09) + i * 2.0, 0)
	_tracer_t -= delta
	if night > 0.4 and _tracer_t <= 0.0:
		_tracer_t = randf_range(2.5, 7.0)
		var tr := _tracers.pick_random() as GPUParticles3D
		tr.rotation = Vector3(deg_to_rad(randf_range(12, 40)), randf() * TAU, 0)
		tr.restart()
	_flash_t -= delta
	if _flash_t <= 0.0:
		_flash_t = randf_range(FLASH_GAP.x, FLASH_GAP.y)
		_distant_hit(cam)


## Вспышка за крышами и глухой удар через секунду-другую.
func _distant_hit(cam: Camera3D) -> void:
	var ang := randf() * TAU
	var dir := Vector3(cos(ang), 0, sin(ang))
	_flash.global_position = cam.global_position * Vector3(1, 0, 1) + dir * 190.0 + Vector3(0, 12, 0)
	var m := _flash.material_override as StandardMaterial3D
	var power := lerpf(0.28, 0.75, night)
	var tw := create_tween()
	for i in randi_range(1, 3):
		tw.tween_property(m, "albedo_color:a", power * randf_range(0.6, 1.0), 0.05)
		tw.tween_property(m, "albedo_color:a", 0.0, randf_range(0.18, 0.4))
	if level == null or not level.get("shelling_enabled") or level.get("story_done"):
		return
	var snd := create_tween()
	snd.tween_interval(randf_range(0.8, 1.8))
	snd.tween_callback(func() -> void:
		if is_instance_valid(cam) and visible:
			level.play_3d("shell_far", cam.global_position + dir * 45.0, -15.0, 200.0))


# ---------------- огонь ----------------

## Костёр на остове или в окне: пламя, мерцающий свет и столб дыма.
func add_fire(at: Vector3, size := 1.0, smoke := true) -> Node3D:
	var root := Node3D.new()
	root.name = "WarFire"
	add_child(root)
	root.global_position = at
	var fx := FireFX.instantiate() as Node3D
	fx.scale = Vector3.ONE * size
	root.add_child(fx)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.46, 0.14)
	l.omni_range = 5.5 + 4.5 * size
	l.light_energy = 2.4 * size
	l.position = Vector3(0, 0.8 * size, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = LIGHT_FADE
	l.distance_fade_length = 15.0
	root.add_child(l)
	var base := l.light_energy
	var tw := l.create_tween().set_loops()
	for i in 6:
		tw.tween_property(l, "light_energy", base * randf_range(0.65, 1.2), randf_range(0.07, 0.2))
	if smoke:
		var p := _plume(Vector2(1.6, 1.6) * size, 16, 5.0, 2.4, Color(0.19, 0.17, 0.16, 0.54), Color(0.105, 0.10, 0.12, 0.54))
		_tint_fire_smoke(p)
		p.position = Vector3(0, 1.1 * size, 0)
		p.visibility_range_end = 110.0
		root.add_child(p)
	return root


## Копоть: те же материалы, но почти чёрные и без блеска.
static func char_model(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null:
				continue
			if not _charred.has(m):
				var d := m.duplicate() as BaseMaterial3D
				d.albedo_color = Color(0.2, 0.18, 0.17)
				d.metallic = 0.0
				d.roughness = 1.0
				_charred[m] = d
			mi.set_surface_override_material(i, _charred[m])


# ---------------- из чего всё сделано ----------------

func _quad_mat(tex: Texture2D, color: Color, dark: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lit.append([m, color, dark])
	return m


func _particles(quad: Vector2, mat: Material, amount: int, life: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = quad
	q.material = mat
	p.draw_pass_1 = q
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.randomness = 0.4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.process_material = ParticleProcessMaterial.new()
	return p


static func _ramp(points: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(points.map(func(p: Array) -> float: return p[0]))
	g.colors = PackedColorArray(points.map(func(p: Array) -> Color: return Color(1, 1, 1, p[1])))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _grow(from: float, to: float) -> CurveTexture:
	var c := Curve.new()
	c.max_value = maxf(1.0, to)
	c.add_point(Vector2(0, from))
	c.add_point(Vector2(1, to))
	var t := CurveTexture.new()
	t.curve = c
	return t


## Поднимающийся дым: quad — размер клуба, up — скорость подъёма.
func _plume(quad: Vector2, amount: int, life: float, up: float, day: Color, dark: Color) -> GPUParticles3D:
	var mat := _quad_mat(level._puff_texture(), day, dark)
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = quad.x * 0.4
	var p := _particles(quad, mat, amount, life)
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = quad.x * 0.22
	pm.direction = Vector3(0.22, 1, 0.08)
	pm.spread = 9.0
	pm.initial_velocity_min = up * 0.8
	pm.initial_velocity_max = up * 1.2
	pm.gravity = Vector3(up * 0.09, 0, up * 0.03)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -8.0
	pm.angular_velocity_max = 8.0
	pm.scale_min = 0.8
	pm.scale_max = 1.2
	pm.scale_curve = _grow(0.5, 2.6)
	pm.color_ramp = _ramp([[0.0, 0.0], [0.08, 1.0], [0.55, 0.7], [1.0, 0.0]])
	var h := up * life * 1.3
	p.visibility_aabb = AABB(Vector3(-h * 0.5, -2, -h * 0.5), Vector3(h * 1.4, h * 1.2, h))
	return p


## Свет у основания пожара сменяется холодной копотью по мере подъёма дыма.
func _tint_fire_smoke(p: GPUParticles3D) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	var ramp := pm.color_ramp as GradientTexture1D
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.08, 0.24, 0.55, 1.0])
	ramp.gradient.colors = PackedColorArray([
		Color(2.2, 1.1, 0.6, 0.0), Color(1.95, 1.08, 0.68, 0.94),
		Color(1.0, 0.93, 0.92, 0.87), Color(0.85, 0.91, 1.06, 0.65),
		Color(0.9, 0.94, 1.1, 0.0)
	])


func _column(at: Vector3, i: int) -> void:
	var k := 1.0 + 0.35 * sin(i * 2.4)
	var p := _plume(Vector2(13, 13) * k, 40, 20.0, 3.6 * k, Color(0.245, 0.225, 0.23, 0.78), Color(0.13, 0.13, 0.16, 0.78))
	_tint_fire_smoke(p)
	var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	m.disable_fog = true
	m.proximity_fade_enabled = false
	p.position = at + Vector3(0, 4, 0)
	add_child(p)


func _sway(trees: Node) -> void:
	var materials := {}
	for part: MeshInstance3D in trees.find_children("*", "MeshInstance3D", true, false):
		var box := part.get_aabb()
		for i in part.mesh.get_surface_count():
			var original := part.get_active_material(i) as BaseMaterial3D
			if not original or not original.albedo_texture:
				continue
			var key := Vector2i(part.mesh.get_instance_id(), i)
			if not materials.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = TREE_WIND
				mat.set_shader_parameter("diffuse", original.albedo_texture)
				mat.set_shader_parameter("bark_normal", original.normal_texture)
				mat.set_shader_parameter("foliage", true)
				mat.set_shader_parameter("branch_sway", 0.085)
				mat.set_shader_parameter("cutoff", 0.0)
				mat.set_shader_parameter("bottom", box.position.y)
				mat.set_shader_parameter("crown_height", maxf(0.01, box.size.y))
				materials[key] = mat
			part.set_surface_override_material(i, materials[key])


func _make_air() -> void:
	# Пять перекрывающихся участков охватывают проспект и оба ряда переулков.
	for i in 5:
		var anchor := Vector3(24 + 52 * i, 0, 0)
		for dust in [false, true]:
			var fx := (DUST if dust else WIND).instantiate() as Node3D
			var p := fx.get_child(0) as GPUParticles3D
			var mat := p.process_material.duplicate() as ShaderMaterial
			mat.set_shader_parameter("shape_scale", Vector3(58, 6, 58))
			mat.set_shader_parameter("shape_position", Vector3(0, 3.4, 0))
			# Пепел от холодного серого до тёплого отблеска.
			var shade := Vector4(0.68, 0.69, 0.74, 0.075) if dust else Vector4(0.76, 0.79, 0.85, 0.10)
			var light := Vector4(1.0, 0.82, 0.62, 0.24) if dust else Vector4(0.94, 0.88, 0.8, 0.21)
			mat.set_shader_parameter("start_color_a", shade)
			mat.set_shader_parameter("start_color_b", light)
			p.process_material = mat
			p.amount = 210 if dust else 540
			p.preprocess = 4.0
			p.visibility_aabb = AABB(Vector3(-56,-8,-56),Vector3(112,28,112))
			p.visibility_range_end = 102.0
			p.visibility_range_end_margin = 12.0
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx.position = anchor
			if dust:
				for axis in ["x", "y", "z"]:
					var key: String = "start_size_" + axis
					var value: Vector4 = mat.get_shader_parameter(key)
					value.y *= 0.5
					value.z *= 0.5
					mat.set_shader_parameter(key, value)
			else:
				fx.position.y += 1.4
				fx.rotation.y = PI * 0.5
			add_child(fx)


func _flyby(eye: Vector3) -> void:
	var course: Vector3 = ROUTES[flyby_count % ROUTES.size()].normalized()
	flyby_count += 1
	var side := course.cross(Vector3.UP)
	var center := Vector3(eye.x, 100.0, eye.z)
	var group := Node3D.new()
	group.name = "Flyby%d" % flyby_count
	add_child(group)
	for i in range(-1, 2):
		var plane := level.bomber.duplicate() as Node3D
		group.add_child(plane)
		var start: Vector3 = center - course * (310.0 + absf(i) * 25.0) + side * i * 28.0
		plane.global_position = start
		plane.look_at(start + course, Vector3.UP)
		plane.show()
		var tw := plane.create_tween()
		if i == 1 and flyby_count % 2 == 0:
			var strike: Vector3 = start + course * 299.0
			tw.tween_property(plane, "global_position", strike, 11.5)
			tw.tween_callback(_falling_plane.bind(plane, strike, course))
		else:
			tw.tween_property(plane, "global_position", start + course * 650.0, 25.0)
	if flyby_count % 2 == 0:
		group.create_tween().tween_interval(10.4).finished.connect(_sky_burst.bind(group, center - course * 36.0 + side * 28.0))
	group.create_tween().tween_interval(26.0).finished.connect(group.queue_free)


func _sky_burst(group: Node3D, end: Vector3) -> void:
	var start := Vector3(end.x + 60, 10, 82 if end.z < 0 else -82)
	for i in 6:
		var streak := MeshInstance3D.new()
		streak.mesh = _tracers[0].draw_pass_1
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(streak)
		var dst := end + Vector3(sin(i * 2.1),0,cos(i)) * (i - 3.0)
		streak.global_position = start
		streak.hide()
		streak.quaternion = Quaternion(Vector3.UP, (dst - start).normalized())
		var tw := streak.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_callback(streak.show)
		tw.tween_property(streak, "global_position", dst, 0.92)
		tw.tween_callback(streak.queue_free)


func _falling_plane(plane: Node3D, start: Vector3, course: Vector3) -> void:
	var trail := _plume(Vector2(3.8, 3.8), 144, 3.2, 1.3, Color(0.12,0.11,0.12,0.95), Color(0.08,0.07,0.09,0.92))
	trail.local_coords = false
	trail.preprocess = 0
	trail.fixed_fps = 60
	trail.randomness = 0.08
	trail.position = Vector3(3,0,0)
	trail.visibility_aabb = AABB(Vector3.ONE * -110.0, Vector3.ONE * 220.0)
	plane.add_child(trail)
	var flash := _glow(start, Vector2(14,14), Color(3.0,1.6,0.55))
	flash.material_override.albedo_color.a = 1.0
	flash.material_override.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var flare := flash.create_tween()
	flare.tween_property(flash.material_override, "albedo_color:a", 0.0, 0.32)
	flare.tween_callback(flash.queue_free)
	var dive := func(t: float) -> void:
		plane.global_position = start + course * (320.0 * t) + Vector3.DOWN * (132.0 * t * t)
		plane.look_at(plane.global_position + course + Vector3.DOWN * (0.825 * t), Vector3.UP)
		plane.rotate_object_local(Vector3.FORWARD, t * 2.4)
	var tw := plane.create_tween()
	tw.tween_method(dive, 0.0, 1.0, 12.0)
	tw.tween_callback(plane.hide)


func _glow(at: Vector3, size: Vector2, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _soft
	m.albedo_color = Color(color, 0.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = at
	return mi


const BEAM_CODE := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float rim = abs(dot(NORMAL, VIEW));
	float h = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float veil = 0.91 + 0.06 * sin(53.0 * h + TIME) + 0.03 * sin(137.0 * h - TIME);
	float core = 0.56 * pow(rim, 1.7) + 0.44 * pow(rim, 7.0);
	ALBEDO = vec3(0.62, 0.7, 0.85);
	ALPHA = core * veil * 0.23 * (1.0 - smoothstep(0.04, 1.0, h));
}"


func _beam(at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = at
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = 1.0
	c.top_radius = 9.0
	c.height = 190.0
	c.radial_segments = 24
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	mi.mesh = c
	var sh := Shader.new()
	sh.code = BEAM_CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 95, 0)
	pivot.add_child(mi)
	return pivot


func _tracer(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.106, 3.4, 0.106)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(2.6, 1.5, 0.6)
	m.disable_fog = true
	b.material = m
	p.draw_pass_1 = b
	p.amount = 7
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.72
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-150, -20, -150), Vector3(300, 240, 300))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 1.45
	pm.initial_velocity_min = 85.0
	pm.initial_velocity_max = 88.0
	pm.gravity = Vector3(0, -6, 0)
	pm.particle_flag_align_y = true
	pm.scale_curve = _grow(1.0, 0.05)
	pm.scale_min = 0.72
	pm.scale_max = 1.15
	p.process_material = pm
	add_child(p)
	p.position = at
	return p
