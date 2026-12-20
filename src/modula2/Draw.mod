(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Draw;
FROM SYSTEM IMPORT CAST, BITSET32;
FROM Video IMPORT R_RenderScale, R_ArtScale, R_WallArt, R_FlatPixels,
                  Pixels, Column, Span, Window, GetColumn, GetSpan, GetWindow,
                  SetWindow, SetSpan, SetFuzz, SetRamps, Z_Malloc, Z_Free,
                  W_CacheLumpName, R_CacheFlat, V_UseBuffer, V_RestoreBuffer,
                  V_DrawPatch, V_MarkRect;

CONST
  Width = 320;
  Height = 200 - 32;
  Static = 1;
  Cache = 8;
  Commercial = 2;
  Unit = 65536;
TYPE
  Texels = POINTER TO ARRAY [0..67108863] OF CARDINAL16;
  Artwork = RECORD pixels: Texels; width, height, id, factor: INTEGER END;
  Picture = POINTER TO Artwork;
  Steps = ARRAY [0..49] OF INTEGER;
CONST Fuzz = Steps {
   1,-1,1,-1,1,1,-1, 1,1,-1,1,1,1,-1, 1,1,1,-1,-1,-1,-1,
   1,-1,-1,1,1,1,1,-1, 1,-1,1,1,-1,-1,1, 1,-1,-1,-1,-1,1,1,
   1,1,-1,1,1,-1,1
};
VAR
  pitch: INTEGER;
  rows: ARRAY [0..799] OF INTEGER;
  background: Pixels;

PROCEDURE ["C"] R_InitBuffer(width, height: INTEGER);
VAR left, top, i: INTEGER;
BEGIN
  pitch := Width * R_RenderScale();
  left := (pitch - width) DIV 2;
  IF width = pitch THEN top := 0 ELSE top := (Height - height) DIV 2 END;
  SetWindow(left, top);
  FOR i := 0 TO height - 1 DO rows[i] := (i + top) * pitch + left END
END R_InitBuffer;

PROCEDURE ["C"] R_InitTranslationTables;
VAR ramps: Pixels; i, j, color: INTEGER;
BEGIN
  ramps := Z_Malloc(768, Static, NIL);
  SetRamps(ramps);
  FOR j := 0 TO 2 DO
    FOR i := 0 TO 255 DO
      color := i;
      IF (i >= 70H) AND (i < 80H) THEN color := i - 16 - 32*j END;
      ramps^[256*j + i] := VAL(CARDINAL8, color)
    END
  END
END R_InitTranslationTables;

PROCEDURE PaintColumn(scale: INTEGER; translated: BOOLEAN);
VAR c: Column; dst, frac, row, y: INTEGER; color: CARDINAL8;
BEGIN
  GetColumn(c);
  IF c.first > c.last THEN RETURN END;
  dst := rows[c.first] + scale * c.x;
  frac := c.mid + (c.first - c.center) * c.step;
  FOR y := c.first TO c.last DO
    row := frac DIV Unit;
    IF translated THEN
      color := c.ramp^[c.source^[row]]
    ELSE
      color := c.source^[row MOD 128]
    END;
    color := c.light^[color];
    c.video^[dst] := color;
    IF scale = 2 THEN c.video^[dst+1] := color END;
    INC(dst, pitch);
    INC(frac, c.step)
  END
END PaintColumn;

PROCEDURE ["C"] R_DrawTexture(id, u: INTEGER);
VAR c: Column; img: Picture; dst, frac, x, v, y, factor, step: INTEGER; color: CARDINAL16;
BEGIN
  GetColumn(c);
  IF c.first > c.last THEN RETURN END;
  img := R_WallArt(id); factor := img^.factor;
  step := Unit DIV factor;
  x := CAST(INTEGER,CAST(BITSET32,u DIV step)*CAST(BITSET32,img^.width-1));
  dst := rows[c.first]+c.x;
  frac := c.mid + (c.first-c.center)*c.step;
  FOR y := c.first TO c.last DO
    v := (frac DIV step) MOD (128*factor);
    color := img^.pixels^[(v MOD img^.height)*img^.width+x];
    IF color = 65535 THEN color := c.source^[v DIV factor] END;
    c.video^[dst] := c.light^[color];
    INC(dst,pitch); INC(frac,c.step)
  END
END R_DrawTexture;

(* A two-sided midtexture does not repeat vertically. Leave gaps untouched. *)
PROCEDURE ["C"] R_DrawGrate(id, col: INTEGER);
VAR c: Column; img: Picture; dst, frac, x, v, y, step: INTEGER; color: CARDINAL16;
BEGIN
  GetColumn(c);
  IF c.first > c.last THEN RETURN END;
  img := R_WallArt(id);
  step := Unit DIV img^.factor;
  x := CAST(INTEGER,CAST(BITSET32,col)*CAST(BITSET32,img^.width-1));
  dst := rows[c.first]+c.x;
  frac := c.mid + (c.first-c.center)*c.step;
  FOR y := c.first TO c.last DO
    v := frac DIV step;
    IF (v >= 0) AND (v < img^.height) THEN
      color := img^.pixels^[v*img^.width+x];
      IF color # 65535 THEN c.video^[dst] := c.light^[color] END
    END;
    INC(dst,pitch); INC(frac,c.step)
  END
END R_DrawGrate;

PROCEDURE ["C"] R_DrawColumn;
BEGIN PaintColumn(1, FALSE) END R_DrawColumn;
PROCEDURE ["C"] R_DrawColumnLow;
BEGIN PaintColumn(2, FALSE) END R_DrawColumnLow;
PROCEDURE ["C"] R_DrawTranslatedColumn;
BEGIN PaintColumn(1, TRUE) END R_DrawTranslatedColumn;
PROCEDURE ["C"] R_DrawTranslatedColumnLow;
BEGIN PaintColumn(2, TRUE) END R_DrawTranslatedColumnLow;

PROCEDURE PaintFuzz(scale: INTEGER);
VAR c: Column; y, i, dst, src: INTEGER;
BEGIN
  GetColumn(c);
  IF c.first = 0 THEN c.first := 1 END;
  IF c.last = c.height - 1 THEN DEC(c.last) END;
  FOR y := c.first TO c.last DO
    dst := rows[y] + scale * c.x;
    src := dst + pitch * Fuzz[c.fuzz];
    FOR i := 0 TO scale - 1 DO
      c.video^[dst+i] := c.maps^[1536 + VAL(INTEGER, c.video^[src+i])]
    END;
    c.fuzz := (c.fuzz + 1) MOD 50
  END;
  SetFuzz(c.first, c.last, c.fuzz)
END PaintFuzz;

PROCEDURE ["C"] R_DrawFuzzColumn;
BEGIN PaintFuzz(1) END R_DrawFuzzColumn;
PROCEDURE ["C"] R_DrawFuzzColumnLow;
BEGIN PaintFuzz(2) END R_DrawFuzzColumnLow;

(* Pack two 6.10 values so advancing y also carries into x. *)
PROCEDURE Pack(x, y: INTEGER): CARDINAL;
BEGIN
  RETURN (VAL(CARDINAL, x) DIV 64 MOD Unit) * Unit +
         (VAL(CARDINAL, y) DIV 64 MOD Unit)
END Pack;

PROCEDURE PaintSpan(scale: INTEGER);
VAR s: Span; flat: Texels; factor, width, pos, delta, spot: CARDINAL; dst, x: INTEGER; color: CARDINAL8;
BEGIN
  GetSpan(s);
  factor := VAL(CARDINAL,R_ArtScale()); width := 64*factor;
  flat := R_FlatPixels();
  pos := Pack(s.xfrac, s.yfrac);
  delta := Pack(s.xstep, s.ystep);
  IF scale = 2 THEN SetSpan(2*s.first, 2*s.last) END;
  dst := rows[s.y] + scale * s.first;
  FOR x := s.first TO s.last DO
    spot := pos DIV (67108864 DIV factor) + (pos DIV (1024 DIV factor) MOD width)*width;
    IF factor = 1 THEN color := s.light^[s.source^[spot]]
    ELSE color := s.light^[flat^[spot]] END;
    s.video^[dst] := color;
    IF scale = 2 THEN s.video^[dst+1] := color END;
    INC(pos, delta);
    INC(dst, scale)
  END
END PaintSpan;

PROCEDURE ["C"] R_DrawSpan;
BEGIN PaintSpan(1) END R_DrawSpan;
PROCEDURE ["C"] R_DrawSpanLow;
BEGIN PaintSpan(2) END R_DrawSpanLow;

PROCEDURE ["C"] R_FillBackScreen;
VAR w: Window; tile, patch: Pixels; x, y, left, top, right, bottom: INTEGER;
BEGIN
  GetWindow(w);
  IF w.width = Width THEN
    IF background # NIL THEN Z_Free(background); background := NIL END;
    RETURN
  END;
  IF background = NIL THEN background := Z_Malloc(Width*Height, Static, NIL) END;
  IF w.mode = Commercial THEN tile := R_CacheFlat("GRNROCK")
  ELSE tile := R_CacheFlat("FLOOR7_2")
  END;
  FOR y := 0 TO Height - 1 DO
    FOR x := 0 TO Width - 1 DO
      background^[y*Width + x] := tile^[(y MOD 64)*64 + (x MOD 64)]
    END
  END;
  V_UseBuffer(background);
  left := w.x - 8; right := w.x + w.width;
  top := w.y - 8; bottom := w.y + w.height;
  patch := W_CacheLumpName("brdr_t", Cache);
  FOR x := w.x TO right - 1 BY 8 DO V_DrawPatch(x, top, patch) END;
  patch := W_CacheLumpName("brdr_b", Cache);
  FOR x := w.x TO right - 1 BY 8 DO V_DrawPatch(x, bottom, patch) END;
  patch := W_CacheLumpName("brdr_l", Cache);
  FOR y := w.y TO bottom - 1 BY 8 DO V_DrawPatch(left, y, patch) END;
  patch := W_CacheLumpName("brdr_r", Cache);
  FOR y := w.y TO bottom - 1 BY 8 DO V_DrawPatch(right, y, patch) END;
  V_DrawPatch(left, top, W_CacheLumpName("brdr_tl", Cache));
  V_DrawPatch(right, top, W_CacheLumpName("brdr_tr", Cache));
  V_DrawPatch(left, bottom, W_CacheLumpName("brdr_bl", Cache));
  V_DrawPatch(right, bottom, W_CacheLumpName("brdr_br", Cache));
  V_RestoreBuffer
END R_FillBackScreen;

PROCEDURE ["C"] R_VideoErase(start: CARDINAL; count: INTEGER);
VAR w: Window; i: INTEGER;
BEGIN
  IF background = NIL THEN RETURN END;
  GetWindow(w);
  FOR i := VAL(INTEGER, start) TO VAL(INTEGER, start) + count - 1 DO
    w.video^[i] := background^[i]
  END
END R_VideoErase;

PROCEDURE ["C"] R_DrawViewBorder;
VAR w: Window; top, side, y: INTEGER;
BEGIN
  GetWindow(w);
  IF w.width = Width THEN RETURN END;
  top := (Height - w.height) DIV 2;
  side := (Width - w.width) DIV 2;
  R_VideoErase(0, top * Width + side);
  R_VideoErase(VAL(CARDINAL, (w.height + top)*Width - side), top * Width + side);
  FOR y := 1 TO w.height - 1 DO
    R_VideoErase(VAL(CARDINAL, (top + y)*Width - side), 2 * side)
  END;
  V_MarkRect(0, 0, Width, Height)
END R_DrawViewBorder;

END Draw.
