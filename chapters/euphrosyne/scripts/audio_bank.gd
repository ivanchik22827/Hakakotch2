extends RefCounted
## Процедурные звуки-заменители (без файлов). Каждый метод возвращает
## AudioStreamWAV; петли помечены loop. Заменяются на файлы по ASSETS.md.

const RATE := 22050


static func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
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


## Плавная склейка конца с началом для петли.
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


class Biquad:
	var b0: float
	var b1: float
	var b2: float
	var a1: float
	var a2: float
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	func _init(freq: float, q: float, rate: float) -> void:
		set_bp(freq, q, rate)

	func set_bp(freq: float, q: float, rate: float) -> void:
		var w0 := TAU * freq / rate
		var alpha := sin(w0) / (2.0 * q)
		var a0 := 1.0 + alpha
		b0 = alpha / a0
		b1 = 0.0
		b2 = -alpha / a0
		a1 = -2.0 * cos(w0) / a0
		a2 = (1.0 - alpha) / a0

	func process(x: float) -> float:
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		return y


## Тихий фон помещения: мягкий «коричневый» шум.
static func room_tone(seconds := 4.0) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var b := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in n:
		b = b * 0.995 + rng.randf_range(-1, 1) * 0.02
		s[i] = b * 0.9
	return _to_wav(_loopify(s, 4000), true)


## Птица за окном: пара коротких свистов.
static func bird_chirp(seed_ := 1) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var n := int(RATE * 0.7)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var notes := rng.randi_range(2, 4)
	var seg := n / notes
	for i in n:
		var k := i / seg
		var t := float(i % seg) / seg
		var f0 := 2600.0 + 500.0 * sin(k * 2.3 + seed_)
		var f := f0 + 900.0 * t * (1 if k % 2 == 0 else -1)
		phase += TAU * f / RATE
		var env := sin(PI * t) * (1.0 if t < 0.8 else 0.0)
		s[i] = sin(phase) * env * 0.25
	return _to_wav(s)


## Скольжение дощечки по столу.
static func wood_slide() -> AudioStreamWAV:
	var n := int(RATE * 0.75)
	var s := PackedFloat32Array()
	s.resize(n)
	var bp := Biquad.new(900.0, 1.2, RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in n:
		var t := float(i) / n
		var env := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.7, 1.0, t))
		var grain := 0.6 + 0.4 * sin(i * 0.013) * sin(i * 0.0031)
		s[i] = bp.process(rng.randf_range(-1, 1)) * env * grain * 2.2
	return _to_wav(s)


## Царапанье стилоса/пальца — черта.
static func scratch() -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var s := PackedFloat32Array()
	s.resize(n)
	var bp := Biquad.new(3200.0, 2.0, RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in n:
		var t := float(i) / n
		var env := sin(PI * t)
		s[i] = bp.process(rng.randf_range(-1, 1)) * env * 1.6
	return _to_wav(s)


## Гул толпы (петля). high=true — детский гомон в школе.
static func murmur(high := false, seconds := 5.0) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21 if high else 7
	var voices := 6
	var filters: Array = []
	var rates: Array = []
	var phases: Array = []
	for v in voices:
		var base := rng.randf_range(450, 900) if high else rng.randf_range(250, 600)
		filters.append([Biquad.new(base, 3.0, RATE), Biquad.new(base * 2.6, 4.0, RATE)])
		rates.append(rng.randf_range(3.0, 5.5))
		phases.append(rng.randf() * TAU)
	for i in n:
		var t := float(i) / RATE
		var acc := 0.0
		for v in voices:
			var syl := maxf(0.0, sin(t * rates[v] * TAU * 0.5 + phases[v]))
			syl *= 0.5 + 0.5 * sin(t * 0.7 + v)
			var x := rng.randf_range(-1, 1)
			acc += (filters[v][0].process(x) + filters[v][1].process(x) * 0.5) * syl
		s[i] = acc * (0.55 if high else 0.7)
	return _to_wav(_loopify(s, 6000), true)


## Крик «Держи!» — формантный возглас.
static func shout() -> AudioStreamWAV:
	var n := int(RATE * 1.1)
	var s := PackedFloat32Array()
	s.resize(n)
	var f1 := Biquad.new(700.0, 5.0, RATE)
	var f2 := Biquad.new(1200.0, 6.0, RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var pitch := 240.0 - 60.0 * t + (40.0 if t < 0.4 else 0.0)
		phase += pitch / RATE
		var saw := 2.0 * (phase - floorf(phase)) - 1.0
		var env := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.35, 0.45, t)) + smoothstep(0.5, 0.55, t) * (1.0 - smoothstep(0.85, 1.0, t))
		s[i] = (f1.process(saw) * 1.4 + f2.process(saw) * 0.9) * env
	return _to_wav(s)


## Мягкий колокольчик — сигнал окна речи.
static func bell(freq := 660.0, seconds := 1.8) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var parts := [[1.0, 1.0], [2.01, 0.45], [2.76, 0.3], [5.4, 0.12]]
	for i in n:
		var t := float(i) / RATE
		var acc := 0.0
		for p in parts:
			acc += sin(TAU * freq * p[0] * t) * p[1] * exp(-t * (2.0 + p[0]))
		s[i] = acc * 0.32 * smoothstep(0.0, 0.004, t)
	return _to_wav(s)


## Цифровой сбой.
static func glitch(seconds := 0.45, seed_ := 9) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var hold := 0.0
	var hold_n := 0
	for i in n:
		if hold_n <= 0:
			hold = rng.randf_range(-1, 1) * (0.6 if rng.randf() < 0.5 else 0.1)
			hold_n = rng.randi_range(8, 220)
		hold_n -= 1
		var t := float(i) / n
		var tone := sin(TAU * (180.0 + 1200.0 * floorf(t * 7.0) / 7.0) * i / RATE) * 0.15
		s[i] = (hold + tone) * (1.0 - t * 0.6) * 0.6
	return _to_wav(s)


## Разрыв связи: нарастающий шум и тон.
static func rupture(seconds := 2.6) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += (120.0 + 1800.0 * t * t) / RATE
		var tone := sin(TAU * phase) * 0.35
		var noise := rng.randf_range(-1, 1) * t * 0.5
		var crush := floorf((tone + noise) * 8.0) / 8.0
		var env := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.93, 1.0, t))
		s[i] = crush * env * 0.8
	return _to_wav(s)


## Шорох-переход во времени.
static func whoosh(seconds := 1.6) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var bp := Biquad.new(400.0, 0.8, RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i in n:
		var t := float(i) / n
		if i % 256 == 0:
			bp.set_bp(300.0 + 2200.0 * sin(PI * t), 0.9, RATE)
		s[i] = bp.process(rng.randf_range(-1, 1)) * sin(PI * t) * 1.5
	return _to_wav(s)


## Низкий гул «НИТИ» — под речь и финальный кадр.
static func hum(seconds := 4.0) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 82.5 * t) * 0.25 + sin(TAU * 110.0 * t + sin(t * 1.5)) * 0.15) * 0.4
	return _to_wav(_loopify(s, 3000), true)
