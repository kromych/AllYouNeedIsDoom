# Building the ports

The runner builds six independent engines and links each to the platform
through the C ABI. The platform bindings use headers from [the reference C
engine](tests/engine/). Only the C control links its engine objects. The
Rust modules build as one `no_std` static library with the 2024 edition of rustc.

The ports use the original numeric lookup values, including the animation
and actor records reported by the [C control](tests/definitions.h). Each
language binds the action indices to its own functions. The state and actor
arrays are writable because the highest difficulty changes animation timing
and projectile speed. The original `doomdef.c` only includes a header, so
the ports use those constants directly in game control.

## Toolchains

Use Python 3.10 or newer, Git, stable Rust with Cargo and, for the Zig port,
[Zig 0.17.1](https://ziglang.org/download/). The following commands install
the CI version of badc through Cargo, keep its platform headers in
`build/compiler/demos/include`, and run the headless suite. Ensure the Cargo
binary directory is on your path.

```sh
python tools/install.py --checkout
python tools/check.py --zig zig
```

The pinned public compiler provides the C, Hare, Modula-2, C3 and Zig
frontends. `--checkout` leaves its Zig frontend out for the standalone compiler.
The standalone Zig build keeps safety checks in Debug and traps on panic.
Both optimization levels target the CPU baseline for the selected
architecture. A game built on an AVX-512-capable runner can then run
on an older x64 machine.
If you have a local compiler checkout with the Zig frontend, use it directly.

```sh
python tools/install.py --path path/to/compiler
python tools/check.py
```

With no path or checkout flag, the installer uses Cargo's Git support.
Use `--badc PATH` in either runner to select an installed executable.

### Shared CI inputs

The [first CI job](.github/workflows/ci.yml) checks out the project and
the pinned compiler once. GitHub Actions caches the Freedoom ZIP, raylib
tarball and Cargo registry between runs. The [preparation script](tools/ci_inputs.py)
checks the SHA-256 hashes of both archives even on a cache hit and uses
`cargo vendor --locked` to collect the compiler's dependencies.

Lint, build and packaging jobs unpack the same `inputs` artifact.
Each build installs the compiler offline through Cargo. Toolchains
and graphics drivers are specific to each runner.

The runner can also use a native C compiler and linker for the C control
and Rust port, and Zig's own compiler for Zig.

```sh
python tools/check.py --cc clang --c-only
python tools/check.py --cc clang --lang rust
python tools/check.py --cc clang --lang zig --zig zig
```

Use `--out DIRECTORY` to keep results from different compilers separate.
Support for additional toolchains is still being tested.

## Linting

Run these checks from the repository root after installing the compilers.
The Rust toolchain needs Clippy and rustfmt. The support checks use Clang,
Ruff and Go.

```sh
rustup component add clippy rustfmt
python -m pip install ruff==0.14.10
python tools/lint.py
ruff check tools tests
go run github.com/rhysd/actionlint/cmd/actionlint@v1.7.7
```

Use `python tools/lint.py --lang rust` to check one port. The Rust check
runs rustfmt and treats Clippy warnings as errors in both the headless
and desktop builds. You can also run `cargo clippy --features desktop` in
`src/rust`. The Zig check runs the formatter and syntax checker. Hare,
Modula-2 and C3 use their frontends with `-Wall -Wextra -Werror`. The
`--lang c` check covers the host code, tests and library bindings.

CI does not run the reference compilers of Hare and C3. All files of the
Hare port were last checked by hand with harec 0.26.3 for arm64, and all
files of the C3 port with c3c 0.8.7. The engine built by c3c at `-O1` for
macOS arm64 reproduced all 24,200 reference frames.

## Desktop

```sh
python tools/desktop.py --lang hare --play
python tools/desktop.py --lang rust --play --phase 2
python tools/desktop.py --lang modula2 --opt O0 --smoke
python tools/desktop.py --lang zig --zig zig --window-test
python tools/desktop.py --zig zig --smoke
```

The default build uses `-O`. Omit `--lang` to build all five ports.
Use `--headers path/to/compiler/demos/include` for a different checkout.
The first build checks the SHA-256 digest of the
[raylib 6.2 source archive](https://github.com/raysan5/raylib/releases/tag/6.2)
before extracting it. The build selects RGFW and OpenGL 3.3 with ALSA,
WinMM or CoreAudio. Linux uses X11. A null audio device provides a fallback
for hosts without speakers. Each port mixes MUS or MIDI music and DMX sound
effects into a stereo stream.

The game compilation step only accepts sources from the selected language.
The final link adds `libraylib.a`, including pointer forms of the library's
record-valued calls, and `libhost.a` with the host ABI, filesystem operations and English strings.
Modula-2 adds `libstorage.a` for unqualified global names and accessors.
The C control and headless allocator stay out of desktop executables.
Each executable has an adjacent `objects.json` listing the inputs.

`--smoke` runs 120 frames offscreen with simulated key presses and releases.
It launches the executable from another directory and checks the pixels
returned by raylib and the first shot mixed with music on Phase 1 E1M1
and Phase 2 MAP01. It repeats the Phase 1 test with
an explicit relative IWAD path and each of `-nomusic`, `-nosfx` and
`-nosound`. Another run loads a temporary PWAD via `-file` and checks
the replacement MUS track against the equivalent MIDI recording. The
Hare test also forwards the relative path through the release launcher.
`--window-test` needs a display. It renders to a hidden window, exercises
the graphics driver and checks the four corners of the framebuffer.
The [input test](tests/desktop_input.c) replaces raylib with scripted mouse
and key input on a simulated clock. It runs at `-O` only.
The [audio test](tests/audio_probe.c) simulates a two-buffer audio device
and checks that the mixer supplies new samples while the game tick is
stopped for the opening wipe. The same test sends wheel and keyboard input
through the desktop loop and checks the player's movement and weapon commands.
This runs even on hosts without audio hardware.
Run a built executable directly with `-iwad path/to/freedoom1.wad`.
Outputs are in `build/desktop/<target>/<optimization>/<language>/`.

### WAD lookup and compatibility

For explicit `-iwad` and `-file` arguments, a bare filename is searched
in the working directory, beside the executable, in `DOOMWADDIR`, then in
each directory listed in `DOOMWADPATH` (separate entries with `;` on Windows
and `:` elsewhere). Empty entries are skipped. A path with a directory
component is used as given. Environment settings do not change the default
campaign. Multiple `-file` groups load in order.

The renderer supports up to 512 visible floor and ceiling planes per frame.
Floor and ceiling textures keep their original slots when a later WAD replaces
the artwork. New names in `F_START`/`F_END` or `FF_START`/`FF_END` ranges
get new slots. The [startup tests](tools/wadcheck.py) check the WAD directory,
map section order and record sizes, and the BLOCKMAP used for collision.
These structural checks cover classic DOOM maps. They cannot make untrusted
game data safe.

### Check a local IWAD

The release executables accept `-smoke` directly. From an empty working
directory, point one at your own DOS or widescreen game file. For example,
to check the first map of DOOM II, run

```sh
/path/to/aynid/doom-hare -iwad "/path/to/DOOM2.WAD" -warp 1 -nomonsters -smoke
```

Use `-warp 1 1` for DOOM's first episode. A successful run exits after
120 frames and writes `video.rgba` and `sound.pcm` in the working directory.
Run each port in a separate directory and compare the two captures byte
for byte using the same WAD and options. The checked-in reference hashes
apply to the bundled Freedoom data. Keep commercial files and captures local.

### Music

The desktop sequencers recognize [DMX MUS](https://wiki.fourthwoods.com/mus_file_format)
and Standard MIDI Files of type 0 or 1 with ticks per quarter note.
They detect the format from the song header. MUS groups simultaneous
events and gives a delay after each group. The ports convert the total
elapsed ticks at 140 Hz to sample positions so rounding never accumulates.
They remember each channel's last note velocity and route MUS channel 15
to the percussion instruments.

The Phase 1 WAD provides 41 songs in MIDI format and the
[GENMIDI instrument bank](https://formats.kaitai.io/genmidi_op2/).
The synthesizer models two-operator OPL instruments in software with
48 voices, layered patches, percussion, pitch bends, sustain and stereo
panning. It approximates the chip's envelopes and waveforms. A base WAD
without a compatible instrument bank still plays sound effects.

The [music test](tests/music.c) links the port's music module into a
separate test executable. It checks malformed input, tempo changes,
running status, panning, volume, pause, resume, stop and sample-exact
looping. It compares two [encodings of the same score](tools/music.py)
sample by sample for 22,050 stereo frames and two additional loops.
It renders 4,096 stereo frames per bundled song and the full 153,391
frames of `D_INTRO` in place of that song's excerpt. The test compares
the resulting 32-bit samples to [one reference](tests/golden/music.sha256)
across all builds. The desktop test checks the final 16-bit stream.
Both checks run with `--smoke`. Run them at both optimization levels
with the following commands.

```sh
python tools/desktop.py --zig zig --smoke --opt O0
python tools/desktop.py --zig zig --smoke --opt O
```

## Targets

The runner selects the host by default. The target names are `linux-x64`,
`linux-aarch64`, `windows-x64`, `windows-arm64` and `macos-aarch64`.
Use `--build-only` with `--target` to cross-compile without running the
result. Install the matching Rust standard library with `rustup target add`
when cross-compiling the Rust port. The [target table](tools/check.py)
lists each Rust triple.

The C build uses GNU structure packing and wrapping integer arithmetic.
The shared test backend uses a 64-bit address space and little-endian
pixel layout. If the fixed test heap is unavailable, the run stops before
comparing frames.

### 32-bit WebAssembly

The five ports also run as `wasm32-wasi`. This check needs badc with their
frontends and Node.js 26 or newer. `python tools/install.py` installs all of
them but the one for Rust, which is not in the pinned version. Build a newer
badc for that port, with the feature `rust`, or leave it out with `--lang`.
CI runs the check on Linux x64 for the other four ports.

```sh
python tools/check.py --target wasm32-wasi
python tools/check.py --target wasm32-wasi --playground-include path/to/badc/tools/libplayground/include
```

The second form also builds and plays the playground example described below.

Some texture columns read past their zone block into the next block's
header, which has a different size with 32-bit pointers. The game state is the
same in all 24,200 frames. The pixels differ from the 64-bit reference in the
frames listed in [the wasm32 reference](tests/golden/freedoom1-wasm32.txt).
The C control and the ports must all reproduce them.

## Playground

```sh
python tools/playground.py --out DIRECTORY
```

This writes `DIRECTORY/doom` in the layout of the examples of badc's
playground, with one folder for each language. It groups the port's units by
subsystem and adds the [C backend](src/platform/playground.c) with its
headers. The page compiles the files of one language as one program, except
for Hare. `main.zig` imports the other Zig groups, and a C3 group holds one
module section for each unit. A Modula-2 file holds one module, so that port
keeps all its modules as separate files. A directory is one Hare module, and
the units of that port repeat names, so each unit has a directory of its
own. The Rust port is one crate, and its modules keep their files. The
example links to its sources and licenses at the current commit, so write it
from a commit that is public. The script needs only Python. Edit the units,
not its output. The wasm32 check replays the grouped sources and, given
`playground.h`, plays them with [scripted input](tests/playground.c).

The program opens `/data/freedoom1.wad`. The page has to supply it as a
read-only file before the program starts. There is no sound.
W, S, A and D move, E or Space uses, and Ctrl or the left mouse button fires.
Escape opens the menu and Tab the map. The page also has buttons for them,
as Escape gives up the focus of the canvas. Saving needs a writable `/tmp`.
The page keeps it in memory, so saved games and changed settings are lost
when the page closes.

## Player profiles

All languages use the same profile. The default is `$HOME/.aynid` on
Unix systems and `%USERPROFILE%\.aynid` on Windows. Set `AYNID_HOME` to
an absolute directory to keep a separate profile. Its parent must exist.
The desktop game reads `preferences.cfg` at startup and writes it on
normal exit. Close the game before editing it. Use one `name=value` per
line. Unknown keys and invalid values are ignored.

| Setting | Accepted values |
| --- | --- |
| `render_scale`, `art_scale` | 1, 2 or 4 for resolution. Artwork also accepts 8 |
| `mmpx` | 0 for Scale2x, 1 for MMPX |
| `music_volume`, `sfx_volume` | 0 to 15 |
| `mouse_sensitivity` | 0 to 9 |
| `always_run` | 0 to walk by default, 1 to run by default. Home toggles this during play |
| `screenblocks`, `detaillevel` | 3 to 11 for view size. 0 for high detail, 1 for low |
| `usegamma`, `show_messages` | Gamma 0 to 4. Messages 0 or 1 |
| `key_forward`, `key_backward`, `key_left`, `key_right` | W, S, A and D by default (87, 83, 65, 68) |
| `key_use`, `key_fire`, `key_run` | E, left Ctrl and left Shift by default (69, 341, 340) |

Use decimal raylib key codes in the ranges 32–96 or 340–346, with
one action per key. Arrow keys remain available. To restore defaults,
move the preferences file out of the profile before starting the game.
Display flags override the saved settings. `-classic` leaves the enhanced
display settings intact. Automated checks use disposable profiles.

The game selects `saves/<id>/` using the contents of the base WAD and
each additional WAD in load order. Moving the game to a new folder
preserves access to your saves. The desktop writer closes a temporary
file beside the destination before replacing the old slot. A checksum
covers the selected WADs and serialized bytes. It detects accidental
damage and incompatible map sets. Only load saves you trust.
`-vanilla-save-limit` opts into the historical 180,224-byte ceiling.
The default supports the larger bundled levels.

## Display settings

Pass these flags to a game executable or either launcher. The desktop
ports read the two scales independently.

| Option | Default | During play |
| --- | --- | --- |
| `-render-scale` | `4` for 1280 × 800 | F11 cycles 3D resolution through `1`, `2` and `4` |
| `-art-scale` | `8` for three doubling passes | F12 cycles texture, sky and sprite detail through `1`, `2`, `4` and `8` |
| `-mmpx` | Off | Selects MMPX at launch. Use `-scale2x` to switch back. |
| `-classic` | Off | Restores the original 320 × 200 view, 640 × 400 output and key bindings |

For example, `./doom-zig -render-scale 4 -art-scale 1` keeps the original
art and draws the world at the highest resolution. The enhanced view
uses a 1280 × 800 output texture for all scale combinations and presents
it at 4:3. The interface keeps its original logical coordinates. Select
high detail and a full-width screen size to enable the enhanced view.

Run `./doom-zig -mmpx` to compare filters at 8×. Use `-mmpx -art-scale 4`
for two passes. Each doubling pass quadruples the pixel count, so the
same image takes four times as much cache space at 8× as it does at 4×.
At 1× the renderer uses the original artwork with either filter.

[Desktop pixel references](tests/golden/hd.sha256) record frame 120
verified across all five ports. `default` uses 4× rendering and 8× Scale2x artwork. `r4a4`
keeps the previous 4× artwork as a regression test. The `mmpx4` and
`mmpx8` captures use MMPX at those artwork scales. Each mode also runs
on all five community maps.

The tests reach `r1a2` and `r2a8` both at launch and by pressing F11 once
and F12 twice during play. These cases exercise wrapping from 8× to 1×
and stepping up from 2× to 8×. All five ports must produce identical
RGBA bytes and the same audio. The classic tests
still use the original [desktop](tests/golden/desktop.sha256) and
[map](tests/golden/maps.sha256) references. Headless replays always use the
original rendering path.

## Regenerating the gallery

With FFmpeg on your path, run `python tools/gallery.py --desktop` after
building all five optimized desktop ports. Each port plays two campaign
levels and one community level. The [capture routes](tools/gallery.py)
are short Doom 1.9 demos that line up the shot with frame 120.
Some views use the full screen with the status bar hidden. The script
compares each 1280 × 800 frame with its [RGBA hash](tests/golden/gallery.sha256)
before encoding the PNGs and looping GIF.

For the classic gallery, build the optimized headless ports and run
`python tools/gallery.py`. It checks every frame up through the chosen
point in each demo.

## Packaging a release

Build all five desktop programs with the optimized profile, then package
the result. Run from the repository root to keep source paths relative.

```sh
python tools/desktop.py --opt O --zig zig --smoke
python tools/package.py --window-test
```

The packager reads `build/desktop/<target>/O`. It places all five programs,
three launchers, verified data for both Freedoom campaigns, five community
maps, credits and licenses in one `aynid/` folder. The maps are included
in the [source tree](maps/README.txt) and checked against their
[SHA-256 hashes](maps/SHA256SUMS). Windows builds use ZIP and Unix builds
use compressed tar archives to keep executable permissions. Find the downloads and
`SHA256SUMS` in `build/dist`. Use `--freedoom path/to/freedoom-0.13.0.zip`
for an offline copy of the original distribution, including its credits.

For a cross-build, pass `--target` to the desktop builder, omit `--smoke`,
then pass the same target to the packager. Repeat `--target` on the
packaging command to produce a combined checksum list. Each archive is
read back and verified. For the native target, the packager also runs
all three launchers and each executable from outside the extracted folder.
It checks both campaigns, a relative `-iwad` path and all five community map
slots. It saves on Phase 1 E4M7, Phase 2 MAP28 and community E1M9, then loads the same files
in a different language from another directory. The tests check that
a failed replacement preserves the old file and that an invalid startup
slot returns to the title.

Use `--window-test` with a display to exercise every extracted program.
CI runs the archive on a matching runner for each system and architecture.
Linux uses Xvfb with Mesa. Windows uses a checksum-pinned build of
Mesa llvmpipe in the temporary test directory. Those drivers stay out
of the downloads. CI retains each tested archive and checksum together.

The desktop suite runs the same map pack in each port at both
optimization levels. The [map references](tests/golden/maps.sha256) cover
frame 120 and 1,024 stereo frames captured with effects on medium difficulty.
