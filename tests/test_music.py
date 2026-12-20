"""Check music fixture ordering and that it cannot silently lose a track."""
from pathlib import Path
import struct
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import desktop
import music


def fixture():
    # Put the bank last and the tracks in reverse order to exercise sorting.
    names = [f'D_{i:02d}'.encode() for i in range(38)] + [b'D_INTRO', b'D_INTROA', b'D_VICTOR']
    data = bytearray(12)
    directory = bytearray()
    for name in [*reversed(names), b'GENMIDI']:
        lump = b'#OPL_II#' if name == b'GENMIDI' else b'MThd' + name
        directory.extend(struct.pack('<II8s', len(data), len(lump), name))
        data.extend(lump)
    struct.pack_into('<4sII', data, 0, b'IWAD', 42, len(data))
    return data + directory


class MusicTests(unittest.TestCase):
    def test_bank_before_sorted_songs(self):
        data = music.inputs(fixture())
        chunks = []
        while data:
            size, = struct.unpack_from('<I', data)
            chunks.append(data[4:4+size])
            data = data[4+size:]
        self.assertEqual(chunks[0], b'#OPL_II#')
        self.assertEqual(len(chunks[1:]), 41)
        self.assertEqual(chunks[1:], sorted(chunks[1:]))
        self.assertEqual(chunks[39], b'MThdD_INTRO')

    def test_reject_bad_directory_and_tracks(self):
        data = fixture()
        for damaged in [data[:-1], data.replace(b'D_00', b'D_01'),
                        data.replace(b'MThd', b'junk', 1), data.replace(b'#OPL', b'nope')]:
            with self.assertRaises(ValueError):
                music.inputs(damaged)

    def test_separate_audio_references(self):
        hashes = desktop.golden_hashes()
        names = ['music.pcm', 'effects.pcm', 'sound.pcm', 'phase2/sound.pcm', 'scores.pcm', 'mus.pcm']
        self.assertEqual(len({hashes[name] for name in names}), len(names))
        for name in names:
            self.assertRegex(hashes[name], r'^[0-9a-f]{64}$')

    def test_mus_override(self):
        midi, mus = music.equivalent_scores()
        self.assertEqual(midi[:4], b'MThd')
        magic, size, start = struct.unpack_from('<4sHH', mus)
        self.assertEqual(magic, b'MUS\x1a')
        self.assertEqual(start + size, len(mus))
        self.assertEqual(mus[-1], 0x60)
        wad = music.music_wad(mus)
        magic, count, offset = struct.unpack_from('<4sII', wad)
        self.assertEqual((magic, count), (b'PWAD', 1))
        pos, length, name = struct.unpack_from('<II8s', wad, offset)
        self.assertEqual(name.rstrip(b'\0'), b'D_E1M1')
        self.assertEqual(wad[pos:pos + length], mus)


if __name__ == '__main__':
    unittest.main()
