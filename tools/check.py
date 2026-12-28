#!/usr/bin/env python3
"""Build each port, compare the engine tests and replay the golden demo."""
import argparse
import hashlib
import itertools
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile

from assets import ROOT, SRC, WAD, FRAMES, reference, ensure
from playground import EXTRA, HOST, generate, programs
from playground import flags as page_flags
from units import EXTENSIONS, MODULES, IMPORTS, SHARED
from wadcheck import wad

ENGINE = ROOT / 'tests' / 'engine'
UNITS = (ENGINE / 'units.txt').read_text().split()
PLATFORM = SRC / 'platform'
REPLACED = set(MODULES.values()) | SHARED.keys()
TARGETS = {
    'macos-aarch64': 'aarch64-apple-darwin',
    'linux-aarch64': 'aarch64-unknown-linux-gnu',
    'linux-x64': 'x86_64-unknown-linux-gnu',
    'windows-arm64': 'aarch64-pc-windows-msvc',
    'windows-x64': 'x86_64-pc-windows-msvc',
}
WASM = 'wasm32-wasi'
# Ports whose records follow the pointer size of the target.
WASM_PORTS = ('zig', 'c3', 'modula2', 'hare', 'rust')
SUPPORT = ('headless', 'heap', 'abi', 'static')


def native():
    machine = os.environ.get('PROCESSOR_ARCHITEW6432', platform.machine()).lower()
    if machine in ('amd64', 'x86_64'):
        cpu = 'x64'
    elif machine in ('arm64', 'aarch64'):
        cpu = 'arm64' if os.name == 'nt' else 'aarch64'
    else:
        raise ValueError(f'Unsupported CPU {machine}')
    system = {'Darwin': 'macos', 'Windows': 'windows', 'Linux': 'linux'}[platform.system()]
    return f'{system}-{cpu}'


def compare(name, expected, actual):
    for i, (want, got) in enumerate(itertools.zip_longest(expected, actual)):
        if want != got:
            raise ValueError(f'{name} mismatch at index {i}\nexpected {want!r}\nactual   {got!r}')


def verify_flats(image, scratch):
    # An unpaired start must not absorb entries from the next file.
    (Path(scratch) / 'flats.wad').write_bytes(wad([
        (b'FF_START', b''), (b'nukage2', bytes([31]) * 4096), (b'Extra123', bytes([42]) * 4096),
        (b'SHORT', b'!'), (b'FF_END', b''), (b'OUTSIDE', b''), (b'F_START', b'')]))
    (Path(scratch) / 'more.wad').write_bytes(wad([
        (b'IGNORED', b''), (b'F_END', b''), (b'F_START', b''),
        (b'NUKAGE2', bytes([77]) * 4096), (b'F_END', b''), (b'EXTRA123', b'!')]))
    run(*image, '--flats', WAD, cwd=scratch, stdout=subprocess.DEVNULL, timeout=20)


