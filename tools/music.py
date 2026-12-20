"""Feed each desktop sequencer the same bank, tracks and MUS/MIDI tests."""
import struct

from assets import ROOT, WAD, verify
from check import run
from wadcheck import wad


def equivalent_scores():
    """One second at 140 ticks/s. The encodings are independent test inputs."""
    # Include an instrument list and one byte of padding before the first event.
    score = bytes.fromhex(
        '40 00 38 49 00 21 40 04 14 49 04 66 '  # patches and panning
        '10 3c 10 c0 63 19 ac 49 9f a4 64 01 '  # two melodic channels and drums
        '20 c1 10 43 99 2f 02 '                 # bend and reused velocities
        '40 08 7f 00 3c c0 03 55 03 '           # hold pedal and volume
        '40 05 60 40 02 48 30 0b b9 0a 04 '     # expression, vibrato, notes/sounds off
        '40 08 00 30 0e 8f 24 01 '              # release pedal, reset, release drum
        '90 45 81 01 60'                        # 129 ticks, then end
    )
    mus = struct.pack('<4s9HB', b'MUS\x1a', len(score), 23, 2, 0, 3, 0, 56, 33, 136, 0) + score
    # A type 0 MIDI file at 120 bpm and 70 ticks per quarter note.
    track = bytes.fromhex(
        '00 c0 38 00 ca 21 00 b0 0a 14 00 ba 0a 66 '
        '00 90 3c 7f 00 90 40 63 00 9a 2c 49 00 99 24 64 '
        '01 e0 40 60 00 90 43 63 00 9a 2f 49 '
        '02 b0 40 7f 00 80 3c 00 00 b0 07 55 '
        '03 b0 0b 60 00 b0 01 48 00 b0 7b 00 00 ba 78 00 '
        '04 b0 40 00 00 b0 79 00 00 89 24 00 '
        '01 90 45 63 81 01 ff 2f 00'
    )
    midi = struct.pack('>4sIHHH4sI', b'MThd', 6, 0, 1, 70, b'MTrk', len(track)) + track
    return midi, mus


def music_wad(score):
    """Replace the first level's soundtrack without editing the base WAD."""
    return wad([(b'D_E1M1', score)])


def inputs(wad):
    magic, count, offset = struct.unpack_from('<4sII', wad)
    if magic != b'IWAD' or offset + 16 * count > len(wad):
        raise ValueError('Invalid IWAD directory')
    lumps = {}
    for i in range(count):
        pos, size, name = struct.unpack_from('<II8s', wad, offset + 16*i)
        name = name.rstrip(b'\0')
        if name == b'GENMIDI' or name.startswith(b'D_'):
            if pos + size > len(wad) or name in lumps:
                raise ValueError(f'Invalid music entry {name!r}')
            lumps[name] = wad[pos:pos+size]
    bank = lumps.pop(b'GENMIDI', b'')
    tracks = sorted(lumps)
    if not bank.startswith(b'#OPL_II#') or len(tracks) != 41 or tracks[38] != b'D_INTRO':
        raise ValueError('Unexpected Freedoom music directory')
    if not all(lumps[name].startswith(b'MThd') for name in tracks):
        raise ValueError('Expected standard MIDI tracks')
    chunks = [bank, *(lumps[name] for name in tracks)]
    return b''.join(struct.pack('<I', len(data)) + data for data in chunks)


def build_driver(suite, lang, game):
    # Only this isolated test binary gets the substitute WAD callbacks.
    out = suite.out / lang
    work = out / 'scores'
    work.mkdir(exist_ok=True)
    objects = {'driver': suite.c_object(ROOT / 'tests/music.c', work / 'driver.o')}
    if lang == 'rust':
        objects['music'] = suite.compile_rust(work, ROOT / 'tests/music.rs', True)
    else:
        objects['music'] = game['Music' if lang == 'modula2' else 'music']
        if lang == 'hare':
            objects['runtime'] = game['runtime']
    image = out / ('music-test' + suite.suffix)
    suite.link(image, objects)
    return image, work


def check_music(suite, lang, game, expected):
    image, work = build_driver(suite, lang, game)
    (work / 'tracks.bin').write_bytes(inputs(WAD.read_bytes()))
    midi, mus = equivalent_scores()
    (work / 'reference.mid').write_bytes(midi)
    (work / 'test.mus').write_bytes(mus)
    capture = work / 'scores.pcm'
    capture.unlink(missing_ok=True)
    run(image.absolute(), cwd=work, timeout=90)
    verify(capture.read_bytes(), expected)
    print(f'{lang} matched all 41 MIDI captures, including the full title track', flush=True)
