"""Check the ports and project-owned C files without changing any sources."""
import argparse
import os
from pathlib import Path

from assets import ROOT, SRC
from check import ENGINE, EXTENSIONS, PLATFORM, module_inputs, run, validate
import raylib


def lint_port(lang, badc, zig):
    folder = SRC / lang
    if lang == 'rust':
        manifest = folder / 'Cargo.toml'
        run('cargo', 'fmt', '--manifest-path', manifest, '--all', '--', '--check')
        for features in ([], ['--features', 'desktop']):
            run('cargo', 'clippy', '--manifest-path', manifest, '--locked', '--all-targets',
                *features, '--', '-D', 'warnings')
    elif lang == 'zig':
        run(zig, 'fmt', '--check', '--ast-check', folder)
    else:
        for source in sorted(folder.rglob('*' + EXTENSIONS[lang])):
            run(badc, '-Wall', '-Wextra', '-Werror', '-fsyntax-only', *module_inputs(lang, source))


def lint_c(playground):
    # The vendored engine remains the upstream control. Check the test driver,
    # host bindings and library adapters that this project maintains.
    folders = [PLATFORM, ROOT / 'tests', SRC / 'modula2', ROOT / 'tools']
    sources = [path for folder in folders for path in sorted(folder.glob('*.c'))]
    if not playground:
        # badc's playground supplies this header.
        sources = [path for path in sources if '<playground.h>' not in path.read_text(encoding='utf-8')]
    run('clang', '-std=gnu11', '-Wall', '-Wextra', '-Werror', '-fsyntax-only',
        '-I', ENGINE, '-I', raylib.source(), *(['-I', playground] if playground else []), *sources)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--lang', choices=[*EXTENSIONS, 'c'], action='append')
    parser.add_argument('--badc', default=os.environ.get('BADC', 'badc'))
    parser.add_argument('--zig', default='zig')
    parser.add_argument('--playground-include', type=Path, metavar='DIR', help='find playground.h here and check its users')
    args = parser.parse_args()
    validate()
    for lang in args.lang or [*EXTENSIONS, 'c']:
        print(f'Linting {lang}', flush=True)
        if lang == 'c':
            lint_c(args.playground_include)
        else:
            lint_port(lang, args.badc, args.zig)


if __name__ == '__main__':
    main()
