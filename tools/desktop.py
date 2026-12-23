"""Build independent desktop ports and link the platform and raylib archives."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from assets import ROOT, SRC, WAD, WAD2, capture_hashes, ensure, verify
from audio_probe import check_audio
from check import EXTENSIONS, PLATFORM, Suite, TARGETS, native, run, validate
import community
from inputcheck import check_input
from music import check_music, equivalent_scores, music_wad
from package import start_script
from playcheck import check_play
from wadcheck import check_wads
import raylib
from windowcheck import check_frame


def host_archive(suite, modula):
    # The fixed-signature libc bindings and string literals are shared with
    # the headless build. Modula-2 also needs unqualified storage symbols.
    name = 'storage' if modula else 'host'
    folder = SRC / 'modula2' if modula else PLATFORM
    files = ('runtime', 'lookup') if modula else ('abi', 'interop', 'files')
    obj = suite.out / name
    obj.mkdir(exist_ok=True)
    members = [suite.c_object(folder / (f + '.c'), obj / (f + '.o')) for f in files]
    archive = obj / f'lib{name}.a'
    run(suite.cc, '--target=' + suite.target, '--ar', '-o', archive, *members)
    return archive


def link(suite, lang, objects, libraries):
    out = suite.out / lang
    for path in objects.values():
        if path.parent != out / 'obj' or path.suffix not in ('.o', '.a'):
            raise ValueError(f'Unexpected object in {lang} game: {path}')
    if any(lib.suffix != '.a' for lib in libraries.values()):
        raise ValueError('Only library archives can be linked to the game')
    image = out / ('play' + suite.suffix)
    suite.link(image, {**objects, **libraries})
    manifest = {'language': lang,
                'game': [str(path.relative_to(out)) for path in objects.values()],
                'libraries': {key: path.name for key, path in libraries.items()}}
    (out / 'objects.json').write_text(json.dumps(manifest, indent=2) + '\n')
    return image


def golden_hashes():
    return capture_hashes('desktop.sha256', 'music.sha256', 'hd.sha256')


def smoke(image, window=False):
    with tempfile.TemporaryDirectory(dir=image.parent) as scratch:
        # Start outside the game folder. Test each binary directly and
        # exercise the launch script with its default port.
        folder = Path(scratch) / 'game files' / 'aynid'
        folder.mkdir(parents=True)
        lang = image.parent.name
        game = folder / ('doom-' + lang + image.suffix)
        shutil.copy2(image, game)
        wad = folder / 'freedoom1.wad'
        shutil.copyfile(WAD, wad)

        def launch(program, *args, warp=(1, 1)):
            run(program, *args, '-warp', *warp, '-nomonsters',
                '-window-test' if window else '-smoke', cwd=scratch,
                shell=program.suffix == '.cmd',
                env=dict(os.environ, HOME=scratch, USERPROFILE=scratch, AYNID_HOME=scratch),
                stdout=log, stderr=subprocess.STDOUT, timeout=90)

        with (image.parent / 'smoke.log').open('wb') as log:
            launch(game)
        if window:
            frame = (Path(scratch) / 'window.rgba').read_bytes()
            (image.parent / 'window.rgba').write_bytes(frame)
            w, h = check_frame(frame)
            print(f'GPU framebuffer {w} x {h}', flush=True)
            return
        golden = golden_hashes()

        def check_capture(audio='sound.pcm', video='default'):
            pixels = 640*400 if video == 'classic' else 1280*800
            reference = 'video.rgba' if video == 'classic' else video + '/video.rgba'
            for name, size in [('video.rgba', pixels*4), ('sound.pcm', 1024*2*2)]:
                path = Path(scratch) / name
                if name == 'sound.pcm' and audio is None:
                    if path.exists():
                        raise ValueError('Unexpected audio with -nosound')
                    continue
                data = path.read_bytes()
                path.unlink()  # Require a fresh capture from each invocation.
                if len(data) != size or len(set(data)) < 3:
                    raise ValueError(f'Empty or invalid desktop capture {name}')
                verify(data, golden[audio if name == 'sound.pcm' else reference])

        check_capture()
        with (image.parent / 'smoke.log').open('ab') as log:
            launch(game, '-iwad', WAD2, warp=(1,))
            check_capture('phase2/sound.pcm', 'phase2')
            print(f'{lang} matched Phase 2 MAP01 video and audio', flush=True)
            check_play(game, golden, log)
            check_wads(game, log)
            for video, flags in [
                ('classic', ['-classic']),
                ('r4a4', ['-art-scale', '4']),
                ('mmpx8', ['-mmpx']),
                ('mmpx4', ['-mmpx', '-art-scale', '4']),
                ('r2a8', ['-render-scale', '2', '-art-scale', '8']),
                ('r2a1', ['-render-scale', '2', '-art-scale', '1']),
                ('r4a2', ['-art-scale', '2']),
                ('r1a2', ['-render-scale', '1', '-art-scale', '2']),
                # One F11 press and two F12 presses must reach the same view.
                ('r1a2', ['-cycle-scales']),
                ('r2a8', ['-render-scale', '1', '-art-scale', '2', '-cycle-scales']),
                ('r2a1', ['-render-scale', '2', '-art-scale', '1', '-mmpx']),
            ]:
                launch(game, *flags)
                check_capture(video=video)
        print(f'{lang} matched Scale2x, MMPX, classic, mixed scales and live F11/F12 changes', flush=True)
        system = native().split('-')[0]
        for name, (data, mode) in community.bundle(system).items():
            path = folder / name
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(data)
            path.chmod(mode)
        with (image.parent / 'smoke.log').open('ab') as log:
            for mode in community.MAP_MODES:
                community.check_maps(game, log, mode=mode)
            if lang == 'hare':
                community.check_maps(folder / community.LAUNCHER[system], log, launcher=True)
        other = Path(scratch) / 'explicit path'
        other.mkdir()
        wad.rename(other / wad.name)
        with (image.parent / 'smoke.log').open('ab') as log:
            relative = Path(other.name) / wad.name
            for flag, capture in [('-nomusic', 'effects.pcm'), ('-nosfx', 'music.pcm'), ('-nosound', None)]:
                launch(game, '-iwad', relative, '-classic', flag)
                check_capture(capture, 'classic')
                print(f'{lang} matched {flag} with a relative -iwad', flush=True)
            # The reference comes from the equivalent MIDI score in the
            # isolated player. Exercise MUS through the game's WAD loader.
            patch = Path('test music.wad')
            (Path(scratch) / patch).write_bytes(music_wad(equivalent_scores()[1]))
            launch(game, '-iwad', relative, '-file', patch, '-classic', '-nosfx')
            check_capture('mus.pcm', 'classic')
            print(f'{lang} matched the MUS replacement for D_E1M1', flush=True)
            if lang == 'hare':
                name, script = start_script(native().split('-')[0])
                launcher = folder / name
                launcher.write_bytes(script)
                launcher.chmod(0o755)
                launch(launcher, '-iwad', relative)
                check_capture()
                print(f'{name} forwarded the relative -iwad path', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=TARGETS, default=native())
    parser.add_argument('--opt', choices=['O0', 'O'], default='O')
    parser.add_argument('--lang', action='append', choices=EXTENSIONS)
    parser.add_argument('--badc', default=os.environ.get('BADC', 'badc'))
    parser.add_argument('--zig', help='native Zig compiler for Zig objects')
    parser.add_argument('--headers', type=Path, default=ROOT / 'build/compiler/demos/include')
    parser.add_argument('--out', type=Path, default=ROOT / 'build/desktop')
    parser.add_argument('--raylib', type=Path, help='already built raylib archive with pointer bindings')
    parser.add_argument('--smoke', action='store_true')
    parser.add_argument('--window-test', action='store_true')
    parser.add_argument('--play', action='store_true', help='launch a single port with Freedoom')
    parser.add_argument('--phase', type=int, choices=(1, 2), help='Freedoom campaign for --play (default 1)')
    args = parser.parse_args()
    args.cc = None
    args.out = args.out.resolve()
    if args.play and len(args.lang or []) != 1:
        parser.error('choose one --lang to play')
    if args.phase and not args.play:
        parser.error('--phase selects the campaign for --play')
    if args.target != native() and (args.smoke or args.window_test or args.play):
        parser.error('execution requires a native target')
    validate()
    if args.smoke or args.window_test or args.play:
        ensure(phase2=args.smoke or args.phase == 2)
    suite = Suite(args, args.opt)
    languages = args.lang or list(EXTENSIONS)
    libs = {'host': host_archive(suite, False),
            'raylib': args.raylib or raylib.build(suite.cc, args.target, args.opt, args.headers,
                                                  raylib.source(), suite.out / 'raylib')}
    for lang in languages:
        print(f'{args.target} -{args.opt} desktop {lang}', flush=True)
        archives = dict(libs)
        if lang == 'modula2':
            archives['storage'] = host_archive(suite, True)
        game = suite.compile_port(lang)
        image = link(suite, lang, game, archives)
        if args.smoke:
            check_audio(suite, lang, game, archives)
            if args.opt == 'O':  # The scripts draw 30,000 frames.
                check_input(suite, lang, game, archives)
            check_music(suite, lang, game, golden_hashes()['scores.pcm'])
            smoke(image)
        if args.window_test:
            smoke(image, window=True)
        if args.play:
            run(image, '-iwad', WAD2 if args.phase == 2 else WAD)


if __name__ == '__main__':
    main()
