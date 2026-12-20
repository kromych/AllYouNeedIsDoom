(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Wipe;
FROM SYSTEM IMPORT CAST;
FROM Video IMPORT Pixels, Window, GetWindow, I_ReadScreen, V_DrawBlock,
                  V_MarkRect, Z_Malloc, Z_Free, M_Random;

TYPE Pairs = POINTER TO ARRAY [0..31999] OF CARDINAL16;
     Columns = POINTER TO ARRAY [0..319] OF INTEGER;
VAR before, after, screen: Pixels;
    pos: Columns;
    active: BOOLEAN;

PROCEDURE Capture(): Pixels;
VAR p: Pixels;
BEGIN
  p := Z_Malloc(320*200, 1, NIL);
  I_ReadScreen(p);
  RETURN p
END Capture;

PROCEDURE ["C"] wipe_StartScreen(x, y, w, h: INTEGER): INTEGER;
BEGIN before := Capture(); RETURN 0 END wipe_StartScreen;

PROCEDURE ["C"] wipe_EndScreen(x, y, w, h: INTEGER): INTEGER;
BEGIN
  after := Capture();
  V_DrawBlock(x, y, w, h, before);
  RETURN 0
END wipe_EndScreen;

PROCEDURE Transpose(buf: Pairs; cols, h: INTEGER);
VAR tmp: Pairs; x, y, i: INTEGER;
BEGIN
  tmp := CAST(Pairs, Z_Malloc(cols*h*2, 1, NIL));
  FOR y := 0 TO h - 1 DO
    FOR x := 0 TO cols - 1 DO tmp^[x*h + y] := buf^[y*cols + x] END
  END;
  FOR i := 0 TO cols*h - 1 DO buf^[i] := tmp^[i] END;
  Z_Free(CAST(Pixels, tmp))
END Transpose;

PROCEDURE InitMelt(w, h: INTEGER);
VAR i, p: INTEGER;
BEGIN
  Transpose(CAST(Pairs, before), w DIV 2, h);
  Transpose(CAST(Pairs, after), w DIV 2, h);
  (* Pairs share a column, but each pixel advances the random stream. *)
  pos := CAST(Columns, Z_Malloc(4*w, 1, NIL));
  pos^[0] := -(M_Random() MOD 16);
  FOR i := 1 TO w - 1 DO
    p := pos^[i-1] + M_Random() MOD 3 - 1;
    IF p > 0 THEN p := 0 ELSIF p < -15 THEN p := -15 END;
    pos^[i] := p
  END
END InitMelt;

PROCEDURE Melt(cols, h, ticks: INTEGER): BOOLEAN;
VAR src, dst, target: Pairs; t, x, y, p, split: INTEGER; done: BOOLEAN;
BEGIN
  src := CAST(Pairs, before);
  target := CAST(Pairs, after);
  dst := CAST(Pairs, screen);
  done := TRUE;
  FOR t := 1 TO ticks DO
    FOR x := 0 TO cols - 1 DO
      p := pos^[x];
      IF p < 0 THEN
        INC(pos^[x]); done := FALSE
      ELSIF p < h THEN
        IF p < 16 THEN split := 2*p + 1 ELSE split := p + 8 END;
        IF split > h THEN split := h END;
        FOR y := p TO split - 1 DO dst^[y*cols + x] := target^[x*h + y] END;
        FOR y := split TO h - 1 DO dst^[y*cols + x] := src^[x*h + y - split] END;
        pos^[x] := split;
        done := FALSE
      END
    END
  END;
  RETURN done
END Melt;

PROCEDURE Fade(n, ticks: INTEGER): BOOLEAN;
VAR i, a, b: INTEGER; done: BOOLEAN;
BEGIN
  done := TRUE;
  FOR i := 0 TO n - 1 DO
    a := VAL(INTEGER, screen^[i]);
    b := VAL(INTEGER, after^[i]);
    IF a # b THEN
      IF a < b - ticks THEN INC(a, ticks)
      ELSIF a > b + ticks THEN DEC(a, ticks)
      ELSE a := b
      END;
      screen^[i] := VAL(CARDINAL8, a);
      done := FALSE
    END
  END;
  RETURN done
END Fade;

PROCEDURE ["C"] wipe_ScreenWipe(kind, x, y, w, h, ticks: INTEGER): INTEGER;
VAR window: Window; i: INTEGER; done: BOOLEAN;
BEGIN
  IF NOT active THEN
    active := TRUE;
    GetWindow(window);
    screen := window.video;
    FOR i := 0 TO w*h - 1 DO screen^[i] := before^[i] END;
    IF kind = 1 THEN InitMelt(w, h) END
  END;
  V_MarkRect(0, 0, w, h);
  IF kind = 1 THEN done := Melt(w DIV 2, h, ticks)
  ELSE done := Fade(w*h, ticks)
  END;
  IF NOT done THEN RETURN 0 END;
  active := FALSE;
  IF kind = 1 THEN
    Z_Free(CAST(Pixels, pos));
    Z_Free(before);
    Z_Free(after)
  END;
  RETURN 1
END wipe_ScreenWipe;

END Wipe.
