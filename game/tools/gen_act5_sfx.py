"""Звуки Акта V: шаги по мокрой грязи, лязг запертой решётки, скрежет и удар надгробной плиты, срыв с ограды, падение в грязь, хриплый выдох раненого, лёгкая дверь башенки, лом у решётки, хрип боли, рассветный ветер, ровное дыхание и тема титров. Чистый синтез, своя работа.

Офлайн-инструмент, в рантайм не входит. Нужны numpy и ffmpeg в PATH:
    python game/tools/gen_act5_sfx.py                      все звуки
    python game/tools/gen_act5_sfx.py dawn_wind calm_breath только названные
"""
import sys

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


def creak(t, rate, tones, decay):
    """Сухая петля: рывки трения, каждый звенит в дереве и железе. rate — рывков в секунду по времени."""
    phase = np.cumsum(rate) / SR
    ticks = np.flatnonzero(np.diff(np.floor(phase)) > 0)
    kicks = np.zeros(len(t))
    kicks[ticks] = duel.rng.uniform(0.55, 1.0, len(ticks))
    ring = time(0.05)
    body = sum(g * np.sin(2 * np.pi * f * ring) for f, g in tones) * np.exp(-ring * decay)
    size = len(t) + len(ring)
    return np.fft.irfft(np.fft.rfft(kicks, size) * np.fft.rfft(body, size), size)[:len(t)]


def turret_door_open():
    # Узкая створка поверх шума дождя: звонкий щелчок щеколды, плотный толчок доски, короткий низкий скрип дерева и петель. Без гула больших врат
    duel.rng = np.random.default_rng(83)
    t = time(1.5)
    latch = iron(t, ((1480, 1.0), (2630, 0.9), (4150, 0.6)), 26.0) + 1.0 * noise(t, 1800, 7000) * np.exp(-t * 80)
    second, on = after(t, 0.11)
    drop = on * (iron(second, ((1190, 1.0), (2240, 0.8), (3720, 0.5)), 22.0) + 0.8 * noise(t, 1500, 6000) * np.exp(-second * 70))
    push, on = after(t, 0.24)
    wood = on * (1.0 * np.sin(2 * np.pi * 148 * push) * np.exp(-push * 24) + 0.6 * np.sin(2 * np.pi * 296 * push) * np.exp(-push * 32) + 0.9 * noise(t, 320, 1700) * np.exp(-push * 34))
    at, on = after(t, 0.32)
    swell = on * np.clip(at / 0.08, 0, 1) * np.exp(-((at - 0.30) / 0.34) ** 2)
    rate = 52 + 70 * np.clip(at / 0.5, 0, 1) - 40 * np.clip((at - 0.5) / 0.4, 0, 1)
    hinge = creak(t, rate, ((640, 1.0), (1130, 1.0), (1870, 0.8), (2900, 0.45)), 60.0)
    plank = creak(t, rate * 0.5, ((235, 1.0), (410, 0.8)), 38.0)
    # Лёгкое насыщение: скрип и удары одинаково плотные
    return np.tanh(0.42 * (1.25 * latch + 1.0 * drop + 1.4 * wood + (0.72 * hinge + 0.5 * plank) * swell + 0.10 * noise(t, 500, 2600) * swell))


def loop(signal, cross):
    """Конец плавно перетекает в начало: петля без шва."""
    n = int(SR * cross)
    ramp = np.sqrt(np.linspace(0.0, 1.0, n))
    signal[:n] = signal[:n] * ramp + signal[-n:] * ramp[::-1]
    return signal[:-n]


def dawn_wind():
    # Петля: ровный мягкий ветер над полем и шорох сухой травы под ним
    duel.rng = np.random.default_rng(91)
    seconds, cross = 14.0, 2.0
    t = time(seconds + cross)
    gust = 0.62 + 0.38 * noise(t, 0.10, 0.45)
    air = noise(t, 130, 520) * gust
    high = noise(t, 480, 1300) * gust ** 2
    grass = noise(t, 2300, 6500) * np.maximum(noise(t, 0.5, 2.2), 0.0) * gust
    return loop(1.0 * air + 0.30 * high + 0.20 * grass, cross)


def calm_breath():
    # Петля одного дыхания: тихий вдох носом, долгий ровный выдох, пауза
    duel.rng = np.random.default_rng(97)
    t = time(5.6)
    inhale = np.sin(np.pi * np.clip((t - 0.15) / 1.5, 0, 1)) ** 1.4
    late = np.clip((t - 1.95) / 2.7, 0, 1)
    exhale = np.clip(late / 0.10, 0, 1) * (1 - late) ** 1.3
    return 0.42 * noise(t, 900, 2600) * inhale + 1.0 * noise(t, 380, 1250) * exhale + 0.22 * noise(t, 1500, 3400) * exhale


