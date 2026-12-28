"""Маркетинговый пакет: снимает игру и собирает скриншоты, GIF, «До / После» и трейлер. Нужны ffmpeg и Godot (GODOT_BIN).

python game/tools/build_marketing.py stills            — 8 скриншотов в marketing/steam
python game/tools/build_marketing.py clips [имя ...]   — отрывки 1920×1080, 60 кадров/с, в assets_raw/marketing (не в Git)
python game/tools/build_marketing.py gifs | before_after | trailer
"""
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "game"
RAW = ROOT / "assets_raw" / "marketing"
STEAM = ROOT / "marketing" / "steam"
TIKTOK = ROOT / "marketing" / "tiktok"
OGG = GAME / "assets" / "audio" / "ogg"
FONTS = GAME / "assets" / "fonts"
FPS = 60

STILLS = ["nave_lightning", "crimson", "chapels", "dawn", "crypt", "novice", "roof", "menu"]
# «:bare» — голые модели без туши, «:tall» — кадр 1080×1920
CLIPS = ["hook", "stealth", "reveal", "rose", "crypt_clips", "novice_clips", "ambulatory", "tower", "belfry", "duel",
         "roof_clip", "trail", "dawn_clip", "fly_nave", "fly_nave:bare", "fly_belfry", "fly_belfry:bare",
         "fly_nave:tall", "fly_nave:bare:tall", "fly_belfry:tall", "fly_belfry:bare:tall"]


def ffmpeg(*args):
    subprocess.run(["ffmpeg", "-y", "-v", "error", *map(str, args)], check=True)


def capture(job):
    """Один запуск игры. Для отрывка — ещё и звук: кадры и AVI идут кадр в кадр."""
    shot, *marks = job.split(":")
    is_clip = job in CLIPS
    command = [os.environ["GODOT_BIN"], "--path", GAME, "--fixed-fps", FPS, "--resolution", "1080x1920" if "tall" in marks else "1920x1080"]
    movie = RAW / f"{'_'.join([shot, *marks])}.avi"
    if is_clip:
        command += ["--write-movie", movie]
    command += ["-s", "res://tools/capture_marketing.gd", "--", f"shot={shot}"]
    if is_clip:
        command.append(f"clips={RAW.as_posix()}")
    command += marks
    log = subprocess.run(list(map(str, command)), capture_output=True, timeout=600).stdout.decode("utf8", "replace")
    problems = [line for line in log.splitlines() if "SCRIPT ERROR" in line or "Can't" in line]
    if "СНЯТО" not in log or problems:
        return f"!! {job}: {problems or log[-400:]}"
    found = re.findall(r"ОТРЫВОК (\w+) (\d+) (\d+)", log)
    for name, start, end in found:
        frames = RAW / name
        count = int(end) - int(start)
        ffmpeg("-framerate", FPS, "-start_number", 0, "-i", frames / "%04d.jpg", "-ss", int(start) / FPS, "-t", count / FPS, "-i", movie,
               "-map", "0:v", "-map", "1:a", "-frames:v", count, "-c:v", "libx264", "-preset", "veryfast", "-crf", 10, "-pix_fmt", "yuv420p",
               "-c:a", "pcm_s16le", RAW / f"{name}.mov")
        shutil.rmtree(frames)
    if is_clip:
        movie.unlink()
    return f"{job}: {[f'{name} {(int(end) - int(start)) / FPS:.1f} с' for name, start, end in found] or 'готово'}"


def capture_all(jobs):
    RAW.mkdir(parents=True, exist_ok=True)
    STEAM.mkdir(parents=True, exist_ok=True)
    # Больше трёх окон 1920×1080 в 2 ГБ видеопамяти не помещается
    with ThreadPoolExecutor(3) as pool:
        for report in pool.map(capture, jobs):
            print(report, flush=True)


# --- GIF для описания в Steam ---

