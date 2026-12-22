"""Prepare one source and asset archive for all runners in this workflow."""
from pathlib import Path
import subprocess
import tarfile

from assets import ROOT, URL, ZIP_SHA, download, verify
import install
import raylib


def fetch(path, url, digest):
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(verify(download(url), digest))
    else:
        verify(path.read_bytes(), digest)
    return path


def prepare():
    compiler = ROOT / 'build/compiler'
    revision = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=compiler, text=True).strip()
    if revision != install.PUBLIC:
        raise ValueError('Compiler checkout does not match the pinned revision')
    freedoom = fetch(ROOT / 'data' / URL.rsplit('/', 1)[1], URL, ZIP_SHA)
    source = fetch(raylib.TARBALL, raylib.URL, raylib.DIGEST)

    # Keep Cargo's relative paths and hidden checksum files inside the tar.
    config = subprocess.check_output(['cargo', 'vendor', '--locked', 'vendor'], cwd=compiler)
    # Cargo makes no folder for a compiler without dependencies.
    (compiler / 'vendor').mkdir(exist_ok=True)
    (compiler / '.cargo').mkdir(exist_ok=True)
    (compiler / '.cargo/config.toml').write_bytes(config)
    (compiler / '.badc-provenance').write_text(
        f'commit={revision}\nbranch=HEAD\nremote={install.URL}\n', encoding='utf-8')

    # Never collect an entire workspace. Only tracked project files, the two
    # verified archives and the compiler's build inputs belong on the runners.
    tracked = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
    with tarfile.open(ROOT / 'build/inputs.tar.gz', 'w:gz', compresslevel=1) as archive:
        for name in filter(None, tracked):
            archive.add(ROOT / name, arcname=name, recursive=False)
        for path in (freedoom, source):
            archive.add(path, arcname=path.relative_to(ROOT))
        inputs = ['Cargo.toml', 'Cargo.lock', 'LICENSE', 'README.md', 'build.rs', 'src', 'libc',
                  'demos/include', 'tools/libplayground/include', 'examples',
                  '.cargo/config.toml', '.badc-provenance', 'vendor']
        for name in inputs:
            archive.add(compiler / name, arcname=Path('build/compiler') / name)
        for path in sorted((compiler / 'tests').glob('*.rs')):
            archive.add(path, arcname=path.relative_to(ROOT))


if __name__ == '__main__':
    prepare()
