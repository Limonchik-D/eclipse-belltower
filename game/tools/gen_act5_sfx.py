"""Звуки Акта V: шаги по мокрой грязи, лязг запертой решётки, скрежет и удар надгробной плиты, срыв с ограды, падение в грязь, хриплый выдох раненого. Чистый синтез, своя работа.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и ffmpeg в PATH:
    python game/tools/gen_act5_sfx.py
"""
import numpy as np

import gen_duel_sfx as duel
from gen_duel_sfx import SR, cracks, noise, save, tail, time


def after(t, at):
    return np.maximum(t - at, 0.0), t >= at


def mud_step(seed):
    # Каблук входит в жижу, потом она отпускает подошву с чмоканьем
    duel.rng = np.random.default_rng(100 + seed)
    pull_at = 0.20 + 0.035 * seed
    t = time(0.62)
    thud = np.sin(2 * np.pi * (78 - 5 * seed - 60 * np.minimum(t, 0.3)) * t) * np.exp(-t * 24)
    squash = noise(t, 260, 1500) * np.exp(-((t - 0.045) / 0.045) ** 2)
    late, on = after(t, pull_at)
    # Пузырьки: частота ползёт вверх, пока подошва отрывается
    suck = noise(t, 420, 1900) * np.exp(-late * 17) * on * (0.4 + 0.6 * np.sin(2 * np.pi * (30 + 95 * late) * late) ** 2)
    drops = cracks(t, [(pull_at + 0.05 + 0.055 * k, 0.30 - 0.07 * k) for k in range(3)], 1700, 5200, 85)
    return 1.15 * thud + 0.85 * squash + 0.62 * suck + 0.5 * drops


def iron(t, tones, decay):
    return sum(g * np.sin(2 * np.pi * f * t + f) * np.exp(-t * decay * (0.7 + f / 3000)) for f, g in tones)


def grille_rattle():
    # Решётку трясут: прутья бьют о раму, замок подпрыгивает на дужке
    duel.rng = np.random.default_rng(21)
    t = time(1.35)
    out = np.zeros(len(t))
    for at, gain in ((0.0, 1.0), (0.13, 0.6), (0.27, 0.95), (0.41, 0.5), (0.56, 0.38)):
        late, on = after(t, at)
        out += gain * on * (0.55 * iron(late, ((312, 0.8), (847, 1.0), (1386, 0.7), (2294, 0.45), (3518, 0.25)), 9.0) + 1.0 * noise(t, 900, 4800) * np.exp(-late * 55) + 0.7 * np.sin(2 * np.pi * 96 * late) * np.exp(-late * 26))
    lock, on = after(t, 0.33)
    return tail(out + 0.4 * on * iron(lock, ((1920, 1.0), (4120, 0.6)), 15.0), (0.09, 0.19), (0.22, 0.12))


def slab_drag():
    # Петля: камень скребёт по гравию и вязнет в грязи. Конец плавно перетекает в начало
    duel.rng = np.random.default_rng(33)
    seconds, cross = 3.2, 0.5
    t = time(seconds + cross)
    slow = 0.62 + 0.38 * noise(t, 3, 9)
    grit = noise(t, 700, 3400) * np.maximum(noise(t, 14, 48), 0.0) ** 0.7
    body = noise(t, 70, 260) * (0.7 + 0.3 * noise(t, 6, 16))
    slop = noise(t, 280, 900) * np.maximum(noise(t, 5, 14), 0.0)
    out = (0.75 * grit + 1.2 * body + 0.7 * slop) * slow
    n = int(SR * cross)
    ramp = np.sqrt(np.linspace(0.0, 1.0, n))
    out[:n] = out[:n] * ramp + out[-n:] * ramp[::-1]
    return out[:-n]


def slab_drop():
    # Плита ложится на цоколь: низкий удар, крошка, шлепок грязи
    duel.rng = np.random.default_rng(41)
    t = time(1.5)
    boom = np.sin(2 * np.pi * (62 - 24 * np.minimum(t, 0.7)) * t) * np.exp(-t * 7.5)
    knock = noise(t, 180, 1300) * np.exp(-t * 30)
    second, on = after(t, 0.085)
    clack = noise(t, 420, 2300) * np.exp(-second * 38) * on
    grit = cracks(t, [(0.16 + 0.07 * k, 0.28 * 0.8 ** k) for k in range(9)], 1400, 5200, 60)
    return tail(1.8 * boom + 1.1 * knock + 0.8 * clack + 0.5 * grit + 0.5 * noise(t, 200, 700) * np.exp(-t * 10), (0.11, 0.23), (0.25, 0.13))


