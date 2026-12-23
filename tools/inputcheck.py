"""Check that a desktop port keeps every mouse movement and opens the menu safely."""
import os
import subprocess
import tempfile

from assets import ROOT, WAD
from check import run
import raylib

# Frames per second, frames between two movements, and units in each.
TURNS = [(30, 5, 40), (35, 5, 40), (60, 5, 40), (60, 5, -40), (60, 2, 10), (60, 1, 3),
         (120, 3, 40), (120, 3, -40), (144, 1, 2)]
CASES = [*({'TEST': 'turn', 'HZ': hz, 'EVERY': every, 'STEP': step} for hz, every, step in TURNS),
         {'TEST': 'focus'}, {'TEST': 'melt'}, {'TEST': 'menu'}, {'TEST': 'menu', 'HZ': 20}]


def check_input(suite, lang, objects, libraries):
    """Link the port with scripted input in place of raylib, and run it without a window."""
    out = suite.out / lang
    source = suite.c_object(ROOT / 'tests/desktop_input.c', out / 'desktop_input.o', '-I', raylib.source())
    image = out / ('input' + suite.suffix)
    others = {key: path for key, path in libraries.items() if key != 'raylib'}
    suite.link(image, {**objects, 'input': source, **others})
    with tempfile.TemporaryDirectory(dir=out) as scratch, (out / 'input.log').open('w+') as log:
        for case in CASES:
            env = {'INPUT_' + key: str(value) for key, value in case.items()}
            try:
                run(image, '-iwad', WAD, '-warp', 1, 1, '-nomonsters', '-nosound', '-classic', cwd=scratch,
                    env=dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=scratch, **env),
                    stdout=log, stderr=subprocess.STDOUT, timeout=300)
            except subprocess.CalledProcessError as error:
                log.seek(0)
                raise ValueError(f'{lang} input {case}: {log.read().splitlines()[-1]}') from error
    print(f'{lang} kept the input of {len(CASES)} scripts', flush=True)
