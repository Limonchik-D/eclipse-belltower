"""Базовые звуки: заслонка фонаря, капли в Крипте, пульс, удар под кадром-вспышкой, лопнувшая цепь Печати, створы Ворот Средокрестия. Чистый синтез, своя работа.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и ffmpeg в PATH:
    python game/tools/gen_core_sfx.py                       все звуки
    python game/tools/gen_core_sfx.py water_drip chain_snap только названные
"""
import sys

import numpy as np

import gen_duel_sfx as duel
from gen_act5_sfx import after, creak, iron
from gen_duel_sfx import SR, cracks, noise, save, tail, time

# Частоты и сила призвуков: кованая собачка, звено толстой цепи
PAWL = ((268, 0.7), (611, 1.0), (1090, 0.7), (1975, 0.4), (3320, 0.2))
LINK = ((1480, 0.6), (2610, 1.0), (4170, 0.8), (6890, 0.55), (9750, 0.3))


def knock(t, at, pitch, drop, decay):
    """Глухой толчок: тон падает по высоте и быстро гаснет."""
    late, on = after(t, at)
    phase = pitch * late - drop * (late - (1 - np.exp(-late * 30)) / 30)
    return on * np.sin(2 * np.pi * phase) * np.exp(-late * decay) * np.clip(late / 0.003, 0, 1)


def click(t, at, tones, decay, low, high):
    """Металл о металл: щелчок касания и короткий звон."""
    late, on = after(t, at)
    return on * (iron(late, tones, decay) / len(tones) + 0.5 * noise(t, low, high) * np.exp(-late * 190))


def tick(t, at, low, high, decay):
    """Сухой щелчок: полоса шума без тона, фронт полмиллисекунды."""
    late, on = after(t, at)
    return on * noise(t, low, high) * np.exp(-late * decay) * np.clip(late / 0.0005, 0, 1)


def scrape(t, start, end, low, high):
    """Жесть шоркает по пазу: шероховатый шум, который цепляется рывками."""
    grain = np.maximum(noise(t, 60, 260), 0.0) ** 0.7
    return noise(t, low, high) * grain * np.clip((t - start) / 0.008, 0, 1) * np.clip((end - t) / 0.015, 0, 1)


def lantern_open():
    # Защёлка отпускает, заслонка легко проходит по пазу и щёлкает об упор
    duel.rng = np.random.default_rng(701)
    t = time(0.20)
    out = 0.55 * tick(t, 0.006, 2600, 9500, 420) + 0.34 * scrape(t, 0.018, 0.112, 2600, 8200)
    return out + tick(t, 0.112, 1900, 8800, 230) + 0.45 * tick(t, 0.112, 850, 1900, 150)


def lantern_close():
    # Короткий ход и глухой удар в паз, защёлка садится следом
    duel.rng = np.random.default_rng(702)
    t = time(0.16)
    out = 0.26 * scrape(t, 0.0, 0.040, 1300, 4200) + tick(t, 0.040, 750, 3600, 250)
    return out + 0.75 * tick(t, 0.040, 280, 900, 130) + 0.34 * tick(t, 0.072, 1500, 5200, 380)


def water_drip():
    # Капля и брызга: пузырёк воздуха звенит с подъёмом тона, камень Крипты отвечает
    duel.rng = np.random.default_rng(704)
    t = time(0.55)
    out = np.zeros(len(t))
    for at, pitch, gain, decay in ((0.010, 1120, 1.0, 34), (0.098, 1560, 0.42, 48), (0.171, 1890, 0.17, 60)):
        late, on = after(t, at)
        out += gain * on * np.sin(2 * np.pi * pitch * (late + 1.5 * late ** 2)) * np.exp(-late * decay) * np.clip(late / 0.002, 0, 1)
        out += 0.10 * gain * on * noise(t, 2600, 7800) * np.exp(-late * 260)
    echo = tail(out, (0.067, 0.113, 0.181, 0.274, 0.397, 0.55), (0.15, 0.12, 0.10, 0.07, 0.045, 0.028))
    # Дальние отражения глуше прямого звука
    soft = np.convolve(echo, np.hanning(24) / np.hanning(24).sum(), "same")
    n = len(out)
    echo[n:] = soft[n:]
    return echo


