extends RefCounted
## Голоса-бормотание: герои «говорят» неразборчивыми слогами, пока идёт реплика.
##
## Банк каждого голоса — sounds/voices/<голос>.res, его печёт tools/bake_voices.gd.
## В банке SLOTS кусков равной длины: гласная × начало слога × высота.
## utterance() идёт по тексту реплики, берёт из банка слоги под его гласные,
## ставит паузы на пробелах и знаках и склеивает всё в один звук. Поэтому
## длина и ритм бормотания совпадают с репликой, а новые реплики озвучивать не нужно.

const DIR := "res://chapters/vera/sounds/voices/"
const RATE := 22050
const VOWELS := 6          ## а о у э и ы
const ONSETS := 4          ## без согласной, носовая, взрывная, шипящая
const PITCHES := 3         ## вниз, ровно, вверх
const SLOTS := VOWELS * ONSETS * PITCHES

## Кто каким голосом говорит (по началу имени в реплике).
const SPEAKERS := {
	"Вера": "vera",
	"Партизан": "partisan",
	"Мужчина": "man",
	"Женщина": "woman",
	"Связной": "courier",
	"Штурмбаннфюрер": "krause",
	"Офицер": "officer",
}

const _VOWEL := {
	"а": 0, "я": 0, "a": 0, "о": 1, "ё": 1, "o": 1, "у": 2, "ю": 2, "u": 2, "ü": 2,
	"э": 3, "е": 3, "e": 3, "ä": 3, "ö": 3, "и": 4, "i": 4, "ы": 5, "y": 5,
}
const _NASAL := "мнлрйmnlrj"
const _HISS := "сшщзжцчфхszfhvß"

static var _banks := {}


static func for_speaker(speaker: String) -> String:
	for s: String in SPEAKERS:
		if speaker.begins_with(s):
			return SPEAKERS[s]
	return "man"


static func _bank(id: String) -> PackedByteArray:
	if not _banks.has(id):
		var res := load(DIR + id + ".res") as AudioStreamWAV
		_banks[id] = res.data if res else PackedByteArray()
	return _banks[id]


## Звук реплики или null, если говорить нечего. max_len — сколько секунд есть.
static func utterance(id: String, text: String, max_len: float) -> AudioStreamWAV:
	var bank := _bank(id)
	if bank.is_empty():
		return null
	var slot := bank.size() / SLOTS              # байт на слог, чётное
	var marks := _parse(text)
	var syl := 0
	var rest := 0.0
	for m: Array in marks:
		if m[0] >= 0:
			syl += 1
		else:
			rest += m[1]
	if syl == 0:
		return null
	# Не помещается — говорит не все слоги: пропуски идут равномерно.
	var one := float(slot / 2) / RATE
	var keep := clampf((max_len - rest) / (one * syl), 0.15, 1.0)
	var out := PackedByteArray()
	var acc := 1.0 - keep
	for m: Array in marks:
		if m[0] < 0:
			var quiet := PackedByteArray()
			quiet.resize(int(float(m[1]) * RATE) * 2)
			out.append_array(quiet)
			continue
		acc += keep
		if acc < 1.0:
			continue
		acc -= 1.0
		var at: int = int(m[0]) * slot
		out.append_array(bank.slice(at, at + slot))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = out
	return w


## Текст → [номер слога, 0] или [-1, пауза в секундах].
static func _parse(text: String) -> Array:
	var t := text.to_lower()
	var out: Array = []
	var onset := 0
	var first := out.size()          # с какого места началась фраза
	for i in t.length():
		var c := t[i]
		if _VOWEL.has(c):
			# Два гласных подряд в немецком (ei, au, ie) — один слог.
			if i > 0 and _VOWEL.has(t[i - 1]) and c.unicode_at(0) < 0x400:
				continue
			out.append([_slot(_VOWEL[c], onset, _drift()), 0.0])
			onset = 0
		elif c == " ":
			out.append([-1, 0.025])
			onset = 0
		elif c in ",:;—–(":
			out.append([-1, 0.11])
		elif c in ".!?…":
			_cadence(out, first, c)
			out.append([-1, 0.2])
			first = out.size()
		elif c in _NASAL:
			onset = 1
		elif c in _HISS:
			onset = 3
		elif c.to_upper() != c:
			onset = 2
	return out


static func _slot(vowel: int, onset: int, pitch: int) -> int:
	return (vowel * ONSETS + onset) * PITCHES + pitch


static func _drift() -> int:
	var r := randf()
	return 1 if r < 0.6 else (0 if r < 0.8 else 2)


## Конец фразы: вопрос и выкрик идут вверх, остальное — вниз.
static func _cadence(out: Array, first: int, mark: String) -> void:
	for i in range(out.size() - 1, first - 1, -1):
		if out[i][0] >= 0:
			out[i][0] = int(out[i][0]) / PITCHES * PITCHES + (0 if mark in ".…" else 2)
			return
