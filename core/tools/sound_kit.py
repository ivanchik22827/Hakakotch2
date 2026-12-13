"""Общие инструменты нарезки и синтеза звука для chapters/*/tools/build_sounds.py.

Звук — массив [кадры, каналы] с частотой SR. Громкость — приблизительные LUFS.
"""
import sys

import numpy as np
import soundfile as sf
from scipy.ndimage import uniform_filter
from scipy.signal import butter, fftconvolve, istft, resample_poly, sosfilt, sosfiltfilt, stft

SR = 44100


def load(folder, prefix, t0=0.0, t1=None, mono=False):
    """Отрезок записи, имя которой начинается с prefix."""
    path = next(f for f in folder.glob(prefix + "*") if f.suffix != ".import")
    sr = sf.info(path).samplerate
    x, _ = sf.read(path, start=int(t0 * sr), stop=None if t1 is None else int(t1 * sr), always_2d=True)
    if mono:
        x = x.mean(1, keepdims=True)
    if sr != SR:
        x = resample_poly(x, SR, sr, axis=0)
    return x


def band(x, low=None, high=None, order=4):
    """Фильтр без сдвига фазы: срез вдвое мягче по order, зато без звона на щелчках."""
    half = max(1, order // 2)
    if low:
        x = sosfiltfilt(butter(half, low, "hp", fs=SR, output="sos"), x, axis=0)
    if high:
        x = sosfiltfilt(butter(half, high, "lp", fs=SR, output="sos"), x, axis=0)
    return x


def denoise(x, depth_db, over=1.6):
    """Приглушает ровный шум записи не сильнее depth_db. Порог у каждой частоты свой."""
    low = 10 ** (-depth_db / 20)
    out = np.zeros_like(x)
    for c in range(x.shape[1]):
        _, _, s = stft(x[:, c], SR, nperseg=2048, noverlap=1536)
        mag = np.abs(s)
        smooth = uniform_filter(mag, (3, 5))
        floor = np.percentile(smooth, 30, axis=1, keepdims=True)
        gain = np.clip((smooth / (floor * over + 1e-12)) ** 2 - 1.0, 0.0, 1.0)
        gain = uniform_filter(low + (1 - low) * gain, (3, 5))
        _, y = istft(s * gain, SR, nperseg=2048, noverlap=1536)
        out[:, c] = np.pad(y, (0, max(0, len(x) - len(y))))[: len(x)]
    return out


def fade(x, start=0.01, end=0.05):
    x = x.copy()
    a, b = int(start * SR), int(end * SR)
    if a:
        x[:a] *= np.sin(np.linspace(0, np.pi / 2, a))[:, None] ** 2
    if b:
        x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b))[:, None] ** 2
    return x


def loop(x, seconds):
    """Конец плавно переходит в начало, громкость на стыке не проседает."""
    n = int(seconds * SR)
    k = np.linspace(0, np.pi / 2, n)[:, None]
    body = x[: len(x) - n].copy()
    body[:n] = body[:n] * np.sin(k) + x[len(x) - n:] * np.cos(k)
    return body


def lufs(x):
    """Приблизительная громкость: самый громкий отрезок 0,4 с и среднее."""
    y = sosfilt(butter(2, 60, "hp", fs=SR, output="sos"), x, axis=0)
    y = y + 0.58 * sosfilt(butter(1, 1500, "hp", fs=SR, output="sos"), y, axis=0)
    p = (y ** 2).sum(1)
    w = int(0.4 * SR)
    if len(p) < w:
        p = np.pad(p, (0, w - len(p)))
    c = np.cumsum(np.r_[0.0, p])
    b = (c[w:] - c[:-w]) / w
    return 10 * np.log10(b.mean() + 1e-12) - 0.69, 10 * np.log10(b.max() + 1e-12) - 0.69


def level(x, target, peak=-1.5, loudest=False):
    """Доводит до громкости target. Пики выше peak скругляет, а не срезает."""
    x = x * 10 ** ((target - lufs(x)[1 if loudest else 0]) / 20)
    top = 10 ** (peak / 20)
    knee = top * 0.6
    over = np.abs(x) > knee
    x[over] = np.sign(x[over]) * (knee + (top - knee) * np.tanh((np.abs(x[over]) - knee) / (top - knee)))
    return x


def calm(x, over_db=5.0):
    """Придерживает внезапные громкие места фона: всё, что выше обычного на over_db, вчетверо тише."""
    w = int(0.15 * SR)
    env = np.sqrt(np.convolve((x ** 2).sum(1), np.ones(w) / w, "same") + 1e-12)
    over = np.maximum(0, 20 * np.log10(env / np.median(env)) - over_db)
    return x * (10 ** (-0.75 * over / 20))[:, None]


def noise(seconds, rng, channels=1):
    return rng.standard_normal((int(seconds * SR), channels))


def timeline(seconds):
    return np.arange(int(seconds * SR)) / SR


def space(x, seconds, dark=2500.0, wet=0.3, seed=1):
    """Лёгкое эхо открытого места."""
    rng = np.random.default_rng(seed)
    t = timeline(seconds)[:, None]
    ir = noise(seconds, rng, 2) * np.exp(-t * 6.9 / seconds)
    ir = band(ir, 180, dark)
    ir /= np.sqrt((ir ** 2).sum(0))
    dry = np.pad(x, ((0, len(ir)), (0, 0)))
    if dry.shape[1] == 1:
        dry = np.repeat(dry, 2, axis=1)
    return dry + wet * fftconvolve(dry, ir, axes=0)[: len(dry)]


def swing(n, rng, seconds, low, high):
    """Медленные случайные волны от low до high, по кругу, чтобы петля не прыгала."""
    points = max(4, int(n / SR / seconds))
    v = rng.uniform(low, high, points)
    k = np.arange(n) / n * points
    i = k.astype(int)
    f = 0.5 - 0.5 * np.cos(np.pi * (k - i))
    return (v[i % points] * (1 - f) + v[(i + 1) % points] * f)[:, None]


def save(x, path):
    """Пишет .ogg (Vorbis) или .wav (16 бит) по расширению и печатает громкость."""
    assert np.isfinite(x).all() and np.abs(x).max() <= 1.0, path.name
    path.parent.mkdir(exist_ok=True)
    if path.suffix == ".ogg":
        with sf.SoundFile(path, "w", SR, x.shape[1], format="OGG", subtype="VORBIS", compression_level=0.45) as f:
            for i in range(0, len(x), SR):      # большим куском libsndfile падает
                f.write(x[i: i + SR])
    else:
        sf.write(path, x, SR, subtype="PCM_16")
    avg, top = lufs(x)
    print(f"{path.name:22s} {len(x) / SR:6.2f} с  {x.shape[1]} кан.  средняя {avg:6.1f}  громкий миг {top:6.1f}"
          f"  пик {20 * np.log10(np.abs(x).max()):5.1f}  {path.stat().st_size // 1024} КБ")


def build(sounds, folder, names):
    """sounds: имя файла -> функция. names — что собрать, пусто — всё."""
    sys.stdout.reconfigure(encoding="utf-8")
    for name, make in sounds.items():
        if not names or name.split(".")[0] in names:
            save(make(), folder / name)
