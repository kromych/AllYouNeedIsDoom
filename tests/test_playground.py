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
            self.assertNotIn('links', meta)
            self.assertEqual('run', meta['mode'])
            self.assertIn('-DAYNID_PLAYGROUND', meta['flags'])
            self.assertEqual(set(playground.EXTENSIONS), set(playground.LANGUAGES))
            for lang, suffix in playground.EXTENSIONS.items():
                files = {p.relative_to(example / lang).as_posix(): p.read_text()
                         for p in (example / lang).rglob('*') if p.is_file()}
                if lang in playground.WRITERS:
                    self.assertEqual(len(playground.GROUPS), sum(n.endswith(suffix) for n in files))
                for name, text in files.items():
                    with self.subTest(language=lang, file=name):
                        # The engine's own copy of this header has no notice.
                        if name != 'doomgeneric.h':
                            self.assertRegex(text[:400], r'SPDX-License-Identifier|GNU General Public License|Copyright')
                        for header in re.findall(r'^\s*#\s*include\s+"([^"]+)"', text, re.M):
                            self.assertIn(header, files)
                combined = '\n'.join(files.values())
                for source in (playground.SRC / lang).glob('*' + suffix):
                    self.assertIn(source.read_text().rstrip('\n'), combined)
                if lang == 'rust':
                    modules = re.findall(r'^mod (\w+);', files['lib.rs'], re.M)
                    stems = {Path(n).parent.name if n.endswith('/mod.rs') else Path(n).stem
                             for n in files if n.endswith(suffix)}
                    self.assertEqual({'lib', *modules} - {'desktop'}, stems)

    def test_the_page_finds_the_data_the_source_and_every_group(self):
        commit = 'a' * 40
        with tempfile.TemporaryDirectory() as directory:
            example = playground.generate(Path(directory), commit)
            meta = json.loads((example / 'example.json').read_text())
            data, = meta['data']
            self.assertIn(f'"{data["path"]}"', (example / 'zig/playground.c').read_text())
            self.assertEqual({
                'path': '/data/freedoom1.wad', 'url': 'data/freedoom1.wad.gz', 'size': 28795076,
                'downloadSize': 10225692, 'label': 'Freedoom: Phase 1',
                'sha256': '7323bcc168c5a45ff10749b339960e98314740a734c30d4b9f3337001f9e703d',
                'license': 'data/FREEDOOM-COPYING.txt'}, data)
            self.assertEqual(120, meta['gfxFrames'])
            self.assertEqual(['Source', *playground.LICENSES], [link['label'] for link in meta['links']])
            for link in meta['links']:
                self.assertTrue(link['url'].startswith(playground.URL + '/'))
                self.assertIn(commit, link['url'])
            imports = set(re.findall(r'@import\("(\w+\.zig)"\)', (example / 'zig/main.zig').read_text()))
            self.assertEqual({p.name for p in (example / 'zig').glob('*.zig')} - {'main.zig'}, imports)

    def test_stale_group_is_removed_and_missing_unit_is_an_error(self):
        with tempfile.TemporaryDirectory() as directory:
            example = playground.generate(Path(directory))
            (example / 'zig/old.zig').write_text('old')
            (example / 'hare/old').mkdir()
            (example / 'hare/old/old.ha').write_text('old')
            playground.generate(Path(directory))
            self.assertFalse((example / 'zig/old.zig').exists())
            self.assertFalse((example / 'hare/old').exists())
            with patch.dict(playground.GROUPS, {'tables': ''}), self.assertRaisesRegex(ValueError, 'tables'):
                playground.generate(Path(directory))


if __name__ == '__main__':
    unittest.main()
