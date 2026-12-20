"""Copy a trusted legacy All You Need Is Doom save into an empty profile slot."""
import argparse
from functools import cache
import os
from pathlib import Path
import re
import struct
import tempfile

from assets import ROOT, SRC, WAD, WAD_SHA, verify
from community import LEVELS


def update(tag, data):
    """Match the per-campaign FNV-1a calculation in src/platform/files.c."""
    for byte in data:
        tag = ((tag ^ byte) * 0x100000001b3) & 0xffffffffffffffff
    return tag


def campaign(iwad, maps):
    files = [verify(iwad.read_bytes(), WAD_SHA)]
    if maps:
        # The supplied directory cannot attest to its own contents.
        sums = (ROOT / 'maps/SHA256SUMS').read_text().splitlines()
        for name, line in zip(LEVELS.values(), sums, strict=True):
            digest, filename = line.split()
            if filename != name:
                raise ValueError('Unexpected map manifest')
            files.append(verify((maps / name).read_bytes(), digest))
    return files


def lumps(wad):
    # Called only after the full WAD digest has matched a pinned asset.
    count, offset = struct.unpack_from('<II', wad, 4)
    data = memoryview(wad)
    directory = struct.iter_unpack('<II8s', data[offset:offset + 16 * count])
    return [(name.rstrip(b'\0').decode(), data[start:start + size]) for start, size, name in directory]


def word(data, offset):
    return struct.unpack_from('<i', data, offset)[0]


@cache
def actor_images():
    # The Rust port keeps the canonical state table as plain integers. Use
    # that data directly so each sprite and frame must match its state.
    source = (SRC / 'rust/info.rs').read_text(encoding='utf-8')
    match = re.search(r'static FRAMES: \[i32; 4835\] = \[([0-9,\s-]+)\];', source)
    if not match:
        raise ValueError('Cannot verify the actor state table')
    fields = [int(n) for n in match[1].strip().rstrip(',').split(',')]
    if len(fields) != 967 * 5:
        raise ValueError('Incomplete actor state table')
    return list(zip(fields[::5], fields[1::5]))


class LegacySave:
    """Read the little-endian Doom 1.9 stream in src/*/p_saveg order."""

    def __init__(self, data):
        self.data = memoryview(data)
        self.pos = 0

    def take(self, count):
        chunk = self.data[self.pos:self.pos + count]
        if len(chunk) != count:
            raise ValueError('Truncated save')
        self.pos += count
        return chunk

    def aligned(self, count):
        if any(self.take(-self.pos % 4)):
            raise ValueError('Unexpected alignment bytes')
        return self.take(count)

    def player(self):
        header = self.take(50)
        if (header[24:40] != b'version 109'.ljust(16, b'\0') or header[40] > 4
                or header[43:47] != b'\1\0\0\0' or not 1 <= header[41] <= 4 or not 1 <= header[42] <= 9):
            raise ValueError('Expected a single-player Doom 1.9 episode save')
        if not re.fullmatch(rb'[ -~]{0,23}\0+', header[:24]):
            raise ValueError('Invalid slot description')
        player = self.aligned(280)
        if (word(player, 4) not in (0, 1) or word(player, 112) not in range(9)
                or word(player, 116) not in (*range(9), 10)
                or any(word(player, offset) not in range(90) for offset in (244, 260))):
            raise ValueError('Invalid player or weapon state')
        return f'E{header[41]}M{header[42]}'

    def world(self, files, level):
        base = lumps(files[0])
        names = [name for name, _ in base]
        flats = names.index('F_END') - names.index('F_START') - 1
        textures = sum(word(data, 0) for name, data in base if name in ('TEXTURE1', 'TEXTURE2'))
        if len(files) > 1 and level in LEVELS:
            base = lumps(files[1 + list(LEVELS).index(level)])
            names = [name for name, _ in base]
        start = names.index(level)
        geometry = dict(base[start+1:start+11])
        sectors = geometry['SECTORS']
        # Sector tags and line tags survive gameplay. An action can be spent
        # and a line can be revealed on the automap.
        for (tag,) in struct.iter_unpack('<24xH', sectors):
            floor, ceiling, saved = struct.unpack('<4xHH4xH', self.take(14))
            if saved != tag or floor >= flats or ceiling >= flats:
                raise ValueError(f'Sector mismatch on {level}')
        for flags, action, tag, front, back in struct.iter_unpack('<4x5H', geometry['LINEDEFS']):
            bits, special, saved = struct.unpack('<3H', self.take(6))
            if (bits ^ flags) & ~0x100 or special not in (0, action) or saved != tag:
                raise ValueError(f'Line mismatch on {level}')
            for side in (front, back):
                if side != 0xffff and any(t >= textures for t in struct.unpack('<4x3H', self.take(10))):
                    raise ValueError(f'Invalid wall texture on {level}')
        return len(sectors) // 26

    def actors(self):
        players = 0
        while (tag := self.take(1)[0]) != 0:
            if tag != 1:
                raise ValueError('Unknown actor record')
            actor = self.aligned(154)
            kind = word(actor, 88)
            sprite, frame = struct.unpack_from('<ii', actor, 36)
            owner = word(actor, 132)
            # Boss targets and teleport destinations spawn in the null state.
            state = word(actor, 100)
            marker = kind in (27, 41) and state == 0
            if (kind not in range(137) or (not marker and state not in range(90, 967))
                    or (sprite, frame) != actor_images()[state] or word(actor, 112) not in range(9)
                    or owner != int(kind == 0) or (owner and state not in range(149, 174))):
                raise ValueError('Invalid actor reference')
            players += owner
        if players != 1:
            raise ValueError('Expected one player body')

    def effects(self, sectors):
        sizes = (48, 40, 42, 56, 36, 36, 28)
        counts = [0] * len(sizes)
        flash_layout = None
        while (tag := self.take(1)[0]) != 7:
            if tag >= len(sizes):
                raise ValueError('Unknown special effect')
            effect = self.aligned(sizes[tag])
            sector = word(effect, (16, 16, 20, 12, 12, 12, 12)[tag])
            counts[tag] += 1
            if sector not in range(sectors) or (tag in (0, 3) and counts[tag] > 30):
                raise ValueError('Invalid sector or too many moving platforms')
            if tag == 4:
                # Earlier Hare builds serialized one padding word and the
                # bright mask, omitting the constant dark mask. Other ports
                # serialized both masks. A single file must use one layout.
                bright, dark = struct.unpack_from('<ii', effect, 28)
                padded = dark == 64
                if (not padded and (bright, dark) != (64, 7)) or flash_layout not in (None, padded):
                    raise ValueError('Unknown light flash layout')
                flash_layout = padded
                if padded:
                    struct.pack_into('<ii', effect, 28, 64, 7)
        if self.take(1)[0] != 29 or self.pos != len(self.data):
            raise ValueError('Invalid save ending or already imported')


