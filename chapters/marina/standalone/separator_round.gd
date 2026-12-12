extends RefCounted

signal impact(index: int, station: int, success: bool)
signal tick

enum { ACTIVE, CLEAR, TIMEOUT }
const BLOCK := 3
const HAZARD := 3
const WAVES := 3
const PER_WAVE := 8
const PER_KIND := 8
const LIMIT := 85.0
const FIRST_GAP := 2.40
const GAP_REDUCTION := 0.0275
const MIN_GAP := 1.63
const INLET := 2.45
const OUTLET := 4.12
const FINISH := 5.85
const SAMPLE_COST := 3
const HAZARD_COST := 5

# 0..2 — верхний, прямой и нижний канал, 3 — вертикальное положение.
var gates := [1, 1]
var kinds: Array[int] = []
var lanes: Array[int] = []
var launch: Array[float] = []
var wave_starts: Array[float] = []
var passed := {}
var exits := {}
var done := {}
var counts := [0, 0, 0]
var targets := [PER_KIND, PER_KIND, PER_KIND]
var wave := 0
var broken := 0
var next_launch := 0.0
var extra_slots := 0
var penalty := 0
var left := LIMIT
var elapsed := 0.0
var state := ACTIVE
var last_error := ""


func _init() -> void:
	# Первые три волны дают ровно по восемь образцов каждого вида.
	for w in WAVES:
		wave_starts.append(next_launch)
		var batch: Array[int] = []
		for i in PER_WAVE:
			batch.append((i+w)%3)
		batch.shuffle()
		for i in range(w+1):
			batch.insert(2+3*i,HAZARD)
		for kind in batch:
			_schedule(kind)


func _schedule(kind: int) -> void:
	launch.append(next_launch)
	kinds.append(kind)
	lanes.append(1 if lanes.is_empty() else (lanes[-1] + randi_range(1,2))%3)
	next_launch += maxf(MIN_GAP, FIRST_GAP - (launch.size() - 1) * GAP_REDUCTION)


func _next_kind() -> int:
	# Сохраняем примеси в непрерывном потоке последней волны.
	extra_slots += 1
	if extra_slots % 4 == 0:
		return HAZARD
	# Предпочитаем недостающие виды с учётом уже направленных образцов.
	var expected := counts.duplicate()
	for i in range(kinds.size()-1, -1, -1):
		if age(i) >= FINISH:
			break
		var kind := kinds[i]
		if kind != HAZARD and not done.has(i) and exits.get(i,kind) == kind:
			expected[kind] += 1
	var available: Array[int] = []
	var lowest := kinds.size() + 1
	for kind in counts.size():
		if counts[kind] >= targets[kind] or expected[kind] > lowest:
			continue
		if expected[kind] < lowest:
			lowest = expected[kind]
			available.clear()
		available.append(kind)
	return available.pick_random()


func turn(station: int, direction: int) -> void:
	var sign_dir := -1 if station == 0 else 1
	gates[station] = posmod(gates[station] + direction * sign_dir, 4)


func age(i: int) -> float:
	return elapsed-launch[i]


func cost(i: int) -> int:
	return HAZARD_COST if kinds[i] == HAZARD else SAMPLE_COST


func _resolve(i: int, station: int, reason := "") -> void:
	done[i] = true
	if not reason.is_empty():
		penalty += cost(i)
		left = maxf(0.,LIMIT-elapsed-penalty)
		last_error = reason
	elif kinds[i] == HAZARD:
		broken += 1
	else:
		var kind := kinds[i]
		counts[kind] = mini(counts[kind] + 1, targets[kind])
	impact.emit(i,station,reason.is_empty())


func _check(i: int) -> void:
	var hazard := kinds[i] == HAZARD
	if not passed.has(i):
		if gates[0] == BLOCK and hazard:
			_resolve(i,0)
			return
		if gates[0] != lanes[i]:
			_resolve(i,0,"Пропущена примесь" if hazard else "Вход перекрыт")
			return
		passed[i] = true
	if elapsed >= launch[i] + OUTLET and not exits.has(i):
		if gates[1] == BLOCK:
			_resolve(i,1,"" if hazard else "Выход перекрыт")
			return
		exits[i] = gates[1]
	if elapsed >= launch[i] + FINISH:
		if hazard:
			_resolve(i,2,"Примесь попала в камеру")
		elif exits[i] != kinds[i]:
			_resolve(i,2,"Перепутаны камеры")
		else:
			_resolve(i,2)


func step(delta: float) -> void:
	if state != ACTIVE:
		return
	var before := ceili(left)
	elapsed = minf(elapsed+delta,LIMIT-penalty)
	left = maxf(0.,LIMIT-elapsed-penalty)
	while wave+1 < WAVES and elapsed >= wave_starts[wave+1]:
		wave += 1
	for i in kinds.size():
		if elapsed < launch[i] + INLET:
			break
		if not done.has(i):
			_check(i)
			if left <= 0. or counts == targets:
				break
	if left <= 0.:
		state = TIMEOUT
	elif counts == targets:
		state = CLEAR
	if state != ACTIVE:
		return
	while elapsed >= next_launch:
		_schedule(_next_kind())
	if ceili(left) < before and ceili(left) <= 10:
		tick.emit()
