extends SceneTree
## Печёт далёкую сирену воздушной тревоги в sounds/siren.res.
##   Godot --headless --path . --script res://chapters/vera/tools/bake_siren.gd
##   … -- demo=<папка> — ещё и WAV, послушать
##
## Ручная сирена военных лет: раскрутка, три волны воя и выбег, когда ротор
## останавливается сам. Верхи срезаны, есть эхо от домов: звук идёт из-за кварталов.

const RATE := 22050
const OUT := "res://chapters/vera/sounds/siren.res"
## Обороты ротора: [секунда, высота в Гц].
const CURVE := [
	[0.0, 90.0], [2.8, 430.0], [4.2, 445.0], [6.4, 265.0], [8.4, 440.0], [9.6, 445.0],
	[11.8, 260.0], [13.8, 435.0], [15.2, 440.0], [20.0, 95.0],
]
const ECHO := [[0.31, 0.34], [0.53, 0.24], [0.94, 0.15]]


func _initialize() -> void:
	var dry := PackedFloat32Array()
	var n := int(20.0 * RATE)
	dry.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var l1 := 0.0
	var l2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1942
	var k := 1.0 - exp(-TAU * 1300.0 / RATE)
	var seg := 0
	for i in n:
		var t := float(i) / RATE
		while seg < CURVE.size() - 2 and t >= CURVE[seg + 1][0]:
			seg += 1
		var a: Array = CURVE[seg]
		var b: Array = CURVE[seg + 1]
		var f: float = lerpf(a[1], b[1], smoothstep(a[0], b[0], t))
		ph = fmod(ph + f / RATE, 1.0)
		ph2 = fmod(ph2 + f * 1.2 / RATE, 1.0)      # второй ряд окон ротора — малая терция
		# Окна ротора режут воздух: почти треугольник с нечётными гармониками.
		var x := _chop(ph) + 0.6 * _chop(ph2) + rng.randf_range(-0.12, 0.12)
		l1 += (x - l1) * k
		l2 += (l1 - l2) * k
		# Тише на низких оборотах; ветер чуть качает громкость.
		var env := smoothstep(80.0, 330.0, f) * (0.85 + 0.15 * sin(TAU * 0.31 * t + 1.0))
		dry[i] = l2 * env * smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(19.0, 20.0, t))
	var total := n + int(1.2 * RATE)
	var wet := PackedFloat32Array()
	wet.resize(total)
	var peak := 0.001
	for i in total:
		var v := dry[i] * 0.8 if i < n else 0.0
		for e: Array in ECHO:
			var j := i - int(float(e[0]) * RATE)
			if j >= 0 and j < n:
				v += dry[j] * float(e[1])
		wet[i] = v
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in total:
		bytes.encode_s16(i * 2, int(wet[i] / peak * 0.7 * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	print("сирена: %s, %.1f с" % [error_string(ResourceSaver.save(w, OUT, ResourceSaver.FLAG_COMPRESS)), w.get_length()])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("demo="):
			w.save_to_wav(arg.trim_prefix("demo=").path_join("siren.wav"))
	quit()


func _chop(p: float) -> float:
	return sin(TAU * p) + 0.33 * sin(TAU * 3.0 * p) + 0.15 * sin(TAU * 5.0 * p)
