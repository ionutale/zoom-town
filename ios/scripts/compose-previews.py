#!/usr/bin/env python3
"""Compose Zoom Town's App Preview videos from captured simulator footage.

Pipeline (see capture-previews.sh):
  1. Trim the raw simulator recording to the scripted scenario timeline.
  2. Render caption plates with Pillow and the app's bundled Fredoka font,
     then overlay them at the timeline's caption cues with alpha fades.
  3. Mix the app's own bundled audio (music loop, engine loop, countdown
     beeps, voice callouts and effects) at the app's relative gains, at the
     timeline's event times.
  4. Encode H.264 yuv420p / 30 fps / faststart with AAC stereo 48 kHz,
     verify the output with ffprobe and volumedetect, and derive the
     886x1920 App Store upload variant.

Run from anywhere:

    python3 ios/scripts/compose-previews.py [--lang en|it|all]
"""

from __future__ import annotations

import argparse
import json
import math
import re
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = Path(__file__).resolve().parent
IOS_DIR = SCRIPT_DIR.parent
AUDIO_DIR = IOS_DIR / "ZoomTown" / "Resources" / "Audio"
FONT_PATH = IOS_DIR / "ZoomTown" / "Resources" / "Fonts" / "Fredoka.ttf"
PREVIEWS_DIR = IOS_DIR / "AppStore" / "previews"
BUILD_DIR = IOS_DIR / "build" / "previews"

NATIVE_WIDTH = 1320
NATIVE_HEIGHT = 2868
STORE_WIDTH = 886
STORE_HEIGHT = 1920
PREVIEW_MIN_SECONDS = 15.0
PREVIEW_MAX_SECONDS = 30.0
FPS = 30

# `simctl io recordVideo` begins capturing slightly before it prints
# "Recording started", which is when capture-previews.sh stamps record-start.
# On the iOS 26.5 simulator this lead measured about 0.25 s (the same value
# SWISH 1.0 verified for its App Preview captures).
RECORDING_START_LEAD_SECONDS = 0.25

# A simulator starved of CPU can stall long enough for `simctl recordVideo` to
# stop delivering frames; the timestamp gap then turns into a frozen frame in
# the resampled 30 fps output. Refuse a take whose trimmed window has a gap
# longer than this (the raw footage is VFR, so brief 0.1-0.2 s gaps are normal).
RAW_GAP_LIMIT_SECONDS = 0.5

# Caption band centre as a fraction of the screen height. The race HUD fills
# the top 16% and the steer/boost controls sit in the bottom 26%, so the upper
# sky band at 22% keeps every caption clear of both.
CAPTION_CENTER_RATIO = 0.22
CAPTION_FONT_MAX_PX = 62
CAPTION_FONT_MIN_PX = 40
CAPTION_MAX_PLATE_RATIO = 0.86
FADE_SECONDS = 0.18

# Palette from the app's Design/Tokens.swift.
CREAM = (255, 246, 227, 248)
INK = (38, 49, 60, 255)
GOLD = (255, 201, 60, 255)

# Audio levels, relative to the source files and matching AudioLevels in
# ios/ZoomTown/Audio/MusicDucker.swift where the app fixes a gain. The music
# bed is raised a little over the in-game 0.18 so it reads on a phone speaker.
MUSIC_GAIN_DB = -7.0
ENGINE_GAIN_DB = -19.0
EFFECTS_GAIN = 0.6
SFX_GAIN = {
    "beep": 0.55,
    "go": 0.8,
    "pop": 0.9,
    "boost": 0.85,
    "star": 0.9,
    "trophy": 0.9,
}
VOICE_GAIN = 1.0


def db(linear: float) -> float:
    return 20.0 * math.log10(linear)


def run(command: list[str], *, check: bool = True) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(command, capture_output=True, text=True)
    if check and result.returncode != 0:
        joined = " ".join(command)
        detail = (result.stderr or result.stdout).strip()
        raise RuntimeError(f"Command failed ({result.returncode}): {joined}\n{detail}")
    return result


