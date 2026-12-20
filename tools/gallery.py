"""Capture verified gameplay stills and assemble a GitHub-compatible carousel."""
import argparse
from dataclasses import dataclass
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from assets import ROOT, WAD, capture_hashes, ensure, reference, verify
from check import native, compare
from community import LEVELS

SHOTS = {'hare': 248, 'modula2': 13253, 'c3': 19841, 'zig': 21626, 'rust': 3150}


def encode(folder, output, names, framerate):
    output.mkdir(parents=True, exist_ok=True)
    for i, name in enumerate(names):
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', folder / f'{i}.ppm',
                        output / f'{name}.png'], check=True)
    # Each captured frame gets its own palette, preserving DOOM's indexed colors.
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-framerate', framerate,
                    '-i', folder / '%d.ppm', '-filter_complex',
                    'split[a][b];[a]palettegen=stats_mode=single:reserve_transparent=0[p];'
                    '[b][p]paletteuse=new=1:dither=none', '-loop', '0',
                    output / 'carousel.gif'], check=True)


@dataclass(frozen=True)
class Scene:
    port: str
    slot: str
    route: bytes
    community: bool = False
    skill: int = 3
    hud: bool = False

    @property
    def name(self):
        # Retain the original full-size links for the five community maps.
        return self.port if self.community else self.slot.lower()

    def demo(self):
        # Single-player Doom 1.9. Pad the route past the frame 120 capture.
        header = bytes([109, self.skill - 1, int(self.slot[1]), int(self.slot[3]),
                        0, 0, 0, 0, 0, 1, 0, 0, 0])
        return header + self.route + bytes(4 * 120) + b'\x80'


def move(tics, forward=0, strafe=0, turn=0, buttons=0):
    return struct.pack('bbbB', forward, strafe, turn, buttons) * tics


FIRE = move(100, buttons=1)
USE = move(1, buttons=2)

# Carousel order. These short demos move the player to each viewpoint and
# time the action. The original WADs, maps and game binaries stay intact.
SCENES = (
    Scene('c3', 'E3M6', move(23, 30) + move(1, turn=9, buttons=1) + FIRE, skill=4, hud=True),
    Scene('zig', 'E4M4', move(24, 30) + move(1, turn=-27) + move(24, 35)),
    Scene('modula2', 'E1M6', move(48, 50) + FIRE),
    Scene('hare', 'E3M3', move(12, 25) + move(1, turn=20)),
    Scene('rust', 'E2M9', move(15, 30, strafe=8) + FIRE, skill=4, hud=True),
    Scene('zig', 'E2M7', move(22, 50) + move(6, turn=4)),
    Scene('modula2', 'E1M9', move(18, 20, strafe=5) + move(1, turn=-8) + FIRE, community=True),
    Scene('rust', 'E4M8', move(16, 50) + USE + move(23) + move(37, 50)),
    Scene('c3', 'E2M4', move(18, 28) + FIRE, skill=4, hud=True),
    Scene('hare', 'E1M1', move(14, -25) + move(1, turn=124) + move(10, buttons=2) + FIRE, community=True),
    Scene('modula2', 'E3M4', move(18, 42, strafe=-7) + FIRE, skill=4, hud=True),
    Scene('zig', 'E2M2', move(10, 50) + USE + move(24) + USE + move(40, 50), community=True),
    Scene('c3', 'E2M1', move(9, 50, buttons=2) + move(15, 50) + move(10, 25, 15, 3), community=True),
    Scene('hare', 'E1M3', move(10, 50) + USE + move(24) + USE + move(40, 50)),
    Scene('rust', 'E2M7', move(5) + move(15, 28) + USE + move(1, turn=-14) + FIRE, community=True),
)


def capture(exe, scene):
    with tempfile.TemporaryDirectory() as scratch:
        folder = Path(scratch)
        (folder / 'view.lmp').write_bytes(scene.demo())
        args = [exe, '-iwad', WAD, '-smoke', '-nosound']
        if scene.community:
            args.extend(['-file', *(ROOT / 'maps' / name for name in LEVELS.values())])
        if not scene.hud:
            # Use the in-game full-width view without pickup messages.
            (folder / 'preferences.cfg').write_text('screenblocks=11\nusegamma=1\nshow_messages=0\n')
            args.append('-test-prefs')
        subprocess.run([*args, '-playdemo', 'view.lmp'], check=True, cwd=folder,
                       stdout=subprocess.DEVNULL, timeout=90,
                       env=dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=scratch))
        return (folder / 'video.rgba').read_bytes()


def desktop(build, folder):
    """Capture each scene in its named port and check the unencoded pixels."""
    golden = capture_hashes('gallery.sha256')
    for i, scene in enumerate(SCENES):
        exe = build / scene.port / ('play.exe' if os.name == 'nt' else 'play')
        data = verify(capture(exe, scene), golden[scene.name + '.rgba'])
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-f', 'rawvideo', '-video_size', '1280x800',
                        '-pixel_format', 'rgba', '-i', '-', '-frames:v', '1', folder / f'{i}.ppm'],
                       input=data, check=True)
    encode(folder, ROOT / 'screenshots/desktop', [scene.name for scene in SCENES], '2/5')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build', type=Path)
    parser.add_argument('--desktop', action='store_true', help='capture campaign and community maps at 1280 x 800')
    args = parser.parse_args()
    ensure()
    base = ROOT / 'build'
    if args.desktop:
        base /= 'desktop'
    build = (args.build or base / native() / 'O').resolve()
    with tempfile.TemporaryDirectory() as scratch:
        folder = Path(scratch)
        if args.desktop:
            return desktop(build, folder)
        golden = reference()
        for i, (lang, frame) in enumerate(SHOTS.items()):
            exe = build / lang / ('doom.exe' if os.name == 'nt' else 'doom')
            subprocess.run([exe, '-iwad', WAD, '-hl-frames', str(frame + 1),
                            '-hl-ppm', str(frame)], check=True, cwd=folder,
                           env=dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=scratch))
            compare('frame', golden[:frame + 1], (folder / 'hashes.txt').read_bytes().splitlines())
            shutil.move(folder / f'frame_{frame:05}.ppm', folder / f'{i}.ppm')
        encode(folder, ROOT / 'screenshots', SHOTS, '1/3')


if __name__ == '__main__':
    main()
