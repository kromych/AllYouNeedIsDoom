"""Package five desktop ports, both Freedoom campaigns and the community maps."""
import argparse
import gzip
import hashlib
import io
import os
from pathlib import Path, PurePosixPath
import subprocess
import tarfile
import tempfile
import zipfile

from assets import ROOT, URL, ZIP_SHA, WAD_SHA, WAD2_SHA, capture_hashes, download, verify
from check import EXTENSIONS, TARGETS, native
import community
import raylib
from savecheck import check_saves
from windowcheck import check_window

FOLDER = 'aynid'
# Keep only Phase 1 beside the executables for automatic IWAD discovery.
IWADS = {'freedoom1.wad': WAD_SHA, 'phase2/freedoom2.wad': WAD2_SHA}
START = {
    'linux': 'Play',
    'macos': 'Play.command',
    'windows': 'Play.cmd',
}
START2 = {
    'linux': 'Play2',
    'macos': 'Play2.command',
    'windows': 'Play2.cmd',
}
SHELL = b'''#!/bin/sh
set -eu
exec "$(dirname "$0")/doom-hare" "$@"
'''
BATCH = b'@echo off\r\n"%~dp0doom-hare.exe" %*\r\n'
SHELL2 = b'''#!/bin/sh
set -eu
dir=$(dirname "$0")
exec "$dir/doom-hare" -iwad "$dir/phase2/freedoom2.wad" "$@"
'''
BATCH2 = b'@echo off\r\n"%~dp0doom-hare.exe" -iwad "%~dp0phase2\\freedoom2.wad" %*\r\n'


def start_script(system, phase=1):
    if phase == 1:
        return START[system], BATCH if system == 'windows' else SHELL
    if phase == 2:
        return START2[system], BATCH2 if system == 'windows' else SHELL2
    raise ValueError(f'Unknown Freedoom phase {phase}')


def filename(target):
    suffix = '.zip' if target.startswith('windows') else '.tar.gz'
    return 'aynid-' + target.replace('aarch64', 'arm64') + suffix


def binary(target, data):
    system, cpu = target.split('-')
    arm = cpu in ('arm64', 'aarch64')
    if system == 'windows':
        offset = int.from_bytes(data[60:64], 'little')
        machine = b'\x64\xaa' if arm else b'\x64\x86'
        valid = data[:2] == b'MZ' and data[offset:offset+6] == b'PE\0\0' + machine
    elif system == 'linux':
        machine = b'\xb7\0' if arm else b'\x3e\0'
        valid = data[:6] == b'\x7fELF\x02\x01' and data[18:20] == machine
    else:
        valid = data[:8] == b'\xcf\xfa\xed\xfe\x0c\0\0\x01'
    if not valid:
        raise ValueError(f'Wrong executable format for {target}')
    if os.fsencode(ROOT) in data or os.fsencode(Path.home()) + b'/' in data:
        raise ValueError('Executable contains a local build path')
    return data


def freedoom_files(data):
    with zipfile.ZipFile(io.BytesIO(verify(data, ZIP_SHA))) as archive:
        prefix = 'freedoom-0.13.0/'
        files = {name: verify(archive.read(prefix + PurePosixPath(name).name), digest)
                 for name, digest in IWADS.items()}
        for name in ('COPYING.txt', 'CREDITS.txt', 'CREDITS-MUSIC.txt'):
            files['licenses/FREEDOOM-' + name] = archive.read(prefix + name)
    return files


def notices(freedoom, compiler):
    data = freedoom.read_bytes() if freedoom else download(URL)
    files = freedoom_files(data)
    files['licenses/COPYING'] = (ROOT / 'COPYING').read_bytes()
    files['licenses/COPYING3'] = (ROOT / 'COPYING3').read_bytes()
    files['licenses/runtime.txt'] = (compiler / 'LICENSE').read_bytes()
    data = verify(raylib.TARBALL.read_bytes(), raylib.DIGEST)
    with tarfile.open(fileobj=io.BytesIO(data), mode='r:gz') as archive:
        def read(name):
            return archive.extractfile(f'raylib-{raylib.VERSION}/' + name).read()
        files['licenses/raylib.txt'] = read('LICENSE')
        files['licenses/RGFW.txt'] = read('src/external/RGFW/RGFW.h').split(b'*/', 1)[0] + b'*/\n'
        audio = read('src/external/miniaudio.h')
        files['licenses/miniaudio.txt'] = audio[audio.rindex(b'ALTERNATIVE 2 - MIT No Attribution'):]
    return files


