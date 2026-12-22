"""Enforce the desktop language boundary independently of the linker."""
from argparse import Namespace
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import check
import community
import desktop
import install
import raylib


class DesktopTests(unittest.TestCase):
    def test_compile_game_never_runs_a_c_compiler(self):
        args = Namespace(target='linux-x64', cc=None, badc=sys.executable, zig=None)
        with tempfile.TemporaryDirectory() as folder:
            args.out = Path(folder)
            suite = check.Suite(args, 'O')
            for lang, suffix in check.EXTENSIONS.items():
                with self.subTest(language=lang), patch('check.run') as run:
                    objects = suite.compile_port(lang)
                    self.assertFalse(set(check.SUPPORT + ('interop', 'lookup')) & objects.keys())
                    for call in run.call_args_list:
                        files = [p for p in call.args if isinstance(p, Path)]
                        self.assertTrue(any(p.suffix == suffix for p in files))
                        self.assertFalse(any(p.suffix == '.c' or 'headless' in p.parts for p in files))
                    if lang == 'rust':
                        self.assertIn('feature="desktop"', run.call_args.args)
                    else:
                        self.assertTrue(set(check.MODULES.values()) <= objects.keys())

    def test_native_zig_uses_the_target_cpu_baseline(self):
        with tempfile.TemporaryDirectory() as folder:
            for target in check.TARGETS:
                args = Namespace(target=target, cc=None, badc=sys.executable, zig='zig', out=Path(folder))
                for opt in ('O0', 'O'):
                    with self.subTest(target=target, opt=opt), patch('check.native', return_value=target), \
                            patch('check.run') as run:
                        check.Suite(args, opt).compile_port('zig')
                        self.assertTrue(run.called)
                        for call in run.call_args_list:
                            module = []
                            for flag in call.args:
                                if str(flag).startswith('-M'):
                                    self.assertIn('-mcpu=baseline', module)
                                    module.clear()
                                else:
                                    module.append(flag)

    def test_link_rejects_control_objects(self):
        suite = Namespace(out=check.ROOT / 'build')
        with self.assertRaisesRegex(ValueError, 'Unexpected object'):
            desktop.link(suite, 'rust', {'base': suite.out / 'c/obj/p_map.o'}, {})
        with self.assertRaisesRegex(ValueError, 'Only library archives'):
            desktop.link(suite, 'zig', {}, {'host': suite.out / 'host/abi.o'})

    def test_raylib_audio_and_video(self):
        for target in check.TARGETS:
            audio = {'macos': 'COREAUDIO', 'windows': 'WINMM', 'linux': 'ALSA'}[target.split('-')[0]]
            self.assertIn('-DMA_ENABLE_' + audio, raylib.flags(target, 'raudio'))
            self.assertIn('-DPLATFORM_DESKTOP_RGFW', raylib.flags(target, 'rcore'))
        self.assertIn('raudio', raylib.MODULES)
        self.assertIn('rcore', raylib.MODULES)

    def test_title_and_hidpi(self):
        for lang, suffix in check.EXTENSIONS.items():
            folder = check.SRC / lang / 'desktop'
            code = '\n'.join(p.read_text() for p in folder.glob('*' + suffix))
            self.assertIn('All You Need Is Doom', code)
            self.assertIn('2004', code)

    def test_resolution_references(self):
        golden = desktop.golden_hashes()
        cases = ['default', 'r4a4', 'r4a2', 'r2a8', 'r2a1', 'r1a2', 'mmpx8', 'mmpx4']
        keys = ['video.rgba', 'phase2/video.rgba', *(case + '/video.rgba' for case in cases)]
        self.assertEqual(set(community.MAP_MODES), {'default', 'classic', 'r4a4', 'mmpx4', 'mmpx8'})
        for prefix in ['', 'r4a4/', 'mmpx8/', 'mmpx4/']:
            keys.extend(prefix + slot + '/video.rgba' for slot in community.LEVELS)
        for key in keys:
            self.assertRegex(golden[key], r'^[0-9a-f]{64}$')
        self.assertEqual(len({golden[key] for key in keys}), len(keys))

    def test_ci_matrix(self):
        ci = (check.ROOT / '.github/workflows/ci.yml').read_text()
        self.assertIn('language: [' + ', '.join(check.EXTENSIONS) + ']', ci)
        self.assertIn('ref: ' + install.PUBLIC, ci)
        for standalone in (False, True):
            features = install.command(None, install.PUBLIC, standalone)[6].split()
            self.assertEqual(not standalone, 'zig' in features)
        self.assertEqual(1, ci.count('python tools/check.py --target ' + check.WASM))
        for opt in ['O0', 'O']:
            for command in ['desktop.py --smoke', 'check.py']:
                self.assertIn('python tools/' + command + ' --opt ' + opt +
                              ' --target ${{ matrix.target }} --lang ${{ matrix.language }}', ci)


if __name__ == '__main__':
    unittest.main()
