(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Scale;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST, size_t;
FROM Video IMPORT Pixels, Z_Malloc, Z_Free, memcpy, memset, puts, M_CheckParm,
  ScreenMode, ModePtr, InitMode, DrawMode;
TYPE
  Image = POINTER TO ARRAY [0..1999999] OF CARDINAL8;
  Color = ARRAY [0..2] OF INTEGER;
VAR
  source, fifth, twoFifths, half: Pixels;
  target: Image;
  pitch: INTEGER;

PROCEDURE ["C"] I_InitScale(src, dst: Pixels; stride: INTEGER);
BEGIN source := src; target := CAST(Image, dst); pitch := stride END I_InitScale;

PROCEDURE Closest(p: Pixels; VAR rgb: Color): CARDINAL8;
VAR i, r, g, b, d, best, distance: INTEGER;
BEGIN
  distance := 200000; best := 0;
  FOR i := 0 TO 255 DO
    r := rgb[0] - VAL(INTEGER, p^[i*3]);
    g := rgb[1] - VAL(INTEGER, p^[i*3+1]);
    b := rgb[2] - VAL(INTEGER, p^[i*3+2]);
    d := r*r + g*g + b*b;
    IF d < distance THEN
      best := i; distance := d;
      IF d = 0 THEN RETURN VAL(CARDINAL8, i) END
    END
  END;
  RETURN VAL(CARDINAL8, best)
END Closest;

PROCEDURE Table(p: Pixels; weight: INTEGER): Pixels;
VAR t: Pixels; a, b, c, x, y: INTEGER; rgb: Color;
BEGIN
  t := Z_Malloc(65536, 1, NIL);
  FOR a := 0 TO 255 DO
    FOR b := 0 TO 255 DO
      FOR c := 0 TO 2 DO
        x := VAL(INTEGER, p^[a*3+c]); y := VAL(INTEGER, p^[b*3+c]);
        rgb[c] := (weight*x + (100-weight)*y) DIV 100
      END;
      t^[256*a+b] := Closest(p, rgb)
    END
  END;
  RETURN t
END Table;

PROCEDURE StretchTables(p: Pixels);
VAR ignored: INTEGER;
BEGIN
  IF fifth = NIL THEN
    ignored := puts("I_InitStretchTables: Generating lookup tables....");
    fifth := Table(p,20); twoFifths := Table(p,40)
  END
END StretchTables;

PROCEDURE HalfTable(p: Pixels);
VAR ignored: INTEGER;
BEGIN
  IF half = NIL THEN
    ignored := puts("I_InitSquashTable: Generating lookup table..");
    half := Table(p,50)
  END
END HalfTable;

PROCEDURE ["C"] I_ResetScaleTables(palette: Pixels);
VAR ignored: INTEGER;
BEGIN
  IF fifth # NIL THEN
    Z_Free(fifth); Z_Free(twoFifths);
    ignored := puts("I_ResetScaleTables: Regenerating lookup tables..");
    fifth := Table(palette,20); twoFifths := Table(palette,40)
  END;
  IF half # NIL THEN
    Z_Free(half);
    ignored := puts("I_ResetScaleTables: Regenerating lookup table..");
    half := Table(palette,50)
  END
END I_ResetScaleTables;

(* Count coverage in fifths of an output pixel, or halves at 800 by 600. *)
PROCEDURE Sample(index, step, coverage, span: INTEGER): CARDINAL8;
VAR a, b: INTEGER;
BEGIN
  IF coverage >= span THEN RETURN source^[index] END;
  a := VAL(INTEGER, source^[index]); b := VAL(INTEGER, source^[index+step]);
  IF span = 2 THEN RETURN half^[256*a+b] END;
  CASE coverage OF
    1: RETURN fifth^[256*a+b]
  | 2: RETURN twoFifths^[256*a+b]
  | 3: RETURN twoFifths^[256*b+a]
  ELSE RETURN fifth^[256*b+a]
  END
END Sample;

PROCEDURE RepeatLine(first, width, n: INTEGER);
VAR j: INTEGER; ignored: ADDRESS;
BEGIN
  FOR j := 1 TO n-1 DO
    ignored := memcpy(ADR(target^[first+j*pitch]), ADR(target^[first]), VAL(size_t, width))
  END
END RepeatLine;

PROCEDURE Magnify(n, x, y, right, bottom: INTEGER): INTEGER;
VAR i, j, base: INTEGER;
BEGIN
  FOR j := y TO bottom-1 DO
    base := j*n*pitch;
    FOR i := x*n TO right*n-1 DO target^[base+i] := source^[j*320+i DIV n] END;
    RepeatLine(base+x*n, (right-x)*n, n)
  END;
  RETURN 1
END Magnify;

PROCEDURE Stretch(n, x, y, right, bottom: INTEGER): INTEGER;
VAR i, j, k, period, row, coverage: INTEGER; color: CARDINAL8; scan: BOOLEAN; ignored: ADDRESS;
BEGIN
  IF (x # 0) OR (y # 0) OR (right # 320) OR (bottom # 200) THEN RETURN 0 END;
  scan := (n = 5) AND (M_CheckParm("-scanline") > 0);
  period := 6*n;
  FOR j := 0 TO 240*n-1 DO
    IF scan AND (j MOD 3 = 2) THEN
      ignored := memset(ADR(target^[j*pitch]), 0, 1600)
    ELSE
      row := (j*5) DIV period; coverage := period - (j*5) MOD period;
      FOR i := 0 TO 319 DO
        color := Sample(row*320+i, 320, coverage, 5);
        FOR k := 0 TO n-1 DO target^[j*pitch+i*n+k] := color END
      END
    END
  END;
  RETURN 1
END Stretch;

PROCEDURE Squash(n, x, y, right, bottom: INTEGER): INTEGER;
VAR width, span, period, i, j, base, pos: INTEGER;
BEGIN
  IF (x # 0) OR (y # 0) OR (right # 320) OR (bottom # 200) THEN RETURN 0 END;
  IF n = 3 THEN width := 800; span := 2; period := 5
  ELSE width := n*256; span := 5; period := n*4 END;
  FOR j := 0 TO 199 DO
    base := j*n*pitch;
    FOR i := 0 TO width-1 DO
      pos := i*span;
      target^[base+i] := Sample(j*320+pos DIV period, 1, period-pos MOD period, span)
    END;
    RepeatLine(base, width, n)
  END;
  RETURN 1
END Squash;

PROCEDURE S1(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Magnify(1,x,y,r,b) END S1;
PROCEDURE S2(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Magnify(2,x,y,r,b) END S2;
PROCEDURE S3(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Magnify(3,x,y,r,b) END S3;
PROCEDURE S4(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Magnify(4,x,y,r,b) END S4;
PROCEDURE S5(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Magnify(5,x,y,r,b) END S5;
PROCEDURE V1(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Stretch(1,x,y,r,b) END V1;
PROCEDURE V2(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Stretch(2,x,y,r,b) END V2;
PROCEDURE V3(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Stretch(3,x,y,r,b) END V3;
PROCEDURE V4(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Stretch(4,x,y,r,b) END V4;
PROCEDURE V5(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Stretch(5,x,y,r,b) END V5;
PROCEDURE H1(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Squash(1,x,y,r,b) END H1;
PROCEDURE H2(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Squash(2,x,y,r,b) END H2;
PROCEDURE H3(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Squash(3,x,y,r,b) END H3;
PROCEDURE H4(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Squash(4,x,y,r,b) END H4;
PROCEDURE H5(x,y,r,b: INTEGER): INTEGER; BEGIN RETURN Squash(5,x,y,r,b) END H5;

PROCEDURE Register(index, w, h: INTEGER; init: InitMode; draw: DrawMode);
VAR m: ModePtr;
BEGIN
  m := ScreenMode(index);
  m^.width := w; m^.height := h;
  m^.init := init; m^.draw := draw;
  m^.poor := ORD((index = 5) OR (index = 10))
END Register;

BEGIN
  Register(0, 320,200,NIL,S1); Register(1, 640,400,NIL,S2);
  Register(2, 960,600,NIL,S3); Register(3, 1280,800,NIL,S4);
  Register(4, 1600,1000,NIL,S5);
  Register(5, 320,240,StretchTables,V1); Register(6, 640,480,StretchTables,V2);
  Register(7, 960,720,StretchTables,V3); Register(8, 1280,960,StretchTables,V4);
  Register(9, 1600,1200,StretchTables,V5);
  Register(10, 256,200,StretchTables,H1); Register(11, 512,400,StretchTables,H2);
  Register(12, 800,600,HalfTable,H3); Register(13, 1024,800,StretchTables,H4);
  Register(14, 1280,1000,StretchTables,H5)
END Scale.
