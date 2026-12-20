(* Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
   2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Misc;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR;
FROM MiscIO IMPORT DoomMkdir, DoomDirectoryError, DoomTempDirectory, DoomPathSeparator,
  DoomTruncated, DoomScanInt, fopen, fclose, ftell, fseek, fread, fwrite, Z_Malloc,
  I_Error, malloc, strlen, strdup, strncmp, strncasecmp, strncpy, toupper, memcpy, memset;
TYPE
  String = POINTER TO ARRAY [0..1073741823] OF CHAR;
  Strings = POINTER TO ARRAY [0..65535] OF ADDRESS;
CONST Nul = 0C;

PROCEDURE ["C"] M_MakeDirectory(path: ADDRESS);
BEGIN DoomMkdir(path, 755B) END M_MakeDirectory;

PROCEDURE ["C"] M_FileExists(path: ADDRESS): INTEGER;
VAR f: ADDRESS; rc: INTEGER;
BEGIN
  f := fopen(path,"r");
  IF f = NIL THEN RETURN DoomDirectoryError() END;
  rc := fclose(f);
  RETURN 1
END M_FileExists;

PROCEDURE ["C"] M_FileLength(f: ADDRESS): LONGINT;
VAR saved, size: LONGINT; rc: INTEGER;
BEGIN
  saved := ftell(f);
  rc := fseek(f,0,2);
  size := ftell(f);
  rc := fseek(f,saved,0);
  RETURN size
END M_FileLength;

PROCEDURE ["C"] M_WriteFile(path, data: ADDRESS; n: INTEGER): INTEGER;
VAR f: ADDRESS; count: LONGCARD; rc: INTEGER;
BEGIN
  f := fopen(path,"wb");
  IF f = NIL THEN RETURN 0 END;
  count := fwrite(data,1,VAL(LONGCARD,n),f);
  rc := fclose(f);
  RETURN ORD(count = VAL(LONGCARD,n))
END M_WriteFile;

PROCEDURE ["C"] M_ReadFile(path: ADDRESS; VAR data: ADDRESS): INTEGER;
VAR f: ADDRESS; n, rc: INTEGER; count: LONGCARD;
BEGIN
  f := fopen(path,"rb");
  IF f = NIL THEN I_Error("Couldn't read file %s", path) END;
  n := VAL(INTEGER, M_FileLength(f));
  data := Z_Malloc(n,1,NIL);
  count := fread(data,1,VAL(LONGCARD,n),f);
  rc := fclose(f);
  IF count # VAL(LONGCARD,n) THEN I_Error("Couldn't read file %s", path) END;
  RETURN n
END M_ReadFile;

PROCEDURE ["C"] M_TempFile(name: ADDRESS): ADDRESS;
VAR parts: ARRAY [0..2] OF ADDRESS; sep: ARRAY [0..1] OF CHAR;
BEGIN
  sep[0] := CHR(DoomPathSeparator()); sep[1] := Nul;
  parts[0] := DoomTempDirectory(); parts[1] := ADR(sep); parts[2] := name;
  RETURN DoomJoin(ADR(parts),3)
END M_TempFile;

PROCEDURE ["C"] M_StrToInt(s: ADDRESS; VAR result: INTEGER): INTEGER;
BEGIN
  IF DoomScanInt(s," 0x%x",result) = 1 THEN RETURN 1 END;
  IF DoomScanInt(s," 0X%x",result) = 1 THEN RETURN 1 END;
  IF DoomScanInt(s," 0%o",result) = 1 THEN RETURN 1 END;
  RETURN ORD(DoomScanInt(s," %d",result) = 1)
END M_StrToInt;

PROCEDURE ["C"] M_ExtractFileBase(path, dest: ADDRESS);
VAR src, dst: String; start, i: INTEGER; sep: CHAR; ignored: ADDRESS;
BEGIN
  src := path; dst := dest;
  sep := CHR(DoomPathSeparator());
  start := VAL(INTEGER,strlen(path));
  IF start > 0 THEN DEC(start) END;
  WHILE (start > 0) AND (src^[start-1] # sep) DO DEC(start) END;
  ignored := memset(dest,0,8);
  i := 0;
  WHILE (src^[start+i] # Nul) AND (src^[start+i] # ".") DO
    IF i = 8 THEN DoomTruncated(ADR(src^[start]),dest); RETURN END;
    dst^[i] := CHR(toupper(ORD(src^[start+i])));
    INC(i)
  END
END M_ExtractFileBase;

PROCEDURE ["C"] M_ForceUppercase(s: ADDRESS);
VAR i: INTEGER; p: String;
BEGIN
  p := s; i := 0;
  WHILE p^[i] # Nul DO p^[i] := CHR(toupper(ORD(p^[i]))); INC(i) END
END M_ForceUppercase;

PROCEDURE ["C"] M_StrCaseStr(s, part: ADDRESS): ADDRESS;
VAR i, n, m: LONGCARD;
BEGIN
  n := strlen(s); m := strlen(part);
  IF m > n THEN RETURN NIL END;
  FOR i := 0 TO n-m DO
    IF strncasecmp(ADDADR(s,i),part,m) = 0 THEN RETURN ADDADR(s,i) END
  END;
  RETURN NIL
END M_StrCaseStr;

PROCEDURE ["C"] M_StringDuplicate(s: ADDRESS): ADDRESS;
VAR copy: ADDRESS;
BEGIN
  copy := strdup(s);
  IF copy = NIL THEN I_Error("Failed to duplicate string") END;
  RETURN copy
END M_StringDuplicate;

PROCEDURE ["C"] M_StringReplace(s, part, value: ADDRESS): ADDRESS;
VAR src, dst: String; n, m, width, needed, i, j: LONGCARD; ignored: ADDRESS;
BEGIN
  src := s; n := strlen(s); m := strlen(part); width := strlen(value);
  IF m = 0 THEN RETURN M_StringDuplicate(s) END;
  needed := n+1; i := 0;
  WHILE i < n DO
    IF strncmp(ADR(src^[i]),part,m) = 0 THEN
      needed := needed-m+width; INC(i,m)
    ELSE INC(i) END
  END;
  dst := malloc(needed);
  IF dst = NIL THEN I_Error("M_StringReplace: Failed to allocate new string") END;
  i := 0; j := 0;
  WHILE i < n DO
    IF strncmp(ADR(src^[i]),part,m) = 0 THEN
      ignored := memcpy(ADR(dst^[j]),value,width);
      INC(i,m); INC(j,width)
    ELSE dst^[j] := src^[i]; INC(i); INC(j)
    END
  END;
  dst^[j] := Nul;
  RETURN dst
END M_StringReplace;

PROCEDURE ["C"] M_StringCopy(dest, src: ADDRESS; size: LONGCARD): INTEGER;
VAR dst, s: String; ignored: ADDRESS;
BEGIN
  IF size = 0 THEN RETURN 0 END;
  dst := dest; s := src;
  dst^[size-1] := Nul;
  ignored := strncpy(dest,src,size-1);
  RETURN ORD(s^[strlen(dest)] = Nul)
END M_StringCopy;

PROCEDURE ["C"] M_StringConcat(dest, src: ADDRESS; size: LONGCARD): INTEGER;
VAR n: LONGCARD;
BEGIN
  n := strlen(dest);
  IF n >= size THEN RETURN 0 END;
  RETURN M_StringCopy(ADDADR(dest,n),src,size-n)
END M_StringConcat;

PROCEDURE ["C"] M_StringStartsWith(s, prefix: ADDRESS): INTEGER;
VAR n: LONGCARD;
BEGIN
  n := strlen(prefix);
  RETURN ORD((strlen(s) > n) AND (strncmp(s,prefix,n) = 0))
END M_StringStartsWith;

PROCEDURE ["C"] M_StringEndsWith(s, suffix: ADDRESS): INTEGER;
VAR n, m: LONGCARD;
BEGIN
  n := strlen(s); m := strlen(suffix);
  IF n < m THEN RETURN 0 END;
  RETURN ORD(strncmp(ADDADR(s,n-m),suffix,m) = 0)
END M_StringEndsWith;

PROCEDURE ["C"] DoomJoin(parts: ADDRESS; count: LONGCARD): ADDRESS;
VAR a: Strings; dst: String; n, length, i, pos: LONGCARD; ignored: ADDRESS;
BEGIN
  a := parts; length := 1;
  FOR i := 0 TO count-1 DO INC(length,strlen(a^[i])) END;
  dst := malloc(length);
  IF dst = NIL THEN I_Error("M_StringJoin: Failed to allocate new string") END;
  pos := 0;
  FOR i := 0 TO count-1 DO
    n := strlen(a^[i]);
    ignored := memcpy(ADR(dst^[pos]),a^[i],n);
    INC(pos,n)
  END;
  dst^[pos] := Nul;
  RETURN dst
END DoomJoin;

PROCEDURE ["C"] DoomFormatLength(buf: ADDRESS; size: LONGCARD; result: INTEGER): INTEGER;
VAR dst: String;
BEGIN
  IF size = 0 THEN RETURN 0 END;
  IF (result >= 0) AND (VAL(LONGCARD,result) < size) THEN RETURN result END;
  dst := buf; dst^[size-1] := Nul;
  RETURN VAL(INTEGER,size-1)
END DoomFormatLength;

END Misc.
