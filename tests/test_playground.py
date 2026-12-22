import json
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import playground


class PlaygroundTest(unittest.TestCase):
    def test_example_is_flat_complete_and_licensed(self):
        with tempfile.TemporaryDirectory() as directory:
            example = playground.generate(Path(directory))
            for name in playground.LICENSES:
                self.assertEqual((playground.ROOT / name).read_text(), (example / name).read_text())
            meta = json.loads((example / 'example.json').read_text())
            self.assertEqual('run', meta['mode'])
            self.assertIn('-DAYNID_PLAYGROUND', meta['flags'])
            for lang, suffix in playground.EXTENSIONS.items():
                if lang not in playground.WRITERS:
                    continue
                files = {p.name: p.read_text() for p in (example / lang).iterdir()}
                self.assertEqual(len(playground.GROUPS), sum(n.endswith(suffix) for n in files))
                for name, text in files.items():
                    with self.subTest(language=lang, file=name):
                        self.assertRegex(text[:400], r'SPDX-License-Identifier|GNU General Public License|Copyright')
                        for header in re.findall(r'^\s*#\s*include\s+"([^"]+)"', text, re.M):
                            self.assertIn(header, files)
                combined = '\n'.join(files.values())
                for source in (playground.SRC / lang).glob('*' + suffix):
                    self.assertIn(source.read_text().rstrip('\n'), combined)

    def test_stale_group_is_removed_and_missing_unit_is_an_error(self):
        with tempfile.TemporaryDirectory() as directory:
            example = playground.generate(Path(directory))
            (example / 'zig/old.zig').write_text('old')
            playground.generate(Path(directory))
            self.assertFalse((example / 'zig/old.zig').exists())
            with patch.dict(playground.GROUPS, {'tables': ''}), self.assertRaisesRegex(ValueError, 'tables'):
                playground.generate(Path(directory))


if __name__ == '__main__':
    unittest.main()
