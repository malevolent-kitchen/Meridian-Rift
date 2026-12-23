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
MAX_TRACK_SECONDS = 4 * 60 * 60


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
    if not 1 <= duration <= MAX_TRACK_SECONDS * 10:
        raise ValueError(f"Track duration outside 0.1–{MAX_TRACK_SECONDS} seconds: {source.name}")
    return duration


def unique_fields(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate key in music library")
    return result


def valid_title(title):
    return (isinstance(title, str) and re.fullmatch(r"[^<>\x00-\x1f]{1,80}", title)
            and re.search(r"[!-\u8000]", title))


def load_library(path, titles):
    """Validate optional script IDs and resolve playlist references before encoding."""
    if path is None:
        return {}, []
    library = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_fields)
    if not isinstance(library, dict) or set(library) - {"tracks", "playlists"}:
        raise ValueError("Expected a library object with tracks and optional playlists")
    tracks = library.get("tracks", {})
    playlists = library.get("playlists", [])
    if not isinstance(tracks, dict) or not isinstance(playlists, list) or len(playlists) > 256:
        raise ValueError("Expected an ID-to-title mapping and up to 256 playlists")

    used_titles = set(titles)
    used_ids = set()

    def register(music_id):
        if not isinstance(music_id, str) or not re.fullmatch(r"[a-z][a-z0-9_]{0,63}", music_id):
            raise ValueError("Use lowercase IDs starting with a letter, up to 64 letters, digits or underscores")
        if music_id in used_ids:
            raise ValueError(f"Duplicate music ID: {music_id}")
        used_ids.add(music_id)

    ids_by_title = {}
    for music_id, title in tracks.items():
        register(music_id)
        if not isinstance(title, str) or title not in used_titles or title in ids_by_title:
            raise ValueError(f"ID {music_id} must name one unassigned source title")
        ids_by_title[title] = music_id

    for playlist in playlists:
        if not isinstance(playlist, dict) or set(playlist) != {"id", "title", "tracks"}:
            raise ValueError("Each playlist needs exactly id, title and tracks")
        register(playlist["id"])
        title = playlist["title"]
        order = playlist["tracks"]
        if not valid_title(title) or title in used_titles:
            raise ValueError("Playlist titles must be valid and unique across the library")
        used_titles.add(title)
        if (not isinstance(order, list) or not 1 <= len(order) <= 256
                or any(not isinstance(key, str) or key not in tracks for key in order)):
            raise ValueError(f"Playlist {title} must contain 1–256 known track IDs")
    return ids_by_title, playlists


def prepare(base_url, output, sources, bitrate=128, *, library=None):
    if bitrate not in BITRATES:
        raise ValueError(f"Use one of {BITRATES} kb/s")
    if not re.fullmatch(r"https://[A-Za-z0-9]+(?:(?:-+|\.)[A-Za-z0-9]+)*/(?:[A-Za-z0-9_-]+/)*", base_url):
        raise ValueError("Use an HTTPS base URL ending in / with simple directory names")
    titles = [source.stem for source in sources]
    if not 1 <= len(titles) <= 256 or len(set(titles)) != len(titles):
        raise ValueError("Supply 1–256 tracks with unique file stems")
    for source in sources:
        if not source.is_file() or not valid_title(source.stem):
            raise ValueError(f"Invalid file or title: {source.name}")
    ids_by_title, playlists = load_library(library, titles)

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
            track = {"title": source.stem, "sha256": digest, "duration_ds": duration}
            if source.stem in ids_by_title:
                track["id"] = ids_by_title[source.stem]
            tracks.append(track)
        manifest = {"base_url": base_url, "tracks": tracks}
        if playlists:
            manifest["playlists"] = playlists
        catalog = Path(temp) / "streams.json"
        catalog.write_text(json.dumps(manifest, indent=2) + "\n",
                           encoding="utf-8")
        catalog.replace(output / catalog.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", required=True, help="HTTPS URL for the audio directory.")
    parser.add_argument("--output", type=Path, default=Path("config/item_music"),
                        help="Server catalog directory. Default is config/item_music.")
    parser.add_argument("--bitrate", type=int, choices=BITRATES, default=128,
                        help="Target kb/s for new encodes. Existing mono/stereo Ogg Opus is copied.")
    parser.add_argument("--library", type=Path, help="Private JSON mapping script IDs to titles and defining playlists.")
    parser.add_argument("sources", type=Path, nargs="+")
    args = parser.parse_args()
    try:
        prepare(args.base_url, args.output, args.sources, args.bitrate, library=args.library)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        parser.error(str(error))
