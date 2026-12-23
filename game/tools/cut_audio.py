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
HEAVY_STEPS = "Медленые глухие шаги для большого существа.mp3"
DOOR_OPEN = "Открытие двери.mp3"
BELL = "bellringer_bell/"
BELL_PATROL_1 = BELL + "для патруля Звонаря/Single_heavy_rusted__#1-1798042044461.wav"
BELL_PATROL_2 = BELL + "для патруля Звонаря/Single_heavy_rusted__#2-1798042044463.wav"
BELL_PATROL_3 = BELL + "для патруля Звонаря/Single_heavy_rusted__#3-1798042044464.wav"
BELL_SOFT = BELL + "Тихий приглушённый звонлязг при ходьбе/Soft_muffled_metalli_#2-1798042187322.wav"
BELL_ALERT = BELL + "Loud_harsh_aggressiv_#4-1798042325291.wav"

# Обе записи — почти чистый саб-бас ниже 150 Гц: на обычных колонках их не слышно, а фильтру «за камнем»
# нечего срезать. Поднимаем живые средние частоты самой записи, которые лежат высоко над её шумом.
EQ = {
    HEAVY_STEPS: "bass=f=120:g=-34:t=q:w=0.6,treble=f=350:g=28:t=q:w=0.5",
    WIND: "bass=f=90:g=-8,treble=f=400:g=16:t=q:w=0.6",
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
]

# имя, исходник, каналы, начало, длина петли, кроссфейд с, громкость дБ, "mean" или "peak"
LOOPS = [
    ("nave_wind", WIND, 2, 18.0, 26.0, 4.0, -20.0, "mean"),
    # Стык приходится на паузу между выдохом и вдохом, внутри четыре полных цикла
    ("player_breath", "мужское дыхание.mp3", 1, 2.20, 11.10, 0.12, -20.0, "peak"),
]

# Ветер за закрытой дверью: та же петля нефа, у которой толстый дуб срезал всё выше этой частоты
DOOR_WIND_CUTOFF_HZ = 320
DOOR_WIND_DB = -20.0

# Натяжение цепей на печати: скрип двери, замедленный в STRAIN_SLOWDOWN раз, и звяканье звеньев из возни
# с колоколом. Звенья: исходник, начало, конец. К концу удержания они звякают чаще и громче
STRAIN_LENGTH = 2.6
STRAIN_SLOWDOWN = 1.45
STRAIN_DB = -17.0
LINKS = [
    (BELL_PATROL_1, 0.955, 1.200),
    (BELL_ALERT, 0.925, 1.200),
    (BELL_SOFT, 1.095, 1.400),
]
LINK_TIMES = [0.00, 0.52, 0.95, 1.32, 1.62, 1.88, 2.08, 2.24, 2.38]


def load(name: str, channels: int) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(RAW / name), "-af", EQ.get(name, "anull"), "-f", "f32le", "-ac", str(channels), "-ar", str(SR), "-"],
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


def cut_one_shot(name, source, channels, start, end, fade_in_ms, fade_out_ms, target_db) -> None:
    x = load(source, channels)[int(start * SR):int(end * SR)]
    x = x - x.mean(0)
    n_in, n_out = int(SR * fade_in_ms / 1000), int(SR * fade_out_ms / 1000)
    check_single_hit(name, x)
    x[:n_in] *= np.linspace(0, 1, n_in)[:, None]
    x[-n_out:] *= (np.cos(np.linspace(0, np.pi, n_out)) * 0.5 + 0.5)[:, None]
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


def build_chain_strain() -> None:
    n = int(STRAIN_LENGTH * SR)
    creak = load(DOOR_OPEN, 1)[:, 0]
    creak = np.interp(np.arange(n) / STRAIN_SLOWDOWN, np.arange(len(creak)), creak)
    creak *= 10 ** (-loudest_db(creak[:, None]) / 20)
    mix = creak * np.linspace(0.5, 1.0, n)
    for i, time in enumerate(LINK_TIMES):
        source, start, end = LINKS[i % len(LINKS)]
        link = load(source, 1)[int(start * SR):int(end * SR), 0]
        link = link * 10 ** (-loudest_db(link[:, None], 0.02) / 20) * np.linspace(1, 0, len(link))
        at = int(time * SR)
        link = link[:n - at]
        mix[at:at + len(link)] += link * (0.45 + 0.55 * time / STRAIN_LENGTH)
    fade = int(SR * 0.15)
    mix[-fade:] *= np.linspace(1, 0, fade)
    x = mix[:, None]
    save("seal_chain_strain", gain_to(x, STRAIN_DB, loudest_db(x)))


if __name__ == "__main__":
    for item in ONE_SHOTS:
        cut_one_shot(*item)
    for item in LOOPS:
        cut_loop(*item)
    cut_door_wind()
    build_chain_strain()
