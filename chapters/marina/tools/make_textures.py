"""Генератор PBR-текстур станции Марины.

    uv run --with numpy --with scipy --with pillow python chapters/marina/tools/make_textures.py [имена]

Без имён пересчитывает всё. Результат — chapters/marina/textures/<имя>_<карта>.png:
  albedo    базовый цвет (обшивка и краска почти белые: цвет задаёт материал)
  normal    карта нормалей, OpenGL (+Y вверх)
  orm       R — затенение в швах, G — шероховатость, B — металличность
  emission  свечение (экран, светильники, ночные города)

Каждый рисунок строится из карты высот: из неё получаются нормали, тёмная линия
в швах и светлый кант на рёбрах, поэтому все карты совпадают между собой.
Земля — в make_earth.py.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

OUT = Path(__file__).resolve().parent.parent / "textures"


# ------------------------------------------------------------------ основа
def save(name, kind, data):
    a = np.clip(np.nan_to_num(data), 0.0, 1.0)
    img = Image.fromarray((a * 255.0 + 0.5).astype(np.uint8))
    OUT.mkdir(exist_ok=True)
    path = OUT / f"{name}_{kind}.png"
    img.save(path, optimize=True)
    print(f"{path.name:32} {img.size}  {path.stat().st_size / 1e6:.2f} МБ", flush=True)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if t.ndim == 2 and (np.ndim(a) in (1, 3) or np.ndim(b) in (1, 3)):
        t = t[..., None]
    return np.asarray(a) * (1.0 - t) + np.asarray(b) * t


def noise(shape, seed, beta=2.0, low=1.0, high=1e9, stretch=(1.0, 1.0)):
    """Бесшовный шум со спектром 1/f^beta, среднее 0, разброс 1. Частоты — в периодах на картинку.
    stretch > 1 растягивает рисунок поперёк оси: (14, 1) — штрихи вдоль X."""
    if np.isscalar(shape):
        shape = (shape, shape)
    h, w = shape
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(h)[:, None] * h * stretch[1]
    fx = np.fft.rfftfreq(w)[None, :] * w * stretch[0]
    f = np.hypot(fx, fy)
    amp = np.where((f >= low) & (f <= high), np.maximum(f, 1e-6) ** (-beta / 2.0), 0.0)
    amp[0, 0] = 0.0
    out = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((h, w))) * amp, s=(h, w))
    return out / (out.std() + 1e-9)


def blur(a, s, wrap=True):
    return ndi.gaussian_filter(a, s, mode="wrap" if wrap else "nearest")


def normals(height, scale, wrap=True):
    """height — в пикселях, scale — сила рельефа."""
    if wrap:
        dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
        dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    else:
        dy, dx = np.gradient(height)
    n = np.stack([-dx * scale, dy * scale, np.ones_like(height)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def scratches(size, seed, count, length, wrap=True):
    """Тонкие, слегка изогнутые царапины; бесшовно."""
    rng = np.random.default_rng(seed)
    total = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(total)
    for _ in range(count):
        x, y = rng.uniform(0, size, 2)
        a = rng.uniform(0, 2 * np.pi)
        n = rng.uniform(0.2, 1.0) * length
        bend = rng.normal(0, 0.25)
        tone = int(rng.uniform(60, 255))
        t = np.linspace(0, 1, 8)
        xs, ys = x + np.cos(a + bend * t) * n * t, y + np.sin(a + bend * t) * n * t
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line(list(zip(xs + ox, ys + oy)), fill=tone)
    return blur(np.asarray(total, np.float64) / 255.0, 0.6, wrap)


def rrect(x, y, cx, cy, hw, hh, r):
    """Расстояние до скруглённого прямоугольника: минус внутри."""
    qx, qy = np.abs(x - cx) - hw + r, np.abs(y - cy) - hh + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


# ======================================================== обшивка и пол (атлас)
# Ячейка атласа — лицо одной панели, 1,4 × 1,4 м. Сборщик растягивает только её
# середину, а поля с винтами и кромкой кладёт без искажений (station_kit.gd, _panel_face).
CELL = 1024
SPAN = 1.4
PX = SPAN / CELL


class Plate:
    """Лицо панели: высота (м), оттенок, шероховатость, металл, наклейки."""

    def __init__(self, seed):
        c = (np.arange(CELL) + 0.5) * PX - SPAN / 2
        self.x, self.y = np.meshgrid(c, -c)          # x вправо, y вверх, метры
        self.seed = seed
        self.h = np.zeros((CELL, CELL))
        self.tone = np.ones((CELL, CELL, 3))
        self.rough = np.zeros((CELL, CELL))
        self.metal = np.zeros((CELL, CELL))
        self.dark = np.zeros((CELL, CELL))
        self.edge = SPAN / 2 - np.maximum(np.abs(self.x), np.abs(self.y))   # до края панели

    def rect(self, cx, cy, hw, hh, r):
        return rrect(self.x, self.y, cx, cy, hw, hh, r)

    def line(self, sd, width=0.005, depth=0.0035):
        """Канавка вдоль контура."""
        self.h -= depth * (1.0 - step(width * 0.35, width, np.abs(sd)))

    def plate(self, sd, depth, tint=None, slope=0.006):
        """Накладка (depth > 0) или углубление."""
        self.h += depth * (1.0 - step(-slope, 0.0, sd))
        if tint is not None:
            self.tone = mix(self.tone, self.tone * np.array(tint), 1.0 - step(-0.002, 0.001, sd))

    def bolt(self, cx, cy, r=0.013, turn=0.0):
        d = np.hypot(self.x - cx, self.y - cy)
        self.h -= 0.0022 * (1.0 - step(r * 1.15, r * 1.55, d))
        self.h += 0.0040 * (1.0 - step(r * 0.72, r, d))
        a = np.abs(np.cos(turn) * (self.x - cx) + np.sin(turn) * (self.y - cy))
        b = np.abs(-np.sin(turn) * (self.x - cx) + np.cos(turn) * (self.y - cy))
        cross = np.minimum(np.maximum(a - r * 0.62, b - r * 0.13), np.maximum(b - r * 0.62, a - r * 0.13))
        self.h -= 0.0022 * (1.0 - step(-0.0008, 0.0008, cross))
        head = 1.0 - step(r * 0.95, r * 1.1, d)
        self.metal = np.maximum(self.metal, head * 0.75)
        self.tone = mix(self.tone, np.array([0.62, 0.65, 0.69]), head)
        self.rough -= head * 0.18

    def corners(self, inset=0.105, r=0.013):
        rng = np.random.default_rng(self.seed + 5)
        p = SPAN / 2 - inset
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.bolt(sx * p, sy * p, r, rng.uniform(0, 1.5))

    def slot(self, cx, cy, hw, hh, depth=0.011):
        sd = self.rect(cx, cy, hw, hh, min(hw, hh) * 0.95)
        self.h -= depth * (1.0 - step(-0.007, 0.0, sd))
        inside = 1.0 - step(-0.007, -0.002, sd)
        self.dark = np.maximum(self.dark, inside * (0.62 + 0.25 * step(-hh, hh, self.y - cy)))
        self.h += 0.0018 * (1.0 - step(0.0, 0.007, np.abs(sd - 0.006)))

    def sticker(self, cx, cy, hw, hh, color, r=0.006):
        m = 1.0 - step(-0.0012, 0.0008, self.rect(cx, cy, hw, hh, r))
        self.h += 0.0005 * m
        self.tone = mix(self.tone, np.array(color), m * 0.92)
        self.rough += m * 0.08

    def render(self, wear=1.0, base_rough=0.62, grime=1.0):
        s, n = self.seed * 13, CELL
        # Покраска: спокойные пятна и еле заметные мазки кисти.
        blot = noise(n, s + 1, 2.6, 1, 14)
        stroke = noise(n, s + 2, 1.6, 3, 90, (1.0, 5.0)) * 0.6 + noise(n, s + 3, 1.6, 3, 90, (5.0, 1.0)) * 0.4
        peel = noise(n, s + 4, 0.6, 60, 260)
        chip = noise(n, s + 6, 1.7, 5, 160)
        lines = np.clip(scratches(n, s + 7, 26, 210) * 0.55 + scratches(n, s + 8, 90, 70) * 0.25, 0, 1) * wear

        macro = self.h / PX
        cavity = np.clip((blur(macro, 5, False) - macro) * 0.62, 0, 1)
        convex = np.clip((macro - blur(macro, 4, False)) * 0.75, 0, 1)
        soft = np.clip((blur(macro, 16, False) - macro) * 0.22, 0, 1)
        rim = np.exp(-((self.edge - 0.030) / 0.0055) ** 2)             # ребро фаски панели
        outer = 1.0 - step(0.0, 0.026, self.edge)

        col = self.tone * 0.93 * (1.0 + 0.016 * blot + 0.009 * stroke)[..., None]
        col = col * (1.0 + 0.045 * np.clip(self.y / 0.7, -1, 1))[..., None]    # сверху светлее
        col = mix(col, col * np.array([0.965, 0.987, 1.012]), np.clip(0.5 + 0.25 * blot, 0, 1))
        col = mix(col, col * np.array([0.42, 0.47, 0.55]), np.clip(cavity * 1.5, 0, 1) * 0.92)
        col = mix(col, col * np.array([0.80, 0.83, 0.87]), soft)
        light = np.clip(convex * 1.1 + rim * 0.75, 0, 1) * (0.55 + 0.45 * step(-1.2, 1.0, chip))
        col = mix(col, np.minimum(col * 1.10 + 0.05, 1.0), light)
        col = mix(col, col * np.array([0.66, 0.70, 0.76]), outer * 0.8)

        # Сколы: у рёбер и углов, под краской — голый металл.
        near = np.clip(rim + np.exp(-self.edge / 0.035) * 0.55 + convex * 0.45, 0, 1.2)
        corner = np.exp(-(np.hypot(SPAN / 2 - np.abs(self.x), SPAN / 2 - np.abs(self.y)) / 0.09) ** 2)
        chips = step(2.45, 2.70, chip * 0.78 + (near * 1.30 + corner * 0.70) * wear)
        ring = np.clip(blur(chips, 2.2, False) * 1.6 - chips, 0, 1)
        col = mix(col, np.array([0.60, 0.63, 0.67]), chips * 0.9)
        col = mix(col, col * 0.80, ring * 0.7)
        col = mix(col, np.minimum(col * 1.12 + 0.03, 1.0), lines * 0.7)

        # Пыль и следы рук, больше внизу панели.
        dust = np.clip(0.30 * noise(n, s + 9, 2.2, 2, 30) + (1.0 - step(-0.75, 0.1, self.y)) * 0.9 - 0.15, 0, 1) * grime
        dust = np.clip(dust, 0, 1)
        col = mix(col, col * np.array([0.86, 0.85, 0.82]), dust * 0.26)
        col = mix(col, np.array([0.045, 0.055, 0.07]), self.dark)

        rough = base_rough + self.rough + 0.035 * noise(n, s + 10, 2.0, 2, 60) + 0.07 * dust - 0.06 * light
        rough = mix(rough, 0.40, chips) + 0.10 * cavity
        metal = np.maximum(self.metal, chips * 0.85)
        ao = 1.0 - np.clip(cavity * 0.75 + soft * 0.45 + self.dark * 0.35, 0, 0.9)
        bump = macro + peel * 0.030 + blot * 0.35 - chips * 0.34 - lines * 0.20
        return col, normals(bump, 0.85, False), np.stack([ao, rough, metal], -1)


def hull_cells():
    plates = []

    p = Plate(1)                                   # 0: простая панель с контуром
    p.line(p.rect(0, 0, 0.63, 0.63, 0.045))
    p.corners()
    plates.append(p)

    p = Plate(2)                                   # 1: две половины со швом и винтами
    p.line(p.rect(0, 0, 0.645, 0.645, 0.035), 0.004, 0.003)
    p.line(np.where(np.abs(p.x) < 0.645, p.y - 0.05, 9.0), 0.006, 0.0045)
    for x in (-0.46, -0.153, 0.153, 0.46):
        p.bolt(x, 0.092, 0.009, x * 7)
        p.bolt(x, 0.008, 0.009, x * 5)
    p.corners(0.10, 0.012)
    plates.append(p)

    p = Plate(3)                                   # 2: утопленное поле
    p.plate(p.rect(0, 0, 0.545, 0.545, 0.07), -0.011, (0.90, 0.945, 0.985), 0.016)
    p.line(p.rect(0, 0, 0.50, 0.50, 0.05), 0.0035, 0.002)
    for x in (-0.28, 0.28):
        p.plate(p.rect(x, 0.585, 0.055, 0.016, 0.008), 0.006, (0.70, 0.75, 0.82))
    p.corners(0.085, 0.012)
    plates.append(p)

    p = Plate(4)                                   # 3: вентиляция
    p.line(p.rect(0, 0, 0.63, 0.63, 0.045))
    p.plate(p.rect(0, -0.17, 0.46, 0.255, 0.04), 0.0055, (0.93, 0.955, 0.985))
    for i in range(6):
        p.slot(0, -0.345 + 0.07 * i, 0.39, 0.0165)
    p.line(p.rect(0, 0.36, 0.46, 0.10, 0.03), 0.004, 0.0028)
    p.sticker(0.31, 0.36, 0.075, 0.026, (0.95, 0.74, 0.25))
    p.corners()
    plates.append(p)

    p = Plate(5)                                   # 4: сервисный люк с защёлками и ручкой
    p.line(p.rect(0, 0, 0.645, 0.645, 0.035), 0.004, 0.003)
    p.plate(p.rect(0, 0, 0.47, 0.49, 0.085), 0.007, (0.965, 0.98, 1.0), 0.010)
    p.line(p.rect(0, 0, 0.487, 0.507, 0.095), 0.009, 0.006)
    p.slot(0, 0.0, 0.135, 0.036, 0.013)
    grip_sd = p.rect(0, 0.004, 0.112, 0.0125, 0.012)
    p.plate(grip_sd, 0.013, None, 0.005)
    grip = 1.0 - step(-0.003, 0.0, grip_sd)
    p.dark *= 1.0 - grip
    p.tone = mix(p.tone, np.array([0.95, 0.72, 0.22]), grip)
    for x in (-0.37, 0.37):
        for y in (-0.38, 0.38):
            p.bolt(x, y, 0.021, 0.7 + x)
    p.sticker(-0.23, 0.30, 0.085, 0.03, (0.62, 0.74, 0.84))
    for i in range(3):
        p.sticker(-0.245, 0.312 - 0.012 * i, 0.055 - 0.012 * i, 0.0022, (0.22, 0.29, 0.38), 0.001)
    p.corners(0.10, 0.012)
    plates.append(p)

    p = Plate(6)                                   # 5: рифлёный низ
    p.line(p.rect(0, 0, 0.63, 0.63, 0.045))
    p.plate(p.rect(0, -0.24, 0.50, 0.20, 0.03), -0.008, (0.86, 0.91, 0.96), 0.008)
    inside = 1.0 - step(-0.022, -0.010, p.rect(0, -0.24, 0.50, 0.20, 0.03))
    p.h += 0.0065 * step(-0.15, 0.45, np.cos(p.x * 2 * np.pi / 0.0625)) * inside
    p.line(np.where(np.abs(p.x) < 0.63, p.y - 0.06, 9.0), 0.0045, 0.0032)
    p.corners()
    plates.append(p)

    p = Plate(7)                                   # 6: круглая заглушка кабельного ввода
    p.line(p.rect(0, 0, 0.63, 0.63, 0.045))
    d = np.hypot(p.x, p.y)
    p.plate(d - 0.235, 0.007, (0.80, 0.85, 0.91), 0.010)
    p.line(d - 0.250, 0.007, 0.005)
    p.line(d - 0.150, 0.005, 0.004)
    p.plate(d - 0.085, 0.006, (0.75, 0.80, 0.87), 0.012)
    for i in range(8):
        a = i * np.pi / 4 + 0.39
        p.bolt(np.cos(a) * 0.193, np.sin(a) * 0.193, 0.010, a)
    p.slot(0, -0.46, 0.16, 0.012, 0.007)
    p.corners()
    plates.append(p)

    plates.append(Plate(8))                        # 7: гладкая, без контура — для косых кусков
    return [p.render() for p in plates]


def floor_cells():
    plates = []

    p = Plate(21)                                  # 0: резиновые пупырышки в раме
    inner = p.rect(0, 0, 0.585, 0.585, 0.05)
    p.line(p.rect(0, 0, 0.61, 0.61, 0.055), 0.006, 0.004)
    q = 0.052
    row = np.round(p.y / (q * 0.866))
    gx = p.x / q - 0.5 * (row % 2)
    d = np.hypot((gx - np.round(gx)) * q, p.y - row * q * 0.866)
    dots = (1.0 - step(0.0125, 0.0175, d)) * (1.0 - step(-0.035, -0.022, inner))
    p.h += dots * 0.0042
    p.tone = mix(p.tone, p.tone * 0.90, 1.0 - step(-0.002, 0.001, inner))
    p.tone = mix(p.tone, p.tone * 1.16, dots)
    p.corners(0.065, 0.012)
    plates.append(p)

    p = Plate(22)                                  # 1: рифлёный лист «чечевица»
    inner = p.rect(0, 0, 0.585, 0.585, 0.05)
    p.line(p.rect(0, 0, 0.61, 0.61, 0.055), 0.006, 0.004)
    u, v = (p.x + p.y) / np.sqrt(2), (p.x - p.y) / np.sqrt(2)
    c = 0.085
    lens = np.zeros_like(u)
    for shift, swap in ((0.0, False), (0.5, True)):
        a, b = u / c + shift, v / c + shift
        a, b = (a - np.round(a)) * c, (b - np.round(b)) * c
        if swap:
            a, b = b, a
        lens = np.maximum(lens, 1.0 - step(0.55, 1.0, np.hypot(a / 0.037, b / 0.0105)))
    lens *= 1.0 - step(-0.035, -0.022, inner)
    p.h += lens * 0.0040
    p.tone = mix(p.tone, p.tone * 1.15, lens)
    p.corners(0.065, 0.012)
    plates.append(p)

    p = Plate(23)                                  # 2: продольные рёбра и подъёмная скоба
    p.line(p.rect(0, 0, 0.61, 0.61, 0.055), 0.006, 0.004)
    ok = 1.0 - step(-0.020, -0.006, p.rect(0, 0, 0.56, 0.56, 0.05))
    ok *= step(0.02, 0.034, p.rect(0, 0.0, 0.15, 0.072, 0.035))
    ribs = step(-0.10, 0.50, np.cos(p.y * 2 * np.pi / 0.048)) * ok
    p.h += ribs * 0.0036
    p.tone = mix(p.tone, p.tone * 1.12, ribs)
    p.slot(0, 0, 0.115, 0.042, 0.010)
    bar = 1.0 - step(-0.003, 0.0, p.rect(0, 0, 0.10, 0.010, 0.010))
    p.h += bar * 0.011
    p.dark *= 1.0 - bar
    p.metal = np.maximum(p.metal, bar * 0.8)
    p.tone = mix(p.tone, np.array([1.5, 1.55, 1.6]), bar)
    p.corners(0.065, 0.012)
    plates.append(p)

    plates.append(Plate(24))                       # 3: гладкая — для косых кусков
    return [p.render(1.15, 0.74, 1.5) for p in plates]


def atlas(name, cells, cols):
    for kind, i in (("albedo", 0), ("normal", 1), ("orm", 2)):
        rows = [np.concatenate([c[i] for c in cells[r:r + cols]], 1) for r in range(0, len(cells), cols)]
        save(name, kind, np.concatenate(rows, 0))


# ============================================================ бесшовные наборы
def paint():
    """Крашеный металл и пластик: мелкая шагрень, пятна, редкие царапины. 1 × 1 м."""
    n = 1024
    blot = noise(n, 101, 2.6, 2, 18)
    stroke = noise(n, 102, 1.6, 4, 100, (1, 5)) * 0.6 + noise(n, 103, 1.6, 4, 100, (5, 1)) * 0.4
    peel = noise(n, 104, 0.5, 80, 300)
    scr = np.clip(scratches(n, 105, 34, 180) * 0.7 + scratches(n, 106, 120, 60) * 0.35, 0, 1)
    spots = step(3.0, 3.4, noise(n, 107, 1.4, 20, 160))
    col = np.ones((n, n, 3)) * 0.93 * (1 + 0.018 * blot + 0.010 * stroke)[..., None]
    col = mix(col, col * np.array([0.965, 0.987, 1.012]), np.clip(0.5 + 0.25 * blot, 0, 1))
    col = mix(col, np.minimum(col * 1.1 + 0.03, 1), scr * 0.6)
    col = mix(col, col * 0.82, spots * 0.6)
    rough = 0.66 + 0.05 * noise(n, 108, 2.0, 2, 60) - 0.10 * scr + 0.05 * spots
    save("paint", "albedo", col)
    save("paint", "normal", normals(peel * 0.030 + blot * 0.5 - scr * 0.20 - spots * 0.15, 0.9))
    save("paint", "orm", np.stack([1 - 0.1 * spots, rough, np.zeros((n, n))], -1))


def metal():
    """Шлифованный металл: штрихи вдоль U, матовые пятна, вмятинки. 0,6 × 0,6 м."""
    n = 1024
    brush = noise(n, 201, 0.35, 60, 500, (10.0, 1.0))
    long = noise(n, 202, 1.0, 8, 200, (16.0, 1.0))
    blot = noise(n, 203, 2.4, 2, 24)
    scr = np.clip(scratches(n, 204, 46, 260) * 0.8 + scratches(n, 205, 130, 60) * 0.4, 0, 1)
    col = np.ones((n, n, 3)) * 0.88 * (1 + 0.028 * brush + 0.018 * long + 0.022 * blot)[..., None]
    col = mix(col, col * np.array([0.95, 0.975, 1.02]), np.clip(0.5 + 0.3 * blot, 0, 1))
    col = mix(col, np.minimum(col * 1.16, 1), scr * 0.6)
    rough = 0.47 + 0.035 * brush + 0.045 * blot - 0.08 * scr + 0.03 * long
    save("metal", "albedo", col)
    save("metal", "normal", normals(brush * 0.030 + long * 0.014 - scr * 0.20, 0.9))
    save("metal", "orm", np.stack([np.ones((n, n)), rough, np.ones((n, n))], -1))


def rubber():
    """Резина и оплётка кабеля: ромбическая сетка с зерном. 0,16 × 0,16 м."""
    n = 512
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    a, b = (x + y) * 12, (x - y) * 12
    weave = np.where((np.floor(a) + np.floor(b)) % 2 == 0, np.sin(np.pi * (a % 1)), np.sin(np.pi * (b % 1)))
    grain = noise(n, 301, 0.8, 20, 200)
    blot = noise(n, 302, 2.4, 1, 10)
    col = np.ones((n, n, 3)) * 0.82 * (0.72 + 0.34 * weave + 0.03 * grain + 0.06 * blot)[..., None]
    save("rubber", "albedo", col)
    save("rubber", "normal", normals(weave * 3.2 + grain * 0.16, 0.8))
    save("rubber", "orm", np.stack([0.55 + 0.45 * weave, 0.80 + 0.04 * grain - 0.08 * weave, np.zeros((n, n))], -1))


def fabric():
    """Плотная стёганая ткань. 0,3 × 0,3 м."""
    n = 1024
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    a, b = x * 64, y * 64
    sa, sb = np.sin(np.pi * (a % 1)), np.sin(np.pi * (b % 1))
    weave = np.where((np.floor(a) + np.floor(b)) % 2 == 0, sa ** 0.7 * (0.75 + 0.25 * sb), sb ** 0.7 * (0.75 + 0.25 * sa))
    u, v = ((x + y) * 3) % 1, ((x - y) * 3) % 1
    seam = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
    puff = np.clip(seam * 2, 0, 1) ** 0.5
    stitch = (1 - step(0.004, 0.010, seam)) * (np.sin(x * np.pi * 192) > -0.3)
    thread = noise(n, 401, 1.0, 20, 300, (6, 1)) * 0.5 + noise(n, 402, 1.0, 20, 300, (1, 6)) * 0.5
    blot = noise(n, 403, 2.4, 1, 12)
    col = np.ones((n, n, 3)) * 0.90 * (0.62 + 0.30 * weave + 0.035 * thread + 0.05 * blot + 0.10 * puff)[..., None]
    col = mix(col, np.minimum(col * 1.35, 1), stitch)
    save("fabric", "albedo", col)
    save("fabric", "normal", normals(weave * 2.0 + puff * 26 + stitch * 1.5, 0.75))
    save("fabric", "orm", np.stack([(0.6 + 0.4 * weave) * (0.75 + 0.25 * puff), 0.94 - 0.05 * weave, np.zeros((n, n))], -1))


def foil():
    """Мятая экранно-вакуумная изоляция. 1 × 1 м."""
    n = 1024
    rng = np.random.default_rng(7)
    best = np.full((n, n), 1e9)
    tone, slope = np.zeros((n, n)), np.zeros((n, n))
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    warp = 0.02 * noise(n, 501, 2.5, 2, 20)
    for _ in range(90):
        px, py = rng.uniform(0, 1, 2)
        dx, dy = (x + warp - px + 0.5) % 1 - 0.5, (y - warp - py + 0.5) % 1 - 0.5
        d = np.hypot(dx, dy)
        g = rng.normal(0, 1, 2)
        m = d < best
        best = np.where(m, d, best)
        slope = np.where(m, (dx * g[0] + dy * g[1]) * 60, slope)
        tone = np.where(m, rng.uniform(-1, 1), tone)
    h = blur(slope, 2.0) + noise(n, 502, 2.2, 6, 120) * 2.4
    cav = np.clip((blur(h, 6) - h) * 0.16, 0, 1)
    col = np.ones((n, n, 3)) * (0.86 + 0.06 * blur(tone, 2) - 0.45 * cav)[..., None]
    save("foil", "albedo", col)
    save("foil", "normal", normals(h, 0.55))
    save("foil", "orm", np.stack([1 - cav * 0.5, 0.30 + 0.05 * tone + 0.25 * cav, np.ones((n, n))], -1))


def wear():
    """Маска потёртостей для шейдера деталей: R сколы, G царапины, B грязь, A зерно."""
    n = 1024
    scr = np.clip(scratches(n, 602, 70, 160) + scratches(n, 603, 160, 50) * 0.5, 0, 1)

    def unit(a):
        return np.clip(a / 6 + 0.5, 0, 1)
    save("wear", "mask", np.stack([unit(noise(n, 601, 1.5, 6, 200)), scr, unit(noise(n, 604, 2.3, 2, 40)), unit(noise(n, 605, 0.4, 40, 400))], -1))


def solar():
    """Солнечная батарея: 4 × 4 элемента с токосъёмными шинами. 1,2 × 1,2 м."""
    n = 1024
    c = (np.arange(n) + 0.5) / n * 4
    x, y = np.meshgrid(c, c)
    fx, fy = x % 1 - 0.5, y % 1 - 0.5
    inside = 1 - step(-0.008, 0.004, rrect(fx, fy, 0, 0, 0.47, 0.47, 0.09))
    bars = (1 - step(0.008, 0.014, np.minimum(np.abs(fx - 0.17), np.abs(fx + 0.17)))) * inside
    finger = (1 - step(0.10, 0.22, np.abs((fy * 26) % 1 - 0.5))) * inside * 0.45
    ids = np.random.default_rng(3).uniform(0, 1, (4, 4))[np.floor(y).astype(int), np.floor(x).astype(int)]
    crystal = noise(n, 701, 2.0, 6, 80)
    col = mix(np.array([0.055, 0.10, 0.27]), np.array([0.10, 0.12, 0.40]), ids) * (1 + 0.10 * crystal)[..., None]
    col = mix(np.array([0.62, 0.64, 0.66]), col, inside)
    col = mix(col, np.array([0.66, 0.70, 0.76]), np.clip(bars + finger * 0.35, 0, 1))
    h = inside * -1.2 + bars * 0.9 + finger * 0.2
    save("solar", "albedo", col)
    save("solar", "normal", normals(blur(h, 0.8) + crystal * 0.02, 0.9))
    save("solar", "orm", np.stack([1 - 0.35 * (1 - inside), 0.24 + 0.05 * ids + 0.35 * (1 - inside) + 0.15 * bars, 0.35 + 0.5 * bars], -1))


def soil():
    n = 512
    lump = noise(n, 801, 1.2, 8, 120)
    h = lump * 1.1 + noise(n, 802, 2.0, 3, 20) * 2.5
    cav = np.clip((blur(h, 4) - h) * 0.35, 0, 1)
    stones = step(1.9, 2.1, noise(n, 803, 1.0, 14, 60))
    col = mix(np.array([0.30, 0.20, 0.13]), np.array([0.13, 0.085, 0.055]), np.clip(0.5 + lump * 0.25, 0, 1))
    col = mix(col, np.array([0.55, 0.52, 0.47]), stones) * (1 - 0.6 * cav)[..., None]
    save("soil", "albedo", col)
    save("soil", "normal", normals(h + stones * 2.5, 0.8))
    save("soil", "orm", np.stack([1 - cav * 0.8, 0.95 - 0.25 * stones, np.zeros((n, n))], -1))


# =================================================================== растения
def leaves():
    """Три листа в ряд с прозрачностью: салат, базилик, перо лука."""
    w, h = 512, 1024
    out = [[], [], []]
    kinds = [(0.46, 0.055, (0.40, 0.66, 0.20), (0.74, 0.86, 0.48)),
             (0.34, 0.018, (0.19, 0.46, 0.16), (0.46, 0.68, 0.30)),
             (0.13, 0.0, (0.28, 0.56, 0.22), (0.56, 0.76, 0.34))]
    for k, (wide, wave, base, rib) in enumerate(kinds):
        x, t = np.meshgrid((np.arange(w) + 0.5) / w - 0.5, 1 - (np.arange(h) + 0.5) / h)   # t = 0 у основания
        prof = np.sin(np.pi * t ** (0.62 if k != 2 else 0.5)) ** (0.75 if k == 0 else 0.9)
        edge = wide * prof + wave * np.sin(t * 46 + np.sign(x) * 1.3) * prof * 0.6
        edge = np.maximum(edge, 0.022 * (1 - 0.6 * t) * (t < 0.16))
        sd = np.abs(x) - edge
        alpha = 1 - step(-0.004, 0.004, sd)
        side = np.abs(x)
        mid = np.exp(-(x / (0.016 * (1.1 - t))) ** 2)
        vein = np.abs(((t - side * 0.75) * (11 if k != 2 else 4)) % 1 - 0.5)
        veins = (1 - step(0.03, 0.085, vein)) * step(0.0, 0.04, side) * (0.8 if k != 2 else 0.2)
        puff = step(0.0, 0.35, vein)
        blot = noise((h, w), 900 + k, 2.2, 2, 30)
        col = np.array(base) * (1 + 0.10 * blot)[..., None]
        col = mix(col * 0.78, col * 1.12, puff * 0.7 + 0.3 * step(0.0, 0.2, -sd))
        col = mix(col, np.array(rib), np.clip(mid + veins * 0.55, 0, 1))
        col = mix(col, col * np.array([1.15, 1.06, 0.7]), (1 - step(0.0, 0.05, -sd)) * 0.6)
        if k == 0:
            col = mix(col, col * np.array([1.2, 1.15, 0.9]), step(0.55, 1.0, t))
        col = mix(np.array(base), col, alpha)           # цвет под прозрачностью, чтобы не было каймы
        out[0].append(np.dstack([np.clip(col, 0, 1), alpha]))
        out[1].append(normals(puff * 7 - mid * 9 + blot - veins * 2, 0.5, False))
        out[2].append(np.stack([0.7 + 0.3 * puff, 0.52 + 0.10 * puff - 0.05 * blot, np.zeros((h, w))], -1))
    for kind, parts in zip(("albedo", "normal", "orm"), out):
        save("leaves", kind, np.concatenate(parts, 1))


# ================================================================ светящееся
def lights():
    """Рассеиватель светильника с диодами (вдоль U 0,6 м) и стрелки направляющей (0,4 м)."""
    w, h = 1024, 256
    x, y = np.meshgrid((np.arange(w) + 0.5) / w, (np.arange(h) + 0.5) / h)
    led = ((x * 12) % 1 - 0.5) / 12 * 0.6
    hot = np.exp(-((led / 0.018) ** 2 + ((y - 0.5) * 0.12 / 0.030) ** 2))
    prism = 0.5 + 0.5 * np.cos(x * 2 * np.pi * 96)
    frame = step(0.0, 0.10, np.minimum(y, 1 - y))
    joint = step(0.0, 0.008, np.minimum(x, 1 - x))
    glow = (0.66 + 0.10 * prism + 0.30 * hot) * (0.35 + 0.65 * frame) * (0.15 + 0.85 * joint)
    save("light", "emission", np.repeat(glow[..., None], 3, -1))
    save("light", "normal", normals(prism * 1.1 + frame * -5 + joint * 4, 0.7))

    w, h = 512, 256
    x, y = np.meshgrid((np.arange(w) + 0.5) / w, (np.arange(h) + 0.5) / h * 2 - 1)
    a = (x * 2 + np.abs(y) * 0.28) % 1
    chev = step(0.10, 0.14, a) * (1 - step(0.46, 0.50, a)) * (1 - step(0.66, 0.72, np.abs(y)))
    rim = step(0.80, 0.86, np.abs(y)) * (1 - step(0.96, 1.0, np.abs(y)))
    glow = 0.10 + 0.90 * np.clip(chev + rim * 0.8, 0, 1)
    save("guide", "emission", np.repeat(glow[..., None], 3, -1))


def screen():
    """Экран стола биологии: снимок культуры, график роста и шкалы."""
    w, h, s = 1024, 614, 2
    img = Image.new("RGB", (w * s, h * s), (3, 16, 14))
    d = ImageDraw.Draw(img, "RGBA")
    g, soft, dim, amber = (110, 255, 140), (70, 200, 130), (24, 84, 62), (255, 190, 80)

    def b(*v):
        return tuple(int(q * s) for q in v)
    for i in range(0, w, 32):
        d.line(b(i, 0, i, h), fill=(20, 70, 52, 70), width=1)
        d.line(b(0, i, w, i), fill=(20, 70, 52, 70), width=1)
    d.rectangle(b(0, 0, w, 46), fill=(12, 60, 44))
    d.rounded_rectangle(b(20, 14, 250, 32), 9 * s, fill=g)
    for i in range(5):
        d.rounded_rectangle(b(w - 40 - 46 * i, 14, w - 10 - 46 * i, 32), 5 * s, fill=(soft if i else amber))
    # Снимок культуры.
    d.rounded_rectangle(b(24, 66, 424, 466), 14 * s, outline=soft, width=3 * s, fill=(4, 26, 20))
    rng = np.random.default_rng(11)
    for _ in range(62):
        a, r = rng.uniform(0, 2 * np.pi), 180 * np.sqrt(rng.uniform(0, 1))
        x, y, q = 224 + np.cos(a) * r, 266 + np.sin(a) * r, rng.uniform(7, 25)
        if np.hypot(x - 224, y - 266) + q > 190:
            continue
        c = amber if rng.uniform() < 0.12 else g
        d.ellipse(b(x - q, y - q, x + q, y + q), fill=c + (70,), outline=c + (220,), width=2 * s)
        d.ellipse(b(x - q * .3, y - q * .3, x + q * .3, y + q * .3), fill=c + (200,))
    d.ellipse(b(34, 76, 414, 456), outline=g, width=2 * s)
    d.line(b(224, 60, 224, 100), fill=amber, width=2 * s)
    d.line(b(224, 432, 224, 472), fill=amber, width=2 * s)
    # График роста.
    d.rounded_rectangle(b(448, 66, 1000, 300), 14 * s, outline=soft, width=3 * s)
    for k, c in enumerate([g, soft, amber]):
        pts = []
        for t in np.linspace(0, 1, 90):
            v = 1 / (1 + np.exp(-(t - 0.35 - 0.14 * k) * 11)) * (0.92 - 0.2 * k) + 0.02 * np.sin(t * 40 + k)
            pts.append(b(466 + t * 516, 284 - v * 196))
        if k == 0:
            d.polygon(pts + [b(982, 286), b(466, 286)], fill=(60, 220, 120, 45))
        d.line(pts, fill=c, width=4 * s, joint="curve")
    # Столбики, строки журнала, круговые шкалы.
    for i in range(14):
        v = 30 + 92 * abs(np.sin(i * 1.7)) * (0.6 + 0.4 * np.cos(i * 0.6))
        d.rectangle(b(456 + i * 19, 466 - v, 469 + i * 19, 466), fill=(amber if i == 9 else g))
    for i in range(6):
        d.rounded_rectangle(b(748, 332 + 23 * i, 748 + 252 * (0.45 + 0.55 * abs(np.cos(i * 2.1))), 343 + 23 * i), 5 * s, fill=(soft if i % 3 else g))
    for i in range(4):
        x = 24 + 250 * i
        d.rounded_rectangle(b(x, 492, x + 226, 590), 12 * s, fill=(8, 44, 34), outline=dim, width=2 * s)
        d.arc(b(x + 16, 506, x + 86, 576), 140, 400, fill=dim, width=9 * s)
        d.arc(b(x + 16, 506, x + 86, 576), 140, 210 + 45 * i, fill=(amber if i == 2 else g), width=9 * s)
        for j in range(3):
            d.rounded_rectangle(b(x + 104, 516 + 22 * j, x + 204 - 26 * j, 526 + 22 * j), 4 * s, fill=soft)
    a = np.asarray(img.resize((w, h), Image.LANCZOS), np.float64) / 255
    a = np.clip(a + 0.35 * ndi.gaussian_filter(a, (7, 7, 0)), 0, 1)
    save("screen_bio", "emission", a * (0.93 + 0.07 * np.cos(np.arange(h) * np.pi))[:, None, None])


def warning():
    """Ромб «высокое напряжение» для дверец шкафов: брус повёрнут на 45°, рисунок — навстречу."""
    n = 256
    c = (np.arange(n) + 0.5) / n - 0.5
    x, y = np.meshgrid(c, -c)
    edge = 0.5 - np.maximum(np.abs(x), np.abs(y))
    u, v = (x - y) / np.sqrt(2), (x + y) / np.sqrt(2)      # оси стены: вправо и вверх
    shape = Image.new("L", (n * 4, n * 4), 0)
    bolt = [(0.055, 0.30), (-0.135, -0.035), (-0.015, -0.035), (-0.065, -0.30), (0.135, 0.065), (0.015, 0.065)]
    ImageDraw.Draw(shape).polygon([((a + 0.5) * n * 4, (0.5 - b) * n * 4) for a, b in bolt], fill=255)
    flat = np.asarray(shape.resize((n, n), Image.LANCZOS), float) / 255
    mark = ndi.map_coordinates(flat, [(0.5 - v) * n - 0.5, (u + 0.5) * n - 0.5], order=1)
    ink = np.clip(mark + (1 - step(0.006, 0.014, np.abs(edge - 0.075))), 0, 1)
    blot = noise(n, 901, 2.0, 2, 30)
    col = mix(np.array([0.95, 0.70, 0.13]), np.array([0.07, 0.07, 0.08]), ink) * (1 + 0.03 * blot)[..., None]
    chip = step(1.3, 1.7, noise(n, 902, 1.5, 6, 60) * 0.7 + np.exp(-edge / 0.02) * 1.2)
    save("warning", "albedo", mix(col, np.array([0.55, 0.57, 0.60]), chip))


def photo():
    """Фотография на полке Марины: горы и солнце над морем."""
    w, h = 384, 288
    x, y = np.meshgrid(np.linspace(-1, 1, w), np.linspace(1, -0.5, h))
    col = mix(np.array([0.98, 0.72, 0.46]), np.array([0.36, 0.56, 0.80]), step(0.0, 1.0, y))
    sun = np.hypot(x - 0.35, (y - 0.38) * 0.8)
    col = mix(col, np.array([1.0, 0.95, 0.78]), 1 - step(0.12, 0.14, sun))
    col = mix(col, np.minimum(col * 1.25, 1), np.exp(-sun * 4) * 0.8)
    for seed, height, color in ((5, 0.32, (0.45, 0.50, 0.66)), (6, 0.14, (0.20, 0.30, 0.36))):
        top = height + noise((4, w), seed, 2.0, 1, 50)[0] * 0.06
        col = mix(col, np.array(color), 1 - step(-0.01, 0.01, y - top[None, :]))
    shine = np.exp(-((x - 0.35) / (0.12 + 0.3 * np.clip(-y, 0, 1))) ** 2) * (0.5 + 0.5 * np.sin(y * 160 + x * 9))
    sea = mix(np.array([0.16, 0.36, 0.46]), np.array([1.0, 0.85, 0.62]), np.clip(shine, 0, 1) * 0.8)
    col = np.where((y < 0)[..., None], sea, col)
    img = np.ones((h + 72, w + 40, 3)) * 0.93
    img[20:20 + h, 20:20 + w] = col
    save("photo", "albedo", img)


ALL = {
    "hull": lambda: atlas("hull", hull_cells(), 4),
    "floor": lambda: atlas("floor", floor_cells(), 2),
    "paint": paint, "metal": metal, "rubber": rubber, "fabric": fabric, "foil": foil, "wear": wear,
    "solar": solar, "soil": soil, "leaves": leaves, "lights": lights, "screen": screen, "warning": warning, "photo": photo,
}

if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    for name in sys.argv[1:] or ALL:
        ALL[name]()