def probe_json(path: Path) -> dict:
    result = run(
        [
            "ffprobe",
            "-v",
            "error",
            "-print_format",
            "json",
            "-show_format",
            "-show_streams",
            str(path),
        ]
    )
    return json.loads(result.stdout)


def parse_frame_rate(value: str) -> float:
    if "/" in value:
        numerator, denominator = value.split("/", 1)
        return float(numerator) / float(denominator or 1)
    return float(value)


def audio_channels(path: Path) -> int:
    info = probe_json(path)
    for stream in info.get("streams", []):
        if stream.get("codec_type") == "audio":
            return int(stream.get("channels", 1))
    raise RuntimeError(f"{path} has no audio stream.")


def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def render_caption(
    *,
    text: str,
    index: int,
    width: int,
    height: int,
    caption_dir: Path,
) -> dict:
    """Render one caption plate with Pillow at 2x and downscale for clean edges."""
    supersample = 2
    pad_x = 38
    pad_y = 24
    bar_w = 12
    gap_bar = 18
    stroke = 5
    max_plate_w = round(width * CAPTION_MAX_PLATE_RATIO)

    font_px = CAPTION_FONT_MAX_PX
    while True:
        font = ImageFont.truetype(str(FONT_PATH), font_px * supersample)
        font.set_variation_by_name("Bold")
        bbox = font.getbbox(text)
        text_w = (bbox[2] - bbox[0]) / supersample
        text_h = (bbox[3] - bbox[1]) / supersample
        plate_w = math.ceil(pad_x * 2 + bar_w + gap_bar + text_w)
        plate_h = math.ceil(text_h + pad_y * 2)
        if plate_w <= max_plate_w or font_px <= CAPTION_FONT_MIN_PX:
            break
        font_px -= 2

    if plate_w > max_plate_w:
        raise RuntimeError(
            f"Caption {text!r} is {plate_w}px wide, wider than the safe limit ({max_plate_w}px)."
        )

    big_w = plate_w * supersample
    big_h = plate_h * supersample
    image = Image.new("RGBA", (big_w, big_h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    radius = big_h // 2
    draw.rounded_rectangle(
        [0, 0, big_w - 1, big_h - 1],
        radius=radius,
        fill=CREAM,
        outline=INK,
        width=stroke * supersample,
    )

    bar_x = pad_x * supersample
    bar_h = round(text_h * 0.72 * supersample)
    bar_top = (big_h - bar_h) // 2
    draw.rounded_rectangle(
        [bar_x, bar_top, bar_x + bar_w * supersample, bar_top + bar_h],
        radius=(bar_w * supersample) // 2,
        fill=GOLD,
    )

    text_x = bar_x + (bar_w + gap_bar) * supersample
    draw.text(
        (text_x, big_h // 2),
        text,
        font=font,
        fill=INK,
        anchor="lm",
    )

    plate = image.resize((plate_w, plate_h), Image.Resampling.LANCZOS)
    safe_slug = f"{index:02d}-{slugify(text)}"
    caption_path = caption_dir / f"{safe_slug}.png"
    plate.save(caption_path, "PNG", optimize=True)

    x = (width - plate_w) // 2
    y = round(height * CAPTION_CENTER_RATIO) - plate_h // 2
    bottom_margin = height - (y + plate_h)
    if bottom_margin < round(height * 0.06):
        raise RuntimeError(
            f"Caption {text!r} sits too close to the bottom safe area ({bottom_margin}px)."
        )

    return {
        "index": index,
        "text": text,
        "file": str(caption_path),
        "png": str(caption_path.relative_to(PREVIEWS_DIR)),
        "x": x,
        "y": y,
        "width": plate_w,
        "height": plate_h,
    }


def build_audio_plan(events: dict[str, float], lang: str, duration: float) -> list[dict]:
    """One entry per audio clip: file, start time, gain and fades."""
    def voice(name: str) -> Path:
        return AUDIO_DIR / "voice" / lang / f"{name}.m4a"

    def sfx(name: str) -> Path:
        return AUDIO_DIR / "sfx" / f"{name}.m4a"

    plan: list[dict] = [
        {
            "sound": "music",
            "file": AUDIO_DIR / "music" / "town-loop.m4a",
            "time": 0.0,
            "length": duration,
            "gain_db": MUSIC_GAIN_DB,
            "fade_in": 0.5,
            "fade_out": 0.8,
            "loop": False,
        }
    ]

    racing = events["racing"]
    finish = events["finish"]
    # The countdown digits tick on simulation time, so a loaded simulator can
    # stretch them past one second each. Prefer the captured digit times and
    # fall back to the nominal one-second spacing.
    count_3 = max(0.0, events.get("count_3", racing - 3.0))
    count_2 = max(0.0, events.get("count_2", racing - 2.0))
    count_1 = max(0.0, events.get("count_1", racing - 1.0))

    plan.append(
        {
            "sound": "engine",
            "file": sfx("engine"),
            "time": count_3,
            "length": max(0.5, finish - count_3),
            "gain_db": ENGINE_GAIN_DB,
            "fade_in": 0.15,
            "fade_out": 0.25,
            "loop": True,
        }
    )

    def add(sound: str, file: Path, time: float, gain: float) -> None:
        plan.append(
            {
                "sound": sound,
                "file": file,
                "time": max(0.0, time),
                "length": None,
                "gain_db": db(gain),
                "fade_in": 0.0,
                "fade_out": 0.0,
                "loop": False,
            }
        )

    beep_gain = EFFECTS_GAIN * SFX_GAIN["beep"]
    go_gain = EFFECTS_GAIN * SFX_GAIN["go"]
    add("beep", sfx("beep"), count_3, beep_gain)
    add("voice:count_3", voice("count_3"), count_3, VOICE_GAIN)
    add("beep", sfx("beep"), count_2, beep_gain)
    add("voice:count_2", voice("count_2"), count_2, VOICE_GAIN)
    add("beep", sfx("beep"), count_1, beep_gain)
    add("voice:count_1", voice("count_1"), count_1, VOICE_GAIN)
    add("go", sfx("beep"), racing, go_gain)
    add("voice:go", voice("go"), racing, VOICE_GAIN)

    pop_gain = EFFECTS_GAIN * SFX_GAIN["pop"]
    pops = sorted(
        (name for name in events if re.fullmatch(r"pop_\d+", name)),
        key=lambda name: int(name.split("_")[1]),
    )
    for name in pops:
        add("pop", sfx("pop"), events[name], pop_gain)

    add("boost", sfx("boost"), events["boost"], EFFECTS_GAIN * SFX_GAIN["boost"])
    add("star", sfx("star"), finish, EFFECTS_GAIN * SFX_GAIN["star"])
    add("trophy", sfx("trophy"), finish, EFFECTS_GAIN * SFX_GAIN["trophy"])
    add("voice:trophy", voice("trophy"), finish, VOICE_GAIN)

    for entry in plan:
        if not Path(entry["file"]).exists():
            raise RuntimeError(f"Missing audio source {entry['file']}.")
    plan.sort(key=lambda item: item["time"])
    return plan


def build_filter_complex(
    *,
    trim_start: float,
    duration: float,
    cues: list[dict],
    plan: list[dict],
    audio_input_start: int,
    caption_input_start: int,
) -> str:
    filters: list[str] = []

    filters.append(
        f"[0:v]fps={FPS},setpts=PTS-STARTPTS,"
        f"trim=start={trim_start:.3f}:end={trim_start + duration:.3f},"
        "setpts=PTS-STARTPTS,format=yuv420p[base0]"
    )

    previous = "base0"
    for index, cue in enumerate(cues):
        cue_duration = cue["end"] - cue["start"]
        fade = min(FADE_SECONDS, cue_duration / 3.0)
        input_index = caption_input_start + index
        filters.append(
            f"[{input_index}:v]format=rgba,trim=duration={cue_duration:.3f},"
            "setpts=PTS-STARTPTS,"
            f"fade=t=in:st=0:d={fade:.3f}:alpha=1,"
            f"fade=t=out:st={cue_duration - fade:.3f}:d={fade:.3f}:alpha=1,"
            f"setpts=PTS+{cue['start']:.3f}/TB[cap{index}]"
        )
        filters.append(
            f"[{previous}][cap{index}]overlay="
            f"x={cue['x']}:y={cue['y']}:"
            f"enable='between(t,{cue['start']:.3f},{cue['end']:.3f})':"
            f"eof_action=pass[v{index}]"
        )
        previous = f"v{index}"
    filters.append(f"[{previous}]format=yuv420p[vout]")

    mix_labels: list[str] = []
    for index, entry in enumerate(plan):
        input_index = audio_input_start + index
        channels = audio_channels(Path(entry["file"]))
        pan = "c0=c0|c1=c0" if channels == 1 else "c0=c0|c1=c1"
        chain = [f"aresample=48000", f"pan=stereo|{pan}"]
        if entry["length"] is not None:
            chain.insert(0, f"atrim=0:{entry['length']:.3f}")
        chain.append("asetpts=PTS-STARTPTS")
        chain.append(f"volume={entry['gain_db']:.1f}dB")
        if entry["fade_in"] > 0:
            chain.append(f"afade=t=in:st=0:d={entry['fade_in']:.3f}")
        if entry["fade_out"] > 0 and entry["length"] is not None:
            start = max(0.0, entry["length"] - entry["fade_out"])
            chain.append(f"afade=t=out:st={start:.3f}:d={entry['fade_out']:.3f}")
        if entry["time"] > 0:
            chain.append(f"adelay=delays={round(entry['time'] * 1000)}:all=1")
        label = f"a{index}"
        filters.append(f"[{input_index}:a]{','.join(chain)}[{label}]")
        mix_labels.append(f"[{label}]")

    filters.append(
        f"anullsrc=r=48000:cl=stereo,atrim=duration={duration:.3f}[abase]"
    )
    mix_inputs = "[abase]" + "".join(mix_labels)
    filters.append(
        f"{mix_inputs}amix=inputs={len(mix_labels) + 1}:"
        "duration=first:dropout_transition=0:normalize=0,"
        "alimiter=limit=0.95:level=0:latency=1[aout]"
    )
    return ";".join(filters)


def check_raw_continuity(
    path: Path, check_start: float, check_end: float
) -> dict[str, float]:
    """Measure the longest stretch without a new raw frame during the action.

    Starts at the first countdown digit, not at the scenario start: the garage
    hold is a static screen and `recordVideo` can legitimately emit no frames
    until the race view appears, which the 30 fps resample turns into a hold
    frame.
    """
    result = run(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "v:0",
            "-show_entries",
            "frame=pts_time",
            "-of",
            "csv=p=0",
            str(path),
        ]
    )
    times: list[float] = []
    for line in result.stdout.splitlines():
        token = line.strip().rstrip(",")
        if not token or token == "N/A":
            continue
        try:
            times.append(float(token))
        except ValueError:
            continue
    times.sort()
    inside = [t for t in times if check_start - 0.05 <= t <= check_end + 0.05]
    if not inside:
        raise RuntimeError(f"{path.name} has no video frames after the countdown starts.")
    lead = max(0.0, inside[0] - check_start)
    tail = max(0.0, check_end - inside[-1])
    internal = [inside[i + 1] - inside[i] for i in range(len(inside) - 1)]
    gap = max([lead, tail, *internal])
    if gap > RAW_GAP_LIMIT_SECONDS:
        if internal and max(internal) >= max(lead, tail):
            index = max(range(len(internal)), key=lambda i: internal[i])
            at = inside[index] - check_start
        elif lead >= tail:
            at = 0.0
        else:
            at = check_end - check_start
        raise RuntimeError(
            f"{path.name} has a {gap:.2f}s gap without a new frame at "
            f"{at:.2f}s after the countdown starts. The simulator or recorder "
            "stalled. Re-run capture-previews.sh when the host is less busy."
        )
    return {
        "frames_after_countdown": len(inside),
        "max_gap_seconds": round(gap, 3),
    }


def verify_output(path: Path, width: int, height: int, duration: float) -> None:
    info = probe_json(path)
    streams = info.get("streams", [])
    videos = [s for s in streams if s.get("codec_type") == "video"]
    audios = [s for s in streams if s.get("codec_type") == "audio"]
    if not videos:
        raise RuntimeError(f"{path} has no video stream.")
    video = videos[0]
    if (video.get("width"), video.get("height")) != (width, height):
        raise RuntimeError(
            f"{path} is {video.get('width')}x{video.get('height')}, expected {width}x{height}."
        )
    if video.get("codec_name") != "h264" or video.get("pix_fmt") != "yuv420p":
        raise RuntimeError(f"{path} video is not H.264 yuv420p.")
    if abs(parse_frame_rate(video.get("avg_frame_rate", "0")) - FPS) > 0.1:
        raise RuntimeError(f"{path} frame rate is not {FPS} fps.")
    container_duration = float(info.get("format", {}).get("duration", 0))
    if not (PREVIEW_MIN_SECONDS <= container_duration <= PREVIEW_MAX_SECONDS):
        raise RuntimeError(
            f"{path} duration {container_duration:.2f}s is outside 15-30 s."
        )
    if abs(container_duration - duration) > 0.4:
        raise RuntimeError(
            f"{path} duration {container_duration:.2f}s does not match timeline {duration:.2f}s."
        )
    if not audios:
        raise RuntimeError(f"{path} has no audio stream.")
    audio = audios[0]
    if audio.get("codec_name") != "aac" or int(audio.get("channels", 0)) != 2:
        raise RuntimeError(f"{path} audio is not stereo AAC.")
    if str(audio.get("sample_rate")) != "48000":
        raise RuntimeError(f"{path} audio sample rate is not 48000.")


def loudness_report(path: Path) -> dict:
    result = run(
        [
            "ffmpeg",
            "-hide_banner",
            "-i",
            str(path),
            "-map",
            "0:a:0",
            "-af",
            "loudnorm=print_format=json",
            "-f",
            "null",
            "-",
        ],
        check=False,
    )
    text = result.stderr
    match = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", text, re.S)
    if not match:
        return {}
    return json.loads(match.group(0))


def compose_language(lang: str) -> dict:
    raw_path = BUILD_DIR / f"iphone-{lang}-raw.mov"
    manifest_path = BUILD_DIR / f"iphone-{lang}-manifest.json"
    for required in (raw_path, manifest_path):
        if not required.exists():
            raise RuntimeError(
                f"Missing {required}. Run ios/scripts/capture-previews.sh --lang {lang} first."
            )
    if not FONT_PATH.exists():
        raise RuntimeError(f"Missing Fredoka font at {FONT_PATH}.")

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    timeline = manifest["timeline"]
    if timeline.get("error"):
        raise RuntimeError(f"Preview scenario error for {lang}: {timeline['error']}")

    offset = float(manifest["offset"])
    duration = float(manifest["duration"])
    trim_start = offset + RECORDING_START_LEAD_SECONDS
    if not (PREVIEW_MIN_SECONDS <= duration <= PREVIEW_MAX_SECONDS):
        raise RuntimeError(f"{lang}: preview duration {duration:.2f}s outside 15-30 s.")

    raw_info = probe_json(raw_path)
    raw_video = next(
        (s for s in raw_info.get("streams", []) if s.get("codec_type") == "video"),
        None,
    )
    if raw_video is None:
        raise RuntimeError(f"{raw_path} has no video stream.")
    if (raw_video.get("width"), raw_video.get("height")) != (
        NATIVE_WIDTH,
        NATIVE_HEIGHT,
    ):
        raise RuntimeError(
            f"{raw_path} is {raw_video.get('width')}x{raw_video.get('height')}, "
            f"expected {NATIVE_WIDTH}x{NATIVE_HEIGHT}."
        )
    raw_duration = float(raw_info.get("format", {}).get("duration", 0))
    if raw_duration + 0.05 < trim_start + duration:
        raise RuntimeError(
            f"{raw_path} is {raw_duration:.2f}s, shorter than needed {trim_start + duration:.2f}s."
        )

    events = {
        item["name"]: float(item["time"])
        for item in timeline.get("events", [])
        if "name" in item and "time" in item
    }
    for name in ("racing", "pop_1", "boost", "finish"):
        if name not in events:
            raise RuntimeError(f"{lang}: timeline is missing the {name!r} event.")
    count_3_time = events.get("count_3", events["racing"] - 3.0)
    continuity = check_raw_continuity(
        raw_path, trim_start + count_3_time, trim_start + duration
    )

    raw_captions = timeline.get("captions", [])
    if not raw_captions:
        raise RuntimeError(f"{lang}: timeline has no caption cues.")

    caption_dir = PREVIEWS_DIR / "captions" / lang
    caption_dir.mkdir(parents=True, exist_ok=True)
    for stale in caption_dir.glob("*.png"):
        stale.unlink()

    parsed = sorted(
        (
            {
                "text": str(cue["text"]),
                "start": float(cue["start"]),
                "end": float(cue["end"]),
            }
            for cue in raw_captions
        ),
        key=lambda cue: cue["start"],
    )
    for index, cue in enumerate(parsed):
        if cue["start"] < 0 or cue["end"] > duration + 0.001 or cue["end"] <= cue["start"]:
            raise RuntimeError(f"{lang}: invalid caption timing {cue}.")
        if index and cue["start"] < parsed[index - 1]["end"] - 0.001:
            raise RuntimeError(f"{lang}: captions overlap at {cue!r}.")

    cues: list[dict] = []
    for index, cue in enumerate(parsed, start=1):
        cue = render_caption(
            text=cue["text"],
            index=index,
            width=NATIVE_WIDTH,
            height=NATIVE_HEIGHT,
            caption_dir=caption_dir,
        ) | {"start": round(parsed[index - 1]["start"], 3), "end": round(parsed[index - 1]["end"], 3)}
        cues.append(cue)

    plan = build_audio_plan(events, lang, duration)

    # ffmpeg inputs: raw video, audio plan clips, caption plates.
    command: list[str] = [
        "ffmpeg",
        "-y",
        "-hide_banner",
        "-loglevel",
        "error",
        "-i",
        str(raw_path),
    ]
    for entry in plan:
        if entry["loop"]:
            command += ["-stream_loop", "-1"]
        command += ["-i", str(entry["file"])]
    for cue in cues:
        command += ["-loop", "1", "-framerate", str(FPS), "-i", cue["file"]]

    audio_input_start = 1
    caption_input_start = 1 + len(plan)
    filter_complex = build_filter_complex(
        trim_start=trim_start,
        duration=duration,
        cues=cues,
        plan=plan,
        audio_input_start=audio_input_start,
        caption_input_start=caption_input_start,
    )

    output_path = PREVIEWS_DIR / f"iphone-6.9-{lang}.mp4"
    output_path.parent.mkdir(parents=True, exist_ok=True)
    command += [
        "-filter_complex",
        filter_complex,
        "-map",
        "[vout]",
        "-map",
        "[aout]",
        "-t",
        f"{duration:.3f}",
        "-c:v",
        "libx264",
        "-preset",
        "slow",
        "-crf",
        "17",
        "-pix_fmt",
        "yuv420p",
        "-r",
        str(FPS),
        "-profile:v",
        "high",
        "-color_primaries",
        "bt709",
        "-color_trc",
        "bt709",
        "-colorspace",
        "bt709",
        "-c:a",
        "aac",
        "-b:a",
        "192k",
        "-ar",
        "48000",
        "-ac",
        "2",
        "-movflags",
        "+faststart",
        str(output_path),
    ]
    run(command)

    verify_output(output_path, NATIVE_WIDTH, NATIVE_HEIGHT, duration)

    store_path = PREVIEWS_DIR / f"iphone-store-886x1920-{lang}.mp4"
    run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(output_path),
            "-vf",
            (
                f"scale={STORE_WIDTH}:-2:flags=lanczos,"
                f"crop={STORE_WIDTH}:{STORE_HEIGHT},fps={FPS},format=yuv420p"
            ),
            "-c:v",
            "libx264",
            "-preset",
            "slow",
            "-crf",
            "17",
            "-profile:v",
            "high",
            "-color_primaries",
            "bt709",
            "-color_trc",
            "bt709",
            "-colorspace",
            "bt709",
            "-c:a",
            "copy",
            "-movflags",
            "+faststart",
            str(store_path),
        ]
    )
    verify_output(store_path, STORE_WIDTH, STORE_HEIGHT, duration)

    loud = loudness_report(store_path)
    timeline_asset = {
        "lang": lang,
        "output": output_path.name,
        "store_output": store_path.name,
        "width": NATIVE_WIDTH,
        "height": NATIVE_HEIGHT,
        "store_width": STORE_WIDTH,
        "store_height": STORE_HEIGHT,
        "fps": FPS,
        "duration": round(duration, 3),
        "source": {
            "raw": raw_path.name,
            "scenario_start_offset_seconds": round(offset, 3),
            "recording_start_lead_seconds": RECORDING_START_LEAD_SECONDS,
            "video_trim_start_seconds": round(trim_start, 3),
            **continuity,
        },
        "events": timeline.get("events", []),
        "captions": [
            {key: cue[key] for key in ("text", "start", "end", "png", "x", "y", "width", "height")}
            for cue in cues
        ],
        "audio": [
            {
                "sound": entry["sound"],
                "file": str(Path(entry["file"]).relative_to(IOS_DIR)),
                "time": round(entry["time"], 3),
                "gain_db": round(entry["gain_db"], 2),
            }
            for entry in plan
        ],
        "loudness": {
            "integrated_lufs": loud.get("input_i"),
            "true_peak_db": loud.get("input_tp"),
        },
    }
    timeline_path = PREVIEWS_DIR / f"iphone-6.9-{lang}.timeline.json"
    timeline_path.write_text(
        json.dumps(timeline_asset, indent=2) + "\n", encoding="utf-8"
    )
    return {
        "lang": lang,
        "output": str(output_path),
        "store_output": str(store_path),
        "duration": duration,
        "loudness": timeline_asset["loudness"],
        "cues": len(cues),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lang", choices=("en", "it", "all"), default="all")
    args = parser.parse_args()

    languages = ["en", "it"] if args.lang == "all" else [args.lang]
    available = [
        lang
        for lang in languages
        if (BUILD_DIR / f"iphone-{lang}-manifest.json").exists()
    ]
    if not available:
        print(
            f"No captured footage in {BUILD_DIR}. Run ios/scripts/capture-previews.sh first.",
            file=sys.stderr,
        )
        return 1

    for lang in available:
        result = compose_language(lang)
        print(
            f"{lang}: {result['output']} -> {result['store_output']} "
            f"({result['duration']:.2f}s, {result['cues']} captions, "
            f"loudness {result['loudness']})"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
