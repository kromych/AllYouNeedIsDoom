Community levels for All You Need Is Doom

Open PlayMaps.cmd on Windows, run ./PlayMaps on Linux or open
PlayMaps.command on macOS. This loads all five levels and starts E1M1
on medium difficulty. Use Play to return to Freedoom Phase 1 or Play2
to start Freedoom Phase 2.

The five maps replace individual levels in the first two episodes.
The other levels, in-game level labels and music come from Freedoom.
To jump straight to Ruins, run the command for your system from aynid.

Windows     .\PlayMaps.cmd -warp 2 1
Linux       ./PlayMaps -warp 2 1
macOS       ./PlayMaps.command -warp 2 1

To load just one map, use Play with the arguments listed below for that
level. For example, to play Ruins on its own, run

Windows     .\Play.cmd -file maps\entry005.wad -warp 2 1
Linux       ./Play -file maps/entry005.wad -warp 2 1
macOS       ./Play.command -file maps/entry005.wad -warp 2 1

E1M1    Opening level by Shadowrunner
  -file maps/entry003.wad -warp 1 1
  Monsters on easy, medium and hard skills    24 / 44 / 56

E1M9    Main Control by Z0k and contributors
  -file maps/entry004.wad -warp 1 9
  Monsters on easy, medium and hard skills    108 / 167 / 214

E2M1    Ruins by Xindage and contributors
  -file maps/entry005.wad -warp 2 1
  Monsters on easy, medium and hard skills    43 / 60 / 83

E2M2    Power Plant by Malinku, with fixes by Catoptromancy
  -file maps/entry006.wad -warp 2 2
  Monsters on easy, medium and hard skills    122 / 128 / 128

E2M7    Quarantine Vessel by Wereknight
  -file maps/entry008.wad -warp 2 7
  Monsters on easy, medium and hard skills    62 / 74 / 78

Source and permissions

These are unmodified maps from the Freedoom Attic. The SHA256SUMS file
in this folder covers the five original WADs.

https://github.com/freedoom/attic/tree/44aa91a44811ff98923ab78c785ad8cc44f9f366/maps/phase1

The upstream license permits redistribution and modification. Keep the
copyright notice, conditions and disclaimer in COPYING.txt. Do not use
the project or contributor names to imply endorsement. See authors.txt and
CREDITS-LEVELS.txt for the original attributions.

The original credits also list other levels from the archive. Only the
five levels listed above are included here.
