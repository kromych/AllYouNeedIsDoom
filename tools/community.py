"""Bundle the five Freedoom Attic levels and check their video and audio."""
import os
from pathlib import Path
import subprocess
import tempfile

from assets import ROOT, capture_hashes, verify

LEVELS = {
    'E1M1': 'entry003.wad',
    'E1M9': 'entry004.wad',
    'E2M1': 'entry005.wad',
    'E2M2': 'entry006.wad',
    'E2M7': 'entry008.wad',
}
LAUNCHER = {'linux': 'PlayMaps', 'macos': 'PlayMaps.command', 'windows': 'PlayMaps.cmd'}


def script(system):
    # Start at E1M1 by default. A player's -warp can still select any slot.
    if system == 'windows':
        maps = ' '.join(f'"%~dp0maps\\{name}"' for name in LEVELS.values())
        return (f'@echo off\r\n"%~dp0doom-hare.exe" -iwad "%~dp0freedoom1.wad" '
                f'-file {maps} -episode 1 %*\r\n').encode()
    maps = ' '.join(f'"$dir/maps/{name}"' for name in LEVELS.values())
    return (f'#!/bin/sh\nset -eu\ndir=$(dirname "$0")\n'
            f'exec "$dir/doom-hare" -iwad "$dir/freedoom1.wad" -file {maps} -episode 1 "$@"\n').encode()


def bundle(system):
    folder = ROOT / 'maps'
    files = {LAUNCHER[system]: (script(system), 0o755)}
    for name in ('README.txt', 'COPYING.txt', 'authors.txt', 'CREDITS-LEVELS.txt', 'SHA256SUMS'):
        files['maps/' + name] = ((folder / name).read_bytes(), 0o644)
    sums = (folder / 'SHA256SUMS').read_text().splitlines()
    if len(sums) != len(LEVELS):
        raise ValueError('Expected exactly five community map checksums')
    for row, name in zip(sums, LEVELS.values()):
        digest, filename = row.split()
        if filename != name:
            raise ValueError(f'Expected a checksum for {name}')
        files['maps/' + name] = (verify((folder / name).read_bytes(), digest), 0o644)
    return files


MAP_MODES = {
    'default': [],
    'r4a4': ['-art-scale', '4'],
    'mmpx8': ['-mmpx'],
    'mmpx4': ['-mmpx', '-art-scale', '4'],
    'classic': ['-classic'],
}


def check_maps(program, log, *, launcher=False, mode='default'):
    """Start outside the installation and require fresh captures on each level."""
    classic = capture_hashes('maps.sha256')
    video = classic if mode == 'classic' else capture_hashes('hd.sha256')
    prefix = '' if mode in ('default', 'classic') else mode + '/'
    args = [program, *MAP_MODES[mode]]
    if not launcher:
        args.extend(['-file', *(program.parent / 'maps' / name for name in LEVELS.values())])
    with tempfile.TemporaryDirectory(prefix='map tests ') as work:
        for slot in LEVELS:
            cwd = Path(work) / slot
            cwd.mkdir()
            warp = [] if launcher and slot == 'E1M1' else ['-warp', slot[1], slot[3]]
            subprocess.run([*args, *warp, '-smoke'], cwd=cwd, check=True, timeout=90,
                           shell=program.suffix == '.cmd', stdout=log, stderr=subprocess.STDOUT,
                           env=dict(os.environ, HOME=work, USERPROFILE=work, AYNID_HOME=work))
            verify((cwd / 'video.rgba').read_bytes(), video[prefix + slot + '/video.rgba'])
            verify((cwd / 'sound.pcm').read_bytes(), classic[slot + '/sound.pcm'])
    print(f'{program.name} matched {mode} video and audio on all five community maps', flush=True)