def beat(t, at, pitch, gain):
    """Удар сердца изнутри груди: низкий толчок, плоть над ним, чтобы пульс слышали и маленькие динамики."""
    late, _ = after(t, at)
    chest = noise(t, 70, 190) * np.exp(-late * 26) * np.clip(late / 0.012, 0, 1)
    return gain * (knock(t, at, pitch, 14, 12) + 0.34 * knock(t, at, pitch * 2.05, 30, 21) + 0.22 * chest)


def heartbeat_pulse():
    # Петля на один удар сердца: «тук-тук» и тишина. Края нулевые, шва не слышно
    duel.rng = np.random.default_rng(705)
    t = time(1.20)
    return (beat(t, 0.03, 62, 1.0) + beat(t, 0.33, 55, 0.85)) * np.clip((1.18 - t) / 0.12, 0, 1)


def flash_pulse():
    # Один резкий удар под кадром-вспышкой: хлопок крови в ушах и провал вниз
    duel.rng = np.random.default_rng(706)
    t = time(0.72)
    slap = noise(t, 110, 420) * np.exp(-t * 44) * np.clip(t / 0.002, 0, 1)
    return knock(t, 0.0, 78, 36, 8.5) + 0.40 * knock(t, 0.0, 104, 40, 17) + 0.42 * slap


def chain_snap():
    # Звено лопается от натяжения, конец цепи хлещет по камню, обрывки осыпаются
    duel.rng = np.random.default_rng(707)
    t = time(1.70)
    crack = noise(t, 1600, 15000) * np.exp(-t * 95)
    # Натянутое железо отпустило: тон срывается вниз
    whip = np.sin(2 * np.pi * (820 * t + 900 * (1 - np.exp(-t * 16)) / 16)) * np.exp(-t * 13)
    out = 1.5 * crack + 1.6 * iron(t, LINK, 4.6) / len(LINK) + 0.35 * whip + 0.42 * knock(t, 0.0, 105, 30, 20)
    for k, at in enumerate((0.17, 0.26, 0.33, 0.42, 0.49, 0.60, 0.74, 0.93)):
        pitch = duel.rng.uniform(0.72, 1.18)
        out += 0.62 * 0.80 ** k * click(t, at, tuple((f * pitch, g) for f, g in LINK), 15, 2200, 12000)
    return tail(out, (0.071, 0.153, 0.262), (0.17, 0.11, 0.07))


def belltower_door_open():
    # Створы идут 3.6 с: петли стонут, кованый низ волочится по плитам, в конце удар об упор
    duel.rng = np.random.default_rng(708)
    t = time(3.9)
    swing = np.clip(t / 0.35, 0, 1) * np.clip((3.62 - t) / 0.30, 0, 1)
    slow = 0.65 + 0.35 * noise(t, 0.8, 3.5)
    rumble = noise(t, 30, 130) * swing * slow
    drag = noise(t, 240, 1500) * np.maximum(noise(t, 9, 32), 0.0) ** 0.8 * swing
    groan = np.zeros(len(t))
    for start, length, pitch in ((0.10, 1.35, 1.0), (1.30, 1.05, 0.84), (2.25, 1.25, 1.12)):
        rate = 21 + 9 * np.sin(2 * np.pi * 0.33 * (t - start))
        body = creak(t, rate, tuple((f * pitch, g) for f, g in ((176, 1.0), (342, 0.9), (655, 0.55), (1310, 0.25))), 70)
        groan += body / np.max(np.abs(body)) * np.sin(np.pi * np.clip((t - start) / length, 0, 1)) ** 1.2
    out = 0.72 * rumble + 0.62 * drag + 0.62 * groan
    out += 0.6 * knock(t, 0.0, 74, 28, 9) + 0.35 * click(t, 0.02, PAWL, 9, 500, 3000)
    out += 0.75 * knock(t, 3.55, 62, 24, 10) + 0.30 * click(t, 3.55, PAWL, 9, 400, 2600)
    return tail(out, (0.13, 0.29, 0.47), (0.24, 0.16, 0.10))


# Имя: генератор, громкость пика, гасить ли конец. У петли конец не гасят.
SOUNDS = {
    "lantern_open": (lantern_open, 0.88, True),
    "lantern_close": (lantern_close, 0.88, True),
    "water_drip": (water_drip, 0.80, True),
    "heartbeat_pulse": (heartbeat_pulse, 0.70, False),
    "flash_pulse": (flash_pulse, 0.74, True),
    "chain_snap": (chain_snap, 0.80, True),
    "belltower_door_open": (belltower_door_open, 0.62, True),
}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        build, peak, fade_out = SOUNDS[name]
        save(name, build(), peak, fade_out)
