(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Arguments;
FROM SYSTEM IMPORT ADDRESS, ADDADR, ADR;
FROM CommandLine IMPORT I_Error, ArgumentCount, Argument, strcasecmp, strrchr,
                        D_TryFindWADByName, W_AddFile, printf, DoomPathSeparator;

PROCEDURE ["C"] M_CheckParmWithArgs(name: ADDRESS; required: INTEGER): INTEGER;
VAR i: INTEGER;
BEGIN
  FOR i := 1 TO ArgumentCount() - required - 1 DO
    IF strcasecmp(name, Argument(i)) = 0 THEN RETURN i END
  END;
  RETURN 0
END M_CheckParmWithArgs;

PROCEDURE ["C"] M_CheckParm(name: ADDRESS): INTEGER;
BEGIN RETURN M_CheckParmWithArgs(name, 0) END M_CheckParm;

PROCEDURE ["C"] M_ParmExists(name: ADDRESS): INTEGER;
BEGIN RETURN ORD(M_CheckParm(name) # 0) END M_ParmExists;

(* The response-file loader is disabled by config.h. *)
PROCEDURE ["C"] M_FindResponseFile;
BEGIN END M_FindResponseFile;

PROCEDURE ["C"] M_GetExecutableName(): ADDRESS;
VAR path, sep: ADDRESS;
BEGIN
  path := Argument(0);
  sep := strrchr(path, DoomPathSeparator());
  IF sep = NIL THEN RETURN path END;
  RETURN ADDADR(sep, 1)
END M_GetExecutableName;

PROCEDURE ["C"] W_ParseCommandLine(): INTEGER;
VAR option: ARRAY [0..5] OF CHAR; i, rc: INTEGER;
    arg: POINTER TO CHAR; path: ADDRESS; loading, modified: BOOLEAN;
BEGIN
  option := "-file";
  loading := FALSE; modified := FALSE;
  FOR i := 1 TO ArgumentCount()-1 DO
    arg := Argument(i);
    IF (arg^ = "-") OR NOT loading THEN
      loading := strcasecmp(ADR(option), arg) = 0;
      IF loading THEN
        IF i+1 = ArgumentCount() THEN I_Error("-file requires a filename") END;
        arg := Argument(i+1);
        IF arg^ = "-" THEN I_Error("-file requires a filename") END
      END
    ELSE
      IF arg^ = 0C THEN I_Error("-file requires a filename") END;
      path := D_TryFindWADByName(arg);
      rc := printf(" adding %s%c", path, VAL(INTEGER,10));
      IF W_AddFile(path) = NIL THEN I_Error("Cannot load -file '%s'",path) END;
      modified := TRUE
    END
  END;
  RETURN ORD(modified)
END W_ParseCommandLine;

END Arguments.