def verify_system(image, scratch, port):
    # Each process reads -setmem once. The original custom mode advances
    # twice per argument, leaving a zero between successive byte values.
    dos = bytes.fromhex("57 92 19 00 f4 06 70 00 16 00")
    cases = [([], dos),
             (['dos71'], bytes.fromhex("9e 0f c9 00 65 04 70 00 16 00")),
             (['DoSbOx'], bytes.fromhex("00 00 00 f1 00 00 00 00 07 00")),
             (['1', '0xff', '010', '258', '11'], bytes([1, 0, 255, 0, 8, 0, 2, 0, 11, 0]))]
    cmd = [*image, '--system', '-nogui', '-mb', '2']
    if port:
        cmd.append('--port')
        verify_flats(image, scratch)
        # C falls through to custom parsing with an uninitialized value.
        cases.append((['dos622'], dos))
    for args, dump in cases:
        flags = ['-setmem', *args] if args else []
        lines = subprocess.check_output([*cmd, *flags], cwd=scratch, timeout=20).splitlines()
        if not lines or not lines[0].startswith(b'zone memory: '):
            raise ValueError('No memory allocation banner')
        expected = []
        for size in (1, 2, 4):
            for i in range(11 - size):
                value = int.from_bytes(dump[i:i + size], 'little')
                expected.append(f'mem {size} {i} {value}'.encode())
        compare('DOS memory and exit hooks', expected + [b'third', b'second', b'first'], lines[1:])
    errors = [
        (['-fatal'], b'exit test 42'),
        (['-invalid-volume'], b'Attempt to set sfx volume at 128'),
        (['-unknown-thing'], b'P_SpawnMapThing: Unknown type 32000 at (-123, 456)'),
        (['-invalid-thinker'], b'Unknown tclass 195 in savegame'),
        (['-invalid-effect'], b'P_UnarchiveSpecials:Unknown tclass 195 in savegame'),
        (['-bad-direction'], b'Weird actor->movedir!'),
        (['-no-target'], b'P_NewChaseDir: called with no target'),
        (['-scroll-limit'], b'Too many scrolling wall linedefs! (Vanilla limit is 64)'),
        (['-floor-limit'], b'Sector with more than 22 adjoining sectors. Vanilla will crash here'),
        (['-unknown'], b"Unknown configuration variable: 'no_such_setting'"),
        (['-missing-file'], b"Couldn't read file absent.bin"),
        (['-iwad', 'absent.wad'], b"IWAD file 'absent.wad' not found!"),
    ]
    if port:
        errors.extend([
            (['-bad-demo', '-short'], b'Truncated demo header'),
            (['-bad-demo'], b'Invalid demo player'),
            (['-maxdemo', '0'], b'Invalid demo buffer size'),
            (['-short-command'], b'Truncated demo command'),
            (['-plane-limit'], b'R_FindPlane: no more visplanes'),
            (['-flat-error', '-missing'], b'Missing flat OUTSIDE'),
            (['-flat-error', '-short'], b'Incomplete flat SHORT'),
            (['-flat-error', '-index'], b'Invalid flat number'),
            (['-flat-error', '-precache'], b'Invalid flat number'),
            (['-flat-error', '-animate'], b'Invalid flat number'),
        ])
    for flags, message in errors:
        failure = subprocess.run([*cmd, *flags], capture_output=True, cwd=scratch, timeout=20)
        if failure.returncode not in (-1, 255, 0xffffffff):
            raise ValueError(f'{flags} exited with unexpected status {failure.returncode}')
        lines = failure.stdout.splitlines()
        if flags[0] in ('-maxdemo', '-bad-demo', '-flat-error'):
            if not lines or not lines[0].startswith(b'zone memory: '):
                raise ValueError('No demo memory allocation banner')
            lines = lines[1:]
        expected = [b'512 planes'] if flags[0] == '-plane-limit' else []
        compare('error hooks', [*expected, b'third', b'first'], lines)
        compare('error message', [message, b''], failure.stderr.splitlines())


def verify_digests(records):
    # Check both WAD stream chunking and the two-block padding boundary.
    lengths = (0, 1, 3, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 193)
    data = b'abcdefghijklmnopqrstuvwxyz' * 8
    expected = []
    for n in lengths:
        digest = hashlib.sha1(data[:n], usedforsecurity=False).hexdigest()
        blocks = (n + 8) // 64
        count = 0 if n % 64 >= 56 else 56
        for step in (1, 4, 16, 64, 256):
            expected.append(f'digest {n} {step} {blocks} {count} {digest}'.encode())
    compare('WAD stream digest', expected, [r for r in records if r.startswith(b'digest ')])


def validate():
    if len(UNITS) != len(set(UNITS)) or REPLACED != set(UNITS):
        raise ValueError('Invalid engine manifest')
    if not set(SHARED.values()) <= set(MODULES.values()) or SHARED.keys() & set(MODULES.values()):
        raise ValueError('Invalid shared unit mapping')
    if set(UNITS) != {f.stem for f in ENGINE.glob('*.c')}:
        raise ValueError('Engine files do not match the build manifest')
    for lang, suffix in EXTENSIONS.items():
        actual = {p.stem for p in (SRC / lang).glob('*' + suffix)}
        expected = set(MODULES) if lang == 'modula2' else set(MODULES.values())
        if lang == 'rust':
            expected.update(('lib', 'game', 'art'))
        if lang == 'hare':
            expected.add('runtime')
        if actual != expected:
            raise ValueError(f'{lang} source manifest differs at {sorted(actual ^ expected)}')
    rust = (SRC / 'rust/lib.rs').read_text().splitlines()
    if {line[4:-1] for line in rust if line.startswith('mod ')} != set(MODULES.values()) | {'game', 'silent', 'desktop', 'runtime', 'art'}:
        raise ValueError('Rust crate modules do not match the common coverage')


