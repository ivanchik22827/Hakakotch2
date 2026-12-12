extends SceneTree
## Печёт голоса-бормотание (scripts/voice.gd) в sounds/voices/*.res.
##   Godot --headless --path . --script res://chapters/vera/tools/bake_voices.gd
##   … -- demo=<папка> — ещё и по одной фразе каждого голоса в WAV, послушать
##
## Голос собран с нуля: импульсы «связок» идут через три форманты гласной,
## согласные — шум, смычка или носовое мычание. Слова нарочно неразборчивы.

const Voice := preload("res://chapters/vera/scripts/voice.gd")

## f0 — высота, Гц; tract — длина тракта (больше 1 — выше форманты, женский голос);
## syl — длина слога, с; air — придыхание; rough — хрипотца; step — размах интонации;
## dull — срез верхов, Гц (меньше — глуше).
const VOICES := {
	"vera": {"f0": 205.0, "tract": 1.15, "syl": 0.135, "air": 0.10, "rough": 0.02, "step": 0.10, "dull": 2900.0},
	"woman": {"f0": 228.0, "tract": 1.19, "syl": 0.140, "air": 0.20, "rough": 0.03, "step": 0.13, "dull": 2700.0},
	"man": {"f0": 138.0, "tract": 1.02, "syl": 0.130, "air": 0.10, "rough": 0.04, "step": 0.12, "dull": 2400.0},
	"partisan": {"f0": 112.0, "tract": 0.96, "syl": 0.130, "air": 0.10, "rough": 0.09, "step": 0.12, "dull": 2200.0},
	"courier": {"f0": 150.0, "tract": 1.00, "syl": 0.145, "air": 0.18, "rough": 0.05, "step": 0.09, "dull": 2300.0},
	"krause": {"f0": 98.0, "tract": 0.95, "syl": 0.155, "air": 0.07, "rough": 0.02, "step": 0.07, "dull": 2300.0},
	"officer": {"f0": 128.0, "tract": 1.00, "syl": 0.115, "air": 0.06, "rough": 0.03, "step": 0.06, "dull": 2500.0},
	"soldier_a": {"f0": 186.0, "tract": 1.03, "syl": 0.150, "air": 0.16, "rough": 0.13, "step": 0.16, "dull": 3400.0},
	"soldier_b": {"f0": 158.0, "tract": 0.97, "syl": 0.160, "air": 0.18, "rough": 0.17, "step": 0.15, "dull": 3200.0},
}

const FORMANTS := [
	[700.0, 1150.0, 2450.0], [480.0, 820.0, 2400.0], [320.0, 680.0, 2300.0],
	[480.0, 1750.0, 2500.0], [300.0, 2150.0, 2900.0], [330.0, 1450.0, 2350.0],
]
const BANDS := [85.0, 110.0, 170.0]
const GAINS := [1.0, 0.55, 0.26]
## Откуда форманты едут к гласной: носовая, взрывная, шипящая.
const LOCUS := [[], [270.0, 1150.0, 2250.0], [260.0, 1600.0, 2500.0], [300.0, 1700.0, 2600.0]]

