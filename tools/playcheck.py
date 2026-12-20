"""Desktop regression checks for menus, keyboard input and settings."""
import os
from pathlib import Path
import subprocess
import tempfile

from assets import verify


def check_play(game, golden, log):
    with tempfile.TemporaryDirectory(prefix='player settings ') as scratch:
        root = Path(scratch)
        profile = root / 'profile'
        config = profile / 'preferences.cfg'
        env = dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=str(profile))

        def capture(*flags, level=1):
            video, audio = root / 'video.rgba', root / 'sound.pcm'
            video.unlink(missing_ok=True)
            audio.unlink(missing_ok=True)
            subprocess.run([game, '-smoke', '-nomonsters', '-warp', '1', str(level), *flags],
                           cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT,
                           check=True, timeout=90)
            return video.read_bytes(), audio.read_bytes() if audio.exists() else b''

        # A matching palette index is still opaque. Check against the entire
        # classic F1 page, even if both maps were to leak the same pixels.
        classic, _ = capture('-test-help', '-classic')
        if len(classic) != 640*400*4 or len(set(classic)) < 3:
            raise ValueError('Missing help page')
        row = 640 * 4
        doubled = b''.join(b''.join(classic[i:i+4] * 2 for i in range(y, y+row, 4)) * 2
                           for y in range(0, len(classic), row))
        for scale in ('1', '2', '4'):
            for level in (1, 2):
                page, _ = capture('-test-help', '-render-scale', scale, level=level)
                if page != doubled:
                    raise ValueError(f'F1 differs from the classic page over E1M{level} at {scale}x')

        # The test drives physical I D D Q D key presses and the game checks
        # the player flag. D must also remain usable as a movement binding.
        capture('-test-cheats')
        if config.exists():
            raise ValueError('Ordinary smoke tests must ignore player preferences')

        def remembered(name, *flags):
            video, audio = capture('-test-prefs', *flags)
            verify(video, golden[name + '/video.rgba'])
            verify(audio, golden['sound.pcm'])
            return video, audio

        remembered('r1a2', '-cycle-scales')
        remembered('r1a2')
        remembered('mmpx4', '-mmpx', '-art-scale', '4', '-render-scale', '4')
        capture('-test-prefs', '-classic')
        remembered('mmpx4')
        default_capture = remembered('default', '-scale2x', '-art-scale', '8')
        settings = dict(line.split('=', 1) for line in config.read_text().splitlines())
        overrides = dict(music_volume='3', sfx_volume='6', key_forward='82',
                         mouse_sensitivity='7', key_use='70')
        settings.update(overrides)
        config.write_bytes(''.join(f'{key}={value}\r\n' for key, value in settings.items()).encode()
                           + b'render_scale=3\nmusic_volume=99\nkey_fire=-1\n')
        video, audio = capture('-test-prefs')
        if dict(line.split('=', 1) for line in config.read_text().splitlines()) != settings:
            raise ValueError('Invalid settings replaced valid preferences')
        if (video, audio) != capture('-test-prefs') or list(profile.glob('*.tmp')):
            raise ValueError('Preferences did not survive a second launch')
        if video == default_capture[0] or not audio or audio == default_capture[1]:
            raise ValueError('Rebinding W and changing volume must affect gameplay')
        print(f'{game.name} matched F1, keyboard cheats and persistent preferences', flush=True)
