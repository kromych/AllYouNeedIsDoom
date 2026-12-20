(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Sky;
FROM Globals IMPORT Index, SkyMid;

PROCEDURE ["C"] R_InitSkyMap;
VAR mid: Index;
BEGIN
  mid := SkyMid();
  mid^ := 100 * 65536
END R_InitSkyMap;

END Sky.
