"""Нарезает записи из music/Ефросиня и синтезирует недостающее в chapters/euphrosyne/sounds.

Запуск из корня проекта:
    uv run --with numpy --with scipy --with soundfile python chapters/euphrosyne/tools/build_sounds.py
Без аргументов собирает всё, с именами (village_morning bell ...) — только их.
Что из чего сделано — sounds/SOURCES.md.
"""
import sys
from pathlib import Path

import numpy as np
from scipy.signal import resample

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "core" / "tools"))
import sound_kit as kit
from sound_kit import SR, band, build, calm, denoise, fade, level, loop, noise, space, swing, timeline

SRC = ROOT / "music" / "Ефросиня"
OUT = ROOT / "chapters" / "euphrosyne" / "sounds"
INTRO = ROOT / "chapters" / "intro" / "sounds"

VILLAGE = "161925__dobroide"
CLASS = "258094__joedeshon"
WRITING = "325134__mokoloko"
WHEEL = "414554__kessir"
CROWD = "486178__craigsmith"
TWIGS = "811536__designerschoice"


def load(prefix, t0=0.0, t1=None, mono=False, folder=SRC):
    return kit.load(folder, prefix, t0, t1, mono)


# ------------------------------------------------------- деревня (dobroide)
def village_bed(t0, t1, target):
    # Ниже 250 Гц в записи только гул микрофона и города. Писк стрижей у самого микрофона срезает level().
    x = denoise(band(load(VILLAGE, t0, t1), 250, 11000, 8), 9)
    return level(loop(calm(x), 4.0), target, peak=-9.0)


def village_call(t0, t1, low, high, start=0.12, end=0.35, depth=26):
    pad = 1.5   # соседний фон нужен, чтобы отличить голос от шума
    x = band(load(VILLAGE, t0 - pad, t1 + pad, mono=True), low, high, 8)
    x = denoise(x, depth, 2.2)[int(pad * SR): -int(pad * SR)]
    return level(fade(x, start, end), -16, peak=-3, loudest=True)


# ------------------------------------------------------------------- сборка
def village_morning(): return village_bed(30.0, 86.0, -24)
def village_day(): return village_bed(371.0, 441.0, -24)
def village_school(): return village_bed(245.5, 281.8, -24)

def rooster_01(): return village_call(2.85, 5.1, 450, 3000)
def rooster_02(): return village_call(27.65, 29.95, 450, 3000)
def rooster_03(): return village_call(92.75, 95.2, 450, 3100)
def rooster_04(): return village_call(107.35, 109.7, 450, 3100)
def rooster_05(): return village_call(42.4, 44.9, 550, 2400)
def bird_01(): return village_call(272.95, 274.15, 1250, 3600, 0.05, 0.2)
def bird_02(): return village_call(431.45, 432.35, 1300, 3600, 0.05, 0.2)
def bird_03(): return village_call(482.25, 483.05, 1250, 3600, 0.05, 0.15)
def sparrow_01(): return village_call(133.85, 136.1, 2200, 9500, 0.05, 0.15)
def swift_01(): return village_call(443.0, 446.1, 3800, 9500, 0.1, 0.5)


def wind_leaves():
    """Ветер в листве: низкое дыхание и шелест, порывы приходят вразнобой."""
    rng = np.random.default_rng(12)
    n = 48 * SR
    low = band(noise(52, rng, 2), 120, 520)
    leaf = band(noise(52, rng, 2), 800, 5200, 2)
    tick = band(noise(52, rng, 2), 2600, 9000)
    gust = swing(n, rng, 4.5, 0.15, 1.0) ** 1.6
    flutter = 1 + 0.12 * np.sin(np.cumsum(swing(n, rng, 0.7, 1.5, 7.0), axis=0) * 2 * np.pi / SR)
    grains = (swing(n, rng, 0.09, 0.0, 1.0) ** 5)
    cut = lambda x: loop(x, 4.0)[:n] / np.sqrt((x ** 2).mean())
    x = cut(low) * (0.35 + gust) + cut(leaf) * gust * flutter * 0.42 + cut(tick) * gust * grains * 0.6
    return level(x, -24, peak=-6)


