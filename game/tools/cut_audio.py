"""Нарезка живых исходников из assets_raw/audio/ в готовые .ogg для игры.

Офлайн-инструмент, в рантайм не входит. Нужны ffmpeg в PATH и numpy.
Запуск из любой папки: python game/tools/cut_audio.py
Точки реза заданы в секундах исходника. Громкость выравнивается по самым громким 100 мс (one-shot)
или по средней громкости (петли), чтобы новые звуки встали на место прежних без правки баланса.
"""
import subprocess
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
BELL = "bellringer_bell/"
BELL_PATROL_1 = BELL + "для патруля Звонаря/Single_heavy_rusted__#1-1798042044461.wav"
BELL_PATROL_2 = BELL + "для патруля Звонаря/Single_heavy_rusted__#2-1798042044463.wav"
BELL_PATROL_3 = BELL + "для патруля Звонаря/Single_heavy_rusted__#3-1798042044464.wav"
BELL_SOFT = BELL + "Тихий приглушённый звонлязг при ходьбе/Soft_muffled_metalli_#2-1798042187322.wav"
BELL_ALERT = BELL + "Loud_harsh_aggressiv_#4-1798042325291.wav"
PORTCULLIS = "portcullis_raise.wav"
KILL_STRIKE = "kill_bell_strike.wav"
CHAIN_STRAIN = "seal_chain_strain.wav"
BREATH = "мужское дыхание.mp3"

# Шаги Звонаря и ветер — почти чистый саб-бас ниже 150 Гц: на обычных колонках их не слышно, а фильтру
# «за камнем» нечего срезать. Поднимаем живые средние частоты самой записи, которые лежат высоко над её шумом.
FILTERS = {
    HEAVY_STEPS: "bass=f=120:g=-34:t=q:w=0.6,treble=f=350:g=28:t=q:w=0.5",
    WIND: "bass=f=90:g=-8,treble=f=400:g=16:t=q:w=0.6",
    # Острые щелчки удара не давали поднять его до громкости прежнего звука смерти
    KILL_STRIKE: "alimiter=level_in=11dB:limit=0.88:attack=1:release=60:level=disabled",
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
    # Рез по главному удару: до него в исходниках слышна возня с колоколом.
    # Тише прежних синтезированных звонов: энергия новых в 4–6 кГц, где слух острее
    ("bellringer_bell_1", BELL_PATROL_1, 1, 1.590, 2.870, 3, 350, -12.0),
    ("bellringer_bell_2", BELL_PATROL_2, 1, 1.450, 2.870, 3, 350, -12.0),
    ("bellringer_bell_3", BELL_PATROL_3, 1, 1.710, 2.870, 3, 350, -12.0),
    ("bellringer_bell_soft", BELL_SOFT, 1, 1.640, 2.870, 5, 350, -18.0),
    # В исходнике два удара. Взят второй, громкий: тревога должна звучать одним ударом
    ("bellringer_bell_alert", BELL_ALERT, 1, 1.895, 2.870, 2, 250, -8.0),
    # Сцена смерти: до 0.94 с в исходнике только гул, удар обязан прийтись в кадр удара
    ("kill_bell_strike", KILL_STRIKE, 2, 0.940, 2.880, 2, 600, -4.0),
    # Послушник. До 1.48 с в исходнике только шум, рывок цепи обязан прийтись в кадр срыва замка
    ("novice_chain_break", "novice_chain_break.wav", 1, 1.480, 4.950, 2, 500, -8.0),
    # Крик и лязг: два всплеска, третий в исходнике обрезан концом файла
    ("novice_plea_chains", "novice_plea_chains.wav", 1, 1.470, 4.440, 8, 160, -12.0),
    # Крик обрывается на полной громкости: дальше его накрывает удар чугуна
    ("novice_death_cry", "novice_death_cry.wav", 1, 2.080, 3.560, 6, 45, -10.0),
    # Железо рвётся сразу: до 2.00 с в исходнике только шорох, хвост — осыпающиеся прутья
    ("novice_grille_break", "novice_grille_break.wav", 1, 1.990, 3.600, 3, 450, -9.0),
    # Штурвал Розы: два разных скрежета из подъёма решётки, оба короче секунды
    ("rose_wheel_turn_1", PORTCULLIS, 1, 0.02, 0.72, 5, 180, -13.0),
    ("rose_wheel_turn_2", PORTCULLIS, 1, 1.15, 1.80, 5, 180, -13.0),
    # Штурвалы заклинены: последний лязг той же решётки
    ("rose_wheel_lock", PORTCULLIS, 1, 2.55, 2.88, 2, 120, -8.0),
    # Засов упёрся: рывок натянутой цепи
    ("gate_lock_jam", CHAIN_STRAIN, 1, 1.36, 1.95, 3, 160, -10.0),
    # Прут снят с камня: одиночный лязг из середины той же записи
    ("prybar_take", CHAIN_STRAIN, 1, 0.77, 1.18, 3, 160, -13.0),
    # Всхлип под репликами Послушника: два вдоха из его же дыхания
    ("novice_gasp_1", "novice_breath_loop.wav", 1, 0.05, 0.98, 12, 300, -15.0),
    ("novice_gasp_2", "novice_breath_loop.wav", 1, 3.62, 4.70, 12, 300, -15.0),
    # Мысль ГГ: один выдох
    ("thought_breath", BREATH, 1, 3.180, 4.150, 60, 350, -24.0),
    # Пробуждение в Крипте: самый тяжёлый вдох записи
    ("wake_breath", BREATH, 1, 8.550, 9.450, 25, 260, -16.0),
    # Крик Послушника вслед: первый всплеск, до лязга цепи
    ("novice_call_out", "novice_plea_chains.wav", 1, 1.480, 2.620, 6, 220, -11.0),
]

