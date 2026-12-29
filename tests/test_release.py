import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from build import check_translations, check_voices
from sdk.buzzmod import compile_wasm


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.data = json.loads(Path("mods/character-roster/manifest.json").read_bytes())

    def test_missing_gallery_key(self):
        del self.data["translations"]["fi"]["selection"]
        with self.assertRaisesRegex(ValueError, "fi.*selection"):
            check_translations("character-roster", self.data)

    def test_missing_translation_in_every_locale(self):
        for labels in self.data["translations"].values():
            del labels["extend_help"]
        with self.assertRaisesRegex(ValueError, "extend_help"):
            check_translations("character-roster", self.data)

    def test_bad_placeholder(self):
        self.data["translations"]["pt-BR"]["hint"] += " %1"
        with self.assertRaisesRegex(ValueError, "pt-BR/hint"):
            check_translations("character-roster", self.data)

    def test_missing_voice(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "clips.tsv").write_text("cs\t1\t0\t1\tTitle\n", encoding="utf-8")
            (root / "rounds.adpcm").write_bytes(b"x")
            with self.assertRaisesRegex(ValueError, "Incomplete voice bank"):
                check_voices(root)

    def test_default_converter_build(self):
        def compiler(args, check):
            self.assertTrue(check)
            self.assertEqual([x for x in args if x.startswith("-O")][-1:], ["-O2"])
            self.assertIn("wasm32-freestanding", args)
            Path(args[args.index("-o") + 1]).write_bytes(b"\0asm\1\0\0\0")

        root = Path("examples/api6-wasm")
        source = next((root / "wasm").glob("*.cpp"))
        with patch("sdk.buzzmod.subprocess.run", side_effect=compiler):
            self.assertEqual(len(list(compile_wasm(root, [("wasm/" + source.name, source)]))), 1)
