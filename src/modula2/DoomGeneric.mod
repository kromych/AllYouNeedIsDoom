(* SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE DoomGeneric;
FROM SYSTEM IMPORT ADDRESS;
FROM Globals IMPORT SaveArguments, M_FindResponseFile, SetScreenBuffer,
                    malloc, DG_Init, D_DoomMain;

PROCEDURE ["C"] doomgeneric_Create(argc: INTEGER; argv: ADDRESS);
BEGIN
  SaveArguments(argc, argv);
  M_FindResponseFile;
  SetScreenBuffer(malloc(640 * 400 * 4));
  DG_Init;
  D_DoomMain
END doomgeneric_Create;

END DoomGeneric.
