#!/usr/bin/env python3
"""Synthesize atmospheric dark fantasy gothic WAV sound effects for Eclipse Belltower.

Шаги, гром и погребальный колокол теперь живые записи: их нарезает tools/cut_audio.py.
"""

import os
import wave
import numpy as np

SR = 22050
OUT_DIR = "/workspace/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)


def save_wav(filename, samples):
    path = os.path.join(OUT_DIR, filename)
    peak = np.max(np.abs(samples))
    if peak > 0.0001:
        samples = samples / peak * 0.88
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"Saved {path} ({len(samples)/SR:.2f}s)")


def add_cavern_reverb(sig, delays_ms=(37, 73, 119, 181, 257, 349), gains=(0.45, 0.36, 0.28, 0.22, 0.16, 0.11)):
    max_d = int(max(delays_ms) * SR / 1000)
    out = np.zeros(len(sig) + max_d + int(SR * 0.4), dtype=np.float64)
    out[: len(sig)] += sig
    for d_ms, g in zip(delays_ms, gains):
        d = int(d_ms * SR / 1000)
        # Low-pass dampen each echo slightly
        echo = sig * g
        echo = np.convolve(echo, np.ones(5) / 5.0, mode="same")
        out[d : d + len(echo)] += echo
    return out


def make_lantern_sfx():
    rng = np.random.default_rng(7)
    # Lantern OPEN: rusty metallic hinge squeak + sharp iron latch click
    dur = 0.42
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    squeak_freq = 1650.0 + 520.0 * np.sin(2 * np.pi * 6.5 * t) + 380.0 * t
    squeak = (
        np.sin(2 * np.pi * squeak_freq * t) * 0.35
        + np.sin(2 * np.pi * squeak_freq * 2.03 * t) * 0.15
    ) * np.exp(-((t - 0.12) ** 2) / (2 * 0.055 ** 2))
    # Metallic latch clink at t=0.22
    t2 = np.maximum(0.0, t - 0.21)
    latch = (
        np.sin(2 * np.pi * 2450.0 * t2)
        + 0.7 * np.sin(2 * np.pi * 3810.0 * t2)
        + 0.5 * rng.standard_normal(len(t))
    ) * np.exp(-t2 * 45.0) * (t >= 0.21)
    save_wav("lantern_open.wav", add_cavern_reverb(squeak + latch * 0.8, (35, 79), (0.22, 0.12)))

    # Lantern CLOSE: heavy iron shutter slam + rattle
    dur_c = 0.38
    tc = np.linspace(0, dur_c, int(SR * dur_c), endpoint=False)
    slam = (
        np.sin(2 * np.pi * 290.0 * tc) * 0.7
        + np.sin(2 * np.pi * 920.0 * tc) * 0.45
        + np.sin(2 * np.pi * 2180.0 * tc) * 0.35
        + rng.standard_normal(len(tc)) * 0.55
    ) * np.exp(-tc * 24.0)
    t_rattle = np.maximum(0.0, tc - 0.09)
    rattle = (np.sin(2 * np.pi * 1740.0 * t_rattle) + 0.5 * rng.standard_normal(len(tc))) * np.exp(-t_rattle * 35.0) * (tc >= 0.09) * 0.45
    save_wav("lantern_close.wav", add_cavern_reverb(slam + rattle, (41, 89), (0.25, 0.14)))


def make_water_drip():
    dur = 0.30
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Classic rising bubble-pitch water droplet
    freq = 950.0 + 1400.0 * (1.0 - np.exp(-t * 32.0))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    drop = np.sin(phase) * np.exp(-t * 28.0)
    reverbed = add_cavern_reverb(drop, (65, 138, 225, 340, 480), (0.48, 0.36, 0.25, 0.17, 0.10))
    save_wav("water_drip.wav", reverbed)


def make_lever_and_gate():
    rng = np.random.default_rng(77)
    # Lever pull: heavy iron ratchet clanks
    dur_l = 0.85
    tl = np.linspace(0, dur_l, int(SR * dur_l), endpoint=False)
    sig_l = np.zeros_like(tl)
    for click_t, pitch in [(0.05, 420), (0.22, 390), (0.39, 440), (0.58, 260)]:
        dt = np.maximum(0.0, tl - click_t)
        mask = tl >= click_t
        sig_l += (
            np.sin(2 * np.pi * pitch * dt) * 0.6
            + np.sin(2 * np.pi * pitch * 2.7 * dt) * 0.4
            + rng.standard_normal(len(tl)) * 0.45
        ) * np.exp(-dt * 28.0) * mask
    save_wav("lever_pull.wav", add_cavern_reverb(sig_l))

    # Heavy iron portcullis gate grinding open (3.6 seconds)
    dur_g = 3.6
    tg = np.linspace(0, dur_g, int(SR * dur_g), endpoint=False)
    raw_n = rng.standard_normal(len(tg))
    low_rumble = np.convolve(raw_n, np.ones(28) / 28.0, mode="same")
    # Metallic scrape resonance
    scrape = (
        np.sin(2 * np.pi * (88.0 + 18.0 * np.sin(2 * np.pi * 1.9 * tg)) * tg) * 0.45
        + np.sin(2 * np.pi * (215.0 + 45.0 * np.sin(2 * np.pi * 3.1 * tg)) * tg) * 0.25
        + np.convolve(raw_n, np.ones(6) / 6.0, mode="same") * 0.5
    )
    # Rhythmic chain rattle pulses
    chain_pulse = 0.55 + 0.45 * np.sin(2 * np.pi * 5.2 * tg)
    env_g = np.minimum(1.0, tg / 0.25) * np.minimum(1.0, (dur_g - tg) / 0.45)
    sig_g = (low_rumble * 1.8 + scrape * chain_pulse * 0.75) * env_g
    # Final heavy thud when gate locks at top
    dt_end = np.maximum(0.0, tg - 3.15)
    thud = (np.sin(2 * np.pi * 65.0 * dt_end) + 0.5 * raw_n) * np.exp(-dt_end * 12.0) * (tg >= 3.15) * 1.2
    save_wav("gate_grind.wav", add_cavern_reverb(sig_g + thud))


if __name__ == "__main__":
    make_lantern_sfx()
    make_water_drip()
    make_lever_and_gate()
    print("All SFX generated successfully.")
