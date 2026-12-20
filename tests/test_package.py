"""Catch broken release links, misplaced game data and mixed platform binaries."""
from contextlib import redirect_stderr, redirect_stdout
from hashlib import sha256
import io
import os
from pathlib import Path
import re
import stat
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.parse import urlsplit
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from assets import GOLDEN_DIR
import community
import package
import windowcheck


CAMPAIGNS = {'freedoom1.wad': b'episode game', 'phase2/freedoom2.wad': b'numbered maps'}
CAMPAIGN_HASHES = {name: sha256(data).hexdigest() for name, data in CAMPAIGNS.items()}


class PackageTests(unittest.TestCase):
    def test_local_documentation_links(self):
        for doc in ('README.md', 'BUILD.md'):
            text = (package.ROOT / doc).read_text(encoding='utf-8')
            links = re.findall(r'\]\(([^)]+)\)', text)
            links.extend(re.findall(r'(?:src|href)="([^"]+)"', text))
            for link in links:
                url = urlsplit(link)
                if not url.scheme and not url.netloc and url.path:
                    with self.subTest(doc=doc, link=link):
                        self.assertTrue((package.ROOT / url.path).exists())

    def test_ci_packages_each_native_target(self):
        ci = (package.ROOT / '.github/workflows/ci.yml').read_text()
        _, archive = ci.split('\n  package:\n')
        for target in package.TARGETS:
            self.assertIn(f'target: {target}\n', archive)
        self.assertIn('needs: native', archive)
        self.assertIn('pattern: game-${{ matrix.target }}-*', archive)
        self.assertIn('name: verified-${{ matrix.target }}', archive)
        self.assertIn('python tools/package.py --target ${{ matrix.target }} --window-test', archive)

    def test_release_links_and_targets(self):
        readme = (package.ROOT / 'README.md').read_text()
        self.assertIn('/releases/latest)', readme.splitlines()[2])
        self.assertIn('(#for-developers)', readme.splitlines()[4])
        self.assertLess(readme.index('## For developers'), readme.index('### Explore the ports'))
        player, developer = readme.split('## For developers')
        self.assertNotRegex(player, r'(?i)\bports?\b')
        self.assertIn('Each [port](src/) implements', developer)
        for target in package.TARGETS:
            name = package.filename(target)
            self.assertIn('/releases/latest/download/' + name, readme)
            self.assertIn(package.START[target.split('-')[0]], readme)
            self.assertIn(package.START2[target.split('-')[0]], readme)
            self.assertIn(community.LAUNCHER[target.split('-')[0]], readme)

    def test_community_map_slots_and_references(self):
        slots = set()
        for slot, name in community.LEVELS.items():
            data = (package.ROOT / 'maps' / name).read_bytes()
            magic, lumps, offset = struct.unpack_from('<4sII', data)
            self.assertEqual(magic, b'PWAD')
            self.assertEqual(lumps, 11)
            headers = [label.rstrip(b'\0').decode() for _, _, label in
                       struct.iter_unpack('<II8s', data[offset:offset + lumps * 16])]
            self.assertEqual(headers[:2], [slot, 'THINGS'])
            slots.add(slot)
        self.assertEqual(slots, {'E1M1', 'E1M9', 'E2M1', 'E2M2', 'E2M7'})
        references = (GOLDEN_DIR / 'maps.sha256').read_text().splitlines()
        self.assertCountEqual([line.split()[1] for line in references],
                              [slot + '/' + file for slot in slots for file in ('video.rgba', 'sound.pcm')])

    def test_freedoom_zip_supplies_both_verified_campaigns(self):
        archive = io.BytesIO()
        with zipfile.ZipFile(archive, 'w') as z:
            for name, data in CAMPAIGNS.items():
                z.writestr('freedoom-0.13.0/' + Path(name).name, data)
            for name in ('COPYING.txt', 'CREDITS.txt', 'CREDITS-MUSIC.txt'):
                z.writestr('freedoom-0.13.0/' + name, b'test notice')
        data = archive.getvalue()
        with (patch.object(package, 'ZIP_SHA', sha256(data).hexdigest()),
              patch.dict(package.IWADS, CAMPAIGN_HASHES)):
            files = package.freedoom_files(data)
            for name, wad in CAMPAIGNS.items():
                self.assertEqual(files[name], wad)
                with (patch.dict(package.IWADS, {name: '0' * 64}),
                      self.assertRaisesRegex(ValueError, 'SHA-256')):
                    package.freedoom_files(data)

    def test_only_one_top_level_folder(self):
        with tempfile.TemporaryDirectory() as tmp:
            for target in package.TARGETS:
                path = Path(tmp) / package.filename(target)
                system = target.split('-')[0]
                launcher = package.START[system]
                launcher2 = package.START2[system]
                maps = community.LAUNCHER[system]
                for lang in package.EXTENSIONS:
                    folder = Path(tmp) / target / 'O' / lang
                    folder.mkdir(parents=True)
                    (folder / ('play.exe' if system == 'windows' else 'play')).write_bytes(b'game')
                with patch.object(package, 'binary', return_value=b'game'):
                    files = package.contents(target, Path(tmp), CAMPAIGNS)
                package.write_archive(path, files)
                with patch.dict(package.IWADS, CAMPAIGN_HASHES):
                    actual = package.check_archive(path, files)
                self.assertEqual(set(actual), {'aynid/' + name for name in files})
                for name, wad in CAMPAIGNS.items():
                    self.assertEqual(actual['aynid/' + name], (wad, 0o644))
                self.assertNotIn('aynid/freedoom2.wad', actual)
                for name in (launcher, launcher2, maps):
                    self.assertTrue(actual['aynid/' + name][1] & stat.S_IXUSR)
                    self.assertIn(name.encode(), actual['aynid/README.txt'][0])
                self.assertNotIn(b'-iwad', actual['aynid/' + launcher][0])
                phase2 = actual['aynid/' + launcher2][0]
                if system == 'windows':
                    self.assertIn(b'"%~dp0doom-hare.exe" -iwad "%~dp0phase2\\freedoom2.wad" %*', phase2)
                else:
                    self.assertIn(b'exec "$dir/doom-hare" -iwad "$dir/phase2/freedoom2.wad" "$@"', phase2)
                script = actual['aynid/' + maps][0]
                self.assertIn(b'freedoom1.wad', script)
                for name in community.LEVELS.values():
                    self.assertIn(name.encode(), script)
                    self.assertNotIn(name.encode(), actual['aynid/' + launcher][0])
                    self.assertNotIn(name.encode(), phase2)
                for name in [*community.LEVELS.values(), 'README.txt', 'COPYING.txt', 'authors.txt',
                             'CREDITS-LEVELS.txt', 'SHA256SUMS']:
                    self.assertEqual(actual['aynid/maps/' + name][0],
                                     (package.ROOT / 'maps' / name).read_bytes())

    def test_archive_rejects_missing_or_corrupt_campaigns(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(package.IWADS, CAMPAIGN_HASHES):
            for archive in ('test.zip', 'test.tar.gz'):
                path = Path(tmp) / archive
                for name in CAMPAIGNS:
                    files = {key: (data, 0o644) for key, data in CAMPAIGNS.items()}
                    del files[name]
                    package.write_archive(path, files)
                    with self.assertRaisesRegex(ValueError, 'Missing'):
                        package.check_archive(path, files)
                    files[name] = (b'damaged', 0o644)
                    package.write_archive(path, files)
                    with self.assertRaisesRegex(ValueError, 'SHA-256'):
                        package.check_archive(path, files)

    def test_reject_extra_member(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'test.zip'
            files = {key: (data, 0o644) for key, data in CAMPAIGNS.items()}
            package.write_archive(path, files)
            with zipfile.ZipFile(path, 'a') as z:
                z.writestr('loose.txt', b'bad')
            with self.assertRaisesRegex(ValueError, 'Unexpected contents'):
                package.check_archive(path, files)

    def test_reject_escaping_paths(self):
        for name in ('../wad', 'dir/../../file', r'a\..\x', '/etc/name', 'C:/path', '.', ''):
            with self.assertRaises(ValueError):
                package.member(name)

    def test_reject_wrong_machine(self):
        amd64 = b'\x7fELF\x02\x01' + bytes(12) + b'\x3e\0'
        self.assertEqual(package.binary('linux-x64', amd64), amd64)
        for target in set(package.TARGETS) - {'linux-x64'}:
            with self.assertRaises(ValueError):
                package.binary(target, amd64)


class WindowTests(unittest.TestCase):
    def test_framebuffer_size_and_coverage(self):
        for w, h in ((960, 720), (1920, 1440)):
            row = bytes(range(256)) * (w // 64)
            self.assertEqual(windowcheck.check_frame(row * h), (w, h))
            # The original high-DPI regression drew only in the bottom left.
            partial = bytes(2 * w * h) + (row[:2*w] + bytes(2*w)) * (h // 2)
            with self.assertRaisesRegex(ValueError, 'Blank viewport'):
                windowcheck.check_frame(partial)
        for frame in (b'', bytes(960 * 720 * 4 - 1), bytes(1280 * 720 * 4)):
            with self.assertRaisesRegex(ValueError, 'framebuffer size'):
                windowcheck.check_frame(frame)

    def test_window_failure_retains_log_and_capture(self):
        def draw_blank(command, **kwargs):
            self.assertEqual(command[0], game)
            self.assertIn('-window-test', command)
            self.assertEqual(kwargs['cwd'], cwd)
            self.assertEqual(kwargs['env']['AYNID_HOME'], str(cwd))
            kwargs['stdout'].write(b'OpenGL driver diagnostic\n')
            (cwd / 'window.rgba').write_bytes(frame)

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            game = root / 'aynid' / 'doom-zig.exe'
            cwd = root / 'window test'
            frame = bytes(320 * 240 * 4)
            errors = io.StringIO()
            with (patch.dict(os.environ, DISPLAY=':10'),
                  patch.object(windowcheck.subprocess, 'run', side_effect=draw_blank),
                  redirect_stdout(io.StringIO()), redirect_stderr(errors),
                  self.assertRaisesRegex(RuntimeError, 'doom-zig.exe window test failed')):
                windowcheck.check_window(game, cwd, root)
            self.assertIn('OpenGL driver diagnostic', errors.getvalue())
            self.assertIn('OpenGL driver diagnostic', (root / 'doom-zig.log').read_text())
            self.assertEqual((root / 'doom-zig.rgba').read_bytes(), frame)

    def test_missing_linux_display_fails(self):
        with (patch.object(sys, 'platform', 'linux'), patch.dict(os.environ, DISPLAY=''),
              self.assertRaisesRegex(RuntimeError, 'xvfb-run')):
            windowcheck.check_window(Path('game'), Path('scratch'), Path('logs'))


if __name__ == '__main__':
    unittest.main()
