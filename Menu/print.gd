@tool
extends Control
## Artwork is laid out in 1152 × 648 design units, shared with the memory shader.
## The main menu and the credits both use it.

const MONO := preload("res://chapters/intro/fonts/JetBrainsMono-Medium.ttf")
const LINEN := Color("f5eace")
const RED := Color("f14939")
const DIM := Color("a6a897")
const GLYPHS := "АЎІЖЗКЛМНПРСТШЯ×"
const SYNC_BREAK := .32

## The column the red thread is tied to.
@export var list_path := ^"Actions"
## Hints at the bottom. [Square brackets] draw a key cap.
@export var controls: PackedStringArray = ["[↑]","[↓]","ВЫБОР","[ENTER]","ПОДТВЕРДИТЬ"]
## Where the stork flies, how big it is, and the edge its drifting letters keep clear of.
@export var art_centre := Vector2(791, 330)
@export var art_span := 527.0
@export var art_left := 442.0
## The thread's slack: how far it leaves the list, how far it trails the beak, how low it sags.
@export var thread_slack := Vector3(86, 53, 96)

var rng := RandomNumberGenerator.new()
var sync_percent := 10
var sync_timer := 2.8
var foreground := Vector2.ZERO
var pointer := Vector2.ZERO

var time := 0.0
var cursor := Vector2.ZERO
var centre := Vector2(802,325)
var span := 538.0
var page := Vector2(1152,648)
var thread_y := 313.0
var target_y := 313.0
var disturbance := 0.0
## The credits fade the red band out, and at the very end pull the thread into a line under the title.
var band := 1.0
var underline := 0.0

func _ready() -> void:
	if not Engine.is_editor_hint():
		sync_percent = rng.randi_range(1, 99)
	get_parent().resized.connect(_layout)
	_layout()

func _layout() -> void:
	var area: Vector2 = get_parent().size
	if area.x <= 0 or area.y <= 0:
		return
	var zoom := minf(area.x / size.x, area.y / size.y)
	scale = Vector2.ONE * zoom
	page = area / zoom
	position = (area - size * zoom) * .5
	$Ribbon.position = (size + page) * .5 - $Ribbon.size
	$LeftRibbon.size = $Ribbon.size
	$LeftRibbon.position = (size - page) * .5
	$Ribbon.material.set_shader_parameter("extent", $Ribbon.size)
	_update_art()

func _input(event: InputEvent) -> void:
	if not Engine.is_editor_hint() and event is InputEventMouseMotion:
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		pointer = ((local - size * .5) / (page * .5)).clamp(-Vector2.ONE, Vector2.ONE)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	time += delta
	sync_timer -= delta
	if sync_timer <= 0.:
		# Keep successive readings distinct, even across the 99% wraparound.
		sync_percent = 1 + (sync_percent - 1 + rng.randi_range(13, 86)) % 99
		sync_timer = rng.randf_range(2.4, 4.5)
	foreground = foreground.lerp(pointer * Vector2(26., 13.), 1. - exp(-delta * 8.))
	var follow := (pointer * page * .5).limit_length(500.) / 500.
	cursor = cursor.lerp(follow, 1. - exp(-delta * 3.))
	thread_y = lerpf(thread_y, target_y, 1. - exp(-delta * 18.))
	disturbance = move_toward(disturbance, 0., delta * 2.7)
	_update_art()

func _update_art() -> void:
	var extra := clampf(page.x - 1152., -112., 440.)
	span = art_span + minf(extra, 0.) * .36
	centre = art_centre + Vector2(extra * .22, 3. * sin(time * .65)) + cursor * 7.
	var shader: ShaderMaterial = $"../Memory".material
	shader.set_shader_parameter("centre", centre)
	shader.set_shader_parameter("span", span)
	shader.set_shader_parameter("page", page)
	shader.set_shader_parameter("clock", time)
	shader.set_shader_parameter("disturbance", disturbance)
	$Ribbon.material.set_shader_parameter("pointer", foreground / Vector2(26., 13.))
	var fault := sin(PI * clampf(sync_timer / SYNC_BREAK, 0., 1.))
	$Title.material.set_shader_parameter("glitch", maxf(disturbance, fault * .58))
	queue_redraw()

func _draw() -> void:
	var margin := (size - page) * .5 + Vector2(44,40)
	var right := size.x - margin.x
	var bottom := size.y - margin.y
	_draw_orbit()
	_draw_thread()
	_draw_sync(Vector2(right - 83., margin.y))
	_draw_controls(Vector2(margin.x + 83., bottom))

func _text(at: Vector2, value: String, height: int, colour: Color) -> void:
	draw_string(MONO, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, colour)

func _draw_sync(at: Vector2) -> void:
	var reading := "%03d%%" % sync_percent
	var level := sync_percent
	var tint := LINEN
	var shift := Vector2.ZERO
	if sync_timer < SYNC_BREAK:
		var frame := int(sync_timer * 36.)
		shift = Vector2(4. * sin(frame * 4.1), (frame % 3) - 1)
		tint = RED
		reading = "???%" if frame < 5 else GLYPHS[frame] + "×" + GLYPHS[frame - 3] + "%"
		level = (frame * 37) % 100
		_text(at + Vector2(-40, 4) - shift, "%03d%%" % sync_percent, 16, Color(LINEN, .39))
	var start := at + Vector2(-178, 0)
	draw_circle(start - Vector2(1, 2), 3., Color(RED, .72 + .28 * sin(time * 3.)), true, -1., true)
	_text(start + Vector2(12, 2), "СИНХР. НИТИ", 13, LINEN)
	_text(at + Vector2(-40, 3) + shift, reading, 16, tint)
	for i in 30:
		var ink := RED if i * 100 < level * 30 else Color(LINEN, .22)
		draw_rect(Rect2(start + Vector2(i * 6 - 3, 10), Vector2(4, 3)), ink)

