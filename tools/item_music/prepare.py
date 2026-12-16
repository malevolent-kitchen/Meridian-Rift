"""Make the Meridian music catalog and its Ogg Opus files."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory


def probe(path):
    result = subprocess.check_output([
        "ffprobe", "-v", "error", "-protocol_whitelist", "file",
        "-show_entries", "format=format_name,duration:stream=codec_name,channels,sample_rate",
        "-of", "json", str(path),
    ])
    return json.loads(result)


BITRATES = (64, 96, 128)


def encode(source, target, bitrate):
    """Keep compatible files bit-for-bit, including their original metadata."""
    info = probe(source)
    streams = info["streams"]
    if (info["format"]["format_name"] == "ogg" and len(streams) == 1
            and streams[0]["codec_name"] == "opus" and streams[0]["channels"] in (1, 2)):
        shutil.copyfile(source, target)
    else:
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-protocol_whitelist", "file",
            "-i", str(source), "-map", "0:a:0", "-map_metadata", "-1", "-map_chapters", "-1",
            "-c:a", "libopus", "-b:a", f"{bitrate}k", "-vbr", "on", "-ac", "2", "-ar", "48000",
            "-frame_duration", "20", str(target),
        ], check=True)
        info = probe(target)
    duration = round(float(info["format"]["duration"]) * 10)
    if not 1 <= duration <= 36000:
        raise ValueError(f"Track duration outside 0.1–3600 seconds: {source.name}")
    return duration


def prepare(base_url, output, sources, bitrate=128):
    if bitrate not in BITRATES:
        raise ValueError(f"Use one of {BITRATES} kb/s")
    if not re.fullmatch(r"https://[A-Za-z0-9]+(?:(?:-+|\.)[A-Za-z0-9]+)*/(?:[A-Za-z0-9_-]+/)*", base_url):
        raise ValueError("Use an HTTPS base URL ending in / with simple directory names")
    titles = [source.stem for source in sources]
    if not 1 <= len(titles) <= 256 or len(set(titles)) != len(titles):
        raise ValueError("Supply 1–256 tracks with unique file stems")
    for source in sources:
        if not source.is_file() or not re.fullmatch(r"[^<>\x00-\x1f]{1,80}", source.stem):
            raise ValueError(f"Invalid file or title: {source.name}")
        # The TGUI list removes characters outside U+0020 to U+8000.
        if not re.search(r"[!-\u8000]", source.stem):
            raise ValueError(f"Empty menu title: {source.name}")

    # Serve only this directory. Keep the catalog and temporary files outside it.
    audio = output / "audio"
    audio.mkdir(parents=True, exist_ok=True)
    tracks = []
    with TemporaryDirectory(dir=output) as temp:
        for source in sources:
            media = Path(temp) / "track.ogg"
            duration = encode(source.resolve(), media, bitrate)
            with media.open("rb") as file:
                digest = hashlib.file_digest(file, "sha256").hexdigest()
            media.replace(audio / f"{digest}.ogg")
            tracks.append({"title": source.stem, "sha256": digest, "duration_ds": duration})
        catalog = Path(temp) / "streams.json"
        catalog.write_text(json.dumps({"base_url": base_url, "tracks": tracks}, indent=2) + "\n",
                           encoding="utf-8")
        catalog.replace(output / catalog.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", required=True, help="HTTPS URL for the audio directory.")
    parser.add_argument("--output", type=Path, default=Path("config/item_music"),
                        help="Server catalog directory. Default is config/item_music.")
    parser.add_argument("--bitrate", type=int, choices=BITRATES, default=128,
                        help="Target kb/s for new encodes. Existing mono/stereo Ogg Opus is copied.")
    parser.add_argument("sources", type=Path, nargs="+")
    args = parser.parse_args()
    try:
        prepare(args.base_url, args.output, args.sources, args.bitrate)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        parser.error(str(error))
