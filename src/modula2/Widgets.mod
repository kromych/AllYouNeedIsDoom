(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Widgets;
FROM BarIO IMPORT Patch, Slot, MinusPatch, BarBackground, W_CacheLumpName,
                  V_CopyRect, V_DrawPatch, I_Error;
CONST Top = 200 - 32;
VAR minus: Slot;

PROCEDURE ["C"] STlib_init;
BEGIN
  minus := MinusPatch();
  minus^ := W_CacheLumpName("STTMINUS", 1)
END STlib_init;

PROCEDURE Restore(x, y, w, h: INTEGER);
BEGIN
  V_CopyRect(x, y-Top, BarBackground(), w, h, x, y)
END Restore;

PROCEDURE ["C"] STlib_initNum(VAR n: Number; x, y: INTEGER; digits: Pictures;
                              value, on: Value; width: INTEGER);
BEGIN
  n.x := x; n.y := y; n.width := width; n.old := 0;
  n.digits := digits; n.value := value; n.on := on
END STlib_initNum;

PROCEDURE ["C"] STlib_drawNum(VAR n: Number; refresh: INTEGER);
VAR x, w, h, value, places: INTEGER;
BEGIN
  n.old := n.value^;
  value := n.old;
  places := n.width;
  IF value < 0 THEN
    IF (places = 2) AND (value < -9) THEN value := -9 END;
    IF (places = 3) AND (value < -99) THEN value := -99 END;
    value := -value
  END;
  w := n.digits^[0]^.width;
  h := n.digits^[0]^.height;
  IF n.y < Top THEN I_Error("drawNum: n->y - ST_Y < 0") END;
  Restore(n.x - places*w, n.y, places*w, h);
  IF value = 1994 THEN RETURN END;
  x := n.x;
  IF value = 0 THEN V_DrawPatch(x-w, n.y, n.digits^[0]) END;
  WHILE (value # 0) AND (places # 0) DO
    DEC(x, w);
    V_DrawPatch(x, n.y, n.digits^[value MOD 10]);
    value := value DIV 10;
    DEC(places)
  END;
  IF n.old < 0 THEN V_DrawPatch(x-8, n.y, minus^) END
END STlib_drawNum;

PROCEDURE ["C"] STlib_updateNum(VAR n: Number; refresh: INTEGER);
BEGIN
  IF n.on^ # 0 THEN STlib_drawNum(n, refresh) END
END STlib_updateNum;

PROCEDURE ["C"] STlib_initPercent(VAR p: Percent; x, y: INTEGER; digits: Pictures;
                                  value, on: Value; sign: Patch);
BEGIN
  STlib_initNum(p.num, x, y, digits, value, on, 3);
  p.sign := sign
END STlib_initPercent;

PROCEDURE ["C"] STlib_updatePercent(VAR p: Percent; refresh: INTEGER);
BEGIN
  IF (refresh # 0) AND (p.num.on^ # 0) THEN V_DrawPatch(p.num.x, p.num.y, p.sign) END;
  STlib_updateNum(p.num, refresh)
END STlib_updatePercent;

PROCEDURE ["C"] STlib_initMultIcon(VAR i: Icon; x, y: INTEGER; images: Pictures;
                                   value, on: Value);
BEGIN
  i.x := x; i.y := y; i.old := -1;
  i.images := images; i.value := value; i.on := on
END STlib_initMultIcon;

PROCEDURE ["C"] STlib_updateMultIcon(VAR i: Icon; refresh: INTEGER);
VAR x, y: INTEGER; p: Patch;
BEGIN
  IF (i.on^ = 0) OR (i.value^ = -1) THEN RETURN END;
  IF (refresh = 0) AND (i.old = i.value^) THEN RETURN END;
  IF i.old # -1 THEN
    p := i.images^[i.old];
    x := i.x - VAL(INTEGER, p^.left); y := i.y - VAL(INTEGER, p^.top);
    IF y < Top THEN I_Error("updateMultIcon: y - ST_Y < 0") END;
    Restore(x, y, p^.width, p^.height)
  END;
  V_DrawPatch(i.x, i.y, i.images^[i.value^]);
  i.old := i.value^
END STlib_updateMultIcon;

PROCEDURE ["C"] STlib_initBinIcon(VAR b: Indicator; x, y: INTEGER; image: Patch;
                                  value, on: Value);
BEGIN
  b.x := x; b.y := y; b.old := 0;
  b.image := image; b.value := value; b.on := on
END STlib_initBinIcon;

PROCEDURE ["C"] STlib_updateBinIcon(VAR b: Indicator; refresh: INTEGER);
VAR x, y: INTEGER;
BEGIN
  IF b.on^ = 0 THEN RETURN END;
  IF (refresh = 0) AND (b.old = b.value^) THEN RETURN END;
  x := b.x - VAL(INTEGER, b.image^.left); y := b.y - VAL(INTEGER, b.image^.top);
  IF y < Top THEN I_Error("updateBinIcon: y - ST_Y < 0") END;
  IF b.value^ # 0 THEN V_DrawPatch(b.x, b.y, b.image)
  ELSE Restore(x, y, b.image^.width, b.image^.height)
  END;
  b.old := b.value^
END STlib_updateBinIcon;

END Widgets.