def crowbar_take():
    # Кованый лом снимают со скобы: короткий звон и тяжесть в ладони
    duel.rng = np.random.default_rng(103)
    t = time(0.9)
    ring = iron(t, ((388, 0.8), (1045, 1.0), (2030, 0.6), (3310, 0.3)), 9.0)
    grip, on = after(t, 0.13)
    return 0.8 * ring + 0.8 * noise(t, 700, 3600) * np.exp(-t * 60) + 0.7 * on * noise(t, 180, 900) * np.exp(-grip * 26)


def crowbar_strain():
    # Рычаг взят: решётка скрежещет в камне всё громче и выше, но не идёт
    duel.rng = np.random.default_rng(109)
    t = time(1.35)
    rise = np.clip(t / 1.15, 0, 1) ** 1.3
    metal = creak(t, 30 + 120 * rise, ((520, 1.0), (1340, 0.9), (2410, 0.65), (3650, 0.35)), 40.0)
    groan = np.sin(2 * np.pi * np.cumsum(148 + 74 * rise) / SR) * (0.5 + 0.5 * np.maximum(noise(t, 8, 26), 0.0))
    stone = noise(t, 260, 1500) * np.maximum(noise(t, 12, 40), 0.0)
    return (0.9 * metal + 0.5 * stone + 0.30 * groan) * (0.14 + 0.86 * rise)


def crowbar_slip():
    # Лом соскакивает с прута и через 0,42 с звонко бьёт о камни, подпрыгивает и ложится
    duel.rng = np.random.default_rng(113)
    t = time(1.9)
    snap = iron(t, ((912, 1.0), (1620, 0.8), (2740, 0.6), (4300, 0.3)), 11.0) + 1.0 * noise(t, 900, 5200) * np.exp(-t * 60)
    out = 0.75 * snap
    for at, gain in ((0.42, 1.0), (0.58, 0.55), (0.69, 0.30), (0.76, 0.16)):
        late, on = after(t, at)
        ring = iron(late, ((612, 0.7), (1705, 1.0), (3130, 0.8), (4870, 0.45)), 7.5 if at < 0.5 else 14.0)
        out += gain * on * (0.95 * ring + 0.9 * noise(t, 300, 2600) * np.exp(-late * 40))
    return out


def shoulder_pain():
    # Рана в плече открылась: резкий хрип сквозь зубы, срыв вдоха и тяжёлый долгий выдох
    duel.rng = np.random.default_rng(127)
    t = time(1.9)
    cry_at, on = after(t, 0.02)
    shape = on * np.clip(cry_at / 0.025, 0, 1) * np.exp(-np.maximum(cry_at - 0.26, 0) * 6.5)
    pitch = 112 + 58 * np.exp(-((cry_at - 0.08) / 0.09) ** 2) - 30 * np.clip(cry_at - 0.22, 0, 1)
    cry = voice(t, pitch, ((540, 170, 1.0), (1120, 210, 0.6), (2500, 380, 0.28)), 0.19)
    rasp = 0.5 + 0.5 * np.maximum(np.sin(2 * np.pi * 41 * t), 0.0)
    gasp = noise(t, 900, 3000) * np.exp(-((t - 0.70) / 0.09) ** 2)
    late, on = after(t, 0.90)
    out = on * np.clip(late / 0.09, 0, 1) * np.exp(-np.maximum(late - 0.15, 0) * 3.6)
    sigh = 0.9 * noise(t, 420, 1500) + 0.4 * noise(t, 1700, 3900) + 0.22 * voice(t, np.full(len(t), 88.0), ((460, 150, 1.0), (980, 190, 0.5)), 0.2)
    return (1.0 * cry * rasp + 0.40 * noise(t, 700, 3200) * rasp) * shape + 0.38 * gasp + 0.55 * sigh * out


def ring_time(t, at, seconds):
    """Время от удара at по кругу петли: хвост удара за её концом продолжается в начале."""
    return (t - at) % seconds


