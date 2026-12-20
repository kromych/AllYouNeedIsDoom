"""Install the compiler from public source or a local checkout with Cargo."""
import argparse
import os
from pathlib import Path
import re
import subprocess


PUBLIC = '9e001a531c26733b5a51a1c04ccb6c99857d4205'
URL = 'https://github.com/kromych/badc.git'


def checkout():
    folder = Path(__file__).resolve().parents[1] / 'build/compiler'
    if not folder.exists():
        folder.mkdir(parents=True)
        subprocess.run(['git', 'init', '-q'], cwd=folder, check=True)
        subprocess.run(['git', 'fetch', '--depth=1', URL, PUBLIC], cwd=folder, check=True)
        subprocess.run(['git', 'checkout', '--detach', PUBLIC], cwd=folder, check=True)
    rev = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=folder, text=True).strip()
    if rev != PUBLIC:
        raise ValueError(f'Existing checkout in {folder} differs from the CI pin. Use --path to select it.')
    return folder


def command(path, rev, standalone_zig=False):
    features = 'full modula2 hare c3'
    if not standalone_zig and (path or rev != PUBLIC):
        features += ' zig'
    cmd = ['cargo', 'install', '--locked', '--bin', 'badc', '--features', features]
    if path:
        return cmd + ['--path', path]
    cmd.extend(['--git', URL])
    if rev:
        if not re.fullmatch('[a-f0-9]{40}', rev):
            raise ValueError('BADC_REV must be a complete Git commit ID')
        cmd.extend(['--rev', rev])
    return cmd


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    sources = parser.add_mutually_exclusive_group()
    sources.add_argument('--path', help='use this local compiler checkout')
    sources.add_argument('--checkout', action='store_true', help='fetch the CI source and platform headers')
    parser.add_argument('--rev', default=os.environ.get('BADC_REV') or PUBLIC)
    parser.add_argument('--standalone-zig', action='store_true', help='use a separate Zig compiler')
    args = parser.parse_args()
    if args.checkout:
        args.path = checkout()
        args.standalone_zig = True
    subprocess.run(command(args.path, args.rev, args.standalone_zig), check=True)
    subprocess.run(['badc', '--version'], check=True)
