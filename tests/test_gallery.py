"""Check the player gallery without a graphics driver or an installed WAD."""
from collections import Counter
from pathlib import Path
import struct
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from assets import ROOT, capture_hashes
from community import LEVELS
from gallery import SCENES, SHOTS


class GalleryTests(unittest.TestCase):
    def test_levels_and_ports(self):
        campaign = [s.slot for s in SCENES if not s.community]
        self.assertEqual(len(set(campaign)), 10)
        self.assertEqual({s[:2] for s in campaign}, {'E1', 'E2', 'E3', 'E4'})
        self.assertEqual({s.slot for s in SCENES if s.community}, set(LEVELS))
        for community, count in [(False, 2), (True, 1)]:
            ports = Counter(s.port for s in SCENES if s.community == community)
            self.assertEqual(ports, dict.fromkeys(SHOTS, count))

    def test_gallery_files(self):
        readme = (ROOT / 'README.md').read_text(encoding='utf-8')
        hashes = capture_hashes('gallery.sha256')
        self.assertEqual(len(set(hashes.values())), len(SCENES))
        self.assertEqual(set(hashes), {s.name + '.rgba' for s in SCENES})
        for scene in SCENES:
            with self.subTest(name=scene.name):
                path = f'screenshots/desktop/{scene.name}.png'
                self.assertIn(f'src="{path}"', readme)
                self.assertIn(f']({path})', readme)
                with (ROOT / path).open('rb') as png:
                    self.assertEqual(png.read(8), b'\x89PNG\r\n\x1a\n')
                    png.seek(16)
                    self.assertEqual(struct.unpack('>II', png.read(8)), (1280, 800))
                demo = scene.demo()
                self.assertEqual(demo[0], 109)
                self.assertEqual(f'E{demo[2]}M{demo[3]}', scene.slot)
                self.assertEqual((len(demo) - 14) % 4, 0)
                self.assertNotIn(128, demo[13:-1:4])
                self.assertEqual(demo[-1], 128)
