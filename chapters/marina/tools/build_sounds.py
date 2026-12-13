"""Нарезает записи из music/Марина и синтезирует недостающее в chapters/marina/sounds.

Запуск из корня проекта:
    uv run --with numpy --with scipy --with soundfile python chapters/marina/tools/build_sounds.py
Без аргументов собирает всё, с именами (alarm fan ...) — только их.
Что из чего сделано — sounds/SOURCES.md.

Петли здесь замкнуты по построению: ноты, пузыри и эхо, которые не поместились до конца,
продолжаются с начала файла.
"""
import sys
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve, resample_poly

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "core" / "tools"))
import sound_kit as kit
from sound_kit import SR, band, build, fade, level, loop, noise, timeline

SRC = ROOT / "music" / "Марина"
OUT = ROOT / "chapters" / "marina" / "sounds"
ASCII = ROOT / "chapters" / "transitions"
TAU = 2 * np.pi


def load(prefix, t0=0.0, t1=None, folder=SRC):
    return kit.load(folder, prefix, t0, t1)


# ------------------------------------------------------------- кирпичики
def seconds(x):
    return len(x) / SR


def silence(sec, channels=2):
    return np.zeros((int(sec * SR), channels))


def put(track, x, at, gain=1.0, pan=0.0, ring=False):
    """Кладёт звук в дорожку. ring — хвост переходит в начало петли. pan: -1 слева, 1 справа."""
    if x.ndim == 1:
        x = x[:, None]
    if track.shape[1] == 2 and x.shape[1] == 1:
        x = x * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414
    i = int(at * SR)
    if ring:
        np.add.at(track, np.arange(i, i + len(x)) % len(track), x * gain)
    else:
        n = min(len(x), len(track) - i)
        track[i: i + n] += x[:n] * gain
    return track


def hiss(sec, shape, rng, channels=2, rate=SR):
    """Шум с заданным спектром shape(частота, Гц). Замкнут сам на себя: годится и для петли."""
    n = int(sec * rate)
    f = np.fft.rfftfreq(n, 1 / rate)
    out = np.zeros((n, channels))
    for c in range(channels):
        s = shape(np.maximum(f, 1.0)) * np.exp(1j * rng.uniform(0, TAU, len(f)))
        out[:, c] = np.fft.irfft(s, n)
    return out / np.sqrt((out ** 2).mean())


def hill(low, high, steep=2.0, tilt=0.0):
    """Спектр: полоса low..high с мягкими склонами, tilt — наклон внутри неё, дБ на октаву."""
    return lambda f: (1 / np.sqrt(1 + (low / f) ** (2 * steep)) / np.sqrt(1 + (f / high) ** (2 * steep))
                      * (f / low) ** (tilt / 6.02))


def wave(sec, turns, phase=0.0):
    """Медленная волна -1..1, целое число оборотов за петлю."""
    return np.sin(TAU * turns * timeline(sec) / sec + phase)


def tone(sec, freq, rng, wobble=0.0, turns=1):
    """Синус, замкнутый в петлю: частота подгоняется под целое число колебаний."""
    f = round(freq * sec) / sec
    return np.sin(TAU * f * timeline(sec) + wobble * wave(sec, turns, rng.uniform(0, TAU)) + rng.uniform(0, TAU))


def ringing(partials, sec, rng, attack=0.0006):
    """Тело, по которому ударили: partials — (частота, громкость, время затухания до -60 дБ)."""
    t = timeline(sec)
    out = np.zeros(len(t))
    for f, a, d in partials:
        out += a * np.sin(TAU * f * t + rng.uniform(0, TAU)) * np.exp(-6.9 * t / d)
    return out * np.minimum(1, t / attack)


def burst(sec, low, high, decay, rng, attack=0.0008):
    """Короткий шумовой удар."""
    x = band(noise(sec, rng), low, high)[:, 0]
    t = timeline(sec)
    return x / np.sqrt((x ** 2).mean()) * np.exp(-6.9 * t / decay) * np.minimum(1, t / attack)