# отрывок, начало, длина, кадров/с, во сколько раз замедлить
GIFS = {
    "gif_01_lantern_stealth": ("stealth", 0.0, 3.4, 25, 1),
    "gif_02_lightning_reveal": ("reveal", 0.0, 3.2, 25, 1),
    "gif_03_rose_or_bell": ("collapse", 0.3, 2.0, 16, 2),
    "gif_04_crimson_trail": ("trail", 0.0, 3.4, 18, 1),
}
# Палитра канона: только серое и алое. Своя палитра ffmpeg смешивает алый с серым в бурый.
GREYS = [(v, v, v) for v in (0, 12, 26, 42, 60, 80, 102, 126, 150, 174, 198, 222, 240, 255)]
CRIMSONS = [(28, 0, 0), (52, 1, 1), (78, 3, 3), (104, 6, 6), (128, 40, 40), (160, 90, 90), (196, 146, 146), (224, 196, 196)]


def build_gif(name):
    clip, start, length, fps, slow = GIFS[name]
    out = STEAM / "gifs" / f"{name}.gif"
    out.parent.mkdir(parents=True, exist_ok=True)
    colors = GREYS + CRIMSONS
    palette = RAW / f"{name}_palette.rgb"
    palette.write_bytes(bytes(sum((colors[min(i, len(colors) - 1)] for i in range(256)), ())))
    ffmpeg("-ss", start, "-t", length, "-i", RAW / f"{clip}.mov", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "16x16", "-i", palette, "-filter_complex",
           f"[0:v]setpts={slow}*PTS,fps={fps},scale=616:-2:flags=area+accurate_rnd+full_chroma_int,format=rgb24[a];[a][1:v]paletteuse=dither=none:diff_mode=rectangle",
           "-loop", 0, out)
    palette.unlink()
    return f"{name}: {out.stat().st_size / 1e6:.1f} МБ"


# --- Звук и надписи ---

def label(text, size, y, start, end, fade=0.4, plate=0):
    """Надпись шрифтом игры, plate — поля чёрной плашки. ffmpeg запускается из папки шрифтов: путь с двоеточием в фильтр не вписать."""
    alpha = f"clip(min((t-{start})/{fade},({end}-t)/{fade}),0,1)"
    return f"drawtext=fontfile=Spectral-Regular.ttf:text='{text}':fontsize={size}:fontcolor=white:x=(w-text_w)/2:y={y}:box={int(plate > 0)}:boxcolor=black:boxborderw={plate}:alpha='{alpha}':enable='between(t,{start},{end})'"


def render(inputs, graph, out, length):
    """inputs — файлы или пары (файл, ключи до -i)."""
    command = ["ffmpeg", "-y", "-v", "error"]
    for item in inputs:
        path, *keys = item if isinstance(item, tuple) else (item,)
        command += [*map(str, keys), "-i", str(path)]
    out.parent.mkdir(parents=True, exist_ok=True)
    command += ["-filter_complex", graph, "-map", "[v]", "-map", "[a]", "-t", str(length), "-r", str(FPS), "-c:v", "libx264", "-preset", "medium", "-crf", "17",
                "-maxrate", "24M", "-bufsize", "48M", "-pix_fmt", "yuv420p", "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
                "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", str(out)]
    subprocess.run(command, check=True, cwd=FONTS)
    return f"{out.name}: {out.stat().st_size / 1e6:.1f} МБ"


def mix(first_input, sounds, bed, length):
    """sounds — (файл .ogg, секунда, громкость дБ). Возвращает входы и граф, который сводит их с дорожкой bed."""
    inputs, graph, names = [], "", [bed]
    for i, (sound, at, gain) in enumerate(sounds):
        inputs.append(OGG / f"{sound}.ogg")
        graph += f"[{first_input + i}:a]aresample=48000,aformat=channel_layouts=stereo,volume={gain}dB,adelay={int(at * 1000)}:all=1[s{i}];"
        names.append(f"[s{i}]")
    graph += f"{''.join(names)}amix=inputs={len(names)}:normalize=0:duration=longest,apad,atrim=0:{length},loudnorm=I=-15:TP=-1.5:LRA=11,aresample=48000[a]"
    return inputs, graph