func _draw_controls(at: Vector2) -> void:
	for hint in controls:
		var label := hint.trim_prefix("[").trim_suffix("]")
		var w := label.length() * 7. + 12.
		if label == hint:
			_text(at + Vector2(3,4),label,11,DIM)
			at.x += w + 11.
		else:
			draw_rect(Rect2(at - Vector2(0,10),Vector2(w,20)),Color(LINEN,.46),false,1.)
			_text(at + Vector2(6,4),label,11,LINEN)
			at.x += w + 5.

func _draw_orbit() -> void:
	var c := centre - Vector2(.064,.032) * span
	var r := .362 * span
	# Leave the silhouette clear where the wings cross the dial.
	for angles in [Vector2(163,282),Vector2(8,28),Vector2(57,86)]:
		var a := deg_to_rad(angles.x)
		var b := deg_to_rad(angles.y)
		draw_arc(c,r,a,b,108,Color(LINEN,.40),1.,true)
		draw_arc(c,r - 18.,a,b,108,Color(RED,.57),1.,true)
		for j in range(int(angles.x),int(angles.y),2):
			var dir := Vector2.from_angle(deg_to_rad(j))
			var major := j % 10 == int(angles.x) % 10
			draw_line(c + dir * (r + 4.), c + dir * (r + (12. if major else 7.)), Color(LINEN,.55 if major else .29),1.,true)
	var angle := 3.85 + .49 * sin(time * .25)
	draw_arc(c,r,angle - .24,angle,32,RED,2.,true)
	draw_circle(c + Vector2.from_angle(angle) * r,3.,LINEN)
	for i in 74:
		var a := i * 2.4 + time * .013
		var point := c + Vector2.from_angle(a) * (r + 32. + fposmod(59.3 * i + time * 4., 109.))
		if point.x < art_left or point.y < 62. or point.y > 580.:
			continue
		var alpha := (.5 + .5 * sin(i * 3.3 + time)) * .64
		var colour := Color(RED if i % 3 == 0 else LINEN,alpha)
		if i % 3 == 1:
			_text(point, GLYPHS[(i + int(time * 2)) % GLYPHS.length()], 11, colour)
		else:
			draw_rect(Rect2(point,Vector2(2.,2.)),colour)

func _draw_thread() -> void:
	# Draw the moving selection underneath the native button text.
	var top := thread_y - 24.
	var left := Color("b82b22",.82 * band)
	var right := Color("7d1714",.03 * band)
	var list: Control = get_node(list_path)
	var x0 := list.position.x
	var x1 := list.get_rect().end.x
	draw_polygon(PackedVector2Array([Vector2(x0,top), Vector2(x1,top),
		Vector2(x1,top+48), Vector2(x0,top+48)]),PackedColorArray([left,right,right,left]))
	for h in [top,top + 48.]:
		draw_line(Vector2(x0,h),Vector2(x1 - 42.,h),Color(RED,.36 * band),1.)
	draw_rect(Rect2(x0,top,3,48),Color(RED,band))
	var start := Vector2(x1,thread_y)
	var end := centre + span * Vector2(-.489,.154)
	var swing := sin(time * 1.34) * 9.
	var points := PackedVector2Array()
	for i in 81:
		var t := i / 80.
		var pt := start.bezier_interpolate(start + Vector2(thread_slack.x,0),end + Vector2(-thread_slack.y,thread_slack.z + swing),end,t)
		pt.y += 5. * sin(t * TAU + time * 1.7) * sin(t * PI)
		points.append(pt)
	draw_polyline(points,Color(RED,.12),5.,true)
	draw_polyline(points,RED,1.65,true)
	var spark := points[int(fmod(time * 34.,80.))]
	draw_circle(spark,4.,Color(RED,.24))
	draw_circle(spark,1.7,LINEN)
	if underline > 0.:
		var tip := Vector2(lerpf(x1,x0,underline),thread_y)
		draw_line(tip,start,Color(RED,.12),5.,true)
		draw_line(tip,start,RED,1.65,true)
	draw_arc(start,7.,0.,TAU,32,Color(RED,1. - underline),1.,true)
	draw_circle(start,3.2,Color(RED,1. - underline))
	# The same scattering Belarusian letters that mark a QTE hit.
	if disturbance > 0.:
		var phase := clampf(1. - disturbance * 2.4, 0., 1.)
		for i in 12:
			var point := start + Vector2(13. + i * 6., sin(i * 4. + time * 6.) * (6. + phase * 25.))
			var letter := GLYPHS[(i * 3 + int(time * 16.)) % GLYPHS.length()]
			_text(point, letter, 12, Color(RED if i % 2 else LINEN, .92 * (1. - phase)))
