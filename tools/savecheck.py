"""Exercise the shipped save and load paths from outside the installation."""
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import tempfile

from check import EXTENSIONS


def save_demo(episode, level, skill=2):
    # Doom 1.9, one player. Request a normal slot-zero save after 12 tics.
    header = bytes([109, skill, episode, level, 0, 0, 0, 0, 0, 1, 0, 0, 0])
    return header + bytes(4*12) + bytes([0, 0, 0, 130]) + bytes(4*210) + b'\x80'


def limit_writes():
    # Only in the disposable child process on POSIX. Make fwrite report a
    # short write in the middle of the world, before the final flush.
    import resource
    import signal
    signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
    resource.setrlimit(resource.RLIMIT_FSIZE, (45056, 45056))


def check_saves(folder, log):
    suffix = '.exe' if os.name == 'nt' else ''
    games = [folder / ('doom-' + lang + suffix) for lang in EXTENSIONS]
    addons = ['-file', *sorted((folder / 'maps').glob('*.wad'))]
    phase2 = ['-iwad', folder / 'phase2/freedoom2.wad']
    campaigns = [('E4M7', 4, 7, []), ('MAP28', 1, 28, phase2), ('E1M9', 1, 9, addons)]
    references = {}
    for game, reader in zip(games, games[1:] + games[:1], strict=True):
        with tempfile.TemporaryDirectory(prefix='save test ') as work:
            root = Path(work)
            home = root / 'game profile'
            save = root / 'first launch'
            load = root / 'second launch'
            save.mkdir()
            load.mkdir()
            env = dict(os.environ, HOME=work, USERPROFILE=work, AYNID_HOME=str(home))

            def play(exe, cwd, *args, short_write=False):
                frame = cwd / 'video.rgba'
                frame.unlink(missing_ok=True)
                if short_write:
                    # Discard the frame so the limit applies only to the slot.
                    frame.symlink_to(os.devnull)
                result = subprocess.run([exe, '-smoke', '-classic', '-nosound', *args],
                                        cwd=cwd, env=env, timeout=90,
                                        preexec_fn=limit_writes if short_write else None,
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                if log != subprocess.DEVNULL:
                    log.write(result.stdout)
                if result.returncode or (not short_write and not frame.is_file()):
                    raise ValueError(f'{exe.name} {args} failed ({result.returncode}) {result.stdout[-512:]}')
                return result.stdout

            def restore(exe, flags, *, valid):
                output = play(exe, load, *flags, '-loadgame', '0')
                if (b'Save unavailable or incompatible.' in output) == valid:
                    raise ValueError(f'{exe.name} unexpected load result {output[-512:]}')
                data = (load / 'video.rgba').read_bytes()
                if len(data) != 640*400*4 or len(set(data)) < 3:
                    raise ValueError(f'{exe.name} invalid frame after loading')
                return sha256(data).digest()

            title = restore(game, [], valid=False)
            slots = {}
            for name, episode, level, flags in campaigns:
                (save / 'save.lmp').write_bytes(save_demo(episode, level))
                play(game, save, *flags, '-playdemo', 'save.lmp')
                paths = set(home.glob('saves/*/doomsav0.dsg')) - slots.keys()
                if len(paths) != 1:
                    raise ValueError(f'{game.name} expected a separate slot for {name}')
                slot, = paths
                original = slot.read_bytes()
                # A second save must actually replace an existing slot.
                (save / 'save.lmp').write_bytes(save_demo(episode, level, skill=3))
                play(game, save, *flags, '-playdemo', 'save.lmp')
                data = slots[slot] = slot.read_bytes()
                if (len(original) <= 180224 or original[40:43] != bytes([2, episode, level])
                        or len(data) <= 180224 or data[40:43] != bytes([3, episode, level])
                        or data[-9] != 29):
                    raise ValueError(f'{game.name} invalid {name} save ({len(data)} bytes)')
                # Refuse an oversized replacement only when explicitly requested.
                (save / 'save.lmp').write_bytes(save_demo(episode, level))
                output = play(game, save, *flags, '-vanilla-save-limit', '-playdemo', 'save.lmp')
                if b'Save failed.' not in output or slot.read_bytes() != data or list(slot.parent.glob('*.tmp')):
                    raise ValueError(f'{game.name} did not preserve {name} after a failed save')
                if os.name == 'posix':
                    output = play(game, save, *flags, '-playdemo', 'save.lmp', short_write=True)
                    if b'Save failed.' not in output or slot.read_bytes() != data or list(slot.parent.glob('*.tmp')):
                        raise ValueError(f'{game.name} lost {name} after a short write')
                for exe in (game, reader):
                    frame = restore(exe, flags, valid=True)
                    if frame == title or references.setdefault(name, frame) != frame:
                        raise ValueError(f'{exe.name} loaded a different world for {name} from {game.name}')
            if len(set(references.values())) != len(campaigns):
                raise ValueError('Different campaigns restored the same frame')
            campaign, sequel, maps = slots
            # Short title, truncated body, changed bytes and unrelated campaigns.
            damaged = bytearray(slots[campaign])
            damaged[0] ^= 1
            for invalid in (b'', slots[campaign][:23], slots[campaign][:45056], damaged,
                            slots[sequel], slots[maps]):
                campaign.write_bytes(invalid)
                if restore(game, [], valid=False) != title:
                    raise ValueError(f'{game.name} did not return to the title after a bad save')
            # Replace the incompatible file through the real save path.
            (save / 'save.lmp').write_bytes(save_demo(4, 7, skill=3))
            play(game, save, '-playdemo', 'save.lmp')
            if restore(reader, [], valid=True) != references['E4M7']:
                raise ValueError(f'{game.name} could not replace an incompatible slot')
            print(f'{game.name} saved, restored in {reader.name}, preserved both phases and the map pack '
                  'and rejected damaged saves', flush=True)
