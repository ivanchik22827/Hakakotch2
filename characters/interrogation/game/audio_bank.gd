extends RefCounted
## Процедурные звуки-заменители главы Веры (без файлов). Каждый метод
## возвращает AudioStreamWAV, петли помечены loop. Результаты кэшируются.
## Заменяются на файлы по ASSETS.md (имя метода = имя будущего файла).

const RATE := 22050

static var _cache := {}


static func get_sound(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStreamWAV
	match name:
		"pistol": s = _shot(1, 0.32, 2600.0, 0.9)
		"rifle": s = _shot(2, 0.55, 1300.0, 0.75)
		"pistol_final": s = _shot(7, 1.6, 1900.0, 1.0)
		"reload": s = _reload()
		"empty": s = _click(0.03, 3200.0)
		"hurt": s = _hurt()
		"drone": s = _drone()
		"whistle": s = _whistle()
		"explosion": s = _explosion()
		"collapse": s = _collapse()
		"train_horn": s = _horn()
		"train_chug": s = _chug()
		"engine": s = _engine()
		"alarm": s = _alarm()
		"thud": s = _thud()
		"room": s = _room()
		"fire": s = _fire()
		"wind_day": s = _wind(0.18, 5)
		"wind_night": s = _wind(0.12, 9)
		"qte_tick": s = _tone(880.0, 0.12, 0.35)
		"qte_ok": s = _tone(220.0, 0.6, 0.45)
		"qte_miss": s = _tone(140.0, 0.4, 0.4)
		"glitch": s = _glitch()
		"heart": s = _heart()
		"steps": s = _steps()
		"slam": s = _thud(0.7)
		"ping": s = _tone(660.0, 0.35, 0.25)
		_:
			push_warning("vera audio: неизвестный звук " + name)
			s = _tone(440.0, 0.1, 0.1)
	_cache[name] = s
	return s


static func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _loopify(s: PackedFloat32Array, xfade: int) -> PackedFloat32Array:
	var n := s.size() - xfade
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = s[i]
	for i in xfade:
		var a := float(i) / xfade
		out[i] = s[n + i] * (1.0 - a) + s[i] * a
	return out


static func _buf(seconds: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * seconds))
	return s


## Однополюсный НЧ-фильтр: k ближе к 1 — глуше.
static func _lp(s: PackedFloat32Array, k: float) -> void:
	var y := 0.0
	for i in s.size():
		y = y * k + s[i] * (1.0 - k)
		s[i] = y


static func _shot(seed_: int, len_s: float, crack_hz: float, gain: float) -> AudioStreamWAV:
	var s := _buf(len_s)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var low := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1, 1)
		low = low * 0.96 + n * 0.04
		ph += TAU * (crack_hz * exp(-t * 30.0) + 60.0) / RATE
		var crack := n * exp(-t * 70.0)
		var body := low * 6.0 * exp(-t * (6.0 / len_s))
		var thump := sin(ph) * exp(-t * 25.0) * 0.6
		s[i] = (crack * 0.8 + body + thump) * gain
	return _to_wav(s)


static func _click(len_s: float, hz: float) -> AudioStreamWAV:
	var s := _buf(len_s)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = sin(TAU * hz * t) * exp(-t * 160.0) * 0.6
	return _to_wav(s)


