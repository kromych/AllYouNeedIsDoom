(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Canvas;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, size_t;
FROM Video IMPORT Pixels, Clip, CanvasState, BindCanvas, I_GetPaletteIndex, I_Error,
  W_CacheLumpName, Z_Malloc, Z_Free, M_AddToBox, M_WriteFile, M_FileExists,
  DoomShotName, memcpy, memset;
CONST Width = 320; Height = 200;
TYPE
  Style = (Normal, Flipped, Tint, Xla, Shadow);
  Patch = POINTER TO RECORD
    w, h, left, top: INTEGER16;
    columns: ARRAY [0..32766] OF INTEGER
  END;
  File = POINTER TO ARRAY [0..128999] OF CARDINAL8;
VAR g: CanvasState; dest: Pixels; clip: Clip;
    coverage: ARRAY [0..63999] OF CARDINAL8;

(* A menu pixel may match a sample of the world but cover other subpixels. *)
PROCEDURE ["C"] V_ClearCoverage(): ADDRESS;
BEGIN RETURN memset(ADR(coverage),0,64000) END V_ClearCoverage;

PROCEDURE Check(x, y, w, h: INTEGER);
BEGIN
  IF (x < 0) OR (y < 0) OR (w < 0) OR (h < 0) OR (x > Width-w) OR (y > Height-h) THEN
    I_Error("V_Draw: rectangle outside screen")
  END
END Check;

PROCEDURE ["C"] V_Init;
BEGIN END V_Init;
PROCEDURE ["C"] V_UseBuffer(p: Pixels);
BEGIN dest := p END V_UseBuffer;
PROCEDURE ["C"] V_RestoreBuffer;
BEGIN dest := g.video^ END V_RestoreBuffer;
PROCEDURE ["C"] V_SetPatchClipCallback(f: Clip);
BEGIN clip := f END V_SetPatchClipCallback;

PROCEDURE ["C"] V_MarkRect(x, y, w, h: INTEGER);
BEGIN
  IF dest = g.video^ THEN
    M_AddToBox(g.dirty, x, y);
    M_AddToBox(g.dirty, x+w-1, y+h-1)
  END
END V_MarkRect;

PROCEDURE Blit(x, y, w, h: INTEGER; src: ADDRESS; stride: INTEGER);
VAR i: INTEGER; p: ADDRESS;
BEGIN
  Check(x,y,w,h);
  V_MarkRect(x,y,w,h);
  FOR i := 0 TO h-1 DO
    IF dest = g.video^ THEN p := memset(ADR(coverage[(y+i)*Width+x]),1,VAL(size_t,w)) END;
    p := memcpy(ADDADR(dest,(y+i)*Width+x), ADDADR(src,i*stride), VAL(size_t,w))
  END
END Blit;

PROCEDURE ["C"] V_CopyRect(sx, sy: INTEGER; src: Pixels; w, h, x, y: INTEGER);
BEGIN
  Check(sx,sy,w,h);
  Blit(x,y,w,h,ADDADR(src,sy*Width+sx),Width)
END V_CopyRect;

PROCEDURE ["C"] V_DrawBlock(x, y, w, h: INTEGER; p: Pixels);
BEGIN Blit(x,y,w,h,p,w) END V_DrawBlock;

PROCEDURE ["C"] V_DrawRawScreen(p: Pixels);
VAR target: ADDRESS;
BEGIN
  IF dest = g.video^ THEN target := memset(ADR(coverage),1,64000) END;
  target := memcpy(dest,p,64000)
END V_DrawRawScreen;

PROCEDURE Paint(x, y: INTEGER; p: Patch; mode: Style);
VAR w,h,first,col,index,row,n,pos,j,shade: INTEGER; post: Pixels; value: CARDINAL8;
BEGIN
  DEC(x,p^.left); DEC(y,p^.top);
  w := p^.w; h := p^.h;
  IF (clip # NIL) AND ((mode = Normal) OR (mode = Flipped) OR (mode = Xla)) THEN
    IF clip(p,x,y) = 0 THEN RETURN END
  END;
  (* Keep the center of widescreen pages and status bars on the original canvas. *)
  first := 0;
  IF (mode = Normal) AND (x = 0) AND (y = 0) AND (w > Width) AND
     ((h = Height) OR (h = 32)) THEN
    first := (w-Width) DIV 2;
    w := Width
  END;
  Check(x,y,w,h);
  IF (mode = Normal) OR (mode = Flipped) THEN V_MarkRect(x,y,w,h) END;
  FOR col := 0 TO w-1 DO
    IF mode = Flipped THEN index := w-1-col ELSE index := col END;
    post := ADDADR(p,p^.columns[first+index]);
    WHILE post^[0] # 255 DO
      row := y+VAL(INTEGER,post^[0]); n := post^[1];
      pos := row*Width+x+col;
      j := 0;
      WHILE (j < n) AND (row+j < y+h) DO
        value := post^[j+3];
        CASE mode OF
          Tint: value := g.tint^^[VAL(INTEGER,dest^[pos])*256+VAL(INTEGER,value)]
        | Xla: value := g.xla^^[VAL(INTEGER,value)*256+VAL(INTEGER,dest^[pos])]
        | Shadow:
            IF (x+col+2 < Width) AND (row+j+2 < Height) THEN
              shade := pos+2*Width+2;
              IF dest = g.video^ THEN coverage[shade] := 1 END;
              dest^[shade] := g.tint^^[VAL(INTEGER,dest^[shade])*256]
            END
        ELSE
        END;
        IF dest = g.video^ THEN coverage[pos] := 1 END;
        dest^[pos] := value;
        INC(pos,Width); INC(j)
      END;
      post := ADDADR(post,n+4)
    END
  END
END Paint;

PROCEDURE ["C"] V_DrawPatch(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Normal) END V_DrawPatch;
PROCEDURE ["C"] V_DrawPatchDirect(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Normal) END V_DrawPatchDirect;
PROCEDURE ["C"] V_DrawPatchFlipped(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Flipped) END V_DrawPatchFlipped;
PROCEDURE ["C"] V_DrawTLPatch(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Tint) END V_DrawTLPatch;
PROCEDURE ["C"] V_DrawAltTLPatch(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Tint) END V_DrawAltTLPatch;
PROCEDURE ["C"] V_DrawXlaPatch(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Xla) END V_DrawXlaPatch;
PROCEDURE ["C"] V_DrawShadowedPatch(x, y: INTEGER; p: ADDRESS);
BEGIN Paint(x,y,p,Shadow) END V_DrawShadowedPatch;
PROCEDURE ["C"] V_LoadTintTable;
BEGIN g.tint^ := W_CacheLumpName("TINTTAB",1) END V_LoadTintTable;
PROCEDURE ["C"] V_LoadXlaTable;
BEGIN g.xla^ := W_CacheLumpName("XLATAB",1) END V_LoadXlaTable;

PROCEDURE ["C"] V_DrawHorizLine(x, y, w, c: INTEGER);
VAR p: ADDRESS;
BEGIN
  IF w > 0 THEN
    p := memset(ADR(coverage[y*Width+x]),1,VAL(size_t,w));
    p := memset(ADDADR(g.video^,y*Width+x),c,VAL(size_t,w))
  END
END V_DrawHorizLine;

PROCEDURE ["C"] V_DrawVertLine(x, y, h, c: INTEGER);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO h-1 DO
    coverage[(y+i)*Width+x] := 1;
    g.video^^[(y+i)*Width+x] := VAL(CARDINAL8,c MOD 256)
  END
END V_DrawVertLine;

PROCEDURE ["C"] V_DrawFilledBox(x, y, w, h, c: INTEGER);
VAR i: INTEGER;
BEGIN FOR i := 0 TO h-1 DO V_DrawHorizLine(x,y+i,w,c) END END V_DrawFilledBox;

PROCEDURE ["C"] V_DrawBox(x, y, w, h, c: INTEGER);
BEGIN
  V_DrawHorizLine(x,y,w,c); V_DrawHorizLine(x,y+h-1,w,c);
  V_DrawVertLine(x,y,h,c); V_DrawVertLine(x+w-1,y,h,c)
END V_DrawBox;

PROCEDURE Word(out: File; pos, value: INTEGER);
BEGIN
  out^[pos] := VAL(CARDINAL8,value MOD 256);
  out^[pos+1] := VAL(CARDINAL8,value DIV 256)
END Word;

PROCEDURE ["C"] WritePCXfile(path: ADDRESS; data: Pixels; w, h: INTEGER; palette: Pixels);
VAR block: Pixels; out: File; i, n, rc: INTEGER; p: ADDRESS;
BEGIN
  block := Z_Malloc(w*h*2+1000,1,NIL);
  out := memset(block,0,128);
  out^[0] := 10; out^[1] := 5; out^[2] := 1; out^[3] := 8;
  Word(out,8,w-1); Word(out,10,h-1);
  Word(out,12,w); Word(out,14,h);
  out^[65] := 1;
  Word(out,66,w); Word(out,68,2);
  n := 128;
  FOR i := 0 TO w*h-1 DO
    IF data^[i] >= 192 THEN out^[n] := 193; INC(n) END;
    out^[n] := data^[i]; INC(n)
  END;
  out^[n] := 12;
  p := memcpy(ADDADR(out,n+1),palette,768);
  rc := M_WriteFile(path,out,n+769);
  Z_Free(block)
END WritePCXfile;

PROCEDURE ["C"] V_ScreenShot(format: ADDRESS);
VAR name: ARRAY [0..15] OF CHAR; i: INTEGER;
BEGIN
  FOR i := 0 TO 99 DO
    DoomShotName(ADR(name),format,i,"pcx");
    IF M_FileExists(ADR(name)) = 0 THEN
      WritePCXfile(ADR(name),g.video^,Width,Height,W_CacheLumpName("PLAYPAL",8));
      RETURN
    END
  END;
  I_Error("V_ScreenShot: no available filename")
END V_ScreenShot;

PROCEDURE ["C"] V_DrawMouseSpeedBox(speed: INTEGER);
VAR bg, border, red, black, yellow, white, n, limit: INTEGER; a: SHORTREAL;
BEGIN
  bg := I_GetPaletteIndex(119,119,119); border := I_GetPaletteIndex(85,85,85);
  red := I_GetPaletteIndex(255,0,0); black := I_GetPaletteIndex(0,0,0);
  yellow := I_GetPaletteIndex(255,255,0); white := I_GetPaletteIndex(255,255,255);
  limit := g.threshold^; a := g.acceleration^;
  IF (g.mouse^ = 0) OR (limit <= 0) OR (a <= 0.0) OR (ABS(a-1.0) < 0.01) THEN RETURN END;
  V_DrawFilledBox(190,15,120,9,bg);
  V_DrawBox(190,15,120,9,border);
  IF speed >= limit THEN speed := limit + VAL(INTEGER,TRUNC(VAL(SHORTREAL,speed-limit)/a)) END;
  n := speed*40 / limit;
  IF n > 119 THEN n := 119 END;
  V_DrawHorizLine(191,19,118,black);
  IF n < 40 THEN V_DrawHorizLine(191,19,n,white)
  ELSE
    V_DrawHorizLine(191,19,40,white);
    V_DrawHorizLine(230,19,n-40,yellow)
  END;
  V_DrawVertLine(230,16,7,red)
END V_DrawMouseSpeedBox;

BEGIN BindCanvas(g)
END Canvas.
