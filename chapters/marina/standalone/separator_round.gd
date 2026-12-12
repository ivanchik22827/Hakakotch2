extends RefCounted

signal impact(index: int, station: int, success: bool)
signal tick

enum { ACTIVE, CLEAR, TIMEOUT, OUT_OF_WASHES }
const MAX_WASHES := 2
const BLOCK := 3
const HAZARD := 3
const INLET := 3.5
const OUTLET := 5.5
const FINISH := 8.0
const WASH := 4.0
const GAPS := [3.2, 2.45, 1.95]
const LIMITS := [42.0, 39.0, 36.0]

# 0..2 — верхний, прямой и нижний канал, 3 — труба отсоединена.
var gates := [1, 1]
var kinds: Array[int] = []
var lanes: Array[int] = []
var passed := {}
var exits := {}
var done := {}
var counts := [0, 0, 0]
var targets := [0, 0, 0]
var errors := 0
var broken := 0
var gap: float
var left: float
var elapsed := 0.0
var rinse := 0.0
var state := ACTIVE
var last_error := ""


func _init(wave: int, failures: int) -> void:
	gap = GAPS[wave] * (1.2 if failures >= 2 else 1.0)
	left = LIMITS[wave] + (10.0 if failures >= 2 else 0.0)
	# За три волны приходит по восемь полезных образцов каждого вида.
	for i in 8:
		var kind := (i + wave) % 3
		kinds.append(kind)
		targets[kind] += 1
	kinds.shuffle()
	for i in range(wave + 1):
		kinds.insert(2 + 3*i, HAZARD)

	var lane := 1
	for i in kinds.size():
		if i > 0:
			lane = (lane + randi_range(1, 2)) % 3
		lanes.append(lane)


func turn(station: int, direction: int) -> void:
	# У входа верхняя ветвь идёт вниз вправо, у выхода — вверх вправо.
	var sign_dir := -1 if station == 0 else 1
	gates[station] = posmod(gates[station] + direction * sign_dir, 4)


func age(i: int) -> float:
	return elapsed - gap * i


func _resolve(i: int, station: int, reason := "") -> void:
	done[i] = true
	if not reason.is_empty():
		errors += 1
		last_error = reason
		if errors > MAX_WASHES:
			state = OUT_OF_WASHES
			return
		rinse = WASH
	elif kinds[i] == HAZARD:
		broken += 1
	else:
		counts[kinds[i]] += 1
	impact.emit(i, station, reason.is_empty())


func _check(i: int) -> void:
	var hazard := kinds[i] == HAZARD
	if not passed.has(i):
		if gates[0] == BLOCK and hazard:
			_resolve(i, 0)
			return
		if gates[0] != lanes[i]:
			_resolve(i, 0, "Поставьте трубу вертикально" if hazard else "Вход перекрыт")
			return
		passed[i] = true
	if age(i) >= OUTLET and not exits.has(i):
		if gates[1] == BLOCK:
			_resolve(i, 1, "" if hazard else "Выход перекрыт")
			return
		exits[i] = gates[1]
	if age(i) >= FINISH:
		if hazard:
			_resolve(i, 2, "Примесь попала в камеру")
		elif exits[i] != kinds[i]:
			_resolve(i, 2, "Перепутаны камеры")
		else:
			_resolve(i, 2)


func step(delta: float) -> void:
	if state != ACTIVE:
		return
	var before := ceili(left)
	delta = minf(delta, left)
	left = maxf(0, left - delta)
	if ceili(left) < before and ceili(left) in range(1, 11):
		tick.emit()
	var pause_time := minf(delta, rinse)
	rinse -= pause_time
	if rinse <= 0:
		elapsed += delta - pause_time
		for i in kinds.size():
			if done.has(i) or age(i) < INLET:
				continue
			_check(i)
			if state == OUT_OF_WASHES:
				return
			if rinse > 0:
				break
		if done.size() == kinds.size() and rinse <= 0 and age(kinds.size()-1) >= FINISH:
			state = CLEAR
	if left <= 0 and state == ACTIVE:
		state = TIMEOUT
