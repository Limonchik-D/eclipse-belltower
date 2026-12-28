"""Звуки схватки на звоннице: скрежет крюка, рассекающий удар, падение колокола и удар о дно башни, скрип и треск дуба, из которого выдирают топор, излом настила, гул колокола без клина. Чистый синтез, своя работа.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и ffmpeg в PATH:
    python game/tools/gen_duel_sfx.py
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[1] / "assets/audio/ogg"
rng = np.random.default_rng(5)


def time(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(t, low, high):
    """Шум в полосе частот."""
    spectrum = np.fft.rfft(rng.standard_normal(len(t)))
    freq = np.fft.rfftfreq(len(t), 1 / SR)
    band = np.exp(-0.5 * (np.log(np.maximum(freq, 1.0) / np.sqrt(low * high)) / (np.log(high / low) / 2.2)) ** 2)
    out = np.fft.irfft(spectrum * band, len(t))
    return out / np.max(np.abs(out))


def bell(t, base, decay):
    """Большой колокол: негармонические призвуки, верхние гаснут первыми."""
    out = np.zeros(len(t))
    for ratio, gain, speed in ((0.5, 0.9, 0.6), (1.0, 1.0, 1.0), (1.19, 0.6, 1.3), (1.5, 0.45, 1.7), (2.0, 0.6, 2.1), (2.66, 0.35, 3.2), (3.01, 0.25, 4.0), (4.2, 0.2, 6.0)):
        beat = 1.0 + 0.12 * np.sin(2 * np.pi * (0.7 + ratio * 0.3) * t)
        out += gain * beat * np.sin(2 * np.pi * base * ratio * t + ratio) * np.exp(-t * speed * decay)
    return out


def tail(signal, delays, gains):
    out = np.concatenate([signal, np.zeros(int(SR * max(delays)) + 1)])
    for d, g in zip(delays, gains):
        shift = int(SR * d)
        out[shift:shift + len(signal)] += signal * g
    return out


def save(name, signal, peak, fade_out=True):
    signal = np.tanh(signal / np.max(np.abs(signal)) * 1.25)
    signal = signal / np.max(np.abs(signal)) * peak
    fade = min(len(signal) // 8, int(SR * 0.25))
    if fade_out:
        signal[-fade:] *= np.linspace(1.0, 0.0, fade)
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "s.wav"
        with wave.open(str(path), "wb") as file:
            file.setnchannels(1 if signal.ndim == 1 else signal.shape[1])
            file.setsampwidth(2)
            file.setframerate(SR)
            file.writeframes((signal * 32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(path), "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"{name}.ogg")], check=True)
    print("SFX", name, "%.2f с" % (len(signal) / SR))


def hook_scrape():
    t = time(0.55)
    grind = noise(t, 1800, 5200) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * (34 + 60 * t) * t)))
    ring = sum(np.sin(2 * np.pi * f * (1 + 0.10 * t) * t) for f in (1430, 2210, 3170)) / 3
    return (grind + 0.35 * ring) * np.clip(t / 0.35, 0, 1) ** 1.5 * np.clip((0.55 - t) / 0.08, 0, 1)


def wound_slash():
    t = time(0.95)
    whoosh = noise(t, 500, 2600) * np.exp(-((t - 0.07) / 0.045) ** 2)
    hit = t - 0.10
    on = hit >= 0
    hit = np.maximum(hit, 0)
    cut = noise(t, 1500, 7000) * np.exp(-hit * 26) * on
    thud = np.sin(2 * np.pi * (72 - 60 * hit) * hit) * np.exp(-hit * 11) * on
    wet = noise(t, 240, 900) * np.exp(-hit * 9) * (0.5 + 0.5 * np.sin(2 * np.pi * 21 * hit)) * on
    iron = sum(np.sin(2 * np.pi * f * hit) for f in (1180, 1990, 2870)) / 3 * np.exp(-hit * 7) * on
    return 0.6 * whoosh + 0.8 * cut + 1.4 * thud + 0.5 * wet + 0.35 * iron


def bell_fall():
    # Гул растёт, пока колокол летит: 1.9 с до дна
    t = time(1.95)
    grow = (t / 1.95) ** 1.6
    rumble = noise(t, 38, 170) * (0.25 + 0.75 * grow)
    wood = noise(t, 220, 1400) * np.exp(-t * 5.0) * (0.4 + 0.6 * (noise(t, 9, 30) > 0.1))
    hum = np.sin(2 * np.pi * (96 - 9 * t) * t) * grow + 0.6 * np.sin(2 * np.pi * (143 - 14 * t) * t) * grow
    rattle = noise(t, 1800, 4800) * (np.sin(2 * np.pi * 17 * t) > 0.72) * 0.35 * np.exp(-t * 1.1)
    return rumble + 0.9 * wood + 0.7 * hum + rattle


def bell_impact():
    t = time(8.5)
    boom = np.sin(2 * np.pi * (46 - 6 * np.minimum(t, 1.5)) * t) * np.exp(-t * 2.4)
    crash = noise(t, 300, 5200) * np.exp(-t * 9.0) + 0.5 * noise(t, 120, 900) * np.exp(-t * 2.8)
    return tail(1.0 * bell(t, 92.0, 0.52) + 1.6 * boom + 1.2 * crash, (0.11, 0.23, 0.41, 0.66), (0.38, 0.28, 0.20, 0.12))


def bell_hum():
    # Клин вылетел: бронза гудит сама, без удара. Тревожные биения близких тонов, железо мелко дребезжит
    t = time(6.0)
    swell = np.clip(t / 0.5, 0, 1) ** 1.5 * np.clip((6.0 - t) / 3.6, 0, 1) ** 1.3
    hum = sum(g * np.sin(2 * np.pi * f * t + f) for f, g in ((46.0, 1.0), (49.3, 0.9), (92.0, 0.8), (97.6, 0.7), (109.5, 0.5), (184.0, 0.3), (193.0, 0.28)))
    tremble = 0.72 + 0.28 * np.sin(2 * np.pi * (6.5 + 0.5 * np.sin(2 * np.pi * 0.4 * t)) * t)
    rattle = noise(t, 1300, 3600) * (np.sin(2 * np.pi * 19 * t) > 0.8) * np.exp(-t * 1.5)
    return hum * tremble * swell + 0.5 * noise(t, 40, 150) * swell + 0.45 * rattle


def cracks(t, moments, low, high, decay):
    """Треск волокон: короткие щелчки шума в заданные мгновения, каждый со своей силой."""
    out = np.zeros(len(t))
    for at, gain in moments:
        after = np.maximum(t - at, 0.0)
        out += gain * noise(t, low, high) * np.exp(-after * decay) * (t >= at)
    return out


def oak_strain():
    # Топор раскачивают: дуб скрипит всё чаще, дважды лопается волокно
    t = time(0.95)
    stick = np.maximum(np.sin(2 * np.pi * (26 + 44 * t) * t), 0.0) ** 6
    creak = noise(t, 260, 1500) * stick * np.clip(t / 0.25, 0, 1)
    return creak + cracks(t, ((0.30, 0.8), (0.60, 1.1)), 700, 4200, 42)


def axe_wrench():
    # Лезвие вырвано из столба: треск дуба и долгий звон стали по всей башне
    t = time(2.6)
    crack = cracks(t, ((0.0, 1.0), (0.05, 0.8), (0.12, 0.5), (0.21, 0.3)), 300, 5200, 24)
    knock = np.sin(2 * np.pi * (118 - 40 * np.minimum(t, 0.5)) * t) * np.exp(-t * 13)
    on = t >= 0.06
    ring = sum(g * np.sin(2 * np.pi * f * t + f) * np.exp(-t * d) for f, g, d in ((1246, 1.0, 1.7), (1262, 0.7, 1.9), (2790, 0.6, 2.6), (4415, 0.35, 4.2), (6120, 0.18, 6.5))) * on
    return tail(1.1 * crack + 1.2 * knock + 0.42 * ring, (0.17, 0.34), (0.22, 0.12))


def deck_break():
    # Двенадцать кусков настила лопаются разом и осыпаются в колодец
    t = time(1.9)
    moments = [(0.0, 1.0), (0.02, 0.9)] + [(float(a), float(g)) for a, g in zip(np.sort(rng.uniform(0.04, 0.95, 16)), np.linspace(0.75, 0.15, 16))]
    boom = np.sin(2 * np.pi * (74 - 22 * np.minimum(t, 1.0)) * t) * np.exp(-t * 6.0)
    return tail(cracks(t, moments, 260, 4600, 30) + 1.5 * boom + 0.4 * noise(t, 120, 700) * np.exp(-t * 3.5), (0.13, 0.29), (0.3, 0.16))


if __name__ == "__main__":
    save("hook_scrape", hook_scrape(), 0.80)
    save("wound_slash", wound_slash(), 0.95)
    save("bell_fall", bell_fall(), 0.90)
    save("bell_impact", bell_impact(), 0.98)
    save("oak_strain", oak_strain(), 0.70)
    save("axe_wrench", axe_wrench(), 0.95)
    save("deck_break", deck_break(), 0.96)
    save("bell_hum", bell_hum(), 0.92)
