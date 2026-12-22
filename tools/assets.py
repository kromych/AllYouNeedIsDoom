"""Pin the demo input and refuse to use stale or partial downloads."""
import hashlib
from http.client import IncompleteRead
import io
from pathlib import Path
import sys
import time
import urllib.error
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'src'
WAD = ROOT / 'data/freedoom1.wad'
WAD2 = ROOT / 'data/freedoom2.wad'
GOLDEN_DIR = ROOT / 'tests' / 'golden'
GOLDEN = GOLDEN_DIR / 'freedoom1.txt'
# Only the frames that differ with 32-bit pointers.
GOLDEN_WASM32 = GOLDEN_DIR / 'freedoom1-wasm32.txt'
FRAMES = 24200
GOLDEN_SHA = 'e3f9342d7963ce30f4e088185f54a32521d1d0083ea3a2c6a537ce78ed73be73'
WAD_SHA = '7323bcc168c5a45ff10749b339960e98314740a734c30d4b9f3337001f9e703d'
WAD2_SHA = 'a8772e088847032510d97ba2312406a6998f21cbab44d4ff10696faa9c0ecd4b'
ZIP_SHA = '3f9b264f3e3ce503b4fb7f6bdcb1f419d93c7b546f4df3e874dd878db9688f59'
URL = 'https://github.com/freedoom/freedoom/releases/download/v0.13.0/freedoom-0.13.0.zip'


def download(url):
    """Retry transient network failures before verifying the downloaded bytes."""
    for attempt in range(3):
        try:
            with urllib.request.urlopen(url, timeout=120) as response:
                return response.read()
        except (urllib.error.URLError, TimeoutError, ConnectionError, IncompleteRead) as exc:
            if isinstance(exc, urllib.error.HTTPError) and exc.code not in (408, 429, 500, 502, 503, 504):
                raise
            if attempt == 2:
                raise
            delay = 2 ** (attempt + 1)
            print(f'Download failed ({exc}). Retrying in {delay}s.', file=sys.stderr)
            time.sleep(delay)


def verify(data, expected):
    actual = hashlib.sha256(data).hexdigest()
    if actual != expected:
        raise ValueError(f'Expected SHA-256 {expected}, got {actual}')
    return data


def install(archive):
    with zipfile.ZipFile(io.BytesIO(verify(archive, ZIP_SHA))) as z:
        files = {wad: verify(z.read('freedoom-0.13.0/' + wad.name), digest)
                 for wad, digest in ((WAD, WAD_SHA), (WAD2, WAD2_SHA))}
    WAD.parent.mkdir(exist_ok=True)
    for wad, data in files.items():
        temp = wad.with_suffix('.tmp')
        temp.write_bytes(data)
        temp.replace(wad)


def capture_hashes(*files):
    """Read the checked-in pixel and audio references by capture name."""
    return {name: digest for file in files
            for digest, name in (line.split() for line in (GOLDEN_DIR / file).read_text().splitlines())}


def reference(*, wasm32=False):
    lines = verify(GOLDEN.read_bytes(), GOLDEN_SHA).splitlines()
    if len(lines) != FRAMES or any(row.split()[0] != str(i).encode() for i, row in enumerate(lines)):
        raise ValueError('Frame list is incomplete or out of order')
    if wasm32:
        for row in GOLDEN_WASM32.read_bytes().splitlines():
            index = int(row.split()[0])
            # Pointer bytes change pixels but never the state of the game.
            if row.split()[2:] != lines[index].split()[2:]:
                raise ValueError(f'Game state differs at frame {index}')
            lines[index] = row
    return lines


def ensure(*, phase2=False):
    if not WAD.exists() or (phase2 and not WAD2.exists()):
        install(download(URL))
    verify(WAD.read_bytes(), WAD_SHA)
    if phase2:
        verify(WAD2.read_bytes(), WAD2_SHA)


if __name__ == '__main__':
    if len(sys.argv) > 1:
        install(Path(sys.argv[1]).read_bytes())
    ensure(phase2=True)
    print(f'Freedoom 0.13.0 Phases 1 and 2 verified, {len(reference())} Phase 1 reference frames')
