# All You Need Is Doom

**Want to play? [Download the release for your OS](https://github.com/kromych/AllYouNeedIsDoom/releases/latest).**

**Want to build it or look at the code? [Jump to the developer guide](#for-developers).**

<p align="center">
  <img src="screenshots/desktop/carousel.gif" width="640" height="480" alt="Gameplay from all four Freedoom Phase 1 episodes and five community maps">
</p>

<details>
<summary><strong>Browse all 15 screenshots</strong> · 1280 × 800 with 8× artwork</summary>

Select a screenshot to open it at full size. Use **PlayMaps** for the community levels.

| Episodes 1 & 2 | Episodes 3 & 4 | Community maps |
| :---: | :---: | :---: |
| [<img src="screenshots/desktop/e1m3.png" alt="A cyborg guarding a fuel barrel" width="232" height="174">](screenshots/desktop/e1m3.png)<br><sub>E1M3 · Waste Disposal</sub> | [<img src="screenshots/desktop/e3m3.png" alt="A carved stone face suspended over a lava fall" width="232" height="174">](screenshots/desktop/e3m3.png)<br><sub>E3M3 · Sacrificial Bastion</sub> | [<img src="screenshots/desktop/hare.png" alt="Mist covering the mountains beyond a stone gate" width="232" height="174">](screenshots/desktop/hare.png)<br><sub>E1M1 · Opening level</sub> |
| [<img src="screenshots/desktop/e1m6.png" alt="A firefight on a fenced walkway" width="232" height="174">](screenshots/desktop/e1m6.png)<br><sub>E1M6 · Training Facility</sub> | [<img src="screenshots/desktop/e3m4.png" alt="The temple courtyard under a crimson sky" width="232" height="174">](screenshots/desktop/e3m4.png)<br><sub>E3M4 · Oblation Temple</sub> | [<img src="screenshots/desktop/modula2.png" alt="Two soldiers charging the player’s shotgun" width="232" height="174">](screenshots/desktop/modula2.png)<br><sub>E1M9 · Main Control</sub> |
| [<img src="screenshots/desktop/e2m4.png" alt="An ambush between blue light panels" width="232" height="174">](screenshots/desktop/e2m4.png)<br><sub>E2M4 · Flooded Installation</sub> | [<img src="screenshots/desktop/e3m6.png" alt="A fireball coming through a torchlit doorway" width="232" height="174">](screenshots/desktop/e3m6.png)<br><sub>E3M6 · Igneous Intrusion</sub> | [<img src="screenshots/desktop/c3.png" alt="A skull switch and cracked walls beneath a red sky" width="232" height="174">](screenshots/desktop/c3.png)<br><sub>E2M1 · Ruins</sub> |
| [<img src="screenshots/desktop/e2m7.png" alt="A mountain ridge above a fortified courtyard" width="232" height="174">](screenshots/desktop/e2m7.png)<br><sub>E2M7 · Control Complex</sub> | [<img src="screenshots/desktop/e4m4.png" alt="A shotgun patrol beneath a field of stars" width="232" height="174">](screenshots/desktop/e4m4.png)<br><sub>E4M4 · Hydroponic Facility</sub> | [<img src="screenshots/desktop/zig.png" alt="Armor and ammunition across a pool of green slime" width="232" height="174">](screenshots/desktop/zig.png)<br><sub>E2M2 · Power Plant</sub> |
| [<img src="screenshots/desktop/e2m9.png" alt="A horned monster at close range" width="232" height="174">](screenshots/desktop/e2m9.png)<br><sub>E2M9 · Fortress 31</sub> | [<img src="screenshots/desktop/e4m8.png" alt="A floating eye in a red-lit chamber" width="232" height="174">](screenshots/desktop/e4m8.png)<br><sub>E4M8 · Launch Bay</sub> | [<img src="screenshots/desktop/rust.png" alt="A shootout in a red passageway" width="232" height="174">](screenshots/desktop/rust.png)<br><sub>E2M7 · Quarantine Vessel</sub> |

</details>

## Play

Download the archive for your computer, extract it, and open the
**`aynid`** folder. Both Freedoom campaigns are included.

| System | Download | Phase 1 · 4 episodes | Phase 2 · 32 maps |
| --- | --- | --- | --- |
| Linux | [x64](https://github.com/kromych/AllYouNeedIsDoom/releases/latest/download/aynid-linux-x64.tar.gz) · [Arm64](https://github.com/kromych/AllYouNeedIsDoom/releases/latest/download/aynid-linux-arm64.tar.gz) | Run `./Play` | Run `./Play2` |
| Windows | [x64](https://github.com/kromych/AllYouNeedIsDoom/releases/latest/download/aynid-windows-x64.zip) · [Arm64](https://github.com/kromych/AllYouNeedIsDoom/releases/latest/download/aynid-windows-arm64.zip) | Open `Play.cmd` | Open `Play2.cmd` |
| macOS | [Arm64](https://github.com/kromych/AllYouNeedIsDoom/releases/latest/download/aynid-macos-arm64.tar.gz) | Open `Play.command` | Open `Play2.command` |

Press **Esc** to open the menu. Choose **New Game**, pick an episode in
Phase 1, then choose a difficulty. You can also
[play your own DOOM WADs](#play-your-own-doom-wads).

| Action | Controls |
| --- | --- |
| Move and strafe | W A S D |
| Turn | Mouse or left and right arrows |
| Fire | Left mouse button or Ctrl |
| Open a door or use a switch | E or Space |
| Run | Hold Shift |
| Toggle always-run | Home. Hold Shift to walk while always-run is on |
| Choose a weapon | Number keys, or scroll up for previous and down for next |
| Navigate the menu | Esc, arrow keys and Enter |
| Help | F1 |
| Save or load a game | F2 or F3 |
| Quicksave or quickload | F6 or F9 |
| Cycle the 3D resolution | F11 |
| Cycle texture and sprite detail | F12 |

The first launch uses **1280 × 800 with 8× artwork**. Press **F11** to cycle
through 320 × 200, 640 × 400 and 1280 × 800. **F12** cycles texture and
sprite detail independently through 1×, 2×, 4× and 8×.

Scale2x is the default filter. To try MMPX, add `-mmpx` to the launcher
command. Switch back with `-scale2x`.
Use `-art-scale 4` to reduce memory use, or
`-classic` for the original picture and function keys.

The game uses OpenGL 3.3 and a resizable 4:3 view. Linux requires X11.
The game plays the bundled MIDI soundtrack, stereo sound effects and
classic MUS music from compatible WADs.
Adjust them separately in **Options → Sound Volume**. For a quiet launch,
use `-nomusic` to mute the soundtrack, `-nosfx` to mute effects or
`-nosound` to mute both.

### Saves and preferences

Press **F2** to save and **F3** to load. **F9** opens the Load menu if
you haven't picked a quicksave slot yet. A successful load from that menu
sets the slot for **F6** and **F9**. Saving is disabled after you die.
You can replace a damaged save with a new one. Phase 1, Phase 2 and the
community maps each have their own save slots.

The game keeps saves and `preferences.cfg` in the `.aynid` folder in your
home directory. It remembers volume, mouse sensitivity, key bindings,
screen size, resolution and artwork settings when you quit. For example,
to use R to move forward, close the game and change `key_forward=87` to
`key_forward=82`. See [all settings](BUILD.md#player-profiles).
Classic keyboard cheats such as `iddqd` still work with WASD.
Turn **Messages** off in Options to hide secret notifications.

### Play the community maps

Open **`PlayMaps.cmd`** on Windows, run **`./PlayMaps`** on Linux or open
**`PlayMaps.command`** on macOS. The pack replaces five levels across two
episodes, starting with Shadowrunner’s opening level.
Use the Phase 1 launcher to return to the original levels.

| Level | Slot | Jump to this level |
| --- | --- | --- |
| Shadowrunner’s opening level | E1M1 | `-warp 1 1` |
| Main Control | E1M9 | `-warp 1 9` |
| Ruins | E2M1 | `-warp 2 1` |
| Power Plant | E2M2 | `-warp 2 2` |
| Quarantine Vessel | E2M7 | `-warp 2 7` |

Add the arguments to the map launcher, for example `./PlayMaps -warp 2 1`
on Linux. The [map guide](maps/README.txt)
lists the filenames, authors and commands for all five levels.

### Play your own DOOM WADs

You can play DOOM, DOOM II and Final DOOM with your own game data.
You can buy **DOOM + DOOM II** on
[Steam](https://store.steampowered.com/app/2280/DOOM__DOOM_II/) or
[GOG](https://www.gog.com/en/game/doom_doom_ii). The commercial WADs are
optional and sold separately.

Look for `DOOM.WAD`, `DOOM2.WAD`, `TNT.WAD` or `PLUTONIA.WAD`. In the
GOG bundle, you can use the widescreen versions in the top-level folder
or the DOS versions under `dosdoom/base/`. The view stays 4:3. The game
centers wide artwork and crops the extra columns on either side.

The game looks for data in the current directory and then beside its
executable. To select a file, run the Phase 1 launcher with `-iwad`
from the `aynid` folder.

| System | Example |
| --- | --- |
| Linux | `./Play -iwad "/path/to/DOOM2.WAD"` |
| Windows | `.\Play.cmd -iwad "C:\Games\DOOM2.WAD"` |
| macOS | `./Play.command -iwad "/path/to/DOOM2.WAD"` |

Use `-warp 2 7` to start DOOM at E2M7 or `-warp 12` to start DOOM II at
MAP12. For DOOM, an episode number alone starts its first map. Add
`-file path/to/map.wad` for a compatible add-on. Use WADs from sources you
trust. If the game can't find a bare filename supplied with `-iwad` or
`-file`, it checks `DOOMWADDIR` and then the directories in `DOOMWADPATH`.

## For developers

Each [port](src/) implements all **80 [engine units](tests/engine/units.txt)** used in the
headless build. The same code drives interactive play and deterministic
replays. The [CI matrix](.github/workflows/ci.yml) pairs **5 languages** with
**5 platform targets** and tests both **`-O0` and `-O`** in each job.

| Check | Coverage per port and optimization level |
| --- | --- |
| [Replay](tests/golden/freedoom1.txt) | 24,200 frames spanning four demos, title screens and transitions |
| [Engine tests](tests/units.c) | 18,160 output records compared with the C control |
| [Game data](tests/definitions.h) | 967 animation states and 137 actor definitions, including action callbacks |
| [Desktop](tools/desktop.py) | 120 frames per run, video and audio for both campaigns, classic video, mixed scales, live F11/F12 changes and four sound settings |
| [Player checks](tools/playcheck.py) | F1 over two maps, cheat sequences, remapped controls, volume and display settings across restarts |
| [WAD tests](tools/wadcheck.py) | Level selection, malformed directories, map sections, BLOCKMAP references and unsupported formats |
| [Input tests](tools/inputcheck.py) | Mouse movement at five frame rates, after a loss of focus and in screen melts, and Escape while firing (at `-O` only) |
| [Device tests](tools/audio_probe.py) | Audio during screen wipes, weapon switching while firing and always-run with Shift |
| [Release archives](tools/package.py) | Extract and launch all five programs on each target, read back actual windows and [exchange saves](tools/savecheck.py) between ports |
| [Community maps](tests/golden/maps.sha256) | All five levels with [Scale2x and MMPX at 4× and 8×](tests/golden/hd.sha256), classic video and matching audio |
| [Music](tests/music.c) | All 41 Phase 1 MIDI tracks, the complete title theme, matching MUS and MIDI audio, looping, pause and volume |

### Build and run

Start with Git, Python 3.10 or newer and stable Rust with Cargo. Install
[Zig 0.17.1](https://ziglang.org/download/) for the standalone Zig build.
Run these commands from the project root. The [build guide](BUILD.md)
covers other compilers, cross-compilation and packaging.

```sh
python tools/install.py --checkout
python tools/desktop.py --lang hare --play
```

Add `--phase 2` to play the second campaign.
Choose `hare`, `modula2`, `c3`, `zig` or `rust` with `--lang`. Add `--zig zig`
for standalone Zig. The first source build downloads the data it needs and
verifies the pinned hashes.

### Run the tests

CI runs [lint checks](BUILD.md#linting) on each port, the test tools and
the GitHub Actions workflow. Run the game checks from the project root.

```sh
python -m unittest discover -s tests -v
python tools/check.py --zig zig
python tools/desktop.py --zig zig --smoke
```

For a quicker check, run `python tools/check.py --lang hare --frames 1200`.
Use `--units-only` to skip the replays or `--opt O` for an optimized build.
With a display attached, `python tools/desktop.py --lang hare --window-test`
checks the rendered image across all four corners of the GPU framebuffer.

### How a frame is checked

The [headless backend](src/platform/headless.c) advances a simulated clock and
hashes the pixels. The [reference list](tests/golden/freedoom1.txt) comes from the
C engine built with Clang at `-O2`. Every line includes the frame index, hash,
game state, demo, episode, map and game tic. The runner reports the first
difference and rejects missing or extra frames. Look under
`build/<target>/<optimization>/<language>/` for logs and object lists.

The engine checks also exercise fixed-point overflow, low-detail rendering,
sprite rotations, all 15 scaling modes, PCX round trips, movement, combat,
teleportation, doors, switches, stereo panning, sound priorities and WAD
lookups. The [desktop hashes](tests/golden/desktop.sha256) cover a frame after
moving and firing and 1,024 stereo frames of the first shot with music.
The [audio checks](tests/golden/music.sha256) also compare music and effects
separately and verify that muting both produces no output.

<details>
<summary>See the classic demo frames from the headless ports</summary>

<p align="center">
  <img src="screenshots/carousel.gif" width="640" alt="Five frames from the Freedoom demos, one captured by each port">
</p>

[Hare · E1M6](screenshots/hare.png) ·
[Modula-2 · E2M4](screenshots/modula2.png) ·
[C3 · E3M9](screenshots/c3.png) ·
[Zig · E4M6](screenshots/zig.png) ·
[Rust · E1M6](screenshots/rust.png)

</details>

### How the desktop renderer works

The renderer builds each texture or sprite when it first appears. Three
passes of [Scale2x](https://www.scale2x.it/algorithm) turn a 64 × 64 tile
into a 512 × 512 tile before lighting and projection. The optional
[MMPX filter](https://jcgt.org/published/0010/02/04/) uses the WAD’s base
palette to distinguish light and dark edges. Both filters preserve palette
indices and wrap tiled surfaces. They also filter the sky and preserve
the openings in grates, fences and sprite borders. Each
cache entry holds one scale in memory. Loading a level or changing artwork
detail clears the cache. The WADs stay untouched.

The filters live in [Hare](src/hare/r_data.ha),
[Modula-2](src/modula2/Materials.mod), [C3](src/c3/r_data.c3),
[Zig](src/zig/r_data.zig) and [Rust](src/rust/art.rs).

Menus, the status bar and wipes retain their 320 × 200 layout. The game
tracks which interface pixels were drawn so that an opaque menu covers
the world even where the two use the same palette color. The two
largest screen sizes in **Options** support the enhanced view at high
detail. Smaller bordered views and low detail use classic rendering.
See [display settings and test references](BUILD.md#display-settings).

### How the music plays

Each port reads MUS or MIDI events and the `GENMIDI` instrument bank from the WAD.
It schedules notes at 22,050 samples per second and mixes them with the
game's sound effects. No soundfont or system MIDI player is required.

The synthesizer uses two operators per voice. Each operator generates a wave
and controls how its volume changes over time. In FM mode the first wave
shapes the second, which gives each instrument its tone. In additive mode
the two waves play together. See the [build guide](BUILD.md#music) for
supported formats and how to reproduce the audio tests.

### Explore the ports

The launchers use `doom-hare`. To try another implementation, run
`doom-modula2`, `doom-c3`, `doom-zig` or `doom-rust` from the `aynid`
folder. Add `-iwad phase2/freedoom2.wad` for Phase 2. All five share
the same gameplay, preferences and saves, so you can switch languages
mid-campaign.

Follow a language link to its desktop implementation, or read down a column
to compare how the ports solve the same problem.

| Language | Fixed-point arithmetic | Drawing columns and spans | Movement and combat | WAD directory |
| --- | --- | --- | --- | --- |
| [Hare](src/hare/desktop/) | [m_fixed](src/hare/m_fixed.ha) | [r_draw](src/hare/r_draw.ha) | [p_map](src/hare/p_map.ha) | [w_wad](src/hare/w_wad.ha) |
| [Modula-2](src/modula2/desktop/) | [Fixed](src/modula2/Fixed.mod) | [Draw](src/modula2/Draw.mod) | [Map](src/modula2/Map.mod) | [Archive](src/modula2/Archive.mod) |
| [C3](src/c3/desktop/) | [m_fixed](src/c3/m_fixed.c3) | [r_draw](src/c3/r_draw.c3) | [p_map](src/c3/p_map.c3) | [w_wad](src/c3/w_wad.c3) |
| [Zig](src/zig/desktop/) | [m_fixed](src/zig/m_fixed.zig) | [r_draw](src/zig/r_draw.zig) | [p_map](src/zig/p_map.zig) | [w_wad](src/zig/w_wad.zig) |
| [Rust](src/rust/desktop/) | [m_fixed](src/rust/m_fixed.rs) | [r_draw](src/rust/r_draw.rs) | [p_map](src/rust/p_map.rs) | [w_wad](src/rust/w_wad.rs) |

The [module map](tools/units.py) shows which original units share an
implementation. The original C engine builds separately as a control.
Each [port](src/) implements its own game loop, drawing, input and audio mixer.
[Raylib](https://www.raylib.com/) and the [host library](src/platform/) for text,
formatting, filesystem access and system calls enter at link time. Modula-2 also links storage
and accessors for shared globals. The headless tests share a fixed-address
allocator and a display recorder.

## Sources and licensing

The reference C engine files come from the [pinned doomgeneric checkout](https://github.com/ozkl/doomgeneric/tree/e257a09527062bfb986b6e5e0780839b6cbd5b71/doomgeneric).
The code retains its original licenses. Most modules use the
[GNU GPL, version 2 or later](COPYING). The [SHA-1 implementation](tests/engine/sha1.c)
uses the [GNU GPL, version 3 or later](COPYING3).
Both bundled campaigns and the artwork in the screenshots come from
[Freedoom 0.13.0](https://github.com/freedoom/freedoom/releases/tag/v0.13.0).
Each archive includes [Freedoom's license](tests/golden/FREEDOOM-COPYING.txt) and
credits. The five extra levels come from the
[Freedoom Attic](https://github.com/freedoom/attic/tree/44aa91a44811ff98923ab78c785ad8cc44f9f366/maps/phase1).
Their [license](maps/COPYING.txt) and [credits](maps/authors.txt) are in
`aynid/maps/`.