# --- «До / После» ---

HOOK = 0.5
WIPE_AT = 3.1
WIPE_SEC = 0.45
FLY_SEC = 6.9


def build_before_after(is_tall):
    """Полсекунды готового кадра, затем два пролёта: голые модели, удар колокола, шторка, тушь."""
    tail = "_tall" if is_tall else ""
    width, height = (1080, 1920) if is_tall else (1920, 1080)
    size = 72 if is_tall else 54
    y = "h*0.80" if is_tall else "h*0.86"
    length = HOOK + 2 * FLY_SEC
    inputs = [(RAW / f"fly_nave{tail}.mov", "-ss", 5.4, "-t", HOOK)]
    graph = f"[0:v]setpts=PTS-STARTPTS,fps={FPS}[h];"
    joined, sound = "[h]", "[0:a]asetpts=PTS-STARTPTS[ah];"
    for i, name in enumerate(["fly_nave", "fly_belfry"]):
        n = 1 + i * 2
        inputs += [RAW / f"{name}_bare{tail}.mov", RAW / f"{name}{tail}.mov"]
        graph += (f"[{n}:v]trim=0:{WIPE_AT + WIPE_SEC},setpts=PTS-STARTPTS,fps={FPS},settb=1/{FPS}[b{i}];"
                  f"[{n + 1}:v]trim={WIPE_AT}:{FLY_SEC},setpts=PTS-STARTPTS,fps={FPS},settb=1/{FPS}[f{i}];"
                  f"[b{i}][f{i}]xfade=transition=wiperight:duration={WIPE_SEC}:offset={WIPE_AT}[x{i}];"
                  f"color=white:s=10x{height}:r={FPS}:d={FLY_SEC}[l{i}];"
                  f"[x{i}][l{i}]overlay=x='(t-{WIPE_AT})/{WIPE_SEC}*W-5':enable='between(t,{WIPE_AT},{WIPE_AT + WIPE_SEC})',"
                  f"{label('ДО · BEFORE', size, y, 0.1, WIPE_AT, 0.15, 20)},{label('ПОСЛЕ · AFTER', size, y, WIPE_AT + WIPE_SEC, FLY_SEC, 0.25, 20)},format=yuv420p[p{i}];")
        joined += f"[p{i}]"
        sound += f"[{n + 1}:a]atrim=0:{FLY_SEC},asetpts=PTS-STARTPTS[a{i}];"
    graph += f"{joined}concat=n=3:v=1:a=0[v];{sound}[ah][a0][a1]concat=n=3:v=0:a=1,volume=-4dB[bed];"
    hits = [("kill_bell_strike", 0.0, -4)]
    for i in range(2):
        at = HOOK + i * FLY_SEC
        hits += [("heartbeat_pulse", at + 0.6, -4), ("kill_bell_strike", at + WIPE_AT - 0.04, 0), ("bell_hum", at + WIPE_AT, -8)]
    sounds, tail_graph = mix(len(inputs), hits, "[bed]", length)
    out = TIKTOK / ("before_after_9x16.mp4" if is_tall else "before_after_16x9.mp4")
    return render(inputs + sounds, graph + tail_graph, out, length)


# --- Трейлер ---

# отрывок, с какой секунды, сколько. Порядок — темп: темнота, крипта, прятки, загадки, подъём, рана, падение, рассвет
CUTS = [
    ("hook", 0.0, 2.1), ("crypt", 0.4, 2.3), ("portcullis", 0.2, 2.6),
    ("stealth", 0.0, 3.4), ("rose", 0.1, 2.5), ("novice", 0.4, 2.7),
    ("ambulatory", 0.2, 2.4), ("lever", 0.0, 2.2), ("tower", 0.0, 2.2), ("clockwork", 0.3, 2.0), ("belfry", 0.3, 2.4),
    ("reveal", 0.2, 2.9), ("wound", 0.9, 3.6), ("trail", 1.2, 1.8), ("roof", 1.1, 2.3), ("collapse", 0.3, 4.2), ("dawn", 1.4, 2.6),
]
# Падение колокола идёт вдвое медленнее, звук — на октаву ниже
SLOW = {"collapse": 2}
TITLE_SEC = 7.0


