(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE GameFiles;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, BITSET32, CAST;
FROM CatalogIO IMPORT M_CheckParmWithArgs, Argument, M_FileExists, M_StringDuplicate,
  DoomPathSeparator, DoomJoin, DoomSearchPath, strcasecmp, strrchr, malloc, free, I_Error, puts, printf;
CONST Unknown = 9; AnyMode = 4; Last = 13;
TYPE Text = ARRAY [0..39] OF CHAR;
VAR catalog: ARRAY [0..Last] OF Game;
    names, titles: ARRAY [0..Last] OF Text;
    unknownFile, unknownGame: Text;
    gameDir: ADDRESS;

PROCEDURE Copy(VAR dst: Text; src: ARRAY OF CHAR);
VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (i <= VAL(INTEGER,HIGH(src))) AND (src[i] # 0C) DO
    dst[i] := src[i]; INC(i)
  END;
  dst[i] := 0C
END Copy;

PROCEDURE Register(i: INTEGER; name: ARRAY OF CHAR; mission,mode: INTEGER; title: ARRAY OF CHAR);
BEGIN
  Copy(names[i],name); Copy(titles[i],title);
  catalog[i] := Game{ADR(names[i]),mission,mode,ADR(titles[i])}
END Register;

PROCEDURE ["C"] D_SetGameDirectory(path: ADDRESS);
BEGIN gameDir := path END D_SetGameDirectory;

PROCEDURE Beside(name: ADDRESS): ADDRESS;
VAR parts: ARRAY [0..1] OF ADDRESS; path: ADDRESS;
BEGIN
  IF gameDir = NIL THEN RETURN NIL END;
  parts[0] := gameDir; parts[1] := name;
  path := DoomJoin(ADR(parts),2);
  IF M_FileExists(path) # 0 THEN RETURN path END;
  free(path);
  RETURN NIL
END Beside;

PROCEDURE ["C"] D_FindWADByName(name: ADDRESS): ADDRESS;
VAR first: POINTER TO CHAR; path: ADDRESS;
BEGIN
  first := name;
  IF first^ = 0C THEN RETURN NIL END;
  IF M_FileExists(name) # 0 THEN RETURN name END;
  IF (strrchr(name,47) # NIL) OR (strrchr(name,92) # NIL) OR (strrchr(name,58) # NIL) THEN RETURN NIL END;
  path := Beside(name);
  IF path # NIL THEN RETURN path END;
  RETURN DoomSearchPath(name,"DOOMWADDIR","DOOMWADPATH")
END D_FindWADByName;

PROCEDURE ["C"] D_TryFindWADByName(name: ADDRESS): ADDRESS;
VAR path: ADDRESS;
BEGIN
  path := D_FindWADByName(name);
  IF path = NIL THEN RETURN name END;
  RETURN path
END D_TryFindWADByName;

PROCEDURE Allowed(i,mask: INTEGER): BOOLEAN;
BEGIN RETURN catalog[i].mission IN CAST(BITSET32,mask) END Allowed;

PROCEDURE Identify(path: ADDRESS; mask: INTEGER): INTEGER;
VAR sep: ADDRESS; i: INTEGER;
BEGIN
  sep := strrchr(path,DoomPathSeparator());
  IF sep # NIL THEN path := ADDADR(sep,1) END;
  FOR i := 0 TO Last DO
    IF Allowed(i,mask) AND (strcasecmp(path,catalog[i].name) = 0) THEN
      RETURN catalog[i].mission
    END
  END;
  RETURN Unknown
END Identify;

PROCEDURE ["C"] D_FindIWAD(mask: INTEGER; VAR mission: INTEGER): ADDRESS;
VAR i, pos, rc: INTEGER; path: ADDRESS;
BEGIN
  pos := M_CheckParmWithArgs("-iwad",1);
  IF (pos = 0) AND (M_CheckParmWithArgs("-iwad",0) # 0) THEN I_Error("-iwad requires a filename") END;
  IF pos > 0 THEN
    path := D_FindWADByName(Argument(pos+1));
    IF path = NIL THEN I_Error("IWAD file '%s' not found!",Argument(pos+1)) END;
    mission := Identify(path,mask);
    RETURN path
  END;
  rc := puts("-iwad not specified, trying a few iwad names");
  FOR i := 0 TO Last DO
    IF Allowed(i,mask) THEN
      rc := printf("Trying IWAD file:%s%c",catalog[i].name,VAL(INTEGER,10));
      IF M_FileExists(catalog[i].name) # 0 THEN
        mission := catalog[i].mission;
        RETURN M_StringDuplicate(catalog[i].name)
      END
    END
  END;
  IF gameDir # NIL THEN
    FOR i := 0 TO Last DO
      IF Allowed(i,mask) THEN
        path := Beside(catalog[i].name);
        IF path # NIL THEN mission := catalog[i].mission; RETURN path END
      END
    END
  END;
  RETURN NIL
END D_FindIWAD;

PROCEDURE ["C"] D_FindAllIWADs(mask: INTEGER): GameList;
VAR list: GameList; i, n: INTEGER;
BEGIN
  list := malloc((Last+2)*SIZE(ADDRESS)); n := 0;
  FOR i := 0 TO Last DO
    IF Allowed(i,mask) AND (M_FileExists(catalog[i].name) # 0) THEN
      list^[n] := ADR(catalog[i]); INC(n)
    END
  END;
  list^[n] := NIL;
  RETURN list
END D_FindAllIWADs;

PROCEDURE Suggest(mission, mode: INTEGER; title: BOOLEAN): ADDRESS;
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO Last DO
    IF (catalog[i].mission = mission) AND ((mode < 0) OR (catalog[i].mode = mode)) THEN
      IF title THEN RETURN catalog[i].title END;
      RETURN catalog[i].name
    END
  END;
  IF title THEN RETURN ADR(unknownGame) END;
  RETURN ADR(unknownFile)
END Suggest;

PROCEDURE ["C"] D_SaveGameIWADName(mission: INTEGER): ADDRESS;
BEGIN RETURN Suggest(mission,-1,FALSE) END D_SaveGameIWADName;

PROCEDURE ["C"] D_SuggestIWADName(mission,mode: INTEGER): ADDRESS;
BEGIN RETURN Suggest(mission,mode,FALSE) END D_SuggestIWADName;

PROCEDURE ["C"] D_SuggestGameName(mission,mode: INTEGER): ADDRESS;
BEGIN
  IF mode = AnyMode THEN mode := -1 END;
  RETURN Suggest(mission,mode,TRUE)
END D_SuggestGameName;

BEGIN
  unknownFile := "unknown.wad"; unknownGame := "Unknown game?";
  Register(0,"doom2.wad",1,2,"Doom II");
  Register(1,"plutonia.wad",3,2,"Final Doom: Plutonia Experiment");
  Register(2,"tnt.wad",2,2,"Final Doom: TNT: Evilution");
  Register(3,"doom.wad",0,3,"Doom");
  Register(4,"doom1.wad",0,0,"Doom Shareware");
  Register(5,"chex.wad",4,0,"Chex Quest");
  Register(6,"hacx.wad",5,2,"Hacx");
  Register(7,"freedm.wad",1,2,"FreeDM");
  Register(8,"freedoom2.wad",1,2,"Freedoom: Phase 2");
  Register(9,"freedoom1.wad",0,3,"Freedoom: Phase 1");
  Register(10,"heretic.wad",6,3,"Heretic");
  Register(11,"heretic1.wad",6,0,"Heretic Shareware");
  Register(12,"hexen.wad",7,2,"Hexen");
  Register(13,"strife1.wad",8,2,"Strife")
END GameFiles.