def source_path(path):
    # Keep build-machine paths out of assertions and embedded file names.
    if isinstance(path, Path) and path.is_relative_to(ROOT) and Path.cwd() == ROOT:
        return path.relative_to(ROOT)
    return path


def run(*args, **kwargs):
    subprocess.run([str(a if 'cwd' in kwargs else source_path(a)) for a in args], check=True, **kwargs)


def executable(name):
    path = shutil.which(name)
    if not path:
        raise ValueError(f'Cannot find compiler {name}')
    return str(Path(path).absolute())


def module_inputs(lang, source):
    """Use the same imports and entry point when linting and compiling."""
    if lang == 'hare' and source.stem == 'window':
        return ['-m', 'hare_start', source]
    if lang != 'modula2':
        return [source]
    folder = source.parent
    inputs = ['-I', folder]
    if folder.name == 'desktop':
        inputs.append(folder / 'Raylib.def')
    elif source.stem in IMPORTS:
        inputs.append(folder / (IMPORTS[source.stem] + '.def'))
    return [*inputs, source.with_suffix('.def'), source]


class Suite:
    def __init__(self, args, opt):
        self.args = args
        self.opt = opt
        self.target = args.target
        self.windows = self.target.startswith('windows')
        self.suffix = {'windows': '.exe', 'wasm32': '.wasm'}.get(self.target.split('-')[0], '')
        # Node supplies the operating system interface for the Wasm images.
        self.host = [executable('node'), '--no-warnings', ROOT / 'tools/wasi.mjs'] if self.target == WASM else []
        self.saves = None  # those of the last port played in the page's interface
        self.out = args.out / self.target / opt
        self.out.mkdir(parents=True, exist_ok=True)
        self.flags = ['--target=' + self.target, '-q', '--verify-ssa', '-' + opt]
        self.cc = executable(args.cc or args.badc)
        self.cflags = (['-std=gnu11', '-fno-strict-aliasing', '-fno-builtin', '-Wno-everything',
                        '-' + opt] if args.cc else self.flags + ['--gnu'])
        self.cflags += ['-fwrapv', '-I', ENGINE]

    def c_object(self, source, dest, *flags):
        run(self.cc, *self.cflags, *flags, '-c', source, '-o', dest)
        return dest

    def baseline(self):
        obj = self.out / 'c/obj'
        obj.mkdir(exist_ok=True, parents=True)
        objects = {key: self.c_object(ENGINE / (key + '.c'), obj / (key + '.o')) for key in UNITS}
        for key in SUPPORT:
            objects[key] = self.c_object(PLATFORM / (key + '.c'), obj / (key + '.o'))
        self.driver = self.c_object(ROOT / 'tests/units.c', self.out / 'driver.o')
        self.control_stats = self.c_object(ROOT / "tests/control_stats.c", self.out / "control_stats.o")
        self.control_sound = self.c_object(ROOT / "tests/control_sound.c", self.out / "control_sound.o")
        return objects

    def compile_rust(self, obj, source, desktop):
        if self.target == WASM:
            # The engine's arithmetic wraps around, as with -Coverflow-checks=off below.
            run(self.args.badc, *self.flags, '--rust-no-debug-assertions', '-c', source, '-o', obj / 'doom.o')
            return obj / 'doom.o'
        # Include the required core routines even at opt-level 0.
        # A single object keeps the precompiled LLVM sections in Darwin's
        # compiler_builtins archive out of the game linker.
        single = self.target == 'macos-aarch64' and not self.args.cc
        lib = obj / 'libdoom.a'
        # On Windows LTO eliminates unused unwind code from prebuilt core.
        rustflags = ['-Clto=fat'] if single or self.windows else []
        if desktop:
            rustflags += ['--cfg', 'feature="desktop"']
        if single or (self.windows and not self.args.cc):
            rustflags += ["--cfg", "doom_standalone"]
        run('rustc', '--edition=2024', '--crate-type=staticlib', '--crate-name', 'doom',
            '--target', TARGETS[self.target], '-Cpanic=abort', '-Coverflow-checks=off',
            '-Ccodegen-units=1', '-Copt-level=' + ('0' if self.opt == 'O0' else '2'),
            *rustflags, source, '-o', lib)
        if single:
            names = subprocess.check_output(['ar', '-t', lib], text=True).splitlines()
            member, = [n for n in names if n.startswith('libdoom.') and n.endswith('.o')]
            code = subprocess.check_output(['ar', '-p', lib, member])
            lib = obj / 'doom.o'
            lib.write_bytes(code)
        return lib

    def compile_port(self, lang, base=None):
        desktop = base is None
        folder = SRC / lang
        obj = self.out / lang / 'obj'
        obj.mkdir(exist_ok=True, parents=True)
        # Only platform objects may cross over from the C control.
        objects = {}
        if not desktop:
            objects = {k: base[k] for k in SUPPORT}
            objects["interop"] = self.c_object(PLATFORM / "interop.c", obj / "interop.o", '-DAYNID_HEADLESS')
            if lang in ('hare', 'zig'):
                # These ports finish populating their tables at startup.
                del objects['static']
        if lang == 'rust':
            objects['rust'] = self.compile_rust(obj, folder / 'lib.rs', desktop)
            return objects
        backend = folder / ('desktop' if desktop else 'headless')
        pattern = '*' + EXTENSIONS[lang]
        for source in sorted(folder.glob(pattern)) + sorted(backend.glob(pattern)):
            stem = source.stem
            key = MODULES[stem] if lang == 'modula2' and source.parent == folder else stem
            dest = obj / (key + '.o')
            if lang == 'zig' and self.args.zig:
                mode = 'Debug' if self.opt == 'O0' else 'ReleaseFast'
                # No private TLS, stack-probe runtime, or target-specific
                # optimized libc imports in objects for the standalone linker.
                triple = TARGETS[self.target].replace('-unknown-', '-').replace('-pc-', '-')
                # Native builds otherwise inherit the runner's instruction set.
                # Zig resets per-module flags at each -M, so pass the baseline
                # to both the root and the game module, including in Debug.
                target = ['-mcpu=baseline']
                if self.target != native():
                    target.extend(['-target', triple])
                if self.target.startswith('linux'):
                    target.append('-fPIC')
                    if self.opt == 'O':
                        target.append('-fstrip')
                run(self.args.zig, 'build-obj', '-fno-compiler-rt', '-O', mode, *target,
                    '--dep', 'unit', '-Mroot=' + str(source_path(folder / 'standalone/root.zig')),
                    '-fno-stack-check', '-fno-stack-protector', '-fno-builtin',
                    '-O', mode, *target, '-Munit=' + str(source_path(source)), '-femit-bin=' + str(dest))
            elif lang == 'hare':
                flags = [f.replace('windows-arm64', 'windows-aarch64') for f in self.flags if f != '-q']
                run(self.args.badc, *flags, '-c', *module_inputs(lang, source), '-o', dest)
            elif lang == 'modula2':
                run(self.args.badc, *self.flags, '-fwrapv', '--m2-no-checks',
                    '-c', *module_inputs(lang, source), '-o', dest)
            else:
                run(self.args.badc, *self.flags, '-fwrapv', '-c', source, '-o', dest)
            objects[key] = dest
        if lang == 'modula2' and not desktop:
            for bridge in sorted(folder.glob('*.c')):
                objects[bridge.stem] = self.c_object(bridge, obj / (bridge.stem + '.o'))
        return objects

    def link(self, dest, objects):
        linker = [self.cc] if self.args.cc else [self.cc, '-q', '--target=' + self.target]
        if self.target == 'linux-x64' and dest.parent.name == 'hare':
            # The x86-64 Hare code for the random table uses absolute addressing.
            linker.append('-no-pie')
        libs = [] if self.windows else ['-lm']
        run(*linker, '-o', dest, *objects.values(), *libs)

    def test_one(self, lang, objects, golden, baseline):
        out = self.out / lang
        image = out / ('doom' + self.suffix)
        tests = out / ('units' + self.suffix)
        self.link(image, objects)
        test_objects = {**objects, 'headless': self.driver}
        if lang == 'c':
            test_objects['statdump'] = self.control_stats
            test_objects["s_sound"] = self.control_sound
        self.link(tests, test_objects)
        manifest = {k: str(v.relative_to(self.out)) for k, v in objects.items()}
        (out / 'objects.json').write_text(json.dumps(manifest, indent=2) + '\n')
        if self.args.build_only:
            return None
        # Exercise real screenshot and file I/O in a private working directory.
        with tempfile.TemporaryDirectory(dir=out) as scratch, (out / 'units.log').open('wb') as log:
            shutil.copyfile(ROOT / 'tests/sample.lmp', Path(scratch) / 'sample.lmp')
            extra = [] if lang == 'c' else ['--port']
            command = [*self.host, tests.absolute()]
            run(*command, WAD, *extra, cwd=scratch, stdout=log, timeout=120)
            verify_system(command, scratch, lang != 'c')
        data = (out / 'units.log').read_bytes().splitlines()
        # Before the first record there is an allocator banner with a runtime pointer.
        records = data[next(i for i, row in enumerate(data) if row.startswith(b'fixed ')):]
        (out / 'units.txt').write_bytes(b'\n'.join(records) + b'\n')
        if not records[-1].startswith(b'weapon 8 '):
            raise ValueError('Incomplete test run')
        verify_digests(records)
        if baseline is not None:
            compare('unit output', baseline, records)
        print(f'{lang} passed {len(records)} unit records', flush=True)
        if not self.args.units_only:
            self.replay(image, out, golden, lang)
        return records

    def replay(self, image, out, golden, name):
        with tempfile.TemporaryDirectory(dir=out) as directory:
            env = dict(os.environ, HOME=directory, USERPROFILE=directory)
            with (out / 'stdout.txt').open('wb') as log:
                run(*self.host, image, '-iwad', WAD, '-hl-frames', len(golden), cwd=directory,
                    env=env, stdout=log, stderr=subprocess.STDOUT, timeout=3600)
            path = out / 'hashes.txt'
            shutil.copyfile(Path(directory) / 'hashes.txt', path)
            compare('frame', golden, path.read_bytes().splitlines())
            print(f'{name} matched all {len(golden)} frames', flush=True)

    def check_playground(self, lang, base, golden):
        """Replay the grouped sources, then play them through the page's interface."""
        folder = generate(self.out / 'playground') / lang
        out = self.out / 'playground' / 'obj' / lang
        out.mkdir(exist_ok=True, parents=True)
        header = self.args.playground_include
        flags = ['-q', '--target=' + self.target, *page_flags(lang)]
        if header:
            flags += ['-I', header]
        # Hare has no option for wrapping arithmetic or for macros.
        options = ['--target=' + self.target, '-O'] if lang == 'hare' else flags
        objects = {}
        for files in programs(folder, lang):
            name = files[0].parent.name + '-port'
            objects[name] = out / (name + '.o')
            run(self.cc, *options, '-c', *files, '-o', objects[name])
        for name in (*EXTRA.get(lang, ()), *(HOST if header else ())):
            objects[name] = out / (name + '.o')
            run(self.cc, *flags, '-c', folder / name, '-o', objects[name])
        interop = self.c_object(PLATFORM / 'interop.c', out / 'headless-interop.o', '-DAYNID_HEADLESS')
        image = out / ('doom' + self.suffix)
        self.link(image, {**{k: v for k, v in objects.items() if k not in HOST}, 'interop': interop,
                          **{k: base[k] for k in ('headless', 'heap', 'abi')}})
        if not self.args.build_only and not self.args.units_only:
            self.replay(image, out, golden, f'{lang} playground')
        if not header:
            print('Skipped the playground input check without --playground-include')
            return
        page = out / ('page' + self.suffix)
        self.link(page, {**objects, 'page': self.c_object(ROOT / 'tests/playground.c', out / 'page.o', '-I', header)})
        if self.args.build_only:
            return
        saves = out / 'saves'
        shutil.rmtree(saves, ignore_errors=True)
        saves.mkdir()
        env = dict(os.environ, GAME_DATA=str(WAD.parent), GAME_SAVES=str(saves.absolute()))
        env.pop('SAVES', None)
        run(*self.host, page, cwd=out, env=env, timeout=120)
        run(*self.host, page, cwd=out, env=dict(env, SAVES='play'), timeout=120)
        if self.saves:
            run(*self.host, page, cwd=out, env=dict(env, SAVES='load', GAME_SAVES=self.saves), timeout=120)
        self.saves = env['GAME_SAVES']

    def check(self, golden):
        print(f'{self.target} -{self.opt}  {len(REPLACED)}/{len(UNITS)} game units translated', flush=True)
        base = self.baseline()
        control = self.test_one('c', base, golden, None)
        errors = []
        for lang in self.args.languages:
            print(f'Building {lang}', flush=True)
            try:
                self.test_one(lang, self.compile_port(lang, base), golden, control)
                if self.target == WASM and self.opt == 'O':
                    self.check_playground(lang, base, golden)
            except (ValueError, subprocess.SubprocessError, OSError) as exc:
                print(f'{lang} failed. {exc}', file=sys.stderr)
                errors.append(lang)
        if errors:
            raise RuntimeError('Failed ' + ', '.join(errors))
        return control


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=[*TARGETS, WASM], default=native())
    parser.add_argument('--opt', choices=['O0', 'O'], help='run one optimization level')
    parser.add_argument('--out', type=Path, default=ROOT / 'build')
    parser.add_argument('--badc', default=os.environ.get('BADC', 'badc'))
    parser.add_argument('--cc', help='use a native Clang or GCC driver for C and linking')
    parser.add_argument('--zig', help='use a native Zig executable for Zig objects')
    parser.add_argument('--playground-include', type=Path, metavar='DIR', help='find playground.h here for the wasm32 check')
    parser.add_argument('--frames', type=int, default=FRAMES)
    parser.add_argument('--lang', dest='languages', action='append', choices=EXTENSIONS)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--build-only', action='store_true', help='cross-compile without executing')
    mode.add_argument('--units-only', action='store_true')
    parser.add_argument('--c-only', action='store_true')
    args = parser.parse_args()
    args.languages = [] if args.c_only else (args.languages or list(WASM_PORTS if args.target == WASM else EXTENSIONS))
    if not 1 <= args.frames <= FRAMES:
        parser.error(f'choose 1 through {FRAMES} frames')
    if args.target == WASM and (args.zig or not set(args.languages) <= set(WASM_PORTS)):
        parser.error('the wasm32 check needs badc and supports ' + ', '.join(WASM_PORTS))
    if args.target not in (native(), WASM) and not args.build_only:
        parser.error('execution requires a native target')
    if args.target != native() and args.cc:
        parser.error('the alternate C compiler requires a native host')
    if args.cc and any(lang != 'rust' and not (lang == 'zig' and args.zig) for lang in args.languages):
        parser.error('use --cc with --c-only or --lang rust or --lang zig --zig PATH')
    args.out = args.out.resolve()
    if args.build_only:
        args.out /= 'cross'
    elif args.units_only:
        args.out /= 'units'
    elif args.frames < FRAMES:
        args.out /= 'prefix'
    validate()
    golden = reference(wasm32=args.target == WASM)[:args.frames]
    if not args.build_only:
        ensure()
    previous = None
    for opt in [args.opt] if args.opt else ['O0', 'O']:
        records = Suite(args, opt).check(golden)
        if previous is not None:
            compare('C optimization levels', previous, records)
        previous = records


if __name__ == '__main__':
    main()
