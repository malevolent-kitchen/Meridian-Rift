"""Use local audio fixtures to exercise the catalog tool."""

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
import wave

from prepare import prepare


class CatalogTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.track = self.root / "First song.wav"
        self.out = self.root / "out"
        self.base = "https://media.example.org/music/"
        with wave.open(str(self.track), "wb") as wav:
            wav.setparams((2, 2, 48000, 0, "NONE", ""))
            wav.writeframes(bytes(48000 * 4))

    def test_long_track_limit(self):
        # Exercise the Opus copy path without storing a multi-hour test recording.
        info = {
            "format": {"format_name": "ogg", "duration": "14400"},
            "streams": [{"codec_name": "opus", "channels": 2}],
        }
        with patch("prepare.probe", return_value=info):
            prepare(self.base, self.out, [self.track])
            manifest = self.out / "streams.json"
            original = manifest.read_bytes()
            self.assertEqual(json.loads(original)["tracks"][0]["duration_ds"], 144000)
            info["format"]["duration"] = "14400.1"
            with self.assertRaisesRegex(ValueError, "Track duration"):
                prepare(self.base, self.out, [self.track])
            self.assertEqual(manifest.read_bytes(), original)

    def test_library_validation(self):
        library = self.root / "library.json"
        playlist = {"id": "set_1", "title": "Small set", "tracks": ["one"]}
        tracks = {"one": "First song"}
        invalid = [
            [], {"track": tracks}, {"tracks": []}, {"playlists": {}},
            {"tracks": {"one": "Unknown"}}, {"tracks": {"one": "First song", "two": "First song"}},
            *({"tracks": {key: "First song"}} for key in ("", "X", "1a", "a/b", "one\n", "a" * 65)),
            *({"tracks": tracks, "playlists": [playlist | changes]} for changes in (
                {"id": "one"}, {"id": None}, {"title": "First song"}, {"title": "<bad>"},
                {"tracks": []}, {"tracks": [1]}, {"tracks": ["missing"]}, {"tracks": ["set_1"]},
                {"tracks": ["one"] * 257}, {"extra": "value"},
            )),
            {"tracks": tracks, "playlists": [playlist, playlist | {"id": "set_2"}]},
            {"tracks": tracks, "playlists": [playlist, playlist | {"title": "Second set"}]},
        ]
        for data in invalid:
            with self.subTest(data=data), self.assertRaises(ValueError):
                library.write_text(json.dumps(data), encoding="utf-8")
                prepare(self.base, self.out, [self.track], library=library)
        library.write_text('{"tracks":{"one":"First song","one":"First song"}}', encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            prepare(self.base, self.out, [self.track], library=library)
        self.assertFalse(self.out.exists())

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "needs FFmpeg")
    def test_library_reuses_audio_and_keeps_order(self):
        prepare(self.base, self.out, [self.track])
        original = json.loads((self.out / "streams.json").read_text(encoding="utf-8"))
        self.assertNotIn("playlists", original)
        self.assertNotIn("id", original["tracks"][0])
        digest = original["tracks"][0]["sha256"]
        files = [self.root / (name + ".opus") for name in ("First", "Second", "Other")]
        for file in files:
            shutil.copyfile(self.out / "audio" / (digest + ".ogg"), file)
        library = self.root / "library.json"
        data = {"tracks": {"one": "First", "two": "Second"},
                "playlists": [{"id": "set_1", "title": "Small set", "tracks": ["two", "one", "two"]}]}
        library.write_text(json.dumps(data), encoding="utf-8-sig")
        prepare(self.base, self.out, files, library=library)
        catalog = self.out / "streams.json"
        result = json.loads(catalog.read_text(encoding="utf-8"))
        self.assertEqual([x.get("id") for x in result["tracks"]], ["one", "two", None])
        self.assertEqual({x["sha256"] for x in result["tracks"]}, {digest})
        self.assertEqual(result["playlists"], data["playlists"])
        self.assertEqual(len(list((self.out / "audio").iterdir())), 1)
        with self.assertRaises(ValueError):
            prepare(self.base, self.out, files[1:], library=library)
        self.assertEqual(json.loads(catalog.read_text(encoding="utf-8")), result)

    def test_blank_menu_label(self):
        for name in ("   .wav", "\U0001f3b5.wav", "\ud55c\uae00.wav"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "title"):
                path = self.root / name
                shutil.copyfile(self.track, path)
                prepare(self.base, self.out, [path])
        self.assertFalse((self.out / "streams.json").exists())

    def test_bad_config(self):
        for base in ("http://example.org/", "https://bad host/", "https://host/?a/",
                     "https://user@host/", "https://bad..host/", "https://-/"):
            with self.subTest(base=base), self.assertRaises(ValueError):
                prepare(base, self.out, [self.track])
        with self.assertRaises(ValueError):
            prepare(self.base, self.out, [self.track, self.track])
        self.assertFalse((self.out / "streams.json").exists())

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "needs FFmpeg")
    def test_quality(self):
        for target in (64, 96, 128):
            with self.subTest(target=target), patch("prepare.subprocess.run", wraps=subprocess.run) as run:
                prepare(self.base, self.out, [self.track], bitrate=target)
                encode, = [call.args[0] for call in run.call_args_list if "-b:a" in call.args[0]]
                self.assertEqual(encode[encode.index("-b:a") + 1], f"{target}k")
        with self.assertRaises(ValueError):
            prepare(self.base, self.out, [self.track], bitrate=4)

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "needs FFmpeg")
    def test_opus(self):
        with patch("prepare.subprocess.run", wraps=subprocess.run) as run:
            prepare(self.base, self.out, [self.track])
            encode, = [call.args[0] for call in run.call_args_list if "-b:a" in call.args[0]]
            self.assertEqual(encode[encode.index("-b:a") + 1], "128k")
        manifest = self.out / "streams.json"
        catalog = json.loads(manifest.read_text(encoding="utf-8"))
        self.assertEqual(catalog["base_url"], self.base)
        track, = catalog["tracks"]
        self.assertEqual(track["title"], "First song")
        self.assertEqual(track["duration_ds"], 10)
        audio = self.out / "audio" / (track["sha256"] + ".ogg")
        self.assertEqual(set(self.out.iterdir()), {self.out / "audio", manifest})
        self.assertEqual(list(audio.parent.iterdir()), [audio])
        self.assertEqual(hashlib.sha256(audio.read_bytes()).hexdigest(), track["sha256"])
        probe = subprocess.check_output([
            "ffprobe", "-v", "error", "-of", "json", "-show_streams", str(audio)
        ])
        stream, = json.loads(probe)["streams"]
        self.assertEqual(stream["codec_name"], "opus")
        self.assertEqual(stream["sample_rate"], "48000")
        self.assertEqual(stream["channels"], 2)
        # A second encode can decrease the audio quality.
        encoded = self.root / "Pre-encoded.opus"
        shutil.copyfile(audio, encoded)
        another = self.root / "reuse"
        prepare(self.base, another, [encoded], bitrate=64)
        self.assertEqual((another / "audio" / audio.name).read_bytes(), encoded.read_bytes())
        with self.assertRaises(ValueError):
            prepare(self.base, self.out, [self.track, self.root / "Missing.wav"])
        self.assertEqual(json.loads(manifest.read_text(encoding="utf-8")), catalog)