def build_trailer():
    inputs, graph, at, starts = [], "", 0.0, {}
    for i, (clip, start, length) in enumerate(CUTS):
        slow = SLOW.get(clip, 1)
        inputs.append((RAW / f"{clip}.mov", "-ss", start, "-t", length / slow))
        # Короткие края убирают щелчки на стыках
        graph += (f"[{i}:v]setpts={slow}*(PTS-STARTPTS),fps={FPS},settb=1/{FPS},format=yuv420p,tpad=stop_mode=clone:stop_duration=1,trim=0:{length}[v{i}];"
                  f"[{i}:a]asetpts=PTS-STARTPTS,aresample=48000,asetrate={48000 // slow},aresample=48000,aformat=channel_layouts=stereo,apad,atrim=0:{length},afade=t=in:d=0.03,afade=t=out:st={length - 0.06}:d=0.06[c{i}];")
        starts[clip] = at
        at += length
    end = at + TITLE_SEC
    count = len(CUTS)
    first, last = at + 0.5, end - 0.5
    graph += (f"color=black:s=1920x1080:r={FPS}:d={TITLE_SEC},settb=1/{FPS},format=yuv420p[v{count}];anullsrc=r=48000:cl=stereo,atrim=0:{TITLE_SEC}[c{count}];"
              + "".join(f"[v{i}][c{i}]" for i in range(count + 1)) + f"concat=n={count + 1}:v=1:a=1[film][raw];[raw]volume=-3dB[bed];"
              + "[film]" + ",".join([
                  label("ECLIPSE BELLTOWER", 128, "h*0.33", first, last, 0.9),
                  label("КОЛОКОЛЬНЯ ЗАТМЕНИЯ", 58, "h*0.48", first + 0.5, last, 0.9),
                  label("WISHLIST ON STEAM", 46, "h*0.66", first + 2.0, last, 0.7),
                  label("DEMO AVAILABLE", 34, "h*0.735", first + 2.5, last, 0.7),
              ]) + "[v];")
    hits = [
        ("kill_bell_strike", 1.2, -1), ("bell_hum", 1.25, -10),
        ("funeral_bell", starts["crypt"], -5), ("funeral_bell", starts["rose"], -8), ("funeral_bell", starts["ambulatory"], -7),
        ("flash_pulse", starts["novice"], -3), ("flash_pulse", starts["lever"], -3), ("flash_pulse", starts["clockwork"], -2),
        ("funeral_bell", starts["belfry"], -4), ("kill_bell_strike", starts["reveal"] + 0.33, -3), ("kill_bell_strike", starts["reveal"] + 1.78, 0),
        ("flash_pulse", starts["trail"], 0), ("funeral_bell", starts["roof"], -5), ("flash_pulse", starts["collapse"], 0), ("funeral_bell", starts["dawn"], -8),
        ("kill_bell_strike", at, 0), ("bell_hum", at + 0.05, -3),
    ]
    hits += [("heartbeat_pulse", starts["tower"] + i * 1.2, -6) for i in range(7)]
    sounds, tail = mix(len(inputs), hits, "[bed]", end)
    return render(inputs + sounds, graph + tail, STEAM / "eclipse_belltower_trailer_1080p.mp4", end) + f", {end:.1f} с"


if __name__ == "__main__":
    what, names = sys.argv[1], sys.argv[2:]
    if what == "stills":
        capture_all(names or STILLS)
    elif what == "clips":
        capture_all(names or CLIPS)
    elif what == "gifs":
        for name in names or GIFS:
            print(build_gif(name), flush=True)
    elif what == "before_after":
        for is_tall in [False, True]:
            print(build_before_after(is_tall), flush=True)
    elif what == "trailer":
        print(build_trailer())
