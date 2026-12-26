#!/usr/bin/env python3
"""Шорох пергамента для «Записей паломника»: assets/audio/journal_rustle.wav. Собственный синтез, без сторонних записей.

Запуск из корня репозитория: python game/tools/gen_journal_sfx.py
"""

import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "journal_rustle.wav")


def band(noise, low, high):
    spectrum = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(len(noise), 1.0 / SR)
    gain = 1.0 / (1.0 + (low / np.maximum(freqs, 1.0)) ** 4) / (1.0 + (freqs / high) ** 4)
    return np.fft.irfft(spectrum * gain, len(noise))


def main():
    rng = np.random.default_rng(1378)
    t = np.arange(int(SR * 0.62)) / SR
    # Лист идёт дугой: шелест нарастает и спадает, поверх него мелкий сухой хруст
    sweep = band(rng.standard_normal(len(t)), 900.0, 4200.0) * np.exp(-((t - 0.2) / 0.11) ** 2)
    settle = band(rng.standard_normal(len(t)), 260.0, 1500.0) * np.exp(-((t - 0.4) / 0.05) ** 2) * 0.9
    crackle = np.zeros(len(t))
    for start in rng.uniform(0.05, 0.42, 26):
        tail = np.maximum(t - start, 0.0)
        crackle += rng.uniform(0.2, 1.0) * rng.standard_normal(len(t)) * np.exp(-tail * 700.0) * (t >= start)
    samples = sweep / np.abs(sweep).max() + settle / np.abs(sweep).max() + band(crackle, 1200.0, 6000.0) * 0.45
    samples *= np.minimum(1.0, (t[-1] - t) / 0.05)
    samples = samples / np.abs(samples).max() * 0.7
    with wave.open(OUT, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes((samples * 32767.0).astype(np.int16).tobytes())


if __name__ == "__main__":
    main()
