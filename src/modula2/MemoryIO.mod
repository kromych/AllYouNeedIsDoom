(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE MemoryIO;
FROM SYSTEM IMPORT ADDRESS, ADDADR;
FROM FileIO IMPORT Z_Malloc, Z_Free, memcpy, printf;

PROCEDURE ["C"] mem_fopen_read(buf: ADDRESS; n: LONGCARD): File;
VAR s: File;
BEGIN
  s := Z_Malloc(VAL(INTEGER, SIZE(Stream)), 1, NIL);
  s^ := Stream{buf, n, 0, 0, ORD(reading)};
  RETURN s
END mem_fopen_read;

PROCEDURE ["C"] mem_fread(buf: ADDRESS; width, count: LONGCARD; s: File): LONGCARD;
VAR left, bytes: LONGCARD; ignored: ADDRESS; rc: INTEGER;
BEGIN
  IF s^.mode # ORD(reading) THEN
    rc := printf("not a read stream%c", VAL(INTEGER,10));
    RETURN MAX(LONGCARD)
  END;
  left := s^.length - VAL(LONGCARD, s^.pos);
  IF (width # 0) AND (count > left DIV width) THEN count := left DIV width END;
  bytes := count * width;
  IF bytes > 0 THEN ignored := memcpy(buf, ADDADR(s^.data, s^.pos), bytes) END;
  INC(s^.pos, VAL(CARDINAL, bytes));
  RETURN count
END mem_fread;

PROCEDURE ["C"] mem_fopen_write(): File;
VAR s: File;
BEGIN
  s := Z_Malloc(VAL(INTEGER, SIZE(Stream)), 1, NIL);
  s^ := Stream{Z_Malloc(1024, 1, NIL), 0, 1024, 0, ORD(writing)};
  RETURN s
END mem_fopen_write;

PROCEDURE ["C"] mem_fwrite(buf: ADDRESS; width, count: LONGCARD; s: File): LONGCARD;
VAR bytes: LONGCARD; new, ignored: ADDRESS;
BEGIN
  IF s^.mode # ORD(writing) THEN RETURN MAX(LONGCARD) END;
  bytes := width * count;
  WHILE bytes > s^.capacity - VAL(LONGCARD, s^.pos) DO
    new := Z_Malloc(VAL(INTEGER, s^.capacity * 2), 1, NIL);
    ignored := memcpy(new, s^.data, s^.capacity);
    Z_Free(s^.data);
    s^.data := new;
    s^.capacity := s^.capacity * 2
  END;
  IF bytes > 0 THEN ignored := memcpy(ADDADR(s^.data, s^.pos), buf, bytes) END;
  INC(s^.pos, VAL(CARDINAL, bytes));
  IF VAL(LONGCARD, s^.pos) > s^.length THEN s^.length := VAL(LONGCARD, s^.pos) END;
  RETURN count
END mem_fwrite;

PROCEDURE ["C"] mem_get_buf(s: File; VAR buf: ADDRESS; VAR n: LONGCARD);
BEGIN buf := s^.data; n := s^.length END mem_get_buf;

PROCEDURE ["C"] mem_fclose(s: File);
BEGIN
  IF s^.mode = ORD(writing) THEN Z_Free(s^.data) END;
  Z_Free(s)
END mem_fclose;

PROCEDURE ["C"] mem_ftell(s: File): LONGINT;
BEGIN RETURN VAL(LONGINT, s^.pos) END mem_ftell;

PROCEDURE ["C"] mem_fseek(s: File; delta: LONGINT; origin: INTEGER): INTEGER;
VAR pos: CARDINAL; rc: INTEGER;
BEGIN
  CASE origin OF
    0: pos := 0
  | 1: pos := s^.pos
  | 2: pos := VAL(CARDINAL, s^.length)
  ELSE RETURN -1
  END;
  INC(pos, VAL(CARDINAL, delta));
  IF VAL(LONGCARD, pos) >= s^.length THEN
    rc := printf("Error seeking to %i%c", VAL(INTEGER, pos), VAL(INTEGER,10));
    RETURN -1
  END;
  s^.pos := pos;
  RETURN 0
END mem_fseek;

END MemoryIO.