def room(x, sec=0.9, dark=3800.0, wet=0.35, seed=1, ring=False, low=160.0):
    """Отсек станции: несколько близких отражений от металла и короткий хвост."""
    rng = np.random.default_rng(seed)
    t = timeline(sec)
    ir = np.stack([rng.standard_normal(len(t)) for _ in range(2)], 1) * np.exp(-6.9 * t / sec)[:, None]
    ir = band(ir, low, dark)
    ir *= np.minimum(1, t / 0.012)[:, None]
    ir /= np.sqrt((ir ** 2).sum(0))
    for c in range(2):
        for _ in range(7):
            ir[int(rng.uniform(0.004, 0.038) * SR), c] += rng.choice([-1, 1]) * rng.uniform(0.12, 0.32)
    if x.ndim == 1:
        x = x[:, None]
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    if ring:
        n = len(x)
        k = -(-len(ir) // n) * n
        fold = np.pad(ir, ((0, k - len(ir)), (0, 0))).reshape(-1, n, 2).sum(0)
        return x + wet * np.fft.irfft(np.fft.rfft(x, axis=0) * np.fft.rfft(fold, axis=0), n, axis=0)
    dry = np.pad(x, ((0, len(ir)), (0, 0)))
    return dry + wet * fftconvolve(dry, ir, axes=0)[: len(dry)]


def trim(x, floor=-66.0, tail=0.03):
    """Отрезает неслышный хвост."""
    loud = np.flatnonzero(np.abs(x).max(1) > np.abs(x).max() * 10 ** (floor / 20))
    end = min(len(x), loud[-1] + int(tail * SR))
    return fade(x[:end], 0.0, min(tail, end / SR / 2))


def mono(x):
    return x.mean(1, keepdims=True) if x.ndim == 2 else x[:, None]


def hit(x, loud=-16.0, peak=-2.0):
    """Разовый звук: громкость меряем по самому громкому мигу."""
    return level(trim(x if x.ndim == 2 else x[:, None]), loud, peak=peak, loudest=True)


def bed(x, loud=-24.0, peak=-5.0):
    return level(x, loud, peak=peak)


def glide(freqs, times, sec):
    """Фаза тона, который плавно ходит между частотами freqs в моменты times."""
    f = np.exp(np.interp(timeline(sec), times, np.log(freqs)))
    return TAU * np.cumsum(f) / SR


# ============================================================ записи
def station_calm():
    """Гул станции с голосами приборов."""
    return bed(loop(load("попадание на станцию", 0.0, 64.5), 4.0))


def station_dark():
    """Тот же гул, но тревожный: самое неспокойное место десятиминутной записи."""
    return bed(loop(load("страшноватый", 158.0, 238.0), 6.0))


def space():
    """Низкий рокот за стеклом."""
    return bed(loop(load("тоже просто", 0.2, 17.7), 3.0))


ALARM_STEP = (15.665 - 0.285) / 22    # сигнал повторяется ровно


def alarm():
    """Шесть гудков сирены с эхом коридоров."""
    x = load("аварийная", 0.24, 0.24 + ALARM_STEP * 6)
    x = fade(band(x, 220, 7000), 0.003, 0.02)
    return hit(room(x, 1.8, 2600, 0.5, seed=4), -16)


def power_down():
    return hit(fade(load("Резкое", 0.0, 6.4), 0.01, 1.2), -15)


def power_up():
    """Щелчок, разгон, гул. Запись плотная и обрывается на 3,5 с: гасим гул заранее и даём хвост отсека."""
    x = fade(band(load("Восстановление", 0.0, 4.8), 35, 9000), 0.002, 0.7)
    x *= np.interp(timeline(seconds(x))[: len(x)], [1.6, 2.6, 3.5], [1.0, 0.5, 0.12])[:, None]
    return hit(room(x, 1.6, 3000, 0.16, seed=6), -15)


def push():
    """Толчок от металлической стенки."""
    return hit(fade(band(load("Отталкивание", 0.0, 2.6), 60, 9000), 0.0, 0.6), -18)


def chirps(t0, t1, start, end):
    x = fade(band(load("Включение", t0, t1), 6000, None), start, end)
    return x / np.abs(x).max()


def terminal_on():
    """Прибор просыпается: щелчок реле, гул экрана, загрузка и четыре ответа (запись)."""
    rng = np.random.default_rng(31)
    out = silence(3.0)
    put(out, relay(rng), 0.0, 0.5)
    sec = 2.9
    t = timeline(sec)
    phase = glide([48, 96, 100, 100], [0, 0.35, 0.6, sec], sec)
    hum = np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.22 * np.sin(4 * phase + 1)
    put(out, hum * np.minimum(1, t / 0.4) * np.exp(-t / 1.1), 0.02, 0.16)
    phase = glide([300, 5200, 7600, 7600], [0, 0.35, 0.7, sec], sec)
    put(out, np.sin(phase) * np.minimum(1, t / 0.3) * np.exp(-t / 0.5), 0.02, 0.012)
    put(out, chirps(0.1, 1.18, 0.01, 0.08), 0.28, 0.2)
    put(out, chirps(6.42, 7.97, 0.005, 0.02), 1.42, 0.2)
    for k, f in enumerate((784, 1175)):
        put(out, bell(f, 0.9, 0.5), 1.44 + 0.95 * k, 0.07, 0.3 * (2 * k - 1))
    return hit(room(out, 0.7, 5000, 0.22, seed=3), -21)


def terminal_off():
    """Два последних сигнала записи, экран гаснет."""
    rng = np.random.default_rng(32)
    out = silence(1.0)
    put(out, chirps(7.42, 7.97, 0.005, 0.02), 0.0, 0.2)
    t = timeline(0.4)
    phase = glide([1400, 240, 60, 45], [0, 0.07, 0.22, 0.4], 0.4)
    put(out, np.sin(phase) * np.exp(-t / 0.1), 0.5, 0.3)
    put(out, relay(rng), 0.5, 0.35)
    return hit(room(out, 0.6, 4000, 0.22, seed=5), -22)


# ============================================================== станция
def bell(freq, sec, decay, bright=1.0):
    """Стеклянный сигнал: мягкая частотная модуляция, верх гаснет первым."""
    t = timeline(sec)
    index = 1.5 * bright * np.exp(-t / (0.12 * decay + 0.02))
    x = np.sin(TAU * freq * t + index * np.sin(TAU * freq * 3.5 * t))
    x += 0.35 * np.sin(TAU * freq * 2.003 * t) * np.exp(-t / 0.15)
    return x * np.exp(-6.9 * t / (decay * 2.2)) * np.minimum(1, t / 0.003) * np.minimum(1, (sec - t) / 0.05)


def relay(rng):
    """Контактор: щелчок пружины и сразу удар якоря."""
    out = silence(0.16, 1)
    put(out, burst(0.03, 1800, 9000, 0.006, rng), 0.0, 0.4)
    put(out, burst(0.05, 500, 5200, 0.012, rng), 0.011, 0.7)
    put(out, ringing([(168, 1.0, 0.07), (431, 0.6, 0.06), (1130, 0.35, 0.04), (2470, 0.2, 0.03)], 0.14, rng), 0.011)
    return out


def relays(seed):
    """Свет мигнул: контактор и короткое гудение лампы."""
    def make():
        rng = np.random.default_rng(seed)
        out = silence(0.4, 1)
        put(out, relay(rng), 0.0)
        t = timeline(0.12 + 0.05 * rng.random())
        s = np.sin(TAU * 100 * t)
        buzz = band((np.sign(s) * np.abs(s) ** 0.3)[:, None], 350, 4200)[:, 0] * np.exp(-t / 0.05)
        put(out, buzz, 0.02, 0.5)
        return hit(room(out, 0.8, 3200, 0.3, seed=seed), -20)
    return make


def sparks(seed):
    """Искрит повреждённый щит: россыпь разрядов, между ними дребезг на 100 Гц."""
    def make():
        rng = np.random.default_rng(seed)
        sec = rng.uniform(0.35, 0.6)
        out = silence(sec + 0.1, 1)
        at = 0.0
        while at < sec:
            size = rng.random() ** 2.5
            put(out, burst(0.02, 1500, 14000, 0.003 + 0.008 * size, rng, 0.0001), at, 0.25 + size)
            at += rng.exponential(0.011) * (1 + 3 * (rng.random() < 0.08))
        t = timeline(sec)
        arc = band(noise(sec, rng), 2200, 9000)[:, 0] * np.maximum(0, np.sin(TAU * 100 * t)) ** 6
        put(out, arc * np.interp(t, [0, 0.01, sec * 0.5, sec], [0, 1, 0.4, 0]), 0.0, 1.2)
        return hit(room(out, 1.1, 5200, 0.25, seed=seed), -19)
    return make


def creaks(seed, low):
    """Корпус остывает и стонет: металл трётся рывками, каждый рывок возбуждает лист обшивки."""
    def make():
        rng = np.random.default_rng(seed)
        sec = rng.uniform(1.6, 2.6)
        t = timeline(sec)
        knots = np.linspace(0, sec, 6)
        rate = np.exp(np.interp(t, knots, np.log(rng.uniform(16, 58, 6))))
        phase = np.cumsum(rate) / SR
        steps = np.flatnonzero(np.diff(np.floor(phase)) > 0)
        steps = np.clip(steps + rng.integers(-70, 70, len(steps)), 0, len(t) - 1)
        drive = np.zeros(len(t))
        drive[steps] = rng.uniform(0.5, 1.0, len(steps))
        drive *= np.sin(np.pi * t / sec) ** 0.7 * np.interp(t, knots, rng.uniform(0.35, 1.0, 6))
        plate = ringing([(low * r, a, d) for r, a, d in (
            (1.0, 1.0, 0.5), (1.71, 0.8, 0.42), (2.46, 0.6, 0.3), (3.62, 0.42, 0.22), (5.1, 0.25, 0.15), (7.3, 0.12, 0.1))], 0.5, rng)
        x = fftconvolve(drive, plate)
        x = np.pad(x, (0, int(0.7 * SR)))[:, None]
        knock = ringing([(low * 0.55, 1.0, 0.5), (low * 1.3, 0.5, 0.3), (low * 2.9, 0.2, 0.16)], 0.6, rng, 0.002)
        put(x, knock, rng.uniform(0.75, 1.0) * sec, np.abs(x).max() * 1.1)
        return hit(room(x, 2.8, 1700, 0.75, seed=seed, low=70), -20)
    return make


def grips(seed):
    """Ладонь берётся за поручень: шорох рукава, мягкий хлопок, труба тихо отзывается."""
    def make():
        rng = np.random.default_rng(seed)
        out = silence(0.7, 1)
        put(out, burst(0.22, 900, 5200, 0.2, rng, 0.06), 0.0, 0.10)
        at = 0.085 + 0.02 * rng.random()
        put(out, burst(0.07, 250, 2300, 0.03, rng, 0.002), at, 0.42)
        k = rng.uniform(0.92, 1.08)
        put(out, ringing([(128 * k, 1.0, 0.09), (236 * k, 0.6, 0.12), (642 * k, 0.12, 0.3),
                          (1487 * k, 0.06, 0.26), (2610 * k, 0.03, 0.2)], 0.4, rng, 0.002), at, 0.9)
        put(out, burst(0.3, 1200, 6000, 0.26, rng, 0.08), at + 0.07, 0.07)
        return hit(mono(room(out, 0.5, 3000, 0.25, seed=seed)), -21)
    return make


def drift():
    """Марина плывёт: воздух у наушников и шорох комбинезона. Громкость ведёт скорость."""
    rng = np.random.default_rng(51)
    sec = 8.0
    air = hiss(sec, hill(140, 900, 1.6, -2), rng) * (1 + 0.35 * wave(sec, 3) + 0.2 * wave(sec, 7, 2))[:, None]
    cloth = silence(sec)
    for _ in range(46):
        d = rng.uniform(0.09, 0.32)
        x = burst(d, rng.uniform(900, 1800), rng.uniform(3500, 7000), d * 1.6, rng, d * 0.45) * np.minimum(1, (d - timeline(d)) / 0.02)
        put(cloth, x, rng.uniform(0, sec), rng.uniform(0.15, 1.0) ** 2, rng.uniform(-0.5, 0.5), ring=True)
    return bed(air + 0.55 * cloth)


def window_grains(sec, rng, density, curve):
    """Станция рассыпается в символы: крупинки общего для всех глав звука ASCII."""
    source = load("long_ascii", 0.5, 15.0, ASCII)
    out = silence(sec)
    at = 0.0
    while at < sec - 0.12:
        d = rng.uniform(0.018, 0.085)
        i = int(rng.uniform(0, seconds(source) - 0.4) * SR)
        g = source[i: i + int(d * SR * 2)][::rng.choice([1, 1, 2, 3])][: int(d * SR)]
        loud = np.interp(at / sec, *curve)
        put(out, fade(g, 0.002, d / 5), at, loud * rng.uniform(0.4, 1.0))
        at += rng.exponential(1 / (density * (0.25 + loud)))
    return out


def sweep(sec, curve, width, rng):
    """Шум, полоса которого ходит по curve (доля времени, Гц)."""
    out = silence(sec)
    n, hop = 2048, 512
    win = np.hanning(n)
    f = np.fft.rfftfreq(n, 1 / SR) + 1
    for c in range(2):
        x = rng.standard_normal(len(out) + 2 * n)
        y = np.zeros(len(x) + n)
        for i in range(0, len(x) - n, hop):
            mid = np.exp(np.interp(i / SR / sec, curve[0], np.log(curve[1])))
            y[i: i + n] += np.fft.irfft(np.fft.rfft(x[i: i + n] * win) * np.exp(-(np.log2(f / mid) / width) ** 2), n) * win
        out[:, c] = y[n // 2: n // 2 + len(out)]
    return out / np.sqrt((out ** 2).mean())


def window_open():
    """Окно прибора выезжает 1,6 с: помехи нарастают к середине, в конце рамка мягко встаёт на место."""
    rng = np.random.default_rng(61)
    out = silence(1.9)
    put(out, window_grains(1.6, rng, 70, ([0, 0.5, 1], [0.1, 1.0, 0.05])), 0.0, 1.5)
    air = sweep(1.6, ([0, 0.55, 1], [260, 2600, 700]), 0.9, rng) * (np.sin(np.pi * timeline(1.6) / 1.6) ** 1.5)[:, None]
    put(out, air, 0.0, 0.11)
    put(out, ringing([(74, 1.0, 0.3), (149, 0.5, 0.2), (388, 0.15, 0.1)], 0.35, rng, 0.004), 1.42, 0.34)
    return hit(room(out, 0.8, 4200, 0.25, seed=61), -20)


def window_close():
    rng = np.random.default_rng(62)
    out = silence(1.8)
    put(out, ringing([(92, 1.0, 0.18), (205, 0.5, 0.12)], 0.25, rng, 0.004), 0.0, 0.26)
    put(out, window_grains(1.6, rng, 60, ([0, 0.45, 1], [0.15, 0.9, 0.02])), 0.0, 1.4)
    air = sweep(1.6, ([0, 0.4, 1], [900, 2300, 220]), 0.9, rng) * (np.sin(np.pi * timeline(1.6) / 1.6) ** 1.5)[:, None]
    put(out, air, 0.0, 0.11)
    return hit(room(out, 0.8, 3600, 0.25, seed=62), -21)


def notice():
    """Сообщение станции: две чистые ноты."""
    out = silence(1.6)
    put(out, bell(659.26, 1.3, 0.7, 0.7), 0.0, 0.5, -0.25)
    put(out, bell(987.77, 1.4, 0.9, 0.7), 0.13, 0.45, 0.25)
    return hit(room(out, 1.4, 5200, 0.35, seed=7), -21)


def denied():
    """Терминал закрыт: два коротких глухих гудка."""
    out = silence(0.45, 1)
    t = timeline(0.11)
    for k, f in enumerate((233, 196)):
        x = np.tanh(2.2 * np.sin(TAU * f * t)) + 0.3 * np.sin(TAU * f * 2.01 * t)
        put(out, x * np.minimum(1, t / 0.006) * np.minimum(1, (0.11 - t) / 0.02), 0.15 * k, 0.5)
    return hit(room(band(out, 120, 1900), 0.5, 2600, 0.25, seed=8), -21)


def radio_band(x):
    """Полоса радиостанции и лёгкая перегрузка."""
    y = band(x if x.ndim == 2 else x[:, None], 320, 2900, 8)
    return np.tanh(2.2 * y / (np.abs(y).max() + 1e-9))


def earth_in():
    """Земля вышла на связь: шумодав открылся, короткий тон."""
    rng = np.random.default_rng(71)
    out = silence(0.42, 1)
    put(out, radio_band(burst(0.4, 500, 2900, 0.42, rng, 0.004)), 0.0, 0.4)
    t = timeline(0.13)
    put(out, np.sin(TAU * 1480 * t) * np.minimum(1, t / 0.004) * np.minimum(1, (0.13 - t) / 0.01), 0.05, 0.3)
    return hit(out, -22)


def earth_cut():
    """Связь оборвалась на полуслове: всплеск помех, свист уходит вниз, тишина."""
    rng = np.random.default_rng(72)
    sec = 1.15
    t = timeline(sec)
    x = hiss(sec, hill(350, 3000, 3), rng, 1)[:, 0] * np.interp(t, [0, 0.04, 0.3, 0.7, 0.72, 0.8, sec], [0, 1, 0.6, 0.9, 0.05, 0.25, 0])
    gaps = (rng.random(int(sec * 40) + 1) > 0.24)[(t * 40).astype(int)].astype(float)
    x *= 0.18 + 0.32 * np.convolve(gaps, np.ones(90) / 90, "same")
    x += np.sin(glide([1900, 2100, 620, 140, 140], [0, 0.2, 0.6, 0.72, sec], sec)) * np.interp(t, [0, 0.1, 0.6, 0.73, sec], [0, 0.5, 0.35, 0, 0])
    return hit(radio_band(x), -20)


# --------------------------------------------------------------- приборы
def bubble(freq, rng):
    """Пузырь: короткий звон, который чуть повышается, пока пузырь всплывает."""
    t = timeline(0.18)
    f = freq * (1 + rng.uniform(1.0, 5.0) * t)
    return np.sin(TAU * np.cumsum(f) / SR) * np.exp(-(14 + 0.045 * freq) * t) * np.minimum(1, t / 0.0015) * np.minimum(1, (0.18 - t) / 0.02)


def bioreactor():
    """Воздух бежит через питательный раствор, тихо работает насос."""
    rng = np.random.default_rng(81)
    sec = 12.0
    out = silence(sec)
    for _ in range(230):
        f = np.exp(rng.uniform(np.log(260), np.log(1500)))
        at = rng.uniform(0, sec)
        for k in range(rng.integers(1, 5)):    # пузыри идут цепочками
            put(out, bubble(f * rng.uniform(0.9, 1.12), rng), (at + k * rng.uniform(0.04, 0.09)) % sec,
                rng.uniform(0.1, 1.0) ** 2 * (500 / f) ** 0.4, rng.uniform(-0.6, 0.6), ring=True)
    out = band(np.tile(out, (3, 1)), 180, 3200)[len(out): 2 * len(out)]
    pump = tone(sec, 50, rng) + 0.6 * tone(sec, 100, rng) + 0.2 * tone(sec, 150, rng)
    out += 0.05 * (pump * (0.75 + 0.25 * wave(sec, 14)))[:, None] + 0.018 * hiss(sec, hill(300, 1500), rng)
    return bed(mono(room(out, 0.6, 2600, 0.3, seed=81, ring=True)))


def freezer():
    """Компрессор холодильника."""
    rng = np.random.default_rng(82)
    sec = 8.0
    x = np.zeros(int(sec * SR))
    for k, a in enumerate((1.0, 0.7, 0.32, 0.4, 0.12, 0.18, 0.05, 0.09), 1):
        x += a * tone(sec, 49.5 * k, rng, 0.25, int(rng.integers(1, 4))) * (1 + 0.25 * wave(sec, int(rng.integers(2, 9)), rng.uniform(0, TAU)))
    return bed(x[:, None] + 0.5 * hiss(sec, hill(120, 520, 1.5), rng, 1) + 0.1 * hiss(sec, hill(1500, 4200), rng, 1))


def fan():
    """Вентилятор: воздух рубят лопасти, слышны биения двух крыльчаток."""
    rng = np.random.default_rng(83)
    sec = 8.0
    chop = sum(np.maximum(0, np.sin(TAU * rate * timeline(sec))) ** 2 for rate in (21.0, 21.5))
    x = hiss(sec, hill(130, 1500, 1.3, -1.5), rng, 1)[:, 0] * (0.55 + 0.45 * chop)
    for k, a in enumerate((0.5, 0.34, 0.16, 0.08), 1):
        x += a * (tone(sec, 84 * k, rng, 0.3, 2) + 0.7 * tone(sec, 86 * k, rng, 0.3, 3))
    return bed(x[:, None])


def power_core():
    """Силовая установка: трансформаторный гул, обертоны дышат вразнобой."""
    rng = np.random.default_rng(84)
    sec = 10.0
    x = np.zeros(int(sec * SR))
    for f, a in ((50, 0.5), (100, 1.0), (200, 0.55), (300, 0.42), (400, 0.2), (500, 0.16), (600, 0.2), (800, 0.07), (1100, 0.045), (1500, 0.02)):
        x += a * tone(sec, f, rng, 0.1) * (1 + 0.3 * wave(sec, int(rng.integers(1, 12)), rng.uniform(0, TAU)))
    return bed(np.tanh(0.5 * x)[:, None] + 0.05 * hiss(sec, hill(700, 4000), rng, 1) * np.abs(tone(sec, 50, rng))[:, None])


def centrifuge():
    """Центрифуга держит обороты: ровный вой ротора и гул подшипников."""
    rng = np.random.default_rng(85)
    sec = 9.0
    x = np.zeros(int(sec * SR))
    for k, a in ((1, 1.0), (2, 0.5), (3, 0.26), (4, 0.12), (6, 0.16), (9, 0.04)):
        x += a * tone(sec, 187 * k, rng, 0.9 * k, 2)
    x *= 1 + 0.12 * wave(sec, 27)
    return bed(x[:, None] + 0.45 * hiss(sec, hill(380, 1700), rng, 1))


# =========================================================== головоломки
def knobs(seed):
    """Фиксатор ручки: сухой щелчок."""
    def make():
        rng = np.random.default_rng(seed)
        k = rng.uniform(0.93, 1.07)
        out = silence(0.09, 1)
        put(out, burst(0.012, 2200, 11000, 0.003, rng, 0.0002), 0.0, 0.5)
        put(out, ringing([(1850 * k, 0.5, 0.018), (3400 * k, 0.4, 0.012), (720 * k, 0.5, 0.022), (5600 * k, 0.15, 0.007)], 0.06, rng, 0.0002), 0.0, 0.8)
        return hit(out, -24, -3)
    return make


def button():
    """Клавиша прибора: нажали, отпустили."""
    rng = np.random.default_rng(94)
    out = silence(0.2, 1)
    for at, g, k in ((0.0, 1.0, 1.0), (0.068, 0.45, 1.22)):
        put(out, burst(0.02, 1200, 8000, 0.005, rng, 0.0003), at, 0.45 * g)
        put(out, ringing([(310 * k, 1.0, 0.035), (940 * k, 0.5, 0.025), (2300 * k, 0.3, 0.015)], 0.08, rng, 0.0004), at, 0.8 * g)
    return hit(mono(room(out, 0.25, 3800, 0.15, seed=94)), -21, -3)


def solved():
    """Прибор справился: три ноты вверх."""
    out = silence(2.3)
    for k, (f, g) in enumerate(((587.33, 0.45), (880.0, 0.42), (1174.66, 0.4))):
        put(out, bell(f, 1.9, 1.0, 0.6), 0.11 * k, g, (k - 1) * 0.35)
    t = timeline(2.0)
    put(out, (np.sin(TAU * 146.83 * t) + 0.5 * np.sin(TAU * 220 * t)) * np.minimum(1, t / 0.08) * np.exp(-t / 0.5), 0.05, 0.22)
    return hit(room(out, 1.9, 4800, 0.4, seed=9), -19)


def failed():
    """Попытка кончилась: мягкий спуск, без насмешки."""
    out = silence(1.7)
    t = timeline(1.2)
    for k, f in enumerate((233.08, 196.0, 155.56)):
        x = np.sin(TAU * f * t) + 0.4 * np.sin(TAU * 2 * f * t) * np.exp(-t / 0.1) + 0.5 * np.sin(TAU * f / 2 * t)
        put(out, x * np.minimum(1, t / 0.01) * np.exp(-t / 0.22), 0.2 * k, 0.4, (1 - k) * 0.2)
    return hit(room(out, 1.5, 2200, 0.4, seed=10), -20)


# ---------------------------------------------------------- приёмник
def radio_noise():
    """Эфир на коротких волнах: шипение то ближе, то дальше, треск разрядов, далёкий свист."""
    rng = np.random.default_rng(101)
    sec = 12.0
    x = hiss(sec, hill(380, 2800, 3, -1.5), rng)
    x *= (0.8 + 0.25 * wave(sec, 2) + 0.2 * wave(sec, 5, 1) + 0.12 * wave(sec, 13, 2))[:, None]
    for _ in range(34):
        put(x, radio_band(burst(0.05, 300, 4000, rng.uniform(0.004, 0.03), rng, 0.0003)), rng.uniform(0, sec),
            rng.uniform(0.6, 2.6), rng.uniform(-0.7, 0.7), ring=True)
    whistle = np.sin(TAU * (round(1130 * sec) / sec) * timeline(sec) + 260 * wave(sec, 1) + 60 * wave(sec, 3))
    return bed(x + (0.10 * whistle * (0.5 + 0.5 * wave(sec, 2, 3)) ** 2)[:, None])


def radio_carrier():
    """Несущая: ровный тёплый тон, который чуть плавает."""
    rng = np.random.default_rng(102)
    sec = 8.0
    out = silence(sec)
    for side in range(2):
        for k, a in ((1, 1.0), (2, 0.35), (3, 0.16), (5, 0.04)):
            out[:, side] += a * (tone(sec, 220 * k, rng, 0.5 * k, 1) + 0.6 * tone(sec, 220.75 * k, rng, 0.4 * k, 2))
    return bed(out * (1 + 0.12 * wave(sec, 6))[:, None], -25)


# Звук речи → три резонанса рта, Гц. У звонких согласных четвёртое число — громкость.
VOWELS = {"а": (720, 1180, 2500), "о": (500, 850, 2450), "и": (280, 2250, 2950), "у": (310, 640, 2350),
          "э": (530, 1800, 2500), "ы": (330, 1480, 2350)}
VOICED = {"м": (250, 1050, 2200, 0.35), "н": (260, 1500, 2500, 0.35), "л": (340, 950, 2550, 0.5), "р": (430, 1300, 2000, 0.6),
          "в": (290, 900, 2200, 0.3), "й": (270, 2200, 2900, 0.5), "з": (280, 1650, 2500, 0.3)}
# Глухие: середина шума, Гц, и громкость.
BREATHY = {"с": (4600, 0.5), "ш": (2700, 0.55), "х": (1400, 0.3), "т": (3600, 0.5), "п": (800, 0.4), "к": (2000, 0.5)}


def speech(text, pitch, rng, rate=12000):
    """Голос оператора: голосовые складки, три резонанса рта, шипящие. * — ударение, точка — пауза."""
    sounds = []
    for ch in text:
        if ch == "*":
            sounds[-1][1] *= 1.5
            sounds[-1][2] = 1.0
        elif ch in " .":
            sounds.append([" ", 0.07 if ch == " " else 0.42, 0.0])
        else:
            sounds.append([ch, 0.095 if ch in VOWELS else 0.06, 0.0])
    total = sum(s[1] for s in sounds)
    n = int(total * rate)
    mouth, voice, stress, air = np.zeros((n, 3)), np.zeros(n), np.zeros(n), np.zeros(n)
    shape = (500.0, 1500.0, 2500.0)
    at = 0
    for ch, sec, accent in sounds:
        k = min(int(sec * rate), n - at)
        part = slice(at, at + k)
        if ch in VOWELS:
            shape = VOWELS[ch]
            voice[part] = 1.0 + 0.3 * accent
        elif ch in VOICED:
            shape = VOICED[ch][:3]
            voice[part] = VOICED[ch][3]
            if ch == "р":
                voice[part] *= 0.5 + 0.5 * np.sign(np.sin(TAU * 26 * np.arange(k) / rate))
        elif ch in BREATHY:
            mid, loud = BREATHY[ch]
            x = hiss(k / rate + 1e-6, lambda f: np.exp(-(np.log2(f / mid) / 0.5) ** 2), rng, 1, rate)[:k, 0]
            air[part] = 0.3 * loud * x * np.sin(np.pi * np.arange(k) / k) ** 0.5
        mouth[part] = shape
        stress[part] = accent
        at += k

    def smooth(v, ms):
        w = np.hanning(int(ms / 1000 * rate) | 1)
        return np.convolve(np.pad(v, (len(w), len(w)), "edge"), w / w.sum(), "same")[len(w): -len(w)]

    voice = smooth(voice, 22)
    t = np.arange(n) / rate
    f0 = pitch * (1.07 - 0.16 * t / total + 0.2 * smooth(stress, 130) + 0.012 * np.sin(TAU * 5.1 * t))
    f0 *= 1 + 0.1 * smooth(rng.standard_normal(n), 25)
    phase = np.cumsum(f0) / rate % 1.0
    folds = np.where(phase < 0.6, 0.5 - 0.5 * np.cos(np.pi * phase / 0.45), 0.0)
    source = (np.diff(folds, prepend=0.0) * 14 + 0.03 * rng.standard_normal(n)) * voice
    out = np.zeros(n)
    for c, (width, gain) in enumerate(((80, 1.0), (110, 0.75), (170, 0.45))):
        angle = TAU * smooth(mouth[:, c], 45) / rate
        r = np.exp(-np.pi * width / rate)
        a1 = 2 * r * np.cos(angle)
        b0 = (1 - r) * np.sqrt(1 - 2 * r * np.cos(2 * angle) + r * r)
        y = np.zeros(n + 2)
        for i in range(n):
            y[i + 2] = b0[i] * source[i] + a1[i] * y[i + 1] - r * r * y[i]
        out += gain * y[2:]
    return resample_poly(out / np.abs(out).max() + air, 147, 40)    # 12 000 → 44 100


def radio_voice():
    """Голос Земли в наушниках: собран из гласных и согласных, слова угадываются."""
    rng = np.random.default_rng(103)
    sec = 12.0
    out = silence(sec, 1)
    at = 0.25
    for text, pitch in (("мари*на.зимлйа*", 118), ("мари*на вас слы*шу хорашо*", 114), ("прийо*м", 124), ("паса*тка па пла*ну", 112),
                        ("мари*на.йэ*та зимлйа*", 119)):
        x = speech(text, pitch, rng)
        put(out, x, at)
        at += seconds(x) + 0.6
    assert at < sec, at
    out = radio_band(out)
    talk = (np.convolve(np.abs(out[:, 0]), np.ones(6000) / 6000, "same") > 0.01).astype(float)
    talk = np.convolve(talk, np.ones(3000) / 3000, "same")
    out += 0.05 * hiss(sec, hill(350, 2900, 3), rng, 1) * (0.35 + talk)[:, None]
    return bed(room(out, 0.12, 3000, 0.12, ring=True, seed=12, low=300), -23)


def radio_data():
    """Телеметрия: пачки двухтонального кода, в конце каждой — контрольный писк."""
    rng = np.random.default_rng(104)
    sec = 8.0
    out = silence(sec)
    for k in range(4):
        bits = rng.integers(0, 2, 68 if k % 2 == 0 else 46)
        f = np.repeat(np.where(bits, 1270.0, 1070.0), int(SR / 50))
        f = np.convolve(np.pad(f, 60, "edge"), np.ones(61) / 61, "same")[60:-60]
        x = fade(np.sin(TAU * np.cumsum(f) / SR)[:, None], 0.006, 0.006)
        put(out, x, k * 2.0, 0.5, -0.2, ring=True)
        t = timeline(0.07)
        put(out, np.sin(TAU * 2040 * t) * np.sin(np.pi * t / 0.07), k * 2.0 + seconds(x) + 0.08, 0.35, 0.3, ring=True)
    return bed(room(out, 0.35, 4000, 0.2, ring=True, seed=13), -25)


def channel_lock():
    """Канал пойман: фиксатор встал, тон ответил."""
    rng = np.random.default_rng(105)
    out = silence(1.0)
    put(out, relay(rng), 0.0, 0.3)
    put(out, bell(880, 0.9, 0.55, 0.5), 0.03, 0.4)
    return hit(room(out, 0.9, 5000, 0.3, seed=14), -21)


# ------------------------------------------------------------- электрощит
def switches(seed):
    """Тяжёлый тумблер: пружина сорвалась, рычаг ударил в упор, щит отозвался."""
    def make():
        rng = np.random.default_rng(seed)
        k = rng.uniform(0.94, 1.06)
        out = silence(0.45, 1)
        put(out, burst(0.02, 1600, 10000, 0.006, rng, 0.0003), 0.0, 0.35)
        put(out, ringing([(2150 * k, 0.4, 0.03), (3480 * k, 0.3, 0.02)], 0.05, rng, 0.0003), 0.0, 0.4)
        at = 0.036 + 0.01 * rng.random()
        put(out, burst(0.05, 350, 5000, 0.018, rng, 0.0004), at, 0.75)
        put(out, ringing([(112 * k, 1.3, 0.12), (287 * k, 0.8, 0.14), (515 * k, 0.5, 0.18), (968 * k, 0.28, 0.13),
                          (1730 * k, 0.16, 0.1), (2890 * k, 0.07, 0.07)], 0.35, rng, 0.0005), at, 0.8)
        put(out, burst(0.02, 900, 6000, 0.008, rng), at + 0.05, 0.12)
        return hit(mono(room(out, 0.5, 2800, 0.25, seed=seed)), -17)
    return make


def breaker_trip():
    """Автомат выбило: удар, дуга, гул садится."""
    rng = np.random.default_rng(114)
    out = silence(1.8)
    put(out, burst(0.12, 120, 7000, 0.06, rng, 0.0003), 0.0, 0.9)
    put(out, ringing([(58, 1.5, 0.35), (121, 1.0, 0.3), (263, 0.5, 0.24), (590, 0.25, 0.2), (1340, 0.12, 0.12)], 0.6, rng), 0.0)
    t = timeline(0.34)
    put(out, band(noise(0.34, rng), 900, 9000)[:, 0] * np.abs(np.sin(TAU * 50 * t)) ** 5 * np.exp(-t / 0.12) * np.minimum(1, (0.34 - t) / 0.1), 0.02, 1.0, 0.2)
    t = timeline(1.6)
    p = glide([100, 96, 52, 24], [0, 0.2, 0.9, 1.6], 1.6)
    hum = np.tanh(1.5 * (np.sin(p) + 0.6 * np.sin(2 * p) + 0.4 * np.sin(3 * p) + 0.2 * np.sin(6 * p)))
    put(out, hum * np.exp(-t / 0.55) * np.minimum(1, (1.6 - t) / 0.4), 0.05, 0.28)
    return hit(room(out, 1.2, 2600, 0.3, seed=15), -15)


def reset_crank():
    """Ручка «Сброс»: храповик и взвод."""
    rng = np.random.default_rng(115)
    out = silence(0.7, 1)
    for k in range(5):
        at = 0.045 * k + 0.004 * rng.random()
        put(out, burst(0.015, 1500, 8000, 0.005, rng, 0.0003), at, 0.22 + 0.05 * k)
        put(out, ringing([(760, 0.4, 0.03), (1620, 0.3, 0.02)], 0.04, rng), at, 0.4)
    put(out, switches(116)(), 0.27, 1.6)
    return hit(mono(room(out, 0.5, 2800, 0.2, seed=16)), -17)


def fans_start():
    """Питание есть: вентиляторы раскручиваются и держат обороты, пока окно не закроется."""
    rng = np.random.default_rng(117)
    sec = 7.5
    t = timeline(sec)
    spin = 1 - np.exp(-t / 1.1)
    out = silence(sec)
    for c, rate in enumerate((21.0, 21.6)):
        phase = TAU * np.cumsum(rate * spin + 0.5) / SR
        x = hiss(sec, hill(140, 1700, 1.3, -1), rng, 1)[:, 0] * (0.5 + 0.5 * np.maximum(0, np.sin(phase)) ** 2) * spin ** 2
        for k, a in enumerate((0.5, 0.3, 0.16, 0.1), 1):
            x += a * np.sin(4 * k * phase) * spin
        out[:, c] = x
    out = 0.8 * out + 0.2 * out[:, ::-1]
    whine = np.sin(glide([90, 620, 980, 1010], [0, 1.0, 2.6, sec], sec))
    out += (0.06 * whine * np.minimum(1, t / 0.3) * np.interp(t, [0, 2.5, 5], [1, 0.8, 0.25]))[:, None]
    put(out, relay(rng), 0.0, 1.4)
    return hit(fade(room(out, 0.8, 3000, 0.2, seed=17)[: len(out)], 0.0, 1.6), -20)


# ------------------------------------------------------------- сепаратор
def flow():
    """Раствор бежит по трубкам под давлением насоса."""
    rng = np.random.default_rng(121)
    sec = 9.0
    water = hiss(sec, hill(260, 1300, 2, -2), rng) * (0.8 + 0.2 * wave(sec, 11) + 0.14 * wave(sec, 29, 1))[:, None]
    drops = silence(sec)
    for _ in range(150):
        f = np.exp(rng.uniform(np.log(420), np.log(2100)))
        put(drops, bubble(f, rng), rng.uniform(0, sec), rng.uniform(0.2, 1) ** 2 * (600 / f) ** 0.5, rng.uniform(-0.8, 0.8), ring=True)
    motor = tone(sec, 94, rng, 0.2) + 0.45 * tone(sec, 188, rng, 0.3) + 0.2 * tone(sec, 376, rng, 0.4)
    return bed(water + 0.7 * drops + 0.3 * (motor * (0.8 + 0.2 * wave(sec, 18)))[:, None])


def valves(seed):
    """Колено повернулось: сервопривод, щелчок упора, сброс давления."""
    def make():
        rng = np.random.default_rng(seed)
        out = silence(0.42, 1)
        sec = 0.075
        phase = glide([210, 520, 430], [0, 0.05, sec], sec)
        servo = (np.sign(np.sin(phase)) + np.sin(2 * phase)) * 0.5 * np.sin(np.pi * timeline(sec) / sec) ** 0.5
        put(out, band(servo[:, None], 250, 3600), 0.0, 0.2)
        put(out, burst(0.03, 700, 7000, 0.01, rng, 0.0004), 0.07, 0.5)
        put(out, ringing([(205, 1.0, 0.06), (660, 0.5, 0.06), (1520, 0.25, 0.04)], 0.14, rng), 0.07, 0.6)
        put(out, burst(0.26, 2600, 9500, 0.24, rng, 0.006), 0.085, 0.16)
        return hit(mono(room(out, 0.35, 3600, 0.2, seed=seed)), -20)
    return make


def sample_ok():
    """Проба в своей камере: капля и ясный тон."""
    rng = np.random.default_rng(124)
    out = silence(0.9)
    put(out, bubble(620, rng), 0.0, 0.5)
    put(out, bell(1046.5, 0.8, 0.5, 0.6), 0.03, 0.4)
    return hit(room(out, 0.8, 5000, 0.28, seed=18), -21)


def sample_error():
    """Не туда: две близкие низкие ноты спорят друг с другом."""
    sec = 0.5
    t = timeline(sec)
    x = np.tanh(1.8 * (np.sin(TAU * 116.5 * t) + np.sin(TAU * 123.5 * t) + 0.5 * np.sin(TAU * 233 * t)))
    x *= np.minimum(1, t / 0.004) * np.interp(t, [0, 0.16, 0.18, 0.21, 0.23, 0.4, sec], [1, 0.9, 0.05, 0.05, 0.95, 0.6, 0])
    return hit(room(band(x[:, None], 70, 2400), 0.6, 2400, 0.25, seed=19), -18)


def shatter():
    """Примесь разбита: хруст и стеклянная крошка."""
    rng = np.random.default_rng(126)
    out = silence(1.0)
    put(out, burst(0.06, 500, 9000, 0.025, rng, 0.0003), 0.0, 0.8)
    put(out, ringing([(190, 1.0, 0.08), (420, 0.5, 0.06)], 0.15, rng), 0.0, 0.6)
    at = 0.004
    while at < 0.5:
        f = rng.uniform(2200, 8800)
        g = ringing([(f, 1.0, rng.uniform(0.03, 0.16)), (f * 1.47, 0.5, 0.05), (f * 2.1, 0.25, 0.03)], 0.16, rng, 0.0002)
        put(out, g, at, rng.uniform(0.1, 0.5) * np.exp(-at / 0.16), rng.uniform(-0.8, 0.8))
        at += rng.exponential(0.011 + 0.05 * at)
    return hit(room(out, 0.7, 7000, 0.22, seed=20), -18)


def countdown():
    """Последние десять секунд: сухой стук метронома."""
    rng = np.random.default_rng(127)
    out = silence(0.2, 1)
    put(out, ringing([(1180, 1.0, 0.05), (2360, 0.35, 0.03), (590, 0.4, 0.06)], 0.12, rng, 0.0005), 0.0, 0.8)
    put(out, burst(0.01, 2000, 8000, 0.004, rng, 0.0003), 0.0, 0.2)
    return hit(mono(room(out, 0.3, 4000, 0.2, seed=21)), -23)


def new_wave():
    """Следующая серия проб: насос набирает давление."""
    rng = np.random.default_rng(128)
    out = silence(1.3)
    rise = np.interp(timeline(0.9), [0, 0.7, 0.9], [0, 1, 0])[:, None] ** 2
    put(out, sweep(0.9, ([0, 0.7, 1], [300, 1900, 2400]), 0.7, rng) * rise, 0.0, 0.14)
    put(out, bell(523.25, 0.5, 0.35, 0.6), 0.72, 0.3, -0.3)
    put(out, bell(783.99, 0.48, 0.4, 0.6), 0.82, 0.3, 0.3)
    return hit(room(out, 0.9, 4500, 0.3, seed=22), -21)


# --------------------------------------------------------------- биология
def droplets(seed):
    """Капля из пипетки в чашку."""
    def make():
        rng = np.random.default_rng(seed)
        out = silence(0.5, 1)
        f = rng.uniform(700, 980)
        put(out, burst(0.02, 1500, 8000, 0.006, rng, 0.0004), 0.0, 0.16)
        for at, k, g in ((0.012, 1.0, 0.8), (0.06, 1.7, 0.28), (0.105, 1.25, 0.16)):
            put(out, bubble(f * k, rng), at, g)
        return hit(mono(room(out, 0.5, 5200, 0.22, seed=seed)), -20)
    return make


def freeze():
    """Ампула с холодом: струя, лёд схватывается и тихо звенит."""
    rng = np.random.default_rng(134)
    out = silence(1.5)
    sec = 0.75
    jet = sweep(sec, ([0, 0.2, 1], [5200, 4200, 7600]), 0.8, rng) * np.interp(timeline(sec), [0, 0.03, 0.3, sec], [0, 1, 0.45, 0])[:, None]
    put(out, jet, 0.0, 0.16)
    at = 0.07
    while at < 1.0:
        size = rng.random() ** 2
        put(out, burst(0.03, 1800, 12000, 0.003 + 0.01 * size, rng, 0.0002), at, 0.12 + 0.5 * size * np.exp(-at / 0.5), rng.uniform(-0.8, 0.8))
        at += rng.exponential(0.02 + 0.05 * at)
    for f in (2093, 2794, 3520, 4186):
        put(out, ringing([(f * rng.uniform(0.99, 1.01), 1.0, 0.9), (f * 2.76, 0.2, 0.3)], 1.1, rng, 0.04), rng.uniform(0.1, 0.35), 0.035, rng.uniform(-0.6, 0.6))
    return hit(room(out, 1.1, 8000, 0.3, seed=23), -19)


def molds(seed):
    """Плесень разрослась: влажный шорох и тихое потрескивание."""
    def make():
        rng = np.random.default_rng(seed)
        sec = 0.95
        out = silence(sec + 0.1)
        t = timeline(sec)
        swell = np.sin(np.pi * t / sec) ** 1.4 * (0.6 + 0.4 * np.sin(TAU * 13 * t + 2 * np.sin(TAU * 3 * t)))
        put(out, sweep(sec, ([0, 0.5, 1], [420, 260, 620]), 0.8, rng) * swell[:, None], 0.0, 0.2)
        at = 0.04
        while at < sec - 0.1:
            g = np.sin(np.pi * at / sec) * rng.random()
            wet = rng.random() < 0.5
            x = bubble(rng.uniform(240, 620), rng) if wet else burst(0.012, 900, 6000, 0.005, rng, 0.0003)
            put(out, x, at, (0.4 if wet else 0.35) * g, rng.uniform(-0.6, 0.6))
            at += rng.exponential(0.018)
        return hit(room(out, 0.4, 3000, 0.2, seed=seed), -21)
    return make


# ---------------------------------------------------------- сеанс с Землёй
BAR = 4.0           # четыре аккорда по четыре секунды, все дорожки одной длины
CHORDS = ((146.83, 220.00, 293.66, 349.23, 523.25), (110.00, 220.00, 261.63, 329.63, 493.88),
          (116.54, 174.61, 293.66, 349.23, 440.00), (98.00, 196.00, 293.66, 392.00, 440.00))
SONG = BAR * len(CHORDS)


def contact_air():
    """Воздух рубки и несущая: сеанс начинается почти в тишине."""
    rng = np.random.default_rng(141)
    x = hiss(SONG, hill(120, 750, 1.5, -2), rng) * (0.85 + 0.15 * wave(SONG, 3))[:, None]
    return bed(x + 0.10 * hiss(SONG, hill(2500, 6500), rng) * (0.5 + 0.5 * wave(SONG, 2, 1))[:, None], -31)


def contact_pad():
    """Тёплые аккорды: каждая нота — несколько чуть расстроенных голосов, верх приоткрывается к середине."""
    rng = np.random.default_rng(142)
    out = silence(SONG)
    sec = BAR + 2.4
    t = timeline(sec)
    shape = np.minimum(1, t / 1.3) ** 1.5 * np.minimum(1, np.maximum(0, sec - t) / 2.6) ** 1.3
    for b, chord in enumerate(CHORDS):
        for n, f in enumerate(chord):
            for side in (-1, 1):
                x = np.zeros(len(t))
                for _ in range(3):
                    tune = f * 2 ** (rng.normal(0, 4.5) / 1200)
                    turn = TAU * tune * t + rng.uniform(0, TAU) + 0.07 * np.sin(TAU * rng.uniform(0.1, 0.35) * t + rng.uniform(0, TAU))
                    for k in range(1, 9):
                        if tune * k < 3800:
                            x += np.sin(k * turn) * np.exp(-(k - 1) * (0.75 - 0.3 * shape)) / k ** 0.4
                put(out, x * shape, b * BAR, (0.5, 0.42, 0.34, 0.3, 0.16)[n] * 0.2, side * 0.75, ring=True)
    return bed(room(out, 3.6, 3200, 0.75, ring=True, seed=24, low=140), -25)


def contact_pulse():
    """Мягкий пульс восьмыми и сердцебиение внизу: до «Конец связи» остаётся всё меньше."""
    out = silence(SONG)
    step = BAR / 8
    t = timeline(1.6)
    for b, chord in enumerate(CHORDS):
        for k, n in enumerate((1, 2, 3, 2, 4, 3, 2, 3)):
            f = chord[n]
            x = np.sin(TAU * f * t) + 0.3 * np.sin(TAU * 2 * f * t) * np.exp(-t / 0.12) + 0.12 * np.sin(TAU * 4 * f * t) * np.exp(-t / 0.05)
            put(out, x * np.minimum(1, t / 0.012) * np.exp(-t / 0.26), b * BAR + k * step, 0.3 if k % 4 == 0 else 0.21, 0.5 * (-1) ** k, ring=True)
        for at, g in ((0.0, 0.75), (0.28, 0.45), (2.0, 0.75), (2.28, 0.45)):
            s = timeline(0.9)
            put(out, np.sin(glide([88, 52, 44], [0, 0.08, 0.9], 0.9)) * np.minimum(1, s / 0.005) * np.exp(-s / 0.1), b * BAR + at, g, ring=True)
    return bed(room(out, 2.2, 3000, 0.4, ring=True, seed=25), -26)


def contact_melody():
    """Колокольчики: песня о доме, которую слышно сквозь помехи."""
    out = silence(SONG)
    tune = ((0, 587.33, 2), (2, 698.46, 1), (3, 880.0, 3), (6, 783.99, 1), (7, 698.46, 1),
            (8, 659.26, 3), (11, 523.25, 1), (12, 587.33, 3), (15, 659.26, 1),
            (16, 698.46, 2), (18, 880.0, 1), (19, 1046.5, 3), (22, 880.0, 2),
            (24, 783.99, 3), (27, 587.33, 1), (28, 440.0, 4))
    step = BAR / 8
    for k, (at, f, length) in enumerate(tune):
        put(out, bell(f, 3.2, 0.7 + 0.22 * length, 0.55), at * step, 0.4, 0.35 * (-1) ** k, ring=True)
        put(out, bell(f, 2.4, 0.6, 0.3), (at + 1.5) * step, 0.11, -0.6 * (-1) ** k, ring=True)
    return bed(room(out, 3.2, 4600, 0.6, ring=True, seed=26), -26)


def contact_static():
    """Помеха рвёт сеанс."""
    rng = np.random.default_rng(145)
    sec = 0.9
    t = timeline(sec)
    x = hiss(sec, hill(250, 5200), rng) * np.interp(t, [0, 0.008, 0.12, 0.5, sec], [0, 1, 0.55, 0.22, 0])[:, None]
    grid = (rng.random(int(sec * 55) + 1) > 0.3)[(t * 55).astype(int)].astype(float)
    x *= (0.25 + 0.75 * np.convolve(grid, np.ones(120) / 120, "same"))[:, None]
    put(x, ringing([(64, 1.0, 0.3), (131, 0.5, 0.2)], 0.4, rng), 0.0, 1.6)
    return hit(room(x, 0.9, 3600, 0.25, seed=27), -17)


def breath():
    """Марина переводит дух перед тем, как начать фразу заново."""
    rng = np.random.default_rng(146)
    out = silence(1.15, 1)
    for at, sec, peaks, g in ((0.0, 0.42, ((620, 1.1), (1700, 0.8), (3100, 0.5)), 1.0), (0.52, 0.55, ((480, 1.0), (1150, 0.9), (2500, 0.35)), 0.7)):
        x = hiss(sec, lambda f: sum(a * np.exp(-(np.log2(f / p) / 0.42) ** 2) for p, a in peaks), rng, 1)[:, 0]
        put(out, x * np.sin(np.pi * (timeline(sec) / sec) ** 0.75) ** 1.6, at, g)
    return hit(mono(room(band(out, 250, 7000), 0.3, 4000, 0.12, seed=28)), -24)


def type_key():
    """Последние слова печатаются по букве."""
    rng = np.random.default_rng(147)
    out = silence(0.16, 1)
    put(out, burst(0.014, 1800, 9000, 0.004, rng, 0.0003), 0.0, 0.3)
    put(out, ringing([(740, 0.8, 0.05), (1110, 0.35, 0.035), (2210, 0.2, 0.02), (265, 0.5, 0.04)], 0.1, rng), 0.0, 0.7)
    return hit(mono(room(out, 0.4, 4000, 0.2, seed=29)), -22)


SOUNDS = {
    # записи
    "station_calm.ogg": station_calm, "station_dark.ogg": station_dark, "space.ogg": space, "alarm.ogg": alarm,
    "power_down.ogg": power_down, "power_up.ogg": power_up, "push.ogg": push,
    "terminal_on.ogg": terminal_on, "terminal_off.ogg": terminal_off,
    # станция
    "drift.ogg": drift, "window_open.ogg": window_open, "window_close.ogg": window_close, "notice.ogg": notice,
    "denied.ogg": denied, "earth_in.ogg": earth_in, "earth_cut.ogg": earth_cut,
    "bioreactor.ogg": bioreactor, "freezer.ogg": freezer, "fan.ogg": fan, "power_core.ogg": power_core, "centrifuge.ogg": centrifuge,
    **{f"grip_{i}.wav": grips(40 + i) for i in (1, 2, 3)},
    **{f"relay_{i}.ogg": relays(45 + i) for i in (1, 2, 3)},
    **{f"spark_{i}.ogg": sparks(50 + i) for i in (1, 2, 3)},
    **{f"creak_{i}.ogg": creaks(55 + i, low) for i, low in ((1, 118), (2, 164), (3, 92), (4, 205))},
    # головоломки
    "button.wav": button, "solved.ogg": solved, "failed.ogg": failed,
    "radio_noise.ogg": radio_noise, "radio_carrier.ogg": radio_carrier, "radio_voice.ogg": radio_voice, "radio_data.ogg": radio_data,
    "channel_lock.ogg": channel_lock, **{f"knob_{i}.wav": knobs(90 + i) for i in (1, 2, 3)},
    **{f"switch_{i}.wav": switches(110 + i) for i in (1, 2, 3)},
    "breaker_trip.ogg": breaker_trip, "reset_crank.wav": reset_crank, "fans_start.ogg": fans_start,
    "flow.ogg": flow, **{f"valve_{i}.wav": valves(120 + i) for i in (1, 2, 3)},
    "sample_ok.ogg": sample_ok, "sample_error.ogg": sample_error, "shatter.ogg": shatter, "countdown.wav": countdown, "new_wave.ogg": new_wave,
    **{f"droplet_{i}.wav": droplets(130 + i) for i in (1, 2, 3)},
    "freeze.ogg": freeze, "mold_1.ogg": molds(135), "mold_2.ogg": molds(136),
    "contact_air.ogg": contact_air, "contact_pad.ogg": contact_pad, "contact_pulse.ogg": contact_pulse, "contact_melody.ogg": contact_melody,
    "contact_static.ogg": contact_static, "breath.wav": breath, "type_key.wav": type_key,
}

if __name__ == "__main__":
    build(SOUNDS, OUT, sys.argv[1:])
