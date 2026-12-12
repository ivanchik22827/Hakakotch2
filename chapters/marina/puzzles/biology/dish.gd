extends RefCounted
## Правила настольной мини-игры. Все координаты относятся к клеткам поля.

enum { PLAY, WIN, LOSS }
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CENTER := Vector2i(4, 4)
var cells: Array[Vector2i] = []
var culture := {}
var mold := {}
var spores: Array[Vector2i] = []
var drops := 2
var doses := 2
var turn := 1
var threshold := 4
var result := PLAY
var undo_state := {}


func _init(failures := 0) -> void:
	threshold = 3 if failures >= 2 else 4
	for y in 9:
		for x in 9:
			var p := Vector2i(x, y)
			if p.distance_squared_to(CENTER) <= 18:
				cells.append(p)
	for x in range(3, 6):
		culture[Vector2i(x, 7)] = true
	for x in range(3, 5):
		mold[Vector2i(x, 1)] = 0
	_plan()


func free_cell(p: Vector2i) -> bool:
	return p in cells and not culture.has(p) and not mold.has(p)


func can_place(p: Vector2i) -> bool:
	if not free_cell(p):
		return false
	for side in SIDES:
		if culture.has(p + side):
			return true
	return false


func near(a: Vector2i, b: Vector2i) -> bool:
	var d := (a - b).abs()
	return maxi(d.x, d.y) <= 1


func targets(p: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if doses > 0 and p in cells:
		for m in mold:
			if near(m, p) and mold[m] < 3:
				found.append(m)
	return found


func neighbors(p: Vector2i) -> int:
	var count := 0
	for y in range(-1, 2):
		for x in range(-1, 2):
			if culture.has(p + Vector2i(x, y)):
				count += 1
	return count


func active_spore(p: Vector2i) -> bool:
	if not free_cell(p):
		return false
	for side in SIDES:
		if mold.get(p + side, -1) == 0:
			return true
	return false


func _frontier() -> Array[Vector2i]:
	var frontier: Array[Vector2i] = []
	for p in mold:
		for side in SIDES:
			var next: Vector2i = p + side
			if free_cell(next) and next not in frontier:
				frontier.append(next)
	return frontier


func _plan() -> void:
	spores.clear()
	var candidates := _frontier()
	candidates.shuffle()
	for p in candidates:
		if active_spore(p):
			spores.append(p)
			if spores.size() == (3 if turn >= 9 else 2):
				break


func play(p: Vector2i, freeze: bool) -> bool:
	if result != PLAY:
		return false
	var affected: Array[Vector2i] = []
	if freeze:
		affected = targets(p)
	if (freeze and affected.is_empty()) or (not freeze and not can_place(p)):
		return false
	undo_state = {"culture": culture.duplicate(), "mold": mold.duplicate(), "doses": doses}
	if freeze:
		doses -= 1
		for m in affected:
			mold[m] = 3
	else:
		culture[p] = true
	drops -= 1
	if drops == 0:
		advance()
	return true


func undo() -> void:
	if undo_state.is_empty() or result != PLAY:
		return
	culture = undo_state.culture
	mold = undo_state.mold
	doses = undo_state.doses
	drops += 1
	undo_state.clear()


func advance() -> void:
	if result != PLAY:
		return
	undo_state.clear()
	# Проверяем все отмеченные клетки до применения изменений.
	var sprouting := spores.filter(active_spore)
	spores.clear()
	for p in sprouting:
		mold[p] = 0
	var captured := []
	for p in mold:
		if neighbors(p) >= threshold:
			captured.append(p)
		mold[p] = maxi(0, mold[p] - 1)
	for p in captured:
		mold.erase(p)
		culture[p] = true
	if _frontier().is_empty():
		result = WIN
	elif mold.size() >= 25:
		result = LOSS
	else:
		turn += 1
		drops = 2
		_plan()