def contents(target, build, common):
    system = target.split('-')[0]
    win = system == 'windows'
    suffix = '.exe' if win else ''
    files = {name: (data, 0o644) for name, data in common.items()}
    launcher, script = start_script(system)
    files[launcher] = (script, 0o755)
    launcher2, script2 = start_script(system, phase=2)
    files[launcher2] = (script2, 0o755)
    files.update(community.bundle(system))
    for lang in EXTENSIONS:
        exe = build / target / 'O' / lang / ('play' + suffix)
        files['doom-' + lang + suffix] = (binary(target, exe.read_bytes()), 0o755)
    example = r'.\Play2.cmd' if win else f'./{launcher2}'
    help_text = f"""All You Need Is Doom

Keep the extracted aynid folder together. Choose a launcher to play.

  {launcher}      Freedoom Phase 1
  {launcher2}     Freedoom Phase 2
  {community.LAUNCHER[system]}  Five community maps starting at E1M1

See maps/README.txt for the map list, launch commands and credits.
To jump straight to the first level of Phase 2, open a terminal in
the aynid folder and run
  {example} -warp 1

The game searches the current directory and then its own folder.
Use {launcher} with -iwad path/to/file.wad to choose a different game file.
Use -file path/to/map.wad to load a compatible add-on.

Your home directory contains a .aynid folder with preferences.cfg and saves.
Each campaign and each combination of map files have separate saves.
Set AYNID_HOME to a writable directory to use a different profile.

Press Esc for the menu. Use the arrows and Enter to start a new game.
Move with W A S D, aim with the mouse, fire with Ctrl or a left click,
and use doors and switches with E or Space. Use the number keys or the
mouse wheel to switch weapons. Hold Shift to run. Press Home to turn
always-run on or off. With always-run on, hold Shift to walk.

Press F2 to save, F3 to load, F6 to quicksave and F9 to quickload.
If you have no quicksave slot yet, F9 lets you choose one to load.
Quit the game before editing preferences.cfg.

The first launch uses 1280 x 800 with 8x Scale2x artwork.
F11 cycles through 320 x 200, 640 x 400 and 1280 x 800.
F12 cycles through 1x, 2x, 4x and 8x texture and sprite detail.
Pass -mmpx to try MMPX or -scale2x to return to Scale2x.
Use -render-scale 2 -art-scale 4 for a 640 x 400 view with 4x artwork.
Use -classic for the original display and key bindings.
For the enhanced view, use high detail and a full-width screen size.

Adjust the soundtrack and effects in Options > Sound Volume.
Use -nomusic for effects only, -nosfx for music only or -nosound for silence.
The game plays MUS and MIDI tracks with the WAD's GENMIDI instruments.

The game data is Freedoom Phase 1 and Phase 2, version 0.13.0.
Licenses and credits are in the licenses and maps folders.
Source and build instructions are available with this release at
https://github.com/kromych/AllYouNeedIsDoom/releases
"""
    files['README.txt'] = (help_text.encode(), 0o644)
    return files


def member(name):
    path = PurePosixPath(name)
    if (not name or name.startswith('/') or '\\' in name or ':' in name
            or '..' in path.parts or str(path) != name or name == '.'):
        raise ValueError(f'Invalid package path {name!r}')
    return FOLDER + '/' + name


def write_archive(path, files):
    if path.suffix == '.zip':
        with zipfile.ZipFile(path, 'w') as archive:
            for name, (data, mode) in sorted(files.items()):
                entry = zipfile.ZipInfo(member(name))
                entry.create_system = 3
                entry.external_attr = (0o100000 | mode) << 16
                archive.writestr(entry, data, compress_type=zipfile.ZIP_DEFLATED)
    else:
        with gzip.GzipFile(str(path), 'wb', mtime=0, compresslevel=6) as output:
            with tarfile.open(fileobj=output, mode='w') as archive:
                for name, (data, mode) in sorted(files.items()):
                    info = tarfile.TarInfo(member(name))
                    info.size = len(data)
                    info.mode = mode
                    archive.addfile(info, io.BytesIO(data))


def check_archive(path, files):
    expected = {member(k): v for k, v in files.items()}
    if path.suffix == '.zip':
        with zipfile.ZipFile(path) as archive:
            actual = {item.filename: (archive.read(item), item.external_attr >> 16 & 0o777)
                      for item in archive.infolist()}
            count = len(archive.infolist())
    else:
        with tarfile.open(path, 'r:gz') as archive:
            actual = {item.name: (archive.extractfile(item).read(), item.mode)
                      for item in archive if item.isfile()}
            count = len(archive.getmembers())
    if actual != expected or len(expected) != count:
        raise ValueError(f'Unexpected contents in {path.name}')
    if {PurePosixPath(p).parts[0] for p in actual} != {'aynid'}:
        raise ValueError('Archive must contain just the aynid directory')
    for name, digest in IWADS.items():
        if member(name) not in actual:
            raise ValueError(f'Missing {name} in {path.name}')
        verify(actual[member(name)][0], digest)
    return actual