def import_save(source, iwad, maps, home, slot=None):
    match = re.fullmatch(r'doomsav([0-5])\.dsg', source.name)
    if not match:
        raise ValueError('Choose a legacy doomsav0.dsg through doomsav5.dsg file')
    if slot is None:
        slot = int(match[1])
    if slot not in range(6):
        raise ValueError('Invalid destination slot')
    with source.open('rb') as stream:
        data = bytearray(stream.read(0x2c001))
    if len(data) > 0x2c000:
        raise ValueError('Exceeds the legacy save limit')
    save = LegacySave(data)
    level = save.player()
    files = campaign(iwad, maps)
    sectors = save.world(files, level)
    save.actors()
    save.effects(sectors)

    tag = 0xcbf29ce484222325
    for wad in files:
        tag = update(update(tag, struct.pack('<Q', len(wad))), wad)
    dest = home / 'saves' / f'{tag:016x}' / f'doomsav{slot}.dsg'
    if os.path.lexists(dest):
        raise FileExistsError(f'Occupied slot {dest}')
    sealed = data + struct.pack('<Q', update(tag, data))
    home.mkdir(mode=0o700, parents=True, exist_ok=True)
    dest.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Publish only a complete file. A racing save wins without being replaced.
    with tempfile.TemporaryDirectory(dir=dest.parent) as scratch:
        pending = Path(scratch) / 'pending'
        pending.write_bytes(sealed)
        os.link(pending, dest)
    return dest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--iwad', type=Path, default=WAD, help='Freedoom Phase 1 v0.13.0')
    parser.add_argument('--maps', type=Path, help='the maps folder for a PlayMaps save')
    parser.add_argument('--home', type=Path, help='destination profile, defaults to AYNID_HOME or ~/.aynid')
    parser.add_argument('--slot', type=int, choices=range(6), help='alternate empty slot')
    args = parser.parse_args()
    home = args.home or Path(os.environ.get('AYNID_HOME') or Path.home() / '.aynid')
    try:
        print(import_save(args.source, args.iwad, args.maps, home, args.slot))
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == '__main__':
    main()