static func _reload() -> AudioStreamWAV:
	var s := _buf(0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for hit in [0.05, 0.42, 0.68]:
		var start := int(hit * RATE)
		for j in int(0.06 * RATE):
			var t := float(j) / RATE
			if start + j < s.size():
				s[start + j] += (rng.randf_range(-1, 1) * 0.5 + sin(TAU * 2200.0 * t) * 0.5) * exp(-t * 90.0) * 0.7
	return _to_wav(s)


static func _hurt() -> AudioStreamWAV:
	var s := _buf(0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in s.size():
		var t := float(i) / RATE
		s[i] = (sin(TAU * 90.0 * t) * 0.7 + rng.randf_range(-1, 1) * 0.3) * exp(-t * 12.0) * 0.8
	_lp(s, 0.7)
	return _to_wav(s)


## Гул двухмоторного самолёта: биение двух близких частот.
static func _drone() -> AudioStreamWAV:
	var s := _buf(4.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var p1 := 0.0
	var p2 := 0.0
	for i in s.size():
		p1 += TAU * 74.0 / RATE
		p2 += TAU * 77.5 / RATE
		var saw1 := fmod(p1 / TAU, 1.0) * 2.0 - 1.0
		var saw2 := fmod(p2 / TAU, 1.0) * 2.0 - 1.0
		s[i] = (saw1 + saw2) * 0.28 + rng.randf_range(-1, 1) * 0.08
	_lp(s, 0.82)
	for i in s.size():
		s[i] *= 2.2
	return _to_wav(_loopify(s, 3000), true)


## Свист падающей бомбы: тон съезжает вниз ~2.6 с.
static func _whistle() -> AudioStreamWAV:
	var s := _buf(2.6)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := lerpf(1900.0, 520.0, pow(t / 2.6, 0.8))
		ph += TAU * f / RATE
		var env := smoothstep(0.0, 0.5, t) * (0.6 + 0.4 * t / 2.6)
		s[i] = sin(ph) * env * 0.35
	return _to_wav(s)


static func _explosion() -> AudioStreamWAV:
	var s := _buf(3.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var low := 0.0
	var mid := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1, 1)
		low = low * 0.985 + n * 0.015
		mid = mid * 0.8 + n * 0.2
		var boom := sin(TAU * (48.0 - t * 8.0) * t) * exp(-t * 2.2)
		s[i] = (low * 9.0 * exp(-t * 1.3) + mid * exp(-t * 9.0) * 0.8 + boom * 0.9) * 0.95
	return _to_wav(s)


static func _collapse() -> AudioStreamWAV:
	var s := _buf(3.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var low := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1, 1)
		low = low * 0.97 + n * 0.03
		var crunch := 0.0
		if rng.randf() < 0.002:
			crunch = rng.randf_range(-1, 1)
		var env := smoothstep(0.0, 0.3, t) * exp(-t * 0.7)
		s[i] = (low * 6.0 + crunch * 0.7) * env
	return _to_wav(s)


static func _horn() -> AudioStreamWAV:
	var s := _buf(1.8)
	var p := 0.0
	for i in s.size():
		var t := float(i) / RATE
		p += TAU * 311.0 / RATE
		var env := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(1.4, 1.8, t))
		s[i] = (sin(p) + sin(p * 1.26) * 0.7 + sin(p * 2.0) * 0.3) * env * 0.25
	return _to_wav(s)


static func _chug() -> AudioStreamWAV:
	var s := _buf(1.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var low := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var beat := fmod(t, 0.3) / 0.3
		low = low * 0.9 + rng.randf_range(-1, 1) * 0.1
		s[i] = low * 3.0 * exp(-beat * 6.0)
	return _to_wav(s, true)


static func _engine() -> AudioStreamWAV:
	var s := _buf(1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var low := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var beat := fmod(t, 1.0 / 14.0) * 14.0
		low = low * 0.92 + rng.randf_range(-1, 1) * 0.08
		s[i] = (low * 2.5 + sin(TAU * 28.0 * t) * 0.3) * (0.5 + 0.5 * exp(-beat * 4.0))
	return _to_wav(s, true)


## Свисток тревоги патрульного (трель).
static func _alarm() -> AudioStreamWAV:
	var s := _buf(1.3)
	var p := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 2900.0 + 260.0 * signf(sin(TAU * 18.0 * t))
		p += TAU * f / RATE
		var env := smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(1.1, 1.3, t))
		s[i] = sin(p) * env * 0.3
	return _to_wav(s)


static func _thud(gain := 1.0) -> AudioStreamWAV:
	var s := _buf(0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in s.size():
		var t := float(i) / RATE
		s[i] = (sin(TAU * (70.0 - t * 40.0) * t) * 1.0 + rng.randf_range(-1, 1) * 0.4 * exp(-t * 40.0)) * exp(-t * 9.0) * gain
	_lp(s, 0.6)
	for i in s.size():
		s[i] *= 2.0
	return _to_wav(s)


## Глухая маленькая комната: низкий гул и редкий капающий звук.
static func _room() -> AudioStreamWAV:
	var s := _buf(6.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var b := 0.0
	for i in s.size():
		b = b * 0.997 + rng.randf_range(-1, 1) * 0.012
		s[i] = b * 1.6 + sin(TAU * 50.0 * float(i) / RATE) * 0.02
	var drip := int(2.3 * RATE)
	for j in int(0.15 * RATE):
		var t := float(j) / RATE
		s[drip + j] += sin(TAU * (1400.0 - t * 3000.0) * t) * exp(-t * 40.0) * 0.12
	return _to_wav(_loopify(s, 5000), true)


static func _fire() -> AudioStreamWAV:
	var s := _buf(3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var low := 0.0
	for i in s.size():
		low = low * 0.95 + rng.randf_range(-1, 1) * 0.05
		var pop := 0.0
		if rng.randf() < 0.0015:
			pop = rng.randf_range(0.4, 1.0)
		s[i] = low * 1.6 + pop * rng.randf_range(-1, 1)
	return _to_wav(_loopify(s, 3000), true)


static func _wind(gain: float, seed_: int) -> AudioStreamWAV:
	var s := _buf(6.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := 0.0
	for i in s.size():
		var t := float(i) / RATE
		b = b * 0.99 + rng.randf_range(-1, 1) * 0.01
		s[i] = b * (0.7 + 0.3 * sin(TAU * t / 3.0)) * gain * 14.0
	return _to_wav(_loopify(s, 6000), true)


static func _tone(hz: float, len_s: float, gain: float) -> AudioStreamWAV:
	var s := _buf(len_s)
	for i in s.size():
		var t := float(i) / RATE
		var env := smoothstep(0.0, 0.01, t) * exp(-t * 5.0 / len_s)
		s[i] = (sin(TAU * hz * t) + sin(TAU * hz * 2.0 * t) * 0.25) * env * gain
	return _to_wav(s)


static func _glitch() -> AudioStreamWAV:
	var s := _buf(0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var hold := 0.0
	for i in s.size():
		if i % 40 == 0:
			hold = rng.randf_range(-1, 1)
		var t := float(i) / RATE
		s[i] = hold * 0.4 * (1.0 - t / 0.5)
	return _to_wav(s)


static func _heart() -> AudioStreamWAV:
	var s := _buf(1.1)
	for beat in [0.0, 0.28]:
		var start := int(beat * RATE)
		for j in int(0.2 * RATE):
			var t := float(j) / RATE
			s[start + j] += sin(TAU * 55.0 * t) * exp(-t * 22.0) * 0.8
	return _to_wav(s, true)


## Шаги по каменному полу (одна пара шагов, петля).
static func _steps() -> AudioStreamWAV:
	var s := _buf(1.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81
	for beat in [0.0, 0.6]:
		var start := int(beat * RATE)
		for j in int(0.12 * RATE):
			var t := float(j) / RATE
			s[start + j] += (rng.randf_range(-1, 1) * 0.6 + sin(TAU * 120.0 * t)) * exp(-t * 45.0) * 0.5
	return _to_wav(s, true)
