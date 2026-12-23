"""Exercise the live audio path with a deterministic device clock."""
import os
import re
import subprocess
import tempfile
from pathlib import Path

from assets import ROOT, WAD
from check import run
import raylib


def check_audio(suite, lang, game, archives):
    # Reuse all desktop objects, replacing only the device library.
    out = (suite.out / lang).resolve()
    with tempfile.TemporaryDirectory(dir=out) as scratch:
        folder = Path(scratch)
        device = suite.c_object(ROOT / 'tests/audio_probe.c', folder / 'probe.o', '-I', raylib.source())
        libraries = {k: path for k, path in archives.items() if k != 'raylib'}
        image = out / ('audio-test' + suite.suffix)
        suite.link(image, {**game, 'device': device, **libraries})
        log = out / 'audio-probe.log'
        with log.open('wb') as output:
            run(image, '-iwad', WAD, '-warp', 1, 1, '-nomonsters', cwd=folder,
                env=dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=scratch),
                stdout=output, stderr=subprocess.STDOUT, timeout=90)
        # Exercise the normal window shutdown hooks. The offscreen smoke
        # harness returns from main directly and saves settings itself.
        if not (folder / 'preferences.cfg').is_file():
            raise ValueError(f'{lang} did not save preferences when the window closed')
        if b'always_run=1' not in (folder / 'preferences.cfg').read_bytes() or b'input probe' not in log.read_bytes():
            raise ValueError(f'{lang} failed the wheel or always-run check. See {log}')
        record = re.search(rb'audio probe (\d+) (\d+) (\d+) (\d+)', log.read_bytes())
        if record is None:
            raise ValueError(f'{lang} never closed the test audio stream. See {log}')
        draws, missed, blocks, audible = map(int, record.groups())
        # A normal opening wipe takes more than a second. Require at least
        # half a second of draws and refills while the game tick is frozen.
        if draws < 18 or missed or blocks < 11 or audible < 11:
            raise ValueError(f'{lang} audio stalled during the wipe. See {log}')
        print(f'{lang} streamed {audible} audible buffers during {draws} wipe frames', flush=True)