def try_launcher(target, entries, diagnostics, window_test=False, opengl32=None):
    diagnostics.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='game bundle ') as work, (diagnostics / 'launch.log').open('wb') as log:
        root = Path(work).resolve()
        # Use the bytes and permissions read back from the verified archive.
        for name, (data, mode) in entries.items():
            dest = root / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            dest.chmod(mode)
        folder = root / FOLDER
        system = target.split('-')[0]
        launcher = folder / START[system]
        launcher2 = folder / START2[system]
        suffix = '.exe' if target.startswith('windows') else ''
        games = [folder / ('doom-' + lang + suffix) for lang in EXTENSIONS]
        golden = capture_hashes('desktop.sha256', 'hd.sha256')

        def check_game(game, cwd, *args, phase=1):
            cwd.mkdir()
            log.write(f'Checking {game.name} from {cwd.name}\n'.encode())
            log.flush()
            warp = ['1'] if phase == 2 else ['1', '1']
            subprocess.run([game, *args, '-smoke', '-warp', *warp, '-nomonsters'],
                           shell=game.suffix == '.cmd',
                           cwd=cwd, check=True, timeout=90, stdout=log, stderr=subprocess.STDOUT,
                           env=dict(os.environ, HOME=work, USERPROFILE=work, AYNID_HOME=str(cwd)))
            if phase == 2:
                video, audio = 'phase2/video.rgba', 'phase2/sound.pcm'
            else:
                video = 'mmpx8/video.rgba' if '-mmpx' in args else 'default/video.rgba'
                if '-classic' in args:
                    video = 'video.rgba'
                audio = 'sound.pcm'
            verify((cwd / 'video.rgba').read_bytes(), golden[video])
            verify((cwd / 'sound.pcm').read_bytes(), golden[audio])

        # Play2 must locate its own WAD even when launched from another directory.
        check_game(launcher2, root / 'phase 2 launcher', phase=2)
        iwad2 = Path('..') / FOLDER / 'phase2/freedoom2.wad'
        for game in [launcher, *games]:
            check_game(game, root / ('outside ' + game.name))
            check_game(game, root / ('phase 2 ' + game.name), '-iwad', iwad2, phase=2)
        check_game(launcher, root / 'mmpx', '-mmpx')
        community.check_maps(folder / community.LAUNCHER[system], log, launcher=True)
        check_saves(folder, log)
        if window_test:
            if opengl32:
                # Only the temporary test installation gets the Windows software driver.
                (folder / 'opengl32.dll').write_bytes(binary(target, opengl32.read_bytes()))
            for game in games:
                check_window(game, root / ('window ' + game.stem), diagnostics)
            if opengl32:
                (folder / 'opengl32.dll').unlink()
        # A launcher must preserve the caller's path and forward -iwad.
        other = root / 'other data'
        other.mkdir()
        (folder / 'freedoom1.wad').rename(other / 'freedoom1.wad')
        check_game(launcher, root / 'caller', '-classic', '-iwad', Path('..') / other.name / 'freedoom1.wad')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=TARGETS, action='append')
    parser.add_argument('--build', type=Path, default=ROOT / 'build/desktop')
    parser.add_argument('--compiler', type=Path, default=ROOT / 'build/compiler')
    parser.add_argument('--freedoom', type=Path, help='local Freedoom 0.13.0 ZIP')
    parser.add_argument('--out', type=Path, default=ROOT / 'build/dist')
    parser.add_argument('--window-test', action='store_true', help='check all five native windows after extraction')
    parser.add_argument('--opengl32', type=Path, help='software OpenGL DLL for the Windows window tests only')
    parser.add_argument('--diagnostics', type=Path, default=ROOT / 'build/verification')
    args = parser.parse_args()
    targets = args.target or [native()]
    if args.window_test and native() not in targets:
        parser.error('--window-test requires a native package')
    if args.opengl32 and not (args.window_test and native().startswith('windows')):
        parser.error('--opengl32 requires --window-test on Windows')
    args.out.mkdir(parents=True, exist_ok=True)
    common = notices(args.freedoom, args.compiler)
    sums = []
    for target in targets:
        path = args.out / filename(target)
        files = contents(target, args.build, common)
        write_archive(path, files)
        actual = check_archive(path, files)
        if target == native():
            try_launcher(target, actual, args.diagnostics / target, args.window_test, args.opengl32)
        sums.append(f'{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n')
        print(f'Verified {path.name} including {len(actual)} files under {FOLDER}/', flush=True)
    (args.out / 'SHA256SUMS').write_text(''.join(sorted(sums)), newline='\n')


if __name__ == '__main__':
    main()
