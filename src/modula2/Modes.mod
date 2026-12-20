(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Modes;
FROM SYSTEM IMPORT ADR;
FROM Identity IMPORT InitGameIdentity;
CONST
  Doom = 0; Doom2 = 1; TNT = 2; Plutonia = 3; Chex = 4; Hacx = 5;
  Heretic = 6; Hexen = 7; Strife = 8; None = 9;
  Shareware = 0; Registered = 1; Commercial = 2; Retail = 3;
VAR names: ARRAY [0..None] OF Name;

PROCEDURE Maps(mission, mode, episode: INTEGER): INTEGER;
BEGIN
  IF episode < 1 THEN RETURN 0 END;
  CASE mission OF
    Doom, Heretic:
      CASE mode OF
        Shareware: IF episode = 1 THEN RETURN 9 END
      | Registered:
          IF episode <= 3 THEN RETURN 9 END;
          IF (mission = Heretic) AND (episode = 4) THEN RETURN 1 END
      | Retail:
          IF episode <= 4 THEN RETURN 9 END;
          IF (mission = Heretic) AND (episode = 5) THEN RETURN 9 END;
          IF (mission = Heretic) AND (episode = 6) THEN RETURN 3 END
      ELSE
      END
  | Chex: IF (mode = Shareware) AND (episode = 1) THEN RETURN 5 END
  | Doom2, TNT, Plutonia, Hacx, Hexen, Strife:
      IF (mode = Commercial) AND (episode = 1) THEN
        IF mission = Hexen THEN RETURN 60 END;
        IF mission = Strife THEN RETURN 34 END;
        RETURN 32
      END
  ELSE
  END;
  RETURN 0
END Maps;

PROCEDURE ["C"] D_ValidGameMode(mission, mode: INTEGER): INTEGER;
BEGIN
  IF Maps(mission, mode, 1) > 0 THEN RETURN 1 ELSE RETURN 0 END
END D_ValidGameMode;

PROCEDURE ["C"] D_ValidEpisodeMap(mission, mode, episode, map: INTEGER): INTEGER;
BEGIN
  IF (map > 0) AND (map <= Maps(mission, mode, episode)) THEN RETURN 1 ELSE RETURN 0 END
END D_ValidEpisodeMap;

PROCEDURE ["C"] D_GetNumEpisodes(mission, mode: INTEGER): INTEGER;
VAR n: INTEGER;
BEGIN
  n := 0;
  WHILE Maps(mission, mode, n + 1) > 0 DO INC(n) END;
  RETURN n
END D_GetNumEpisodes;

PROCEDURE ["C"] D_ValidGameVersion(mission, version: INTEGER): INTEGER;
BEGIN
  CASE mission OF
    Doom..Hacx: IF (version >= 4) AND (version <= 9) THEN RETURN 1 END
  | Heretic: IF version = 10 THEN RETURN 1 END
  | Hexen: IF version = 11 THEN RETURN 1 END
  | Strife: IF (version = 12) OR (version = 13) THEN RETURN 1 END
  ELSE
  END;
  RETURN 0
END D_ValidGameVersion;

PROCEDURE ["C"] D_IsEpisodeMap(mission: INTEGER): INTEGER;
BEGIN
  CASE mission OF Doom, Heretic, Chex: RETURN 1 ELSE RETURN 0 END
END D_IsEpisodeMap;

PROCEDURE ["C"] D_GameMissionString(mission: INTEGER): NamePtr;
BEGIN
  IF (mission < Doom) OR (mission > Strife) THEN RETURN ADR(names[None]) END;
  RETURN ADR(names[mission])
END D_GameMissionString;

BEGIN
  InitGameIdentity(4, Doom, 8, NIL, 0);
  names[Doom] := "doom"; names[Doom2] := "doom2"; names[TNT] := "tnt";
  names[Plutonia] := "plutonia"; names[Chex] := "chex"; names[Hacx] := "hacx";
  names[Heretic] := "heretic"; names[Hexen] := "hexen"; names[Strife] := "strife";
  names[None] := "none"
END Modes.
