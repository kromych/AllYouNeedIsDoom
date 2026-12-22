(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Display;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST, size_t;
FROM ScreenIO IMPORT V_ClearCoverage, Bytes, State, DisplayState, DG_DrawFrame, DG_SetWindowTitle,
  R_ClearArt, DesktopPreference, I_InitInput, I_GetEvent, M_CheckParmWithArgs, Argument, atoi, strcmp, puts,
  Z_Malloc, Z_Free, memcpy, I_Error, DoomVideoLog;
CONST Width = 320; Height = 200; Pitch = 640;
TYPE Words = POINTER TO ARRAY [0..255999] OF CARDINAL;
VAR
  bpp: INTEGER;
  mmpx: BOOLEAN;
  (* Input may change during the draw pass. Latch both factors at its start. *)
  requested, scale, artwork, activeArt, rows: INTEGER;
  saved: Bytes;
  world: ARRAY [0..1023999] OF CARDINAL8;
  coverage: Bytes;
  wide: ARRAY [0..255] OF CARDINAL;
  narrow: ARRAY [0..255] OF CARDINAL16;

PROCEDURE ["C"] I_SetPalette(src: Bytes);
VAR d: State; i, base: INTEGER; r, g, b: CARDINAL;
BEGIN
  DisplayState(d);
  base := 256*d.gamma^;
  FOR i := 0 TO 255 DO
    r := d.ramps^[base + VAL(INTEGER, src^[3*i])];
    g := d.ramps^[base + VAL(INTEGER, src^[3*i+1])];
    b := d.ramps^[base + VAL(INTEGER, src^[3*i+2])];
    wide[i] := 65536*r + 256*g + b;
    narrow[i] := VAL(CARDINAL16, (r DIV 8)*2048 + (g DIV 4)*32 + b DIV 8)
  END
END I_SetPalette;

PROCEDURE ["C"] cmap_to_rgb565(dst: Halfwords; src: Bytes; count: INTEGER);
VAR d: State; i: INTEGER;
BEGIN
  DisplayState(d);
  FOR i := 0 TO count-1 DO dst^[i*d.scale^] := narrow[src^[i]] END
END cmap_to_rgb565;

PROCEDURE Expand(dst, src: Bytes; count, scale: INTEGER);
VAR i, j: INTEGER; halves: Halfwords; words: Words; color: CARDINAL;
BEGIN
  IF bpp = 16 THEN
    halves := CAST(Halfwords, dst);
    FOR i := 0 TO count-1 DO
      FOR j := 0 TO scale-1 DO halves^[i*scale+j] := narrow[src^[i]] END
    END
  ELSE
    words := CAST(Words, dst);
    FOR i := 0 TO count-1 DO
      color := wide[src^[i]];
      FOR j := 0 TO scale-1 DO words^[i*scale+j] := color END
    END
  END
END Expand;

PROCEDURE ["C"] cmap_to_fb(dst, src: Bytes; count: INTEGER);
VAR d: State;
BEGIN
  DisplayState(d);
  Expand(dst, src, count, d.scale^)
END cmap_to_fb;

PROCEDURE ["C"] I_InitGraphics;
VAR d: State; i: INTEGER; mode: ADDRESS;
BEGIN
  DisplayState(d);
  bpp := 32;
  i := M_CheckParmWithArgs("-gfxmode", 1);
  IF i > 0 THEN
    mode := Argument(i+1);
    IF strcmp(mode, "rgb565") = 0 THEN bpp := 16
    ELSIF strcmp(mode, "rgba8888") # 0 THEN I_Error("Unknown gfxmode value: %s%c", mode, VAL(INTEGER,10))
    END
  END;
  i := M_CheckParmWithArgs("-scaling", 1);
  IF i > 0 THEN d.scale^ := atoi(Argument(i+1)) ELSE d.scale^ := 2 END;
  IF (d.scale^ < 1) OR (d.scale^ > 2) THEN I_Error("Invalid framebuffer scale") END;
  DoomVideoLog(bpp, d.scale^, i);
  d.input^ := Z_Malloc(Width*Height, 1, NIL);
  d.visible^ := 1;
  I_InitInput
END I_InitGraphics;

PROCEDURE ["C"] I_ShutdownGraphics;
VAR d: State;
BEGIN DisplayState(d); Z_Free(d.input^) END I_ShutdownGraphics;

PROCEDURE ["C"] I_FinishUpdate;
VAR d: State; y, scale, left, bytes, start: INTEGER; ignored: ADDRESS;
BEGIN
  DisplayState(d);
  scale := d.scale^;
  left := (Pitch-Width*scale) DIV 2;
  bytes := bpp DIV 8;
  FOR y := 0 TO Height-1 DO
    start := (y*scale*Pitch + left)*bytes;
    Expand(ADR(d.output^[start]), ADR(d.input^^[y*Width]), Width, scale);
    IF scale = 2 THEN
      ignored := memcpy(ADR(d.output^[start+Pitch*bytes]), ADR(d.output^[start]), VAL(size_t, Pitch*bytes))
    END
  END;
  DG_DrawFrame
END I_FinishUpdate;

PROCEDURE ["C"] I_ReadScreen(dst: Bytes);
VAR d: State; ignored: ADDRESS;
BEGIN
  DisplayState(d);
  ignored := memcpy(dst, d.input^, Width*Height)
END I_ReadScreen;

PROCEDURE ["C"] I_GetPaletteIndex(r, g, b: INTEGER): INTEGER;
VAR ignored: INTEGER;
BEGIN
  (* The C lookup searches a separate table which stays empty. *)
  ignored := puts("I_GetPaletteIndex");
  RETURN 0
END I_GetPaletteIndex;

PROCEDURE ["C"] I_SetWindowTitle(title: ADDRESS);
BEGIN DG_SetWindowTitle(title) END I_SetWindowTitle;
PROCEDURE ["C"] I_StartTic;
BEGIN I_GetEvent END I_StartTic;
PROCEDURE ["C"] I_StartFrame;
BEGIN END I_StartFrame;
PROCEDURE ["C"] I_UpdateNoBlit;
BEGIN END I_UpdateNoBlit;
PROCEDURE ["C"] I_BeginRead;
BEGIN END I_BeginRead;
PROCEDURE ["C"] I_EndRead;
BEGIN END I_EndRead;
PROCEDURE ["C"] I_GraphicsCheckCommandLine;
BEGIN END I_GraphicsCheckCommandLine;
PROCEDURE ["C"] I_SetGrabMouseCallback(cb: ADDRESS);
BEGIN END I_SetGrabMouseCallback;
PROCEDURE ["C"] I_EnableLoadingDisk;
BEGIN END I_EnableLoadingDisk;
PROCEDURE ["C"] I_BindVideoVariables;
BEGIN END I_BindVideoVariables;
PROCEDURE ["C"] I_DisplayFPSDots(on: INTEGER);
BEGIN END I_DisplayFPSDots;
PROCEDURE ["C"] I_CheckIsScreensaver;
BEGIN END I_CheckIsScreensaver;

(* Only the perspective view changes resolution. Keep the original indexed
   screen for menus, the status bar, thumbnails and transitions. *)
PROCEDURE ["C"] R_GetRenderPreference(): INTEGER;
BEGIN RETURN requested END R_GetRenderPreference;

PROCEDURE ["C"] R_GetFilterPreference(): INTEGER;
BEGIN IF mmpx THEN RETURN 1 ELSE RETURN 0 END END R_GetFilterPreference;

PROCEDURE ["C"] R_GetArtPreference(): INTEGER;
BEGIN RETURN artwork END R_GetArtPreference;

PROCEDURE Factor(name: ARRAY OF CHAR; index, maximum: INTEGER): INTEGER;
VAR i: INTEGER; p: ADDRESS;
BEGIN
  IF M_CheckParmWithArgs(name,0) = 0 THEN
    i := DesktopPreference(index,maximum);
    IF (i = 1) OR (i = 2) OR (i = 4) OR ((i = 8) AND (maximum = 8)) THEN RETURN i END;
    RETURN maximum
  END;
  i := M_CheckParmWithArgs(name,1);
  IF i # 0 THEN
    p := Argument(i+1);
    IF strcmp(p,"1") = 0 THEN RETURN 1 END;
    IF strcmp(p,"2") = 0 THEN RETURN 2 END;
    IF strcmp(p,"4") = 0 THEN RETURN 4 END;
    IF (maximum = 8) AND (strcmp(p,"8") = 0) THEN RETURN 8 END
  END;
  I_Error("Use 1, 2 or 4 for -render-scale and 1, 2, 4 or 8 for -art-scale.");
  RETURN 1
END Factor;

PROCEDURE ["C"] R_ConfigureView(): INTEGER;
BEGIN
  IF M_CheckParmWithArgs("-classic",0) # 0 THEN RETURN 0 END;
  requested := Factor("-render-scale",0,4);
  artwork := Factor("-art-scale",1,8);
  mmpx := (M_CheckParmWithArgs("-mmpx",0) # 0) OR
          ((M_CheckParmWithArgs("-scale2x",0) = 0) AND (DesktopPreference(2,0) = 1));
  RETURN 1
END R_ConfigureView;

PROCEDURE ["C"] R_CycleScale(key: INTEGER);
BEGIN
  IF key = 300 THEN requested := requested*2; IF requested > 4 THEN requested := 1 END
  ELSE artwork := artwork*2; IF artwork > 8 THEN artwork := 1 END
  END
END R_CycleScale;

PROCEDURE ["C"] R_RenderScale(): INTEGER;
BEGIN IF saved = NIL THEN RETURN 1 ELSE RETURN scale END END R_RenderScale;

PROCEDURE ["C"] R_ArtScale(): INTEGER;
BEGIN IF saved = NIL THEN RETURN 1 ELSE RETURN activeArt END END R_ArtScale;

PROCEDURE ["C"] R_ResetView;
BEGIN rows := 0 END R_ResetView;

PROCEDURE ["C"] R_ViewPixels(): ADDRESS;
BEGIN RETURN ADR(world) END R_ViewPixels;

PROCEDURE ["C"] R_BeginView(): INTEGER;
VAR d: State;
BEGIN
  IF requested = 0 THEN RETURN 0 END;
  IF activeArt # artwork THEN R_ClearArt END;
  scale := requested; activeArt := artwork;
  DisplayState(d);
  saved := d.input^;
  d.input^ := ADR(world);
  RETURN 1
END R_BeginView;

PROCEDURE ["C"] R_EndView(height: INTEGER);
VAR d: State; x, y, i: INTEGER;
BEGIN
  coverage := V_ClearCoverage();
  rows := height DIV scale;
  FOR y := 0 TO rows-1 DO
    FOR x := 0 TO Width-1 DO
      i := y*Width+x;
      saved^[i] := world[(y*Width*scale+x)*scale]
    END
  END;
  DisplayState(d);
  d.input^ := saved; saved := NIL
END R_EndView;

PROCEDURE ["C"] R_PresentView(out: ADDRESS);
VAR dst: POINTER TO ARRAY [0..1023999] OF CARDINAL;
    colors: ARRAY [0..255] OF CARDINAL; d: State; p: CARDINAL;
    x, y, i, j, src, pos, ratio: INTEGER; ignored: ADDRESS;
BEGIN
  DisplayState(d);
  dst := out; ratio := 4 DIV scale;
  FOR i := 0 TO 255 DO
    p := wide[i];
    colors[i] := 0FF000000H + (p MOD 256)*65536 + (p DIV 256 MOD 256)*256 + p DIV 65536
  END;
  FOR y := 0 TO 799 DO
    IF y MOD ratio # 0 THEN
      ignored := memcpy(ADR(dst^[y*1280]), ADR(dst^[(y-1)*1280]), 5120)
    ELSE
      FOR x := 0 TO Width-1 DO
        i := (y DIV 4)*Width+x; pos := 1280*y+4*x;
        IF (y DIV 4 < rows) AND (coverage^[i] = 0) THEN
          src := ((y DIV ratio)*Width+x)*scale;
          FOR j := 0 TO 3 DO dst^[pos+j] := colors[world[src+j DIV ratio]] END
        ELSE
          FOR j := 0 TO 3 DO dst^[pos+j] := colors[d.input^^[i]] END
        END
      END
    END
  END
END R_PresentView;
BEGIN bpp := 32; scale := 1
END Display.
