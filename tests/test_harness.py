"""The comparison and coverage rules are executable before any game is built."""
import hashlib
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError, URLError
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import assets
import check
import ci_inputs
import install


class HarnessTests(unittest.TestCase):
    def test_reference_metadata(self):
        frames = assets.reference()
        self.assertEqual(len(frames), 24200)
        self.assertIn(b'gs=3 demo=0 seq=0 e0m0 tic=1', frames[0])
        self.assertTrue(any(b'demo=1' in row for row in frames))
        self.assertIn(b'e4m6 tic=23962', frames[-1])
        for row in frames:
            self.assertRegex(row, rb'^\d+ [a-f0-9]{16} gs=\d+ demo=\d+ seq=-?\d+ e\d+m\d+ tic=\d+$')

    def test_reject_bad_download(self):
        with self.assertRaisesRegex(ValueError, 'SHA-256'):
            assets.install(b'not the pinned zip')

    def test_transient_download_failures(self):
        with patch('urllib.request.urlopen') as request, patch('time.sleep') as sleep, \
                patch('sys.stderr', io.StringIO()):
            request.side_effect = [URLError('DNS unavailable'), TimeoutError(), io.BytesIO(b'data')]
            self.assertEqual(assets.download(assets.URL), b'data')
            self.assertEqual(sleep.call_count, 2)
            request.reset_mock()
            request.side_effect = URLError('offline')
            with self.assertRaises(URLError):
                assets.download(assets.URL)
            self.assertEqual(request.call_count, 3)
            request.reset_mock()
            with HTTPError(assets.URL, 404, 'Not found', {}, None) as missing:
                request.side_effect = missing
                with self.assertRaises(HTTPError):
                    assets.download(assets.URL)
            self.assertEqual(request.call_count, 1)

    def test_ci_inputs_are_verified_before_reuse(self):
        with tempfile.TemporaryDirectory() as folder, patch('ci_inputs.download') as request:
            path = Path(folder) / 'data/game.zip'
            request.return_value = b'game data'
            digest = hashlib.sha256(request.return_value).hexdigest()
            for _ in range(2):
                self.assertEqual(ci_inputs.fetch(path, assets.URL, digest), path)
            path.write_bytes(b'partial')
            with self.assertRaisesRegex(ValueError, 'SHA-256'):
                ci_inputs.fetch(path, assets.URL, digest)
            request.assert_called_once_with(assets.URL)

    def test_ci_fetches_shared_inputs_once(self):
        ci = (check.ROOT / '.github/workflows/ci.yml').read_text()
        prepare, consumers = ci.split('\n  lint:\n')
        self.assertEqual(prepare.count('python tools/ci_inputs.py'), 1)
        self.assertIn('ref: ' + install.PUBLIC, prepare)
        self.assertIn('uses: actions/cache@', prepare)
        self.assertIn('data/raylib-*.tar.gz', prepare)
        self.assertNotIn('uses: actions/checkout', consumers)
        self.assertEqual(consumers.count('tar -xzf inputs.tar.gz'), 3)
        self.assertIn("CARGO_NET_OFFLINE: 'true'", consumers)
        archive = 'data/' + assets.URL.rsplit('/', 1)[1]
        self.assertIn(archive, prepare)
        self.assertIn('python tools/assets.py ' + archive, consumers)
        for command in consumers.splitlines():
            if 'python tools/package.py' in command:
                self.assertIn('--freedoom ' + archive, command)

    def test_both_campaigns_are_checked_before_installing(self):
        data = io.BytesIO()
        with zipfile.ZipFile(data, 'w') as archive:
            for phase in (1, 2):
                archive.writestr(f'freedoom-0.13.0/freedoom{phase}.wad', bytes([phase]))
        payload = data.getvalue()
        with tempfile.TemporaryDirectory() as folder:
            one = Path(folder) / 'freedoom1.wad'
            two = Path(folder) / 'freedoom2.wad'
            one.write_bytes(b'existing')
            with patch.multiple(assets, WAD=one, WAD2=two, ZIP_SHA=hashlib.sha256(payload).hexdigest(),
                                WAD_SHA=hashlib.sha256(bytes([1])).hexdigest()):
                with self.assertRaisesRegex(ValueError, 'SHA-256'):
                    assets.install(payload)
                self.assertEqual(one.read_bytes(), b'existing')
                self.assertFalse(two.exists())
                with patch.object(assets, 'WAD2_SHA', hashlib.sha256(bytes([2])).hexdigest()):
                    assets.install(payload)
                    assets.ensure(phase2=True)
                    two.write_bytes(b'damaged')
                    with self.assertRaisesRegex(ValueError, 'SHA-256'):
                        assets.ensure(phase2=True)

    def test_first_difference_includes_context(self):
        with self.assertRaisesRegex(ValueError, 'frame mismatch at index 1') as ctx:
            check.compare('frame', [b'a', b'expected', b'last'], [b'a', b'bad', b'extra'])
        self.assertIn('expected', str(ctx.exception))
        self.assertIn('bad', str(ctx.exception))

    def test_reject_missing_and_extra_frames(self):
        for actual in [[1], [1,2,3]]:
            with self.subTest(actual=actual), self.assertRaises(ValueError):
                check.compare('frame', [1,2], actual)

    def test_reference_is_exact(self):
        ref = assets.reference()
        check.compare('frame', ref, ref)
        with self.assertRaises(ValueError):
            check.compare('frame', ref[:1], [ref[0].replace(b'tic=1', b'tic=2')])

    def test_missing_or_corrupt_stream_digest(self):
        with self.assertRaisesRegex(ValueError, 'WAD stream digest mismatch at index 0'):
            check.verify_digests([])
        with self.assertRaisesRegex(ValueError, 'WAD stream digest mismatch at index 1'):
            check.verify_digests([b'digest 0 1 0 56 da39a3ee5e6b4b0d3255bfef95601890afd80709',
                                  b'digest 0 4 0 56 0000000000000000000000000000000000000000'])

    def test_port_coverage(self):
        check.validate()
        self.assertEqual(80, len(check.UNITS))
        self.assertEqual(set(check.UNITS), check.REPLACED)
        self.assertEqual(['hare', 'modula2', 'c3', 'zig', 'rust'], list(check.EXTENSIONS))

    def test_missing_engine_unit_fails_before_linking(self):
        with patch.object(check, 'REPLACED', check.REPLACED - {'info'}):
            with self.assertRaisesRegex(ValueError, 'engine manifest'):
                check.validate()

    def test_cargo_installer(self):
        rev = 'a' * 40
        cmd = install.command(None, rev)
        self.assertEqual(cmd[:2], ['cargo','install'])
        self.assertIn('--locked', cmd)
        self.assertEqual(cmd[-2:], ['--rev',rev])
        self.assertIn('zig', cmd[cmd.index('--features')+1].split())
        with self.assertRaises(ValueError):
            install.command(None,'HEAD')

    def test_ci_covers_all_targets(self):
        ci = (check.ROOT / '.github/workflows/ci.yml').read_text()
        self.assertEqual(5, len(check.TARGETS))
        for target, triple in check.TARGETS.items():
            self.assertIn(f'target: {target}\n', ci)
            self.assertIn(f'rust: {triple}\n', ci)
        for level in ('O0','O'):
            self.assertIn(f'--opt {level} --target', ci)

    def test_wasm32_reference_changes_pixels_only(self):
        native, wasm = assets.reference(), assets.reference(wasm32=True)
        changed = [i for i, (a, b) in enumerate(zip(native, wasm)) if a != b]
        self.assertEqual(len(assets.GOLDEN_WASM32.read_text().splitlines()), len(changed))
        self.assertTrue(all(native[i].split()[2:] == wasm[i].split()[2:] for i in changed))


if __name__ == '__main__':
    unittest.main()
