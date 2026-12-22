(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Zone;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, SUBADR, CAST;
FROM ZoneIO IMPORT I_ZoneBase, I_Error, printf, fprintf;
CONST
  Magic = 1D4A11H; Static = 1; Free = 4; Purge = 7; MinFragment = 64;
TYPE
  Block = POINTER TO Header;
  Header = RECORD
    bytes: INTEGER; user: Owner; tag, id: INTEGER; next, prev: Block
  END;
  Arena = RECORD bytes: INTEGER; head: Header; rover: Block END;
  ZonePtr = POINTER TO Arena;
VAR zone: ZonePtr;

PROCEDURE Payload(b: Block): ADDRESS;
BEGIN RETURN ADDADR(b, SIZE(Header)) END Payload;

PROCEDURE ["C"] Z_ClearZone(ptr: ADDRESS);
VAR z: ZonePtr; first: Block;
BEGIN
  z := ptr;
  first := ADDADR(z, SIZE(Arena));
  z^.head.next := first;
  z^.head.prev := first;
  z^.head.user := CAST(Owner, z);
  z^.head.tag := Static;
  z^.rover := first;
  first^.prev := ADR(z^.head);
  first^.next := ADR(z^.head);
  first^.tag := Free;
  first^.bytes := z^.bytes - VAL(INTEGER, SIZE(Arena))
END Z_ClearZone;

PROCEDURE ["C"] Z_Init;
VAR n: INTEGER;
BEGIN
  zone := I_ZoneBase(n);
  zone^.bytes := n;
  Z_ClearZone(zone)
END Z_Init;

PROCEDURE Merge(left, right: Block);
BEGIN
  INC(left^.bytes, right^.bytes);
  left^.next := right^.next;
  left^.next^.prev := left;
  IF zone^.rover = right THEN zone^.rover := left END
END Merge;

PROCEDURE ["C"] Z_Free(ptr: ADDRESS);
VAR b: Block;
BEGIN
  b := SUBADR(ptr, SIZE(Header));
  IF b^.id # Magic THEN I_Error("Z_Free: freed a pointer without ZONEID") END;
  IF (b^.tag # Free) AND (b^.user # NIL) THEN b^.user^ := NIL END;
  b^.tag := Free; b^.user := NIL; b^.id := 0;
  IF b^.prev^.tag = Free THEN Merge(b^.prev, b); b := b^.prev END;
  IF b^.next^.tag = Free THEN Merge(b, b^.next) END
END Z_Free;

PROCEDURE Find(bytes: INTEGER): Block;
VAR base, first, cursor, before: Block;
BEGIN
  base := zone^.rover;
  IF base^.prev^.tag = Free THEN base := base^.prev END;
  first := base^.prev;
  cursor := base;
  REPEAT
    IF cursor = first THEN I_Error("Z_Malloc: failed on allocation of %i bytes", bytes) END;
    IF cursor^.tag = Free THEN
      cursor := cursor^.next
    ELSIF cursor^.tag < Purge THEN
      cursor := cursor^.next;
      base := cursor
    ELSE
      (* Either neighbor can be absorbed during the purge. *)
      before := base^.prev;
      Z_Free(Payload(cursor));
      base := before^.next;
      cursor := base^.next
    END
  UNTIL (base^.tag = Free) AND (base^.bytes >= bytes);
  RETURN base
END Find;

PROCEDURE ["C"] Z_Malloc(bytes, tag: INTEGER; user: Owner): ADDRESS;
VAR align, extra: INTEGER; b, tail: Block; ptr: ADDRESS;
BEGIN
  align := VAL(INTEGER, SIZE(ADDRESS));
  bytes := ((bytes + align - 1) DIV align) * align + VAL(INTEGER, SIZE(Header));
  b := Find(bytes);
  extra := b^.bytes - bytes;
  IF extra > MinFragment THEN
    tail := ADDADR(b, VAL(CARDINAL, bytes));
    tail^.bytes := extra;
    tail^.tag := Free; tail^.user := NIL;
    tail^.prev := b; tail^.next := b^.next;
    tail^.next^.prev := tail;
    b^.next := tail; b^.bytes := bytes
  END;
  IF (user = NIL) AND (tag >= Purge) THEN
    I_Error("Z_Malloc: an owner is required for purgable blocks")
  END;
  b^.user := user; b^.tag := tag;
  ptr := Payload(b);
  IF user # NIL THEN user^ := ptr END;
  zone^.rover := b^.next;
  b^.id := Magic;
  RETURN ptr
END Z_Malloc;

PROCEDURE ["C"] Z_FreeTags(low, high: INTEGER);
VAR b, next: Block;
BEGIN
  b := zone^.head.next;
  WHILE b # ADR(zone^.head) DO
    next := b^.next;
    IF (b^.tag # Free) AND (b^.tag >= low) AND (b^.tag <= high) THEN Z_Free(Payload(b)) END;
    b := next
  END
END Z_FreeTags;

PROCEDURE ["C"] Z_ChangeTag2(ptr: ADDRESS; tag: INTEGER; file: ADDRESS; line: INTEGER);
VAR b: Block;
BEGIN
  b := SUBADR(ptr, SIZE(Header));
  IF b^.id # Magic THEN I_Error("%s:%i: Z_ChangeTag: block without a ZONEID!", file, line) END;
  IF (tag >= Purge) AND (b^.user = NIL) THEN
    I_Error("%s:%i: Z_ChangeTag: an owner is required for purgable blocks", file, line)
  END;
  b^.tag := tag
END Z_ChangeTag2;

PROCEDURE ["C"] Z_ChangeUser(ptr: ADDRESS; user: Owner);
VAR b: Block;
BEGIN
  b := SUBADR(ptr, SIZE(Header));
  IF b^.id # Magic THEN I_Error("Z_ChangeUser: Tried to change user for invalid block!") END;
  b^.user := user; user^ := ptr
END Z_ChangeUser;

PROCEDURE ["C"] Z_FreeMemory(): INTEGER;
VAR b: Block; total: INTEGER;
BEGIN
  total := 0;
  b := zone^.head.next;
  WHILE b # ADR(zone^.head) DO
    IF (b^.tag = Free) OR (b^.tag >= Purge) THEN INC(total, b^.bytes) END;
    b := b^.next
  END;
  RETURN total
END Z_FreeMemory;

PROCEDURE ["C"] Z_ZoneSize(): CARDINAL;
BEGIN RETURN VAL(CARDINAL, zone^.bytes) END Z_ZoneSize;

PROCEDURE Report(file: ADDRESS; strict: BOOLEAN; msg: ARRAY OF CHAR);
VAR rc: INTEGER;
BEGIN
  IF strict THEN I_Error("Z_CheckHeap: %s%c", ADR(msg[0]), VAL(INTEGER,10))
  ELSIF file = NIL THEN rc := printf("ERROR: %s%c", ADR(msg[0]), VAL(INTEGER,10))
  ELSE rc := fprintf(file, "ERROR: %s%c", ADR(msg[0]), VAL(INTEGER,10))
  END
END Report;

PROCEDURE Inspect(file: ADDRESS; low, high: INTEGER; strict: BOOLEAN);
CONST title = "zone size: %i  location: %p%c";
      row = "block:%p    size:%7i    user:%p    tag:%3i%c";
VAR rc: INTEGER; b: Block;
BEGIN
  IF file # NIL THEN rc := fprintf(file, title, zone^.bytes, zone, VAL(INTEGER,10))
  ELSIF NOT strict THEN
    rc := printf(title, zone^.bytes, zone, VAL(INTEGER,10));
    rc := printf("tag range: %i to %i%c", low, high, VAL(INTEGER,10))
  END;
  b := zone^.head.next;
  WHILE b # ADR(zone^.head) DO
    IF file # NIL THEN rc := fprintf(file, row, b, b^.bytes, b^.user, b^.tag, VAL(INTEGER,10))
    ELSIF NOT strict AND (b^.tag >= low) AND (b^.tag <= high) THEN
      rc := printf(row, b, b^.bytes, b^.user, b^.tag, VAL(INTEGER,10))
    END;
    IF b^.next = ADR(zone^.head) THEN RETURN END;
    IF ADDADR(b, VAL(CARDINAL, b^.bytes)) # b^.next THEN
      Report(file, strict, "block size does not touch the next block")
    END;
    IF b^.next^.prev # b THEN Report(file, strict, "next block doesn't have proper back link") END;
    IF (b^.tag = Free) AND (b^.next^.tag = Free) THEN Report(file, strict, "two consecutive free blocks") END;
    b := b^.next
  END
END Inspect;

PROCEDURE ["C"] Z_DumpHeap(low, high: INTEGER);
BEGIN Inspect(NIL, low, high, FALSE) END Z_DumpHeap;

PROCEDURE ["C"] Z_FileDumpHeap(file: ADDRESS);
BEGIN Inspect(file, 0, 0, FALSE) END Z_FileDumpHeap;

PROCEDURE ["C"] Z_CheckHeap;
BEGIN Inspect(NIL, 0, 0, TRUE) END Z_CheckHeap;

END Zone.
