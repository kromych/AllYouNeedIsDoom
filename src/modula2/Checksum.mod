(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Checksum;
FROM SYSTEM IMPORT ADDRESS, ADR, size_t;
FROM Directory IMPORT Entry, Context, LumpAt, LumpCount, realloc, free,
  SHA1_Init, SHA1_UpdateString, SHA1_UpdateInt32, SHA1_Final;
TYPE
  Catalog = RECORD
    files: POINTER TO ARRAY [0..268435455] OF ADDRESS;
    count: CARDINAL
  END;

(* Assign file numbers in order of first appearance. *)
PROCEDURE FileNumber(VAR d: Catalog; handle: ADDRESS): CARDINAL;
VAR i: CARDINAL;
BEGIN
  i := 0;
  WHILE i < d.count DO
    IF d.files^[i] = handle THEN RETURN i END;
    INC(i)
  END;
  INC(d.count);
  d.files := realloc(d.files, VAL(size_t, d.count) * VAL(size_t, SIZE(ADDRESS)));
  d.files^[i] := handle;
  RETURN i
END FileNumber;

PROCEDURE ["C"] W_Checksum(digest: ADDRESS);
VAR c: Context; d: Catalog; name: ARRAY [0..8] OF CHAR;
    e: Entry; i, count: CARDINAL; j: INTEGER;
BEGIN
  SHA1_Init(c);
  d.files := NIL; d.count := 0;
  name[8] := CHR(0);
  count := LumpCount();
  i := 0;
  WHILE i < count DO
    e := LumpAt(i);
    FOR j := 0 TO 7 DO name[j] := e^.name[j] END;
    SHA1_UpdateString(c, ADR(name));
    SHA1_UpdateInt32(c, FileNumber(d, e^.file));
    SHA1_UpdateInt32(c, e^.position);
    SHA1_UpdateInt32(c, e^.length);
    INC(i)
  END;
  SHA1_Final(digest, c);
  free(d.files)
END W_Checksum;
END Checksum.