# Звуки под длину действия в игре, склеенные из кусков одной записи.
# имя, исходник, куски (начало, конец), кроссфейд с, вход мс, выход мс, громкость дБ
JOINED = [
    # Решётка идёт вверх 3.6 с, исходник короче. Громкий лязг с 2.64 с приходится на упор решётки
    ("portcullis_raise", PORTCULLIS, [(0.00, 2.30), (1.04, 2.88)], 0.30, 40, 220, -12.5),
    # Лебёдка Крипты без клина: барабан провернулся и сорвался назад
    ("winch_slip", PORTCULLIS, [(1.04, 1.36), (2.50, 2.88)], 0.05, 4, 160, -9.0),
    # Брус засова ползёт и бьёт в упор
    ("gate_lock_open", PORTCULLIS, [(0.04, 0.60), (2.52, 2.88)], 0.05, 5, 140, -9.0),
    # «Венец Капелл»: цепи сорвались, рычаги разом бьют вверх. Последний лязг — упор рукоятей
    ("chapel_levers_reset", PORTCULLIS, [(1.04, 1.80), (2.50, 2.88)], 0.05, 4, 200, -7.0),
    # Печать держат 2.2 с. Первым звякает хвост записи, рывок с 1.77 с приходится на срыв печати
    ("seal_chain_strain", CHAIN_STRAIN, [(2.26, 2.72), (0.00, 2.00)], 0.06, 5, 120, -14.0),
]

# имя, исходник, каналы, начало, длина петли, кроссфейд с, громкость дБ, "mean" или "peak"
LOOPS = [
    ("nave_wind", WIND, 2, 18.0, 26.0, 4.0, -20.0, "mean"),
    # Ливень над крышей Акта IV. Ровный по громкости, поэтому кроссфейд длинный
    ("storm_rain", RAIN, 2, 3.0, 52.0, 5.0, -18.0, "mean"),
    # Стык приходится на паузу между выдохом и вдохом, внутри четыре полных цикла
    ("player_breath", BREATH, 1, 2.20, 11.10, 0.12, -20.0, "peak"),
    # Стык на тишине между вдохами
    ("novice_breath", "novice_breath_loop.wav", 1, 0.02, 4.85, 0.10, -20.0, "peak"),
]

# Ветер за закрытой дверью: та же петля нефа, у которой толстый дуб срезал всё выше этой частоты
DOOR_WIND_CUTOFF_HZ = 320
DOOR_WIND_DB = -20.0

# Погребальный колокол, каким его слышно из Крипты: камень срезал верх, остался гул
FAR_BELL_CUTOFF_HZ = 600
FAR_BELL_DB = -15.0

# Удар сердца под кадром-вспышкой: один такт петли пульса
FLASH_PULSE_SEC = 0.72
FLASH_PULSE_DB = -9.0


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


def cut_flash_pulse() -> None:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(OUT.parent / "heartbeat_pulse.wav"),
         "-af", f"highpass=f=28,lowpass=f=240,atrim=0:{FLASH_PULSE_SEC}",
         "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
        capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 1).astype(np.float64)
    shape_ends(x, 3, 260)
    save("flash_pulse", gain_to(x, FLASH_PULSE_DB, loudest_db(x)))


if __name__ == "__main__":
    for item in ONE_SHOTS:
        cut_one_shot(*item)
    for item in LOOPS:
        cut_loop(*item)
    for item in JOINED:
        cut_joined(*item)
    cut_door_wind()
    cut_far_bell()
    cut_flash_pulse()
    # Засов башни: один рычаг сдвинул его на ступень, три верных сняли совсем
    cut_through_stone("tower_bolt_shift", "gate_lock_open", 520.0, 1.2, -9.0)
    cut_through_stone("tower_bolt_release", "portcullis_raise", 620.0, 1.8, -7.0)
