(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Archive;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, CAST, BITSET32;
FROM Directory IMPORT Entry, Lump, File, LumpBase, LumpAt, LumpCount, SetDirectory,
  DoomIncludeFile, W_OpenFile, W_Read, M_ExtractFileBase, Z_Malloc, Z_Free, Z_ChangeTag2,
  Z_ChangeUser, I_BeginRead, I_EndRead, I_Error, printf, calloc, free, strlen, strcasecmp, strncasecmp,
  strncmp, strncpy, toupper;

CONST Static = 1; Cache = 8;
TYPE
  Header = RECORD magic: ARRAY [0..3] OF CHAR; count, start: CARDINAL END;
  DiskEntry = RECORD pos, length: CARDINAL; name: ARRAY [0..7] OF CHAR END;
  Records = POINTER TO ARRAY [0..67108863] OF DiskEntry;
  Entries = POINTER TO ARRAY [0..33554431] OF Lump;
  Buckets = POINTER TO ARRAY [0..67108863] OF Entry;
  Key = POINTER TO ARRAY [0..7] OF CHAR;
VAR buckets: Buckets;

PROCEDURE ["C"] W_LumpNameHash(name: ADDRESS): CARDINAL;
VAR h, c: CARDINAL; key: Key; i: INTEGER;
BEGIN
  h := 5381;
  key := name;
  FOR i := 0 TO 7 DO
    IF key^[i] = CHR(0) THEN RETURN h END;
    c := VAL(CARDINAL, toupper(ORD(key^[i])));
    h := CAST(CARDINAL, CAST(BITSET32, h*32) / CAST(BITSET32, h) / CAST(BITSET32, c))
  END;
  RETURN h
END W_LumpNameHash;

PROCEDURE Number(e: Entry): CARDINAL;
BEGIN
  RETURN VAL(CARDINAL, (CAST(LONGCARD, e) - CAST(LONGCARD, LumpBase())) DIV VAL(LONGCARD, SIZE(Lump)))
END Number;

(* Fix both kinds of pointers into the old array before freeing it. *)
PROCEDURE Extend(count: CARDINAL);
VAR entries: Entries; i: CARDINAL; e, old: Entry;
BEGIN
  entries := calloc(VAL(LONGCARD, count), SIZE(Lump));
  IF entries = NIL THEN I_Error("Couldn't realloc lumpinfo") END;
  i := 0;
  WHILE i < LumpCount() DO
    e := ADR(entries^[i]);
    old := LumpAt(i); e^ := old^;
    IF e^.cache # NIL THEN Z_ChangeUser(e^.cache, ADR(e^.cache)) END;
    IF e^.next # NIL THEN e^.next := ADR(entries^[Number(e^.next)]) END;
    INC(i)
  END;
  free(LumpBase());
  SetDirectory(ADR(entries^[0]), count)
END Extend;

PROCEDURE DiscardIndex;
BEGIN
  IF buckets # NIL THEN Z_Free(buckets); buckets := NIL END
END DiscardIndex;

PROCEDURE ["C"] W_AddFile(path: ADDRESS): File;
VAR f: File; h: Header; records: Records; i, first, count: CARDINAL;
    n, bytes, got: LONGCARD; rc: INTEGER; e: Entry; ignored: ADDRESS;
BEGIN
  f := W_OpenFile(path);
  IF f = NIL THEN rc := printf(" couldn't open %s%c", path, VAL(INTEGER,10)); RETURN NIL END;
  n := strlen(path);
  IF (n >= 3) AND (strcasecmp(ADDADR(path, n-3), "wad") = 0) THEN
    got := W_Read(f, 0, ADR(h), SIZE(Header));
    IF got # VAL(LONGCARD, SIZE(Header)) THEN I_Error("Short WAD header in %s", path) END;
    IF (strncmp(ADR(h.magic), "IWAD", 4) # 0) AND (strncmp(ADR(h.magic), "PWAD", 4) # 0) THEN
      I_Error("Wad file %s doesn't have IWAD or PWAD id%c", path, VAL(INTEGER,10))
    END;
    IF (h.start < SIZE(Header)) OR (h.start > f^.length) OR (h.count = 0) OR
       (h.count > (f^.length - h.start) DIV SIZE(DiskEntry)) THEN
      I_Error("Invalid WAD directory in %s", path)
    END;
    count := h.count;
    bytes := VAL(LONGCARD, count) * VAL(LONGCARD, SIZE(DiskEntry));
    records := Z_Malloc(VAL(INTEGER, bytes), Static, NIL);
    got := W_Read(f, h.start, records, bytes);
    IF got # bytes THEN I_Error("Short WAD directory in %s", path) END;
    DoomIncludeFile(path)
  ELSE
    count := 1;
    records := Z_Malloc(VAL(INTEGER, SIZE(DiskEntry)), Static, NIL);
    records^[0].pos := 0; records^[0].length := f^.length;
    M_ExtractFileBase(path, ADR(records^[0].name))
  END;
  first := LumpCount();
  IF count > 33554432 - first THEN I_Error("Too many lumps in %s", path) END;
  Extend(first + count);
  i := 0;
  WHILE i < count DO
    (* Empty markers have no data and can carry arbitrary offsets. *)
    IF (records^[i].length = 0) AND (records^[i].pos > f^.length) THEN records^[i].pos := 0 END;
    IF (records^[i].pos > f^.length) OR (records^[i].length > f^.length - records^[i].pos) THEN
      I_Error("Invalid lump bounds in %s", path)
    END;
    e := LumpAt(first+i);
    e^.file := f; e^.position := records^[i].pos; e^.length := records^[i].length;
    ignored := strncpy(ADR(e^.name), ADR(records^[i].name), 8);
    INC(i)
  END;
  Z_Free(records);
  DiscardIndex();
  RETURN f
END W_AddFile;

PROCEDURE ["C"] W_NumLumps(): INTEGER;
BEGIN RETURN VAL(INTEGER, LumpCount()) END W_NumLumps;

PROCEDURE ["C"] W_CheckNumForName(name: ADDRESS): INTEGER;
VAR e: Entry; i: CARDINAL;
BEGIN
  IF buckets # NIL THEN
    e := buckets^[W_LumpNameHash(name) MOD LumpCount()];
    WHILE e # NIL DO
      IF strncasecmp(ADR(e^.name), name, 8) = 0 THEN RETURN VAL(INTEGER, Number(e)) END;
      e := e^.next
    END
  ELSE
    i := LumpCount();
    WHILE i > 0 DO
      DEC(i);
      e := LumpAt(i);
      IF strncasecmp(ADR(e^.name), name, 8) = 0 THEN RETURN VAL(INTEGER, i) END
    END
  END;
  RETURN -1
END W_CheckNumForName;

PROCEDURE ["C"] W_GetNumForName(name: ADDRESS): INTEGER;
VAR i: INTEGER;
BEGIN
  i := W_CheckNumForName(name);
  IF i < 0 THEN I_Error("W_GetNumForName: %s not found!", name) END;
  RETURN i
END W_GetNumForName;

PROCEDURE Matches(id, part: CARDINAL; name: ARRAY OF CHAR): BOOLEAN;
VAR e, marker: Entry;
BEGIN
  IF id + part >= LumpCount() THEN RETURN FALSE END;
  e := LumpAt(id + part); marker := LumpAt(id);
  RETURN (e^.file = marker^.file) AND (strncasecmp(ADR(e^.name), ADR(name[0]), 8) = 0)
END Matches;

PROCEDURE Section(id, part: CARDINAL; name: ARRAY OF CHAR; stride: CARDINAL);
VAR e, marker: Entry; n: CARDINAL;
BEGIN
  marker := LumpAt(id);
  IF NOT Matches(id, part, name) THEN
    I_Error("Map %.8s is missing %s or has it out of order", ADR(marker^.name), ADR(name[0]))
  END;
  e := LumpAt(id + part); n := e^.length;
  (* Only NODES and REJECT may be empty. LINEDEFS through SECTORS use 16-bit indices. *)
  IF (n MOD stride # 0) OR ((n = 0) AND (part # 7) AND (part # 9)) THEN
    I_Error("Map %.8s has invalid %s data", ADR(marker^.name), ADR(name[0]))
  END;
  IF (part >= 2) AND (part <= 8) AND (n > 32768 * stride) THEN
    I_Error("Map %.8s has too many %s for classic Doom", ADR(marker^.name), ADR(name[0]))
  END
END Section;

PROCEDURE ["C"] W_GetMap(name: ADDRESS): INTEGER;
VAR found: INTEGER; id: CARDINAL;
BEGIN
  found := W_CheckNumForName(name);
  IF found < 0 THEN I_Error("Map %s not found", name) END;
  id := VAL(CARDINAL, found);
  IF Matches(id, 1, "TEXTMAP") THEN I_Error("Map %s uses unsupported UDMF format (TEXTMAP)", name) END;
  IF Matches(id, 11, "BEHAVIOR") THEN I_Error("Map %s uses unsupported Hexen format (BEHAVIOR)", name) END;
  Section(id, 1, "THINGS", 10);
  Section(id, 2, "LINEDEFS", 14);
  Section(id, 3, "SIDEDEFS", 30);
  Section(id, 4, "VERTEXES", 4);
  Section(id, 5, "SEGS", 12);
  Section(id, 6, "SSECTORS", 4);
  Section(id, 7, "NODES", 28);
  Section(id, 8, "SECTORS", 26);
  Section(id, 9, "REJECT", 1);
  Section(id, 10, "BLOCKMAP", 2);
  RETURN found
END W_GetMap;

PROCEDURE ["C"] W_LumpLength(i: CARDINAL): INTEGER;
VAR e: Entry;
BEGIN
  IF i >= LumpCount() THEN I_Error("W_LumpLength: %i >= numlumps", i) END;
  e := LumpAt(i); RETURN VAL(INTEGER, e^.length)
END W_LumpLength;

PROCEDURE ["C"] W_ReadLump(i: CARDINAL; dst: ADDRESS);
VAR e: Entry; got: CARDINAL; f: File;
BEGIN
  IF i >= LumpCount() THEN I_Error("W_ReadLump: %i >= numlumps", i) END;
  e := LumpAt(i); f := e^.file;
  I_BeginRead();
  got := VAL(CARDINAL, W_Read(f, e^.position, dst, VAL(LONGCARD, e^.length)));
  IF got < e^.length THEN I_Error("W_ReadLump: only read %i of %i on lump %i", got, e^.length, i) END;
  I_EndRead()
END W_ReadLump;

PROCEDURE ["C"] W_CacheLumpNum(i, tag: INTEGER): ADDRESS;
VAR e: Entry; f: File;
BEGIN
  IF VAL(CARDINAL, i) >= LumpCount() THEN I_Error("W_CacheLumpNum: %i >= numlumps", i) END;
  e := LumpAt(VAL(CARDINAL, i)); f := e^.file;
  IF f^.mapped # NIL THEN RETURN ADDADR(f^.mapped, e^.position) END;
  IF e^.cache # NIL THEN Z_ChangeTag2(e^.cache, tag, "w_wad.c", 410)
  ELSE
    e^.cache := Z_Malloc(VAL(INTEGER, e^.length), tag, ADR(e^.cache));
    W_ReadLump(VAL(CARDINAL, i), e^.cache)
  END;
  RETURN e^.cache
END W_CacheLumpNum;

PROCEDURE ["C"] W_CacheLumpName(name: ADDRESS; tag: INTEGER): ADDRESS;
BEGIN RETURN W_CacheLumpNum(W_GetNumForName(name), tag) END W_CacheLumpName;

PROCEDURE ["C"] W_ReleaseLumpNum(i: INTEGER);
VAR e: Entry; f: File;
BEGIN
  IF VAL(CARDINAL, i) >= LumpCount() THEN I_Error("W_ReleaseLumpNum: %i >= numlumps", i) END;
  e := LumpAt(VAL(CARDINAL, i)); f := e^.file;
  IF f^.mapped = NIL THEN Z_ChangeTag2(e^.cache, Cache, "w_wad.c", 461) END
END W_ReleaseLumpNum;

PROCEDURE ["C"] W_ReleaseLumpName(name: ADDRESS);
BEGIN W_ReleaseLumpNum(W_GetNumForName(name)) END W_ReleaseLumpName;

PROCEDURE ["C"] W_GenerateHashTable;
VAR count, i, slot: CARDINAL; e: Entry;
BEGIN
  DiscardIndex();
  count := LumpCount();
  IF count = 0 THEN RETURN END;
  buckets := Z_Malloc(VAL(INTEGER, count)*VAL(INTEGER, SIZE(ADDRESS)), Static, NIL);
  FOR i := 0 TO count-1 DO buckets^[i] := NIL END;
  FOR i := 0 TO count-1 DO
    e := LumpAt(i);
    slot := W_LumpNameHash(ADR(e^.name)) MOD count;
    e^.next := buckets^[slot];
    buckets^[slot] := e
  END
END W_GenerateHashTable;

PROCEDURE Check(mission, other: INTEGER; marker, game: ARRAY OF CHAR);
BEGIN
  IF (mission # other) AND (W_CheckNumForName(ADR(marker[0])) >= 0) THEN
    I_Error("This IWAD requires a %s engine.", ADR(game[0]))
  END
END Check;

PROCEDURE ["C"] W_CheckCorrectIWAD(mission: INTEGER);
BEGIN
  Check(mission, 0, "POSSA1", "Doom");
  Check(mission, 6, "IMPXA1", "Heretic");
  Check(mission, 7, "ETTNA1", "Hexen");
  Check(mission, 8, "AGRDA1", "Strife")
END W_CheckCorrectIWAD;
END Archive.