# ------------------------------------------------------------- дела в деревне
def board_slide():
    """Дощечку двигают по столу: шорох дерева и стук в конце (designerschoice)."""
    n = int(1.5 * SR)
    t = timeline(1.5)[:, None]
    rub = resample(load(WRITING, 28.0, 29.0, mono=True), int(1.7 * SR))[:n]
    rub = band(rub, 160, 3200)
    rub /= np.abs(rub).max()
    rng = np.random.default_rng(3)
    grain = band(noise(1.5, rng), 350, 1800)
    grain /= np.abs(grain).max()
    push = np.clip(t / 0.12, 0, 1) * np.clip((0.95 - t) / 0.2, 0, 1)
    x = (rub * 0.8 + grain * (0.35 + 0.25 * np.sin(t * 61) * np.sin(t * 23))) * push * 0.5
    hit = band(load(TWIGS, mono=True), 90)
    hit = hit / np.abs(hit).max()
    for at, gain in ((0.02, 0.22), (0.83, 0.8)):
        i = int(at * SR)
        m = min(len(hit), n - i)
        x[i: i + m] += hit[:m] * gain
    return level(fade(x, 0.004, 0.2), -20, peak=-2, loudest=True)


def stroke(t0, t1):
    x = denoise(band(load(WRITING, t0, t1, mono=True), 140, 11000), 14)
    return level(fade(x, 0.02, 0.12), -22, peak=-3, loudest=True)


def writing_01(): return stroke(3.02, 5.0)
def writing_02(): return stroke(12.28, 14.1)
def writing_03(): return stroke(18.55, 20.95)


def loom_weave():
    """Ксеня ткёт ряд: мерный стук станка (kessir)."""
    x = denoise(band(load(WHEEL, 129.75, 134.3, mono=True), 90, 12000), 12)
    return level(fade(x, 0.02, 0.9), -20, peak=-2, loudest=True)


def loom_work():
    x = denoise(band(load(WHEEL, 81.6, 102.9, mono=True), 90, 12000), 12)
    return level(loop(x, 1.2), -24, peak=-4)


def wood_knock(rate, dark):
    """Стук топора со стройки: та же деревяшка, ниже и дальше."""
    x = band(load(TWIGS, mono=True), 70)
    x = resample(x, int(len(x) / rate))
    x = x[: int(0.4 * SR)] * np.exp(-timeline(0.4)[: len(x)] * 9)[:, None]
    x = space(band(x / np.abs(x).max(), None, dark), 0.5, dark, 0.22, int(rate * 100))
    return level(fade(x.mean(1, keepdims=True), 0.002, 0.25), -20, peak=-2, loudest=True)


def wood_knock_01(): return wood_knock(0.62, 3400)
def wood_knock_02(): return wood_knock(0.70, 3800)
def wood_knock_03(): return wood_knock(0.55, 3000)


def rope_pull():
    """Верёвку тянут и она натягивается: скрип волокон всё чаще, в конце тугой толчок."""
    rng = np.random.default_rng(7)
    sec = 1.9
    t = timeline(sec)
    n = len(t)
    x = np.zeros(n)
    at = 0.12
    while at < 1.0:
        k = (at - 0.12) / 0.88
        i = int(at * SR)
        x[i] += rng.uniform(0.4, 1.0) * (0.25 + k)
        at += (0.034 - 0.021 * k) * rng.uniform(0.75, 1.3)
    body = np.zeros(n)
    for f, decay, gain in ((310, 60, 1.0), (640, 85, 0.75), (1180, 120, 0.55), (2150, 170, 0.35)):
        ring = np.sin(2 * np.pi * f * timeline(0.12)) * np.exp(-timeline(0.12) * decay) * gain
        body += np.convolve(x, ring)[:n]
    fibre = band(noise(sec, rng), 700, 3200)[:, 0]
    fibre *= np.clip(t / 0.15, 0, 1) * np.clip((1.05 - t) / 0.12, 0, 1) * (0.4 + 0.6 * np.abs(np.sin(t * 19)))
    tail = np.clip(t - 1.02, 0, None)
    twang = np.where(t > 1.02, np.sin(2 * np.pi * (88 * tail + 7 * np.exp(-tail * 14))) * np.exp(-tail * 9), 0)
    x = body / np.abs(body).max() * 0.8 + fibre / np.abs(fibre).max() * 0.12 + twang * 0.7
    return level(fade(x[:, None], 0.01, 0.3), -20, peak=-2, loudest=True)


