"""Нарезка живых исходников из assets_raw/audio/ в готовые .ogg для игры.

Офлайн-инструмент, в рантайм не входит. Нужны ffmpeg в PATH и numpy.
Запуск из любой папки:
    python game/tools/cut_audio.py                 все звуки
    python game/tools/cut_audio.py lever_pull      только названные
Точки реза заданы в секундах исходника. Громкость выравнивается по самым громким 100 мс (one-shot)
или по средней громкости (петли), чтобы новые звуки встали на место прежних без правки баланса.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "assets_raw" / "audio"
OUT = ROOT / "game" / "assets" / "audio" / "ogg"
PEAK_LIMIT_DB = -1.0

THUNDER = "97757__duophonic__thunder-fp33-2xb3-stereo_25-05-2010.flac"
STEPS = "бетонные шаги.mp3"
WIND = "ветер глухой гул.mp3"
RAIN = "storm_rain.mp3"
HEAVY_STEPS = "Медленые глухие шаги для большого существа.mp3"
DOOR_OPEN = "Открытие двери.mp3"
# Записи ElevenLabs, тариф Starter: коммерческие права, квитанция в assets_raw/licenses/. Всё, что сделано из ElevenLabs, режется только отсюда
COMMERCIAL = "elevenlabs_commercial/"
BELL_PATROL_1 = COMMERCIAL + "bellringer_bell_patrol_1.wav"
BELL_PATROL_2 = COMMERCIAL + "bellringer_bell_patrol_2.wav"
BELL_PATROL_3 = COMMERCIAL + "bellringer_bell_patrol_3.wav"
BELL_ALERT = COMMERCIAL + "bellringer_bell_alert.wav"
KILL_STRIKE = COMMERCIAL + "kill_bell_strike.wav"
PORTCULLIS = COMMERCIAL + "portcullis_raise.wav"
CHAIN_STRAIN = COMMERCIAL + "seal_chain_strain.wav"
SHUTTER = COMMERCIAL + "lantern_shutter.wav"
CHAIN_BREAK = COMMERCIAL + "novice_chain_break.wav"
PLEA = COMMERCIAL + "novice_plea_chains.wav"
DEATH_CRY = COMMERCIAL + "novice_death_cry.wav"
GRILLE_BREAK = COMMERCIAL + "novice_grille_break.wav"
NOVICE_BREATH = COMMERCIAL + "novice_breath_loop.wav"
CRYPT = COMMERCIAL + "crypt_ambience.wav"
BREATH = "мужское дыхание.mp3"

# Шаги Звонаря и ветер — почти чистый саб-бас ниже 150 Гц: на обычных колонках их не слышно, а фильтру
# «за камнем» нечего срезать. Поднимаем живые средние частоты самой записи, которые лежат высоко над её шумом.
FILTERS = {
    HEAVY_STEPS: "bass=f=120:g=-34:t=q:w=0.6,treble=f=350:g=28:t=q:w=0.5",
    WIND: "bass=f=90:g=-8,treble=f=400:g=16:t=q:w=0.6",
    # Острые щелчки удара не давали поднять его до громкости прежнего звука смерти
    KILL_STRIKE: "alimiter=level_in=12dB:limit=0.88:attack=1:release=60:level=disabled",
    # Гул крипты лежит ниже 150 Гц и гуляет на 15 дБ: поднята середина, перепады сжаты
    CRYPT: "bass=f=70:g=-5,treble=f=300:g=12:t=q:w=0.6,acompressor=threshold=-42dB:ratio=2.5:attack=300:release=1500",
    # Жестяная заслонка масляного фонаря. Выше 5 кГц в записи шипение, которое и звучало бы электричеством: срезано, тело жести поднято
    SHUTTER: "lowpass=f=5200,lowpass=f=7500,equalizer=f=420:t=q:w=0.8:g=4",
    # Первые звенья тише рывка на 20–30 дБ: компрессор делает их слышными с начала удержания
    CHAIN_STRAIN: "acompressor=threshold=-42dB:ratio=2.2:attack=5:release=150",
}

# имя, исходник, каналы, начало, конец, вход мс, выход мс, громкость дБ
ONE_SHOTS = [
    ("thunder_1", THUNDER, 2, 5.86, 12.80, 4, 2200, -11.0),
    ("thunder_2", THUNDER, 2, 237.96, 243.40, 4, 1800, -11.0),
    ("thunder_3", THUNDER, 2, 298.10, 302.90, 4, 1600, -11.0),
    ("thunder_4", THUNDER, 2, 122.56, 130.00, 4, 2600, -11.0),
    ("stair_door_open", DOOR_OPEN, 1, 0.00, 2.70, 8, 250, -14.0),
    # С 1.65 с: на 2.00 с, как в имени исходника, срезалось начало удара
    ("stair_door_close", "Закрытие двери с 02сек.mp3", 1, 1.65, 3.00, 8, 120, -14.0),
    ("funeral_bell", "Далекий глубокий резонанс церковного колокола.mp3", 1, 0.08, 4.43, 5, 500, -11.5),
    ("player_step_1", STEPS, 1, 15.092, 15.499, 3, 70, -19.0),
    ("player_step_2", STEPS, 1, 59.199, 59.626, 3, 70, -19.0),
    ("player_step_3", STEPS, 1, 5.072, 5.458, 3, 70, -19.0),
    ("player_step_4", STEPS, 1, 26.149, 26.562, 3, 70, -19.0),
    ("player_step_5", STEPS, 1, 2.556, 2.939, 3, 70, -19.0),
    ("player_step_6", STEPS, 1, 43.104, 43.497, 3, 70, -19.0),
    ("bellringer_step_1", HEAVY_STEPS, 1, 0.105, 1.060, 5, 300, -8.0),
    ("bellringer_step_2", HEAVY_STEPS, 1, 1.100, 2.060, 5, 300, -8.0),
    ("bellringer_step_3", HEAVY_STEPS, 1, 2.100, 3.060, 5, 300, -8.0),
    ("bellringer_step_4", HEAVY_STEPS, 1, 3.105, 4.060, 5, 300, -8.0),
    ("bellringer_step_5", HEAVY_STEPS, 1, 4.105, 5.060, 5, 300, -8.0),
    # Рез по главному удару: до него в исходниках тишина и возня с колоколом.
    # Тише синтезированных звонов прототипа: энергия в 4–6 кГц, где слух острее
    ("bellringer_bell_1", BELL_PATROL_1, 1, 3.755, 5.200, 3, 450, -12.0),
    ("bellringer_bell_2", BELL_PATROL_2, 1, 1.825, 3.250, 3, 400, -12.0),
    ("bellringer_bell_3", BELL_PATROL_3, 1, 1.248, 2.700, 3, 400, -12.0),
    # В исходнике серия ударов. Взят последний, с чистым хвостом: тревога должна звучать одним ударом
    ("bellringer_bell_alert", BELL_ALERT, 1, 2.895, 4.150, 2, 350, -8.0),
    # Сцена смерти: до 1.30 с в исходнике тишина, удар обязан прийтись в кадр удара
    ("kill_bell_strike", KILL_STRIKE, 2, 1.303, 3.250, 2, 600, -4.0),
    # Послушник. Рывок цепи обязан прийтись в кадр срыва замка
    ("novice_chain_break", CHAIN_BREAK, 1, 0.803, 4.270, 2, 500, -8.0),
    # Четыре крика, последний самый громкий: на нём срывается решётка
    ("novice_plea_chains", PLEA, 1, 1.262, 4.460, 8, 160, -12.0),
    # Крик обрывается на полной громкости: дальше его накрывает удар чугуна
    ("novice_death_cry", DEATH_CRY, 1, 1.300, 2.780, 6, 45, -10.0),
    # Железо рвётся сразу: до 2.01 с в исходнике только шорох, хвост — осыпающиеся прутья
    ("novice_grille_break", GRILLE_BREAK, 1, 2.012, 3.700, 3, 450, -9.0),
    # Решётка идёт вверх 3.6 с: последний громкий перебор храповика кончается вместе с подъёмом
    ("portcullis_raise", PORTCULLIS, 1, 2.220, 6.350, 40, 420, -12.5),
    # Штурвал Розы: мерный храповик и сплошной скрежет, оба короче секунды
    ("rose_wheel_turn_1", PORTCULLIS, 1, 1.00, 1.70, 5, 180, -13.0),
    ("rose_wheel_turn_2", PORTCULLIS, 1, 2.95, 3.60, 5, 180, -13.0),
    # Штурвалы заклинены: одиночный лязг той же решётки
    ("rose_wheel_lock", PORTCULLIS, 1, 4.13, 4.46, 2, 120, -8.0),
    # Засов упёрся: рывок натянутой цепи
    ("gate_lock_jam", CHAIN_STRAIN, 1, 2.795, 3.400, 3, 160, -10.0),
    # Заслонка фонаря: крючок отпустил, жесть повернулась на петлях и щёлкнула об упор
    ("lantern_open", SHUTTER, 1, 2.880, 3.240, 2, 130, -18.5),
    # Заслонка захлопнулась: глухой хлопок жести, крючок сел на место
    ("lantern_close", SHUTTER, 1, 3.500, 3.800, 2, 110, -17.5),
    # Прут снят с камня: одиночный лязг из начала той же записи
    ("prybar_take", CHAIN_STRAIN, 1, 1.06, 1.46, 3, 160, -13.0),
    # Цепь фонаря в главном меню: три коротких перебора звеньев
    ("menu_chain_1", CHAIN_STRAIN, 1, 0.50, 0.98, 25, 200, -16.0),
    ("menu_chain_2", CHAIN_STRAIN, 1, 1.83, 2.24, 25, 180, -16.0),
    ("menu_chain_3", CHAIN_STRAIN, 1, 3.06, 3.54, 25, 200, -16.0),
    # Всхлип под репликами Послушника: два вдоха из его же дыхания
    ("novice_gasp_1", NOVICE_BREATH, 1, 0.78, 1.48, 12, 250, -15.0),
    ("novice_gasp_2", NOVICE_BREATH, 1, 8.60, 9.30, 12, 250, -15.0),
    # Мысль ГГ: один выдох
    ("thought_breath", BREATH, 1, 3.180, 4.150, 60, 350, -24.0),
    # Пробуждение в Крипте: самый тяжёлый вдох записи
    ("wake_breath", BREATH, 1, 8.550, 9.450, 25, 260, -16.0),
    # Зов Послушника вслед: два первых крика
    ("novice_call_out", PLEA, 1, 1.262, 2.720, 6, 220, -11.0),
]

# Звуки под длину действия в игре, склеенные из кусков одной записи.
# имя, исходник, куски (начало, конец), кроссфейд с, вход мс, выход мс, громкость дБ
JOINED = [
    # Рычаг лебёдки: железо трётся в гнезде, собачка храповика встаёт на зуб
    ("lever_pull", PORTCULLIS, [(5.36, 5.86), (4.13, 4.46)], 0.03, 25, 150, -9.0),
    # Лебёдка Крипты без клина: барабан провернулся и через 0.3 с сорвался назад
    ("winch_slip", PORTCULLIS, [(1.40, 1.72), (4.13, 4.48)], 0.05, 4, 160, -9.0),
    # Брус засова ползёт и бьёт в упор
    ("gate_lock_open", PORTCULLIS, [(2.50, 3.06), (4.13, 4.48)], 0.05, 5, 140, -9.0),
    # «Венец Капелл»: цепи сорвались, рычаги разом бьют вверх. Последний лязг — упор рукоятей
    ("chapel_levers_reset", PORTCULLIS, [(4.50, 5.24), (4.13, 4.50)], 0.05, 4, 200, -7.0),
    # Печать держат 2.2 с. Первым звякает лязг с конца записи, паузы вырезаны, самый сильный рывок приходится на срыв печати
    ("seal_chain_strain", CHAIN_STRAIN, [(3.59, 3.80), (0.18, 1.22), (1.66, 2.28), (2.40, 3.04)], 0.06, 5, 120, -14.0),
]

# имя, исходник, каналы, начало, длина петли, кроссфейд с, громкость дБ, "mean" или "peak"
LOOPS = [
    ("nave_wind", WIND, 2, 18.0, 26.0, 4.0, -20.0, "mean"),
    # Ливень над крышей Акта IV. Ровный по громкости, поэтому кроссфейд длинный
    ("storm_rain", RAIN, 2, 3.0, 52.0, 5.0, -18.0, "mean"),
    # Стык приходится на паузу между выдохом и вдохом, внутри четыре полных цикла
    ("player_breath", BREATH, 1, 2.20, 11.10, 0.12, -20.0, "peak"),
    # Стык на тишине между вдохами
    ("novice_breath", NOVICE_BREATH, 1, 2.36, 4.84, 0.10, -20.0, "peak"),
    # Гул крипты. Хвост записи затихает, кроссфейд прячет его под начало
    ("crypt_ambience", CRYPT, 2, 0.30, 15.0, 4.0, -20.0, "mean"),
]

# Ветер за закрытой дверью: та же петля нефа, у которой толстый дуб срезал всё выше этой частоты
DOOR_WIND_CUTOFF_HZ = 320
DOOR_WIND_DB = -20.0

# Погребальный колокол, каким его слышно из Крипты: камень срезал верх, остался гул
FAR_BELL_CUTOFF_HZ = 600
FAR_BELL_DB = -15.0


def load(name: str, channels: int) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(RAW / name), "-af", FILTERS.get(name, "anull"), "-f", "f32le", "-ac", str(channels), "-ar", str(SR), "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).astype(np.float64)


def loudest_db(x: np.ndarray, window: float = 0.1) -> float:
    n = min(int(SR * window), len(x))
    power = np.cumsum(np.insert((x ** 2).mean(1), 0, 0.0))
    return 10 * np.log10(((power[n:] - power[:-n]) / n).max())


def gain_to(x: np.ndarray, target_db: float, measured_db: float) -> np.ndarray:
    x = x * 10 ** ((target_db - measured_db) / 20)
    peak = 20 * np.log10(np.abs(x).max())
    return x * 10 ** (min(0.0, PEAK_LIMIT_DB - peak) / 20)


def save(name: str, x: np.ndarray, quality: int = 5) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", str(x.shape[1]), "-ar", str(SR), "-i", "-",
         "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
         "-c:a", "libvorbis", "-q:a", str(quality), str(OUT / f"{name}.ogg")],
        input=x.astype(np.float32).tobytes(), check=True)
    print(f"{name}.ogg  {len(x) / SR:.2f} с")


def check_single_hit(name: str, x: np.ndarray) -> None:
    """Шаг — один удар в самом начале. Удар во второй половине значит, что в вырезку попал соседний шаг."""
    if "step" not in name:
        return
    split = len(x) // 2
    if np.abs(x[split:]).max() > np.abs(x[:split]).max() * 0.35:
        raise ValueError(f"{name}: в хвосте второй удар, проверьте точки реза")


def shape_ends(x: np.ndarray, fade_in_ms: float, fade_out_ms: float) -> None:
    n_in, n_out = int(SR * fade_in_ms / 1000), int(SR * fade_out_ms / 1000)
    x[:n_in] *= np.linspace(0, 1, n_in)[:, None]
    x[-n_out:] *= (np.cos(np.linspace(0, np.pi, n_out)) * 0.5 + 0.5)[:, None]


def cut_one_shot(name, source, channels, start, end, fade_in_ms, fade_out_ms, target_db) -> None:
    x = load(source, channels)[int(start * SR):int(end * SR)]
    x = x - x.mean(0)
    check_single_hit(name, x)
    shape_ends(x, fade_in_ms, fade_out_ms)
    save(name, gain_to(x, target_db, loudest_db(x)))


def cut_joined(name, source, pieces, fade, fade_in_ms, fade_out_ms, target_db) -> None:
    source_x = load(source, 1)
    k = int(fade * SR)
    t = np.linspace(0, np.pi / 2, k)[:, None]
    x = np.zeros((0, 1))
    for start, end in pieces:
        piece = source_x[int(start * SR):int(end * SR)].copy()
        if len(x) > 0:
            piece[:k] = x[-k:] * np.cos(t) + piece[:k] * np.sin(t)
            x = x[:-k]
        x = np.concatenate([x, piece])
    x = x - x.mean(0)
    shape_ends(x, fade_in_ms, fade_out_ms)
    save(name, gain_to(x, target_db, loudest_db(x)))


def cut_loop(name, source, channels, start, length, fade, target_db, mode) -> None:
    """Хвост за концом петли подмешивается в её начало: последний сэмпл переходит в первый без скачка."""
    n, k = int(length * SR), int(fade * SR)
    x = load(source, channels)[int(start * SR):int(start * SR) + n + k]
    x = x - x.mean(0)
    t = np.linspace(0, np.pi / 2, k)[:, None]
    loop = x[:n].copy()
    loop[:k] = x[:k] * np.sin(t) + x[n:n + k] * np.cos(t)
    measured = loudest_db(loop) if mode == "peak" else 10 * np.log10((loop ** 2).mean())
    # Выше качество — точнее стык после сжатия
    save(name, gain_to(loop, target_db, measured), 8)


def cut_door_wind() -> None:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-stream_loop", "1", "-i", str(OUT / "nave_wind.ogg"),
         "-af", f"lowpass=f={DOOR_WIND_CUTOFF_HZ},lowpass=f={DOOR_WIND_CUTOFF_HZ}", "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
        capture_output=True, check=True).stdout
    twice = np.frombuffer(raw, np.float32).reshape(-1, 1).astype(np.float64)
    # Второй проход петли: фильтр уже разогнан, поэтому стык остаётся бесшовным
    loop = twice[len(twice) // 2:]
    save("stair_door_wind", gain_to(loop, DOOR_WIND_DB, 10 * np.log10((loop ** 2).mean())), 8)


def cut_far_bell() -> None:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(OUT / "funeral_bell.ogg"),
         "-af", f"apad=pad_dur=1.6,lowpass=f={FAR_BELL_CUTOFF_HZ},lowpass=f={FAR_BELL_CUTOFF_HZ},aecho=0.8:0.5:210|470|830:0.42|0.28|0.17",
         "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
        capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 1).astype(np.float64)
    shape_ends(x, 12, 1400)
    save("funeral_bell_far", gain_to(x, FAR_BELL_DB, loudest_db(x)))


def cut_through_stone(name: str, source: str, lowpass_hz: float, tail_sec: float, target_db: float) -> None:
    """Готовый звук издалека: камень срезал верх, рукав собора дал эхо."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(OUT / f"{source}.ogg"),
         "-af", f"apad=pad_dur={tail_sec},lowpass=f={lowpass_hz},aecho=0.8:0.6:140|310|560:0.45|0.32|0.2",
         "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
        capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 1).astype(np.float64)
    shape_ends(x, 8, tail_sec * 800)
    save(name, gain_to(x, target_db, loudest_db(x)))


# Звук из готового звука режется последним. Засов башни: один рычаг сдвинул его на ступень, три верных сняли совсем
DERIVED = {
    "stair_door_wind": cut_door_wind,
    "funeral_bell_far": cut_far_bell,
    "tower_bolt_shift": lambda: cut_through_stone("tower_bolt_shift", "gate_lock_open", 520.0, 1.2, -9.0),
    "tower_bolt_release": lambda: cut_through_stone("tower_bolt_release", "portcullis_raise", 620.0, 1.8, -7.0),
}

if __name__ == "__main__":
    wanted = sys.argv[1:]
    for items, cut in ((ONE_SHOTS, cut_one_shot), (LOOPS, cut_loop), (JOINED, cut_joined)):
        for item in items:
            if not wanted or item[0] in wanted:
                cut(*item)
    for name, cut in DERIVED.items():
        if not wanted or name in wanted:
            cut()
