"""Exercise the legacy importer offline, before the large IWAD is installed."""
from hashlib import sha256
import os
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import import_save


def tiny_wad():
    # One sector, one line with a single side, one flat and one wall texture.
    entries = [(b'F_START', b''), (b'FLAT1', b''), (b'F_END', b''),
               (b'TEXTURE1', struct.pack('<I', 1)), (b'E1M1', b''),
               (b'SECTORS', struct.pack('<24xH', 17)),
               (b'LINEDEFS', struct.pack('<4x5H', 1, 2, 17, 0, 0xffff))]
    data = bytearray()
    directory = bytearray()
    for name, chunk in entries:
        directory.extend(struct.pack('<II8s', 12 + len(data), len(chunk), name))
        data.extend(chunk)
    return struct.pack('<4sII', b'IWAD', len(entries), 12 + len(data)) + data + directory


def legacy(bright=64, dark=7):
    data = bytearray(558)
    struct.pack_into('<24s16s7B', data, 0, b'TEST', b'version 109', 2, 1, 1, 1, 0, 0, 0)
    struct.pack_into('<12xH', data, 332, 17)           # sector
    struct.pack_into('<3H', data, 346, 0x101, 0, 17)   # mapped, spent line
    data[362] = 1                                    # actor
    struct.pack_into('<i', data, 364 + 36, 28)         # player sprite
    struct.pack_into('<i', data, 364 + 100, 149)       # player state
    struct.pack_into('<i', data, 364 + 132, 1)         # player one
    data[519] = 4                                    # light flash
    struct.pack_into('<ii', data, 520 + 28, bright, dark)
    data[-2:] = b'\x07\x1d'
    return data


class ImportSaveTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        self.home = root / 'new profile'
        self.source = root / '.savegame' / 'doomsav3.dsg'
        self.source.parent.mkdir()
        self.source.write_bytes(legacy())
        self.iwad = root / 'freedoom1.wad'
        self.iwad.write_bytes(tiny_wad())
        replacement = patch.object(import_save, 'WAD_SHA', sha256(tiny_wad()).hexdigest())
        replacement.start()
        self.addCleanup(replacement.stop)

    def copy(self, **kwargs):
        return import_save.import_save(self.source, self.iwad, None, self.home, **kwargs)

    def test_legacy_flash_and_profile(self):
        # This vector is also produced by DoomIncludeFile for a five-byte file.
        self.assertEqual(import_save.update(0xcbf29ce484222325, struct.pack('<Q', 5) + b'first'),
                         0x8cce8cb3b373c6ce)
        padded = legacy(-1987540855, 64)
        self.source.write_bytes(padded)
        dest = self.copy()
        self.assertEqual(self.source.read_bytes(), padded)
        self.assertEqual(dest.name, 'doomsav3.dsg')
        self.assertEqual(dest.parent.parent, self.home / 'saves')
        data = dest.read_bytes()
        self.assertEqual(data[:-8], legacy())
        tag = import_save.update(int(dest.parent.name, 16), legacy())
        self.assertEqual(data[-8:], struct.pack('<Q', tag))
        dest.write_bytes(b'my existing slot')
        with self.assertRaises(FileExistsError):
            self.copy()
        self.assertEqual(dest.read_bytes(), b'my existing slot')
        self.assertEqual(self.copy(slot=5).read_bytes(), data)

    def test_concurrent_save_wins(self):
        link = os.link

        def racing_link(source, destination):
            destination.write_bytes(b'new game')
            link(source, destination)

        with patch.object(os, 'link', side_effect=racing_link), self.assertRaises(FileExistsError):
            self.copy()
        dest, = self.home.glob('saves/*/*')
        self.assertEqual(dest.read_bytes(), b'new game')

    def test_reject_uncertain_stream_before_writing(self):
        bad = [legacy()[:length] for length in (0, 50, 331, 352, 517, 557)]
        bad.extend([legacy() + bytes(8), bytes(0x2c001), legacy(64, 9)])
        # Description, header, player, geometry, actor, special, terminator.
        for offset in (0, 24, 40, 42, 45, 51, 164, 296, 336, 344, 346, 348, 350,
                       356, 362, 400, 452, 464, 496, 518, 519, 532, 556, 557):
            data = legacy()
            data[offset] = 255
            bad.append(data)
        for i, data in enumerate(bad):
            with self.subTest(case=i):
                self.source.write_bytes(data)
                with self.assertRaises(ValueError):
                    self.copy()
                self.assertFalse(self.home.exists())

    def test_wrong_campaign_or_wad(self):
        with self.assertRaises(ValueError):
            import_save.import_save(self.source, self.iwad, import_save.ROOT / 'maps', self.home)
        self.iwad.write_bytes(b'other data')
        with self.assertRaisesRegex(ValueError, 'SHA-256'):
            self.copy()
        self.assertFalse(self.home.exists())


if __name__ == '__main__':
    unittest.main()