# -------------------------------------------------------------------- толпа
def crowd(seconds=32):
    """Семь секунд спора (craigsmith) слоями на разной высоте: отдельных слов уже не разобрать."""
    rng = np.random.default_rng(486)
    src = denoise(band(load(CROWD, 0.32, None, mono=True), 130, 7000), 10)[:, 0]
    src /= np.sqrt((src ** 2).mean())
    n = int((seconds + 2) * SR)
    mix = np.zeros((n, 2))
    for pitch, gain, pan in ((1.0, 0.55, 0.5), (0.89, 0.7, 0.2), (1.1, 0.55, 0.8), (0.8, 0.6, 0.65), (0.95, 0.5, 0.35)):
        voice = resample(src, int(len(src) / pitch))
        at = -rng.integers(0, len(voice) // 2)
        while at < n:
            size = int(rng.uniform(1.6, 3.4) * SR)
            start = rng.integers(0, len(voice) - size)
            piece = fade(voice[start: start + size, None], 0.35, 0.35)[:, 0]
            a, b = max(0, at), min(n, at + size)
            if b > a:
                part = piece[a - at: b - at] * gain
                mix[a:b, 0] += part * np.cos(pan * np.pi / 2)
                mix[a:b, 1] += part * np.sin(pan * np.pi / 2)
            at += size - int(0.35 * SR)
    return level(loop(mix, 2.0), -20, peak=-2)


def crowd_shout():
    """Всплеск голосов на крик «Держи вора!»."""
    src = denoise(band(load(CROWD, 2.65, 4.25, mono=True), 150, 7500), 10)
    n = int(1.9 * SR)
    mix = np.zeros((n, 1))
    for pitch, at, gain in ((1.0, 0.0, 1.0), (0.84, 0.09, 0.8), (1.13, 0.05, 0.5)):
        voice = fade(resample(src, int(len(src) / pitch)), 0.03, 0.5)
        i = int(at * SR)
        m = min(len(voice), n - i)
        mix[i: i + m] += voice[:m] * gain
    return level(space(fade(mix, 0.01, 0.4), 0.7, 2800, 0.25, 4), -15, peak=-2, loudest=True)


# -------------------------------------------------------------------- школа
def school_room():
    """Дети заняты делом: шорох, скрип лавок, покашливание (joedeshon)."""
    x = calm(denoise(band(load(CLASS, 0.3, 73.8), 420, 11000, 8), 12))
    return level(loop(x, 4.0), -24, peak=-6)


def school_writing():
    """Несколько писал сразу (mokoloko)."""
    parts = [denoise(band(load(WRITING, a, a + 15.0, mono=True), 220, 11000), 14)[:, 0] for a in (8.3, 24.9, 27.4)]
    mix = np.zeros((int(15 * SR), 1))
    for x, gain, shift in zip(parts, (1.0, 0.7, 0.55), (0, 2.6, 7.1)):
        x = np.roll(x[: len(mix)], int(shift * SR))
        mix[: len(x), 0] += x / np.sqrt((x ** 2).mean()) * gain
    return level(loop(mix, 1.0), -24, peak=-4)


# ------------------------------------------------------- колокол и гусли
def bell():
    """Далёкий колокол обители: три удара. Обертоны попарно чуть расстроены, отсюда биение."""
    rng = np.random.default_rng(1173)
    sec = 13.0
    t = timeline(sec)
    x = np.zeros(len(t))
    f0 = 233.0
    partials = ((0.5, 0.55, 5.5), (1.0, 1.0, 3.6), (1.19, 0.8, 2.7), (1.5, 0.35, 1.9), (2.0, 0.75, 1.6),
                (2.52, 0.28, 0.9), (2.67, 0.22, 0.8), (3.01, 0.25, 0.6), (4.16, 0.14, 0.35), (5.43, 0.08, 0.22))
    for at, force in ((0.0, 1.0), (2.9, 0.85), (5.8, 0.92)):
        s = np.clip(t - at, 0, None)
        hit = np.zeros(len(t))
        for ratio, gain, ring in partials:
            for side in (-1, 1):
                f = f0 * ratio * (1 + side * 0.0011)
                hit += np.sin(2 * np.pi * f * s + rng.uniform(0, 6.28)) * gain * np.exp(-s / ring)
        hit *= (t >= at) * np.clip(s / 0.004, 0, 1)
        x += hit * force
    x = fade(band(x[:, None], 90, 2600), 0.002, 2.0)
    return level(space(x, 2.6, 1800, 0.5, 9), -20, peak=-3, loudest=True)


def pluck(f, sec, rng, bright=0.5):
    """Струна Карплуса — Стронга."""
    n = int(sec * SR)
    size = SR / f
    whole = int(size - 0.5)
    frac = size - 0.5 - whole
    line = rng.uniform(-1, 1, whole + 1)
    for _ in range(int(2 + (1 - bright) * 6)):
        line = 0.5 * (line + np.roll(line, 1))
    spot = int(len(line) * 0.17)
    line = line - np.roll(line, spot)       # щипок не посередине струны
    line -= line.mean()
    y = np.zeros(n + whole + 2)
    y[: len(line)] = line
    damp = 0.9985 ** (f / 220)
    d = whole + 1
    i = len(line)
    while i < n:                             # блоками короче задержки
        j = min(i + whole - 2, n)
        a = y[i - d: j - d]
        b = y[i - d + 1: j - d + 1]
        c = y[i - d - 1: j - d - 1] if i - d - 1 >= 0 else np.r_[0.0, y[: j - d - 1]]
        now = a * (1 - frac) + c * frac
        old = b * (1 - frac) + a * frac
        y[i:j] = damp * 0.5 * (now + old)
        i = j
    y = y[:n] / np.abs(y[:n]).max()
    return y * np.clip((sec - np.arange(n) / SR) / 0.2, 0, 1)


def gusli(notes, sec, seed):
    rng = np.random.default_rng(seed)
    x = np.zeros((int(sec * SR), 2))
    for at, f, gain, pan in notes:
        y = pluck(f, min(3.5, sec - at), rng) * gain
        i = int(at * SR)
        x[i: i + len(y), 0] += y * np.cos(pan * np.pi / 2)
        x[i: i + len(y), 1] += y * np.sin(pan * np.pi / 2)
    x = band(x, 110, 7000) + 0.5 * band(x, 220, 520)   # корпус
    return space(x, 1.4, 3500, 0.22, seed)


D3, A3, C4, D4, E4, F4, G4, A4, C5, D5 = 146.83, 220.0, 261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 523.25, 587.33


def task_done():
    """Дело сделано: короткий перебор гуслей."""
    return level(fade(gusli(((0.0, D4, 0.7, 0.4), (0.11, A4, 0.65, 0.55), (0.25, D5, 0.6, 0.6)), 2.6, 5), 0.002, 0.6), -20, peak=-3, loudest=True)


def years_later():
    """Годы спустя: звук утягивает в темноту, потом под титром гусли."""
    rng = np.random.default_rng(1120)
    sec = 6.6
    t = timeline(sec)[:, None]
    x = np.zeros((len(t), 2))
    air = noise(sec, rng, 2)
    for f, a, b in ((260, 0.0, 0.8), (620, 0.35, 1.05), (1400, 0.6, 1.2), (2900, 0.85, 1.28)):
        rise = np.clip((t - a) / (b - a), 0, 1) ** 2.2 * (t < 1.3)
        part = band(air, f * 0.7, f * 1.5)
        x += part / np.sqrt((part ** 2).mean()) * rise * 0.16
    s = np.clip(t - 1.28, 0, None)
    x += (t >= 1.28) * np.sin(2 * np.pi * (46 * s + 5 * (1 - np.exp(-s * 7)))) * np.exp(-s * 2.4) * 0.85
    song = gusli(((1.55, D3, 0.8, 0.45), (1.60, A3, 0.5, 0.5), (1.95, D4, 0.55, 0.6), (2.3, F4, 0.55, 0.35),
                  (2.65, A4, 0.6, 0.55), (3.2, G4, 0.5, 0.4), (3.55, E4, 0.5, 0.6), (3.95, D4, 0.65, 0.5), (4.0, A3, 0.45, 0.4)), sec, 8)
    x += band(song, 90)[: len(x)] * 0.8
    return level(fade(x, 0.05, 1.2), -18, peak=-2, loudest=True)


# ------------------------------------------- разрыв нити (переход в 1-ю сцену)
def rupture():
    """Последние пять секунд звука из transitions/immersion_cut.gd: те же дорожки, та же громкость."""
    first, total = 5.0, 10.0
    n = int(total * SR)
    t = np.arange(n) / SR
    mania = np.clip((t - 0.5) / 6.5, 0, 1)
    out = np.clip((t - 9.25) / 0.75, 0, 1)
    ramp = lambda a, b: 10 ** (((a + (b - a) * mania) * (1 - out) - 46 * out) / 20)
    mix = np.zeros((n, 2))

    def wide(x):
        return np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x

    def at_speed(x, speed, offset=0.0, begin=0.0):
        """Скорость может меняться по ходу: так же, как pitch_scale в сцене."""
        pos = np.cumsum(np.broadcast_to(speed, n) * (t >= begin)) / SR + offset
        k = pos * SR
        i = k.astype(int)
        good = i < len(x) - 1
        y = np.zeros((n, 2))
        f = (k - i)[good, None]
        y[good] = x[i[good]] * (1 - f) + x[i[good] + 1] * f
        return y * (t >= begin)[:, None]

    glitch = at_speed(wide(load("long_ascii", folder=ROOT / "chapters" / "transitions")), 1.0) * ramp(-16, -5)[:, None]
    # Шина GlitchEcho: два отражения и затухающий повтор.
    wet = np.zeros((n, 2))
    for ms, db, pan in ((140, -7, -0.35), (270, -11, 0.35)):
        d = int(ms / 1000 * SR)
        wet[d:] += glitch[:-d] * 10 ** (db / 20) * np.array([min(1, 1 - pan), min(1, 1 + pan)])
    d = int(0.22 * SR)
    back = np.zeros((n, 2))
    for k in range(1, 8):
        if d * k < n:
            back[d * k:] += glitch[: n - d * k] * 10 ** (-9 * k / 20)
    mix += glitch * 0.85 + wet + back
    hum = wide(load("799662", folder=INTRO))
    mix += at_speed(np.tile(hum, (3, 1)), 0.88 + 0.6 * mania) * ramp(-23.5, -13.5)[:, None]
    mix += at_speed(wide(load("784341", 35, 46, folder=INTRO)), 1.0) * ramp(-20.5, -5.5)[:, None]
    mix += at_speed(wide(load("686797", folder=INTRO)), 1.16, begin=1.2) * ramp(-17, -12)[:, None]
    beep = wide(load("ekg_beep", folder=INTRO))
    at = 1.4
    while at < 9.15:
        m = float(np.clip((at - 0.5) / 6.5, 0, 1))
        y = resample(beep, int(len(beep) / (1.04 + 0.38 * m))) * 10 ** ((-16.5 + 6 * m) / 20)
        i = int(at * SR)
        mix[i: i + len(y)] += y[: n - i]
        at += 0.55 - 0.33 * m
    x = fade(mix[int(first * SR):], 0.35, 0.02)
    print("    rupture: пик сцены %.1f дБ" % (20 * np.log10(np.abs(x).max())))
    return x * 10 ** (-1.0 / 20) / max(np.abs(x).max(), 1e-9)


OGG = {"village_morning", "village_day", "village_school", "wind_leaves", "loom_work", "crowd", "school_room",
       "school_writing", "bell", "years_later", "rupture"}
WAV = {"rooster_01", "rooster_02", "rooster_03", "rooster_04", "rooster_05", "bird_01", "bird_02", "bird_03",
       "sparrow_01", "swift_01", "board_slide", "writing_01", "writing_02", "writing_03", "loom_weave",
       "wood_knock_01", "wood_knock_02", "wood_knock_03", "rope_pull", "crowd_shout", "task_done"}


if __name__ == "__main__":
    build({n + ".ogg": globals()[n] for n in sorted(OGG)} | {n + ".wav": globals()[n] for n in sorted(WAV)}, OUT, sys.argv[1:])