def credits_theme():
    # Петля титров, 52 с, стерео. Всё в ней периодично на длине петли, поэтому шва нет: тоны укладываются в неё целое число раз,
    # шум и эхо считаются по кругу. Орган и виолончель за стеной держат сдержанный ре минор, к концу терция уходит и остаётся открытая квинта
    seconds = 52.0
    t = time(seconds)
    turn = 2 * np.pi * t / seconds

    def swell(centre, half):
        # Голос приходит и уходит за half секунд по обе стороны от centre
        away = np.abs((t - centre + seconds / 2) % seconds - seconds / 2)
        return np.cos(np.clip(away / half, 0, 1) * np.pi / 2) ** 2

    # Нота, громкость, огибающая: басы стоят всегда, ре-минор дышит в начале, соль-минорная тень в середине, просветление в конце
    dawn = swell(42.0, 15.0)
    voices = (
        (73.42, 1.00, 0.86 + 0.14 * np.cos(turn)), (110.00, 0.62, 1.0 - 0.75 * swell(22.0, 9.0)), (146.83, 0.50, 0.80 + 0.20 * np.sin(turn)),
        (174.61, 0.40, swell(8.0, 13.0)), (220.00, 0.20, swell(6.0, 14.0)),
        (98.00, 0.55, swell(22.0, 10.0)), (233.08, 0.24, swell(22.0, 9.0)),
        (220.00, 0.34, dawn), (293.66, 0.26, dawn), (440.00, 0.10, swell(43.0, 11.0)),
    )

    channels = []
    for side in (0, 1):
        duel.rng = np.random.default_rng(131 + side)
        drone = np.zeros(len(t))
        for pitch, gain, shape in voices:
            voice_sum = np.zeros(len(t))
            for k in range(1, 9):
                for detune in (-0.0021, 0.0, 0.0017):
                    cycles = round(pitch * k * (1 + detune * (1 if side == 0 else -1)) * seconds)
                    voice_sum += np.sin(2 * np.pi * cycles / seconds * t + duel.rng.uniform(0, 2 * np.pi)) * np.exp(-pitch * k / 520) / k ** 0.9
            drone += gain * shape * voice_sum
        # Далёкий колокол: редкие обертоны, удар мягкий, басовой ноты почти нет
        bells = np.zeros(len(t))
        for at, gain in ((13.0, 0.8), (30.5, 0.6), (44.0, 1.0)):
            late = ring_time(t, at + 0.012 * side, seconds)
            for ratio, part, decay in ((1.0, 0.7, 0.30), (2.0, 1.0, 0.42), (2.4, 0.45, 0.60), (3.0, 0.40, 0.75), (4.0, 0.28, 1.1)):
                bells += gain * part * np.sin(2 * np.pi * 146.83 * ratio * late + ratio) * np.exp(-late * decay) * np.clip(late / 0.05, 0, 1)
        # noise() считает шум через спектр: его конец и так переходит в начало
        gust = 0.6 + 0.4 * noise(t, 0.08, 0.35)
        wind = noise(t, 150, 620) * gust + 0.25 * noise(t, 600, 1500) * gust ** 2
        # Свод: эхо по кругу, высокие гаснут первыми
        echo = duel.rng.standard_normal(len(t)) * np.exp(-t * 1.5)
        freq = np.fft.rfftfreq(len(t), 1 / SR)
        hall = np.fft.rfft(echo) * np.exp(-freq / 900)
        dry = drone / np.max(np.abs(drone)) + 0.17 * bells
        wet = np.fft.irfft(np.fft.rfft(dry) * hall, len(t))
        channels.append(0.62 * dry + 0.55 * wet / np.max(np.abs(wet)) + 0.20 * wind)
    return np.stack(channels, axis=1)


# Имя: генератор, громкость пика, гасить ли конец. У петель конец не гасят.
SOUNDS = {
    **{f"mud_step_{k}": (lambda k=k: mud_step(k), 0.80, True) for k in range(1, 5)},
    "grille_rattle": (grille_rattle, 0.88, True),
    "slab_drop": (slab_drop, 0.95, True),
    "fence_climb_pain": (fence_climb_pain, 0.92, True),
    "mud_fall": (mud_fall, 0.95, True),
    "tired_gasp": (tired_gasp, 0.72, True),
    "slab_drag": (slab_drag, 0.80, False),
    "turret_door_open": (turret_door_open, 0.74, True),
    "dawn_wind": (dawn_wind, 0.70, False),
    "calm_breath": (calm_breath, 0.60, True),
    "credits_theme": (credits_theme, 0.62, False),
    "crowbar_take": (crowbar_take, 0.72, True),
    "crowbar_strain": (crowbar_strain, 0.82, True),
    "crowbar_slip": (crowbar_slip, 0.92, True),
    "shoulder_pain": (shoulder_pain, 0.92, True),
}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        build, peak, fade_out = SOUNDS[name]
        save(name, build(), peak, fade_out)
