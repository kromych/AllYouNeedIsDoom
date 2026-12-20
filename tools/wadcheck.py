"""Exercise WAD and map preflight with temporary files and the desktop game."""
import os
from pathlib import Path
import struct
import subprocess
import tempfile

from assets import WAD2
from import_save import lumps


def wad(entries, magic=b'PWAD'):
    data = bytearray()
    directory = bytearray()
    for name, payload in entries:
        # Marker offsets have no meaning and must never be dereferenced.
        pos = 12 + len(data) if payload else 0xffffffff
        directory.extend(struct.pack('<II8s', pos, len(payload), name))
        data.extend(payload)
    return struct.pack('<4sII', magic, len(entries), 12 + len(data)) + data + directory


def check_wads(game, log):
    game = game.resolve()
    base = game.with_name('freedoom1.wad')
    entries = lumps(base.read_bytes())
    i = next(i for i, (name, _) in enumerate(entries) if name == 'E1M1')
    level = [(name.encode(), data) for name, data in entries[i:i+11]]
    with tempfile.TemporaryDirectory(prefix='wad tests ') as scratch:
        root = Path(scratch)
        directory = root / 'my games'
        directory.mkdir()
        env = dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=scratch,
                   DOOMWADDIR=str(directory),
                   DOOMWADPATH=os.pathsep.join(['', str(root / 'absent'), str(WAD2.parent)]))

        def launch(*args, error=None, start=None):
            proc = subprocess.run([game, '-smoke', '-classic', '-nosound', *args],
                                  cwd=root, env=env, capture_output=True, timeout=90)
            log.write(proc.stdout + proc.stderr)
            if error:
                if proc.returncode not in (-1, 255, 0xffffffff) or error not in proc.stderr:
                    raise ValueError(f'{args} expected {error!r}, got {proc.returncode} {proc.stderr!r}')
            elif proc.returncode or (start and start not in proc.stdout):
                raise ValueError(f'{args} failed to start {start!r}, see smoke.log')

        # The map after the episode is optional. A switch is never a number.
        launch('-warp', '1', '-nomonsters', start=b'startmap: 1  startepisode: 1')
        launch('-warp', '2', '07', '-skill', '5', start=b'startmap: 7  startepisode: 2')
        for args in [('-warp',), ('-warp', '0'), ('-warp', '1', '1a'), ('-warp', '1', '-2'),
                     ('-warp', '-nomonsters'), ('-warp', '2', '10'), ('-skill', '6'),
                     ('-skill', '0'), ('-episode', '2b'), ('-timer', '9'*32),
                     ('-loadgame', 'abc'), ('-loadgame', '6'), ('-iwad',),
                     ('-file',), ('-file', ''), ('-file', '-nomonsters'), ('-turbo', '-1')]:
            launch(*args, error=args[0].encode())
        launch('-iwad', '', error=b'IWAD')
        launch('-warp', '9', '9', error=b'E9M9')
        launch('-iwad', 'freedoom2.wad', '-warp', '12', start=b'startmap: 12  startepisode: 1')
        launch('-iwad', 'freedoom2.wad', '-warp', '12x', error=b'-warp')
        launch('-iwad', 'freedoom2.wad', '-warp', '0', error=b'-warp')
        (directory / 'extra.wad').write_bytes(wad([(b'EXTRA', b'test')]))
        launch('-file', 'extra.wad', '-warp', '1', start=b'startmap: 1  startepisode: 1')
        launch('-file', './extra.wad', error=b'./extra.wad')
        for prefix in [[], ['extra.wad'], ['extra.wad', '-nomonsters', '-file']]:
            launch('-file', *prefix, 'missing.wad', error=b'missing.wad')
        # Local files take priority over search paths.
        (root / 'extra.wad').write_bytes(b'')
        launch('-file', 'extra.wad', error=b'Short WAD header')

        def probe(contents, message, extra=None, iwad=False):
            (root / 'input.wad').write_bytes(contents)
            args = ['-iwad'] if iwad else ['-iwad', base, '-file']
            args.append('input.wad')
            if extra is not None:
                (root / 'more.wad').write_bytes(extra)
                args.append('more.wad')
            launch('-warp', '1', '1', *args, error=message, start=b'startmap: 1  startepisode: 1')

        probe(b'PWAD', b'Short WAD header')
        probe(wad([(b'X', b'x')])[:-1], b'Invalid WAD directory')
        for count, start in [(0xffffffff, 12), (1, 0xffffffff), (1, 0)]:
            probe(struct.pack('<4sII', b'PWAD', count, start) + bytes(16), b'Invalid WAD directory')
        for pos, size in [(28, 1), (0xffffffff, 2), (12, 0xffffffff)]:
            probe(struct.pack('<4sIIII8s', b'PWAD', 1, 12, pos, size, b'X'), b'Invalid lump bounds')
        for marker, title in [(b'IMPXA1', b'Heretic'), (b'ETTNA1', b'Hexen'), (b'AGRDA1', b'Strife')]:
            probe(wad([(marker, b'')], b'IWAD'), b'requires a ' + title + b' engine', iwad=True)

        probe(wad([level[0], (b'textmap', b'')]), b'unsupported UDMF format (TEXTMAP)')
        probe(wad([*level, (b'behavior', b'')]), b'unsupported Hexen format (BEHAVIOR)')
        probe(wad(level[:1]), b'missing THINGS')
        probe(wad(level[:2] + level[3:]), b'missing LINEDEFS')
        probe(wad(level[:-1]), b'missing BLOCKMAP', wad(level[-1:]))
        probe(wad([level[0], (b'THINGS', b'x'), *level[2:]]), b'invalid THINGS data')
        probe(wad([*level[:8], (b'SECTORS', bytes(32769 * 26)), *level[9:]]), b'too many SECTORS')
        probe(wad([*level[:-1], (b'BLOCKMAP', bytes(2))]), b'Short BLOCKMAP header')
        probe(wad([*level[:-1], (b'BLOCKMAP', bytes(8))]), b'Invalid BLOCKMAP dimensions')
        for start, line, end, error in [(-1, 0, -1, b'Invalid BLOCKMAP offset'),
                                        (7, 0, -1, b'Invalid BLOCKMAP offset'),
                                        (6, -1, 0, b'Invalid BLOCKMAP offset'),
                                        (5, 0, 0, b'Unterminated BLOCKMAP list'),
                                        (5, 32767, -1, b'Invalid BLOCKMAP line')]:
            data = struct.pack('<7h', 0, 0, 1, 1, start, line, end)
            probe(wad([*level[:-1], (b'BLOCKMAP', data)]), error)
        # Padding after the final list is harmless. A different file's BEHAVIOR
        # must not turn a valid Doom map into a Hexen map.
        level[-1] = (b'BLOCKMAP', bytes(level[-1][1]) + bytes(2))
        probe(wad([(name.lower(), data) for name, data in level]), None, wad([(b'BEHAVIOR', b'')]))
    print(f'{game.name} checked launch options, search paths, WAD directories and maps', flush=True)