const DEMO := {
	"vera": "Немцы рядом. Прячьтесь здесь и ждите, пока я не скажу.",
	"soldier_a": "Komm raus, du Ratte!",
	"soldier_b": "Verdammtes Flintenweib! Knallt sie ab!",
	"krause": "Мои люди внизу умеют спрашивать. Я умею ждать.",
}

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Voice.DIR))
	for id: String in VOICES:
		_rng.seed = hash(id)
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = Voice.RATE
		w.data = _bank(VOICES[id])
		var err := ResourceSaver.save(w, Voice.DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %s, %.1f с" % [id, error_string(err), w.get_length()])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("demo="):
			for id: String in VOICES:
				Voice.utterance(id, DEMO.get(id, "Путь свободен. Иди, Вера, связной ждёт. Я догоню своих."), 4.0) \
					.save_to_wav(a.trim_prefix("demo=").path_join(id + ".wav"))
	quit()


func _bank(v: Dictionary) -> PackedByteArray:
	var all: Array[PackedFloat32Array] = []
	var peak := 0.0
	for vowel in Voice.VOWELS:
		for onset in Voice.ONSETS:
			for pitch in Voice.PITCHES:
				var s := _syllable(v, vowel, onset, pitch - 1)
				# Все слоги одной громкости: иначе «у» и «и» проваливаются.
				var rms := 0.0
				for x in s:
					rms += x * x
				rms = sqrt(rms / s.size())
				var k := 0.17 / maxf(rms, 0.0001) * _rng.randf_range(0.85, 1.1)
				for i in s.size():
					s[i] = tanh(s[i] * k * 1.3)
					peak = maxf(peak, absf(s[i]))
				all.append(s)
	var out := PackedByteArray()
	out.resize(all.size() * all[0].size() * 2)
	var at := 0
	for s in all:
		for x in s:
			out.encode_s16(at, int(x / peak * 0.7 * 32767.0))
			at += 2
	return out


func _syllable(v: Dictionary, vowel: int, onset: int, pitch: int) -> PackedFloat32Array:
	var n := int(float(v["syl"]) * Voice.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f0: float = float(v["f0"]) * (1.0 + float(v["step"]) * pitch) * _rng.randf_range(0.97, 1.03)
	var goal: Array = FORMANTS[vowel]
	var from: Array = goal if onset == 0 else LOCUS[onset]
	var lead := [0.0, 0.035, 0.028, 0.042][onset] as float     # длина согласной, с
	var y1 := [0.0, 0.0, 0.0]
	var y2 := [0.0, 0.0, 0.0]
	var a1 := [0.0, 0.0, 0.0]
	var a2 := [0.0, 0.0, 0.0]
	var g := [0.0, 0.0, 0.0]
	var ph := 0.0
	var amp := 1.0
	var low := 0.0
	var low2 := 0.0
	var hiss := 0.0
	var dull := 1.0 - exp(-TAU * float(v["dull"]) / Voice.RATE)
	var r1 := exp(-PI * 1.0 / Voice.RATE)
	for i in n:
		var t := float(i) / Voice.RATE
		if i % 32 == 0:
			# Форманты доезжают до гласной за 40 мс после согласной.
			var k := 1.0 if onset == 0 else smoothstep(lead * 0.5, lead + 0.04, t)
			for j in 3:
				var f: float = lerpf(from[j], goal[j], k) * float(v["tract"])
				var r := pow(r1, float(BANDS[j]))
				a1[j] = 2.0 * r * cos(TAU * f / Voice.RATE)
				a2[j] = -r * r
				g[j] = (1.0 - r) * float(GAINS[j]) * 6.0
		var glide := 1.0 + 0.03 * sin(PI * float(i) / n) - 0.03 * float(i) / n
		ph += f0 * glide / Voice.RATE
		if ph >= 1.0:
			ph -= 1.0
			# Хрипотца: каждый толчок чуть другой силы и длины.
			amp = 1.0 - float(v["rough"]) * _rng.randf_range(0.0, 3.0)
			ph += float(v["rough"]) * _rng.randf_range(-0.25, 0.25)
		var pulse := (1.0 - ph / 0.6) * ph * 6.0 if ph < 0.6 else -0.55
		var noise := _rng.randf_range(-1.0, 1.0)
		var src := pulse * amp + noise * float(v["air"])
		# Согласная в начале: смычка глушит голос, носовая оставляет мычание.
		var voiced := 1.0
		if t < lead:
			voiced = [1.0, 0.55, 0.06, 0.04][onset]
		elif t < lead + 0.012:
			voiced = lerpf([1.0, 0.55, 0.06, 0.04][onset], 1.0, (t - lead) / 0.012)
		src *= voiced
		var sum := 0.0
		for j in 3:
			var y: float = src * g[j] + a1[j] * y1[j] + a2[j] * y2[j]
			y2[j] = y1[j]
			y1[j] = y
			sum += y
		# Шум согласной — мимо формант, тихий: бормотание, а не дикция.
		var burst := 0.0
		if onset == 3 and t < lead:
			burst = 0.10 * sin(PI * t / lead)
		elif onset == 2 and t > lead - 0.006 and t < lead + 0.010:
			burst = 0.12
		hiss += (noise - hiss) * 0.45
		sum += (noise - hiss) * burst
		low += (sum - low) * dull
		low2 += (low - low2) * dull
		var env := smoothstep(0.0, 0.010, t) * (1.0 - smoothstep(0.70, 1.0, float(i) / n) * 0.75)
		env *= 1.0 - smoothstep(float(n - 180), float(n - 1), float(i))
		s[i] = low2 * env
	return s
