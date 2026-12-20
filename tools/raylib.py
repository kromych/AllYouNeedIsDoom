"""Fetch and build raylib independently of any DOOM port."""
import argparse
import io
import os
from pathlib import Path
import shutil
import tarfile

from assets import ROOT, download, verify
from check import TARGETS, native, run

VERSION = '6.2'
TARBALL = ROOT / f'data/raylib-{VERSION}.tar.gz'
URL = f'https://github.com/raysan5/raylib/archive/refs/tags/{VERSION}.tar.gz'
DIGEST = 'df7a13129b1bec9e73a6962efff170beba310ee6eab8f94cd000b7316b4db5ee'
MODULES = ('raudio', 'rcore', 'rshapes', 'rtextures', 'rtext', 'rmodels', 'raylib_abi')


def source():
    TARBALL.parent.mkdir(exist_ok=True)
    if not TARBALL.exists():
        TARBALL.write_bytes(verify(download(URL), DIGEST))
    data = verify(TARBALL.read_bytes(), DIGEST)
    src = TARBALL.parent / f'raylib-{VERSION}/src'
    with tarfile.open(fileobj=io.BytesIO(data), mode='r:gz') as archive:
        for item in archive:
            if not item.isfile() or not item.name.startswith(f'raylib-{VERSION}/src/'):
                continue
            path = (TARBALL.parent / item.name).resolve()
            if not path.is_relative_to(src.resolve()):
                raise ValueError(item.name)
            path.parent.mkdir(exist_ok=True, parents=True)
            with archive.extractfile(item) as f, path.open('wb') as dest:
                shutil.copyfileobj(f, dest)
    return src


def flags(target, unit):
    options = ['--gnu', '-DPLATFORM_DESKTOP_RGFW', '-DGRAPHICS_API_OPENGL_33',
               '-DSTBIR_NO_SIMD', '-DSTBI_NO_SIMD', '-DSUPPORT_FILEFORMAT_MP3=0']
    system = target.split('-')[0]
    if system == 'linux':
        options += ['-DRGFW_NO_X11_CURSOR', '-DRGFW_NO_DPI', '-DRGFW_NO_X11_XI_PRELOAD']
    if unit == 'rcore':
        backend = {'macos': 'macos', 'windows': 'win32', 'linux': 'x11'}[system]
        options += ['-include', f'rgfw_{backend}_link.h']
        if system == 'linux':
            options += ['-include', 'X11/extensions/Xrandr.h']
    if unit == 'raudio':
        audio = {'macos': 'COREAUDIO', 'windows': 'WINMM', 'linux': 'ALSA'}[system]
        options += ['-DMA_NO_NEON', '-DMA_NO_SSE2', '-DMA_NO_AVX2',
                    '-DMA_ENABLE_ONLY_SPECIFIC_BACKENDS', '-DMA_ENABLE_NULL',
                    '-DMA_ENABLE_' + audio, '-DSUPPORT_FILEFORMAT_FLAC=0']
        if system == 'macos':
            options += ['-include', 'audio_macos_link.h']
    return options


def build(cc, target, opt, headers, src, out):
    if not (headers / 'rgfw_x11_link.h').exists():
        raise ValueError(f'Missing platform headers in {headers}')
    out.mkdir(exist_ok=True, parents=True)
    objects = []
    for unit in MODULES:
        print(f'{target} -{opt} raylib {unit}', flush=True)
        obj = out / (unit + '.o')
        folder = ROOT / 'tools' if unit == 'raylib_abi' else src
        run(cc, '-q', '--target=' + target, '-' + opt, '-c', *flags(target, unit),
            '-I', ROOT / 'tools/include', '-I', headers, '-I', src, folder / (unit + '.c'), '-o', obj)
        objects.append(obj)
    archive = out / 'libraylib.a'
    run(cc, '--target=' + target, '--ar', '-o', archive, *objects)
    return archive


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=TARGETS, default=native())
    parser.add_argument('--opt', choices=['O0', 'O'], default='O')
    parser.add_argument('--badc', default=os.environ.get('BADC', 'badc'))
    parser.add_argument('--headers', type=Path, default=ROOT / 'build/compiler/demos/include')
    parser.add_argument('--out', type=Path, default=ROOT / 'build')
    args = parser.parse_args()
    print(build(args.badc, args.target, args.opt, args.headers, source(),
                args.out / args.target / args.opt / 'raylib'))