def voice(t, pitch, formants, rough):
    """Сдавленный голос: гортанный тон через резонансы рта, с хрипом."""
    phase = 2 * np.pi * np.cumsum(pitch * (1 + rough * noise(t, 18, 70))) / SR
    out = np.zeros(len(t))
    for k in range(1, 30):
        f = pitch * k
        gain = sum(g * np.exp(-((f - at) / width) ** 2) for at, width, g in formants)
        out += gain / k ** 0.35 * np.sin(phase * k)
    return out / np.max(np.abs(out))


def fence_climb_pain():
    # Рвётся ткань, прут скрежещет и отпускает, герой давит крик сквозь зубы
    duel.rng = np.random.default_rng(57)
    t = time(1.7)
    rip = noise(t, 1500, 6200) * np.exp(-((t - 0.10) / 0.075) ** 2) * (0.35 + 0.65 * (np.sin(2 * np.pi * 88 * t) > 0))
    late, on = after(t, 0.07)
    bar = on * iron(late, ((421, 1.0), (1160, 0.8), (2075, 0.5), (3340, 0.25)), 4.2)
    cry_at, on = after(t, 0.16)
    shape = on * np.clip(cry_at / 0.05, 0, 1) * np.exp(-np.maximum(cry_at - 0.22, 0) * 5.2)
    pitch = 118 + 62 * np.exp(-((cry_at - 0.13) / 0.12) ** 2) - 26 * np.clip(cry_at - 0.3, 0, 1)
    cry = voice(t, pitch, ((560, 170, 1.0), (1150, 210, 0.6), (2550, 380, 0.30)), 0.10)
    hiss = noise(t, 1600, 5200) * on * np.exp(-((cry_at - 0.62) / 0.24) ** 2)
    return 0.9 * rip + 0.42 * bar + 1.0 * cry * shape + 0.16 * noise(t, 900, 3200) * shape + 0.22 * hiss


def mud_fall():
    # Тело падает в грязь плашмя, воздух выбит из груди, брызги осыпаются вокруг
    duel.rng = np.random.default_rng(63)
    t = time(1.6)
    body = np.sin(2 * np.pi * (66 - 30 * np.minimum(t, 0.5)) * t) * np.exp(-t * 11)
    slap = noise(t, 240, 1700) * np.exp(-t * 17)
    second, on = after(t, 0.12)
    limbs = (noise(t, 200, 1100) * np.exp(-second * 21) + 0.6 * np.sin(2 * np.pi * 84 * second) * np.exp(-second * 24)) * on
    spatter = cracks(t, [(0.15 + float(d), float(g)) for d, g in zip(np.sort(duel.rng.uniform(0, 0.6, 14)), np.linspace(0.42, 0.10, 14))], 1200, 4800, 70)
    air, on = after(t, 0.05)
    breath = noise(t, 500, 1900) * on * np.exp(-((air - 0.12) / 0.09) ** 2)
    return 1.6 * body + 1.0 * slap + 0.8 * limbs + 0.45 * spatter + 0.35 * breath


def tired_gasp():
    # Попытка побежать: короткий хриплый выдох сквозь зубы, без голоса, только хрип на дне
    duel.rng = np.random.default_rng(71)
    t = time(0.75)
    shape = np.clip(t / 0.035, 0, 1) * np.exp(-np.maximum(t - 0.10, 0) * 6.0)
    air = 0.9 * noise(t, 620, 1500) + 0.55 * noise(t, 1900, 4200)
    rasp = 0.55 + 0.45 * np.maximum(np.sin(2 * np.pi * (46 - 22 * t) * t), 0.0)
    groan = voice(t, 96 - 20 * t, ((480, 150, 1.0), (1020, 190, 0.5)), 0.16)
    return (air * rasp + 0.34 * groan) * shape


if __name__ == "__main__":
    for number in range(1, 5):
        save(f"mud_step_{number}", mud_step(number), 0.80)
    save("grille_rattle", grille_rattle(), 0.88)
    save("slab_drop", slab_drop(), 0.95)
    save("fence_climb_pain", fence_climb_pain(), 0.92)
    save("mud_fall", mud_fall(), 0.95)
    save("tired_gasp", tired_gasp(), 0.72)
    save("slab_drag", slab_drag(), 0.80, fade_out=False)
