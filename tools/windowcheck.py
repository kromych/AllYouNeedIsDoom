"""Validate the real 4:3 raylib window readback on normal and high-DPI displays."""
from math import isqrt
import os
import shutil
import subprocess
import sys


def check_frame(frame):
    # One logical point may cover several framebuffer pixels.
    unit = isqrt(len(frame) // 48)
    w, h = 4 * unit, 3 * unit
    if not unit or len(frame) != w * h * 4:
        raise ValueError(f'Unexpected framebuffer size {len(frame)}')
    for x in (w // 8, 7 * w // 8):
        for y in (h // 8, 7 * h // 8):
            region = {frame[4*(j*w+i):4*(j*w+i)+3] for j in range(y-h//10, y+h//10, 3)
                      for i in range(x-w//10, x+w//10, 3)}
            if len(region) < 3:
                raise ValueError(f'Blank viewport near {x},{y}')
    return w, h


def check_window(game, cwd, diagnostics):
    """Run the extracted executable in a fresh directory and retain failure evidence."""
    if sys.platform.startswith('linux') and not os.environ.get('DISPLAY'):
        raise RuntimeError('No X11 display. Run the window test under xvfb-run with Mesa installed.')
    cwd.mkdir()
    log = diagnostics / (game.stem + '.log')
    capture = cwd / 'window.rgba'
    print(f'Testing the packaged {game.name} window', flush=True)
    try:
        with log.open('wb') as stream:
            subprocess.run([game, '-window-test', '-warp', '1', '1', '-nomonsters'],
                           env=dict(os.environ, HOME=str(cwd), USERPROFILE=str(cwd), AYNID_HOME=str(cwd)),
                           cwd=cwd, check=True, timeout=120, stdout=stream, stderr=subprocess.STDOUT)
        w, h = check_frame(capture.read_bytes())
        renderer = next((line.strip() for line in log.read_text(errors='replace').splitlines()
                         if 'Renderer:' in line), '')
        print(f'{game.name} framebuffer {w} x {h} {renderer}', flush=True)
    except (subprocess.SubprocessError, OSError, ValueError) as error:
        if capture.exists():
            shutil.copyfile(capture, diagnostics / (game.stem + '.rgba'))
        if log.exists():
            print(log.read_text(errors='replace')[-3500:], file=sys.stderr)
        raise RuntimeError(f'{game.name} window test failed. A working OpenGL 3.3 display is required. '
                           f'See {log}') from error
