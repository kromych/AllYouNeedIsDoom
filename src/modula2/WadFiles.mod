(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE WadFiles;
FROM SYSTEM IMPORT ADR, ADDRESS, CAST;
FROM FileIO IMPORT fopen, fclose, fread, fseek, M_FileLength, DoomErrorText, Z_Malloc, Z_Free;
TYPE
  Stream = RECORD wad: Header; handle: ADDRESS END;
  StreamPtr = POINTER TO Stream;
VAR stdio: Methods;

PROCEDURE Open(path: ADDRESS): File;
VAR f: ADDRESS; s: StreamPtr; n: LONGINT;
BEGIN
  f := fopen(path, "rb");
  IF f = NIL THEN RETURN NIL END;
  (* Leave room for alignment and the zone header in signed byte counts. *)
  n := M_FileLength(f);
  IF (n < 0) OR (n > 7FFFFF80H) THEN DoomErrorText("Invalid or unsupported file size for %s", path) END;
  s := Z_Malloc(VAL(INTEGER, SIZE(Stream)), 1, NIL);
  s^.wad.methods := ADR(stdio);
  s^.wad.mapped := NIL;
  s^.wad.length := VAL(CARDINAL, n);
  s^.handle := f;
  RETURN ADR(s^.wad)
END Open;

PROCEDURE Close(wad: File);
VAR s: StreamPtr; ignored: INTEGER;
BEGIN
  s := CAST(StreamPtr, wad);
  ignored := fclose(s^.handle);
  Z_Free(s)
END Close;

PROCEDURE Read(wad: File; start: CARDINAL; buf: ADDRESS; n: LONGCARD): LONGCARD;
VAR s: StreamPtr;
BEGIN
  s := CAST(StreamPtr, wad);
  IF fseek(s^.handle, VAL(LONGINT, start), 0) # 0 THEN RETURN 0 END;
  RETURN fread(buf, 1, n, s^.handle)
END Read;

PROCEDURE ["C"] W_OpenFile(path: ADDRESS): File;
BEGIN RETURN stdio.open(path) END W_OpenFile;

PROCEDURE ["C"] W_CloseFile(wad: File);
BEGIN wad^.methods^.close(wad) END W_CloseFile;

PROCEDURE ["C"] W_Read(wad: File; start: CARDINAL; buf: ADDRESS; n: LONGCARD): LONGCARD;
BEGIN RETURN wad^.methods^.read(wad, start, buf, n) END W_Read;

BEGIN
  (* There is no mmap backend in the pinned configuration. *)
  stdio := Methods{Open, Close, Read}
END WadFiles.
