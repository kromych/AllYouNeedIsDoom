(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Planes;
FROM SYSTEM IMPORT ADR, ADDADR, ADDRESS, CAST;
FROM PlaneIO IMPORT R_ArtScale, R_SelectFlat, Plane, Surface, Draw, State, BindPlanes, FixedMul, FixedDiv,
  R_DrawTexture, R_GetColumn, W_CacheLumpNum, W_ReleaseLumpNum, I_Error, PlaneCount, R_FlatLump;
CONST Width = 320; Height = 800; Empty = 255; Fine = 524288;
TYPE Row = RECORD height, distance, dx, dy: INTEGER END;
VAR g: State; used, baseX, baseY, light: INTEGER;
    cache: ARRAY [0..Height-1] OF Row;
    start: ARRAY [0..Height-1] OF INTEGER;

(* The classic plane record uses byte coordinates. Store tall views
   separately so both guards and all 800 row numbers are representable. *)
TYPE Bounds = RECORD top, bottom: ARRAY [0..1281] OF CARDINAL16 END;
VAR edges: ARRAY [0..PlaneCount-1] OF Bounds;

PROCEDURE Index(p: Surface): INTEGER;
BEGIN
  RETURN VAL(INTEGER,(CAST(LONGCARD,p)-CAST(LONGCARD,ADR(g.planes^[0]))) DIV VAL(LONGCARD,SIZE(Plane)))
END Index;

PROCEDURE ["C"] R_MarkPlane(ptr: ADDRESS; x, a, b: INTEGER);
VAR p: Surface; i: INTEGER;
BEGIN
  p := ptr;
  IF g.width^ > Width THEN
    i := Index(p);
    edges[i].top[x+1] := VAL(CARDINAL16,a);
    edges[i].bottom[x+1] := VAL(CARDINAL16,b)
  ELSE
    p^.top[x+1] := VAL(CARDINAL8,a);
    p^.bottom[x+1] := VAL(CARDINAL8,b)
  END
END R_MarkPlane;

PROCEDURE Top(p: Surface; x: INTEGER): INTEGER;
BEGIN
  IF g.width^ > Width THEN RETURN edges[Index(p)].top[x] END;
  IF p^.top[x] = Empty THEN RETURN 65535 END;
  RETURN p^.top[x]
END Top;

PROCEDURE Bottom(p: Surface; x: INTEGER): INTEGER;
BEGIN
  IF g.width^ > Width THEN RETURN edges[Index(p)].bottom[x] END;
  RETURN p^.bottom[x]
END Bottom;

PROCEDURE ["C"] R_InitPlanes;
BEGIN END R_InitPlanes;

PROCEDURE ["C"] R_ClearPlanes;
VAR i: INTEGER; angle: CARDINAL;
BEGIN
  FOR i := 0 TO g.width^-1 DO
    g.floorClip^[i] := VAL(INTEGER16, g.height^);
    g.ceilingClip^[i] := -1
  END;
  used := 0;
  g.next^ := ADR(g.planes^[0]);
  g.last^ := g.openings;
  FOR i := 0 TO Height-1 DO cache[i].height := 0 END;
  angle := g.angle^ - 40000000H;
  angle := angle DIV Fine;
  baseX := FixedDiv(g.cosine^^[angle], g.center^);
  baseY := -FixedDiv(g.sine^[angle], g.center^)
END R_ClearPlanes;

PROCEDURE ["C"] R_ReserveOpenings(n: INTEGER): ADDRESS;
VAR p: ADDRESS; bytes: LONGCARD;
BEGIN
  p := g.last^;
  bytes := CAST(LONGCARD,p)-CAST(LONGCARD,g.openings);
  IF bytes+VAL(LONGCARD,n*2) > 1280*64*2 THEN
    I_Error("R_StoreWallRange: no more openings"); RETURN NIL
  END;
  g.last^ := ADDADR(p,n*2);
  RETURN p
END R_ReserveOpenings;

PROCEDURE NewPlane(height, pic, level, first, last: INTEGER): Surface;
VAR p: Surface; x: INTEGER;
BEGIN
  IF used = PlaneCount THEN I_Error("R_FindPlane: no more visplanes"); RETURN NIL END;
  p := ADR(g.planes^[used]);
  INC(used);
  g.next^ := ADDADR(p, SIZE(Plane));
  p^.height := height; p^.pic := pic; p^.light := level;
  p^.first := first; p^.last := last;
  (* Columns 0 and Width+1 guard the left and right edges. *)
  IF g.width^ > Width THEN
    FOR x := 1 TO g.width^ DO edges[used-1].top[x] := 65535 END
  ELSE FOR x := 1 TO Width DO p^.top[x] := Empty END END;
  RETURN p
END NewPlane;

PROCEDURE ["C"] R_FindPlane(height, pic, light: INTEGER): Surface;
VAR i: INTEGER; p: Surface;
BEGIN
  IF pic = g.sky^ THEN height := 0; light := 0 END;
  FOR i := 0 TO used-1 DO
    p := ADR(g.planes^[i]);
    IF (p^.height = height) AND (p^.pic = pic) AND (p^.light = light) THEN RETURN p END
  END;
  IF g.width^ > Width THEN RETURN NewPlane(height,pic,light,g.width^,-1) END;
  RETURN NewPlane(height, pic, light, Width, -1)
END R_FindPlane;

PROCEDURE ["C"] R_CheckPlane(p: Surface; first, last: INTEGER): Surface;
VAR lo, hi, x: INTEGER;
BEGIN
  lo := first; hi := last;
  IF lo < p^.first THEN lo := p^.first END;
  IF hi > p^.last THEN hi := p^.last END;
  FOR x := lo TO hi DO
    IF Top(p,x+1) # 65535 THEN
      RETURN NewPlane(p^.height, p^.pic, p^.light, first, last)
    END
  END;
  IF first < p^.first THEN p^.first := first END;
  IF last > p^.last THEN p^.last := last END;
  RETURN p
END R_CheckPlane;

PROCEDURE ["C"] R_MapPlane(y, first, last: INTEGER);
VAR length, index: INTEGER; angle: CARDINAL; draw: Draw;
BEGIN
  WITH cache[y] DO
    IF height # g.distance^ THEN
      height := g.distance^;
      distance := FixedMul(height, g.slopes^[y]);
      dx := FixedMul(distance, baseX);
      dy := FixedMul(distance, baseY)
    END;
    g.dx^ := dx; g.dy^ := dy;
    length := FixedMul(distance, g.distances^[first]);
    index := distance DIV 1048576
  END;
  angle := g.angle^ + g.columns^[first];
  angle := angle DIV Fine;
  g.sx^ := g.x^ + FixedMul(g.cosine^^[angle], length);
  g.sy^ := -g.y^ - FixedMul(g.sine^[angle], length);
  IF g.fixed^ # NIL THEN g.spanLight^ := g.fixed^
  ELSE
    IF (index < 0) OR (index > 127) THEN index := 127 END;
    g.spanLight^ := g.lights^[light, index]
  END;
  g.row^ := y; g.left^ := first; g.right^ := last;
  draw := g.span^;
  draw()
END R_MapPlane;

PROCEDURE ["C"] R_MakeSpans(x, a, b, c, d: INTEGER);
BEGIN
  WHILE (a < c) AND (a <= b) DO R_MapPlane(a, start[a], x-1); INC(a) END;
  WHILE (b > d) AND (b >= a) DO R_MapPlane(b, start[b], x-1); DEC(b) END;
  WHILE (c < a) AND (c <= d) DO start[c] := x; INC(c) END;
  WHILE (d > b) AND (d >= c) DO start[d] := x; DEC(d) END
END R_MakeSpans;

PROCEDURE Sky(p: Surface);
VAR x: INTEGER; angle: CARDINAL; draw: Draw;
BEGIN
  g.step^ := g.scale^;
  IF g.detail^ # 0 THEN g.step^ := g.step^ DIV 2 END;
  g.columnLight^ := g.maps^;
  g.mid^ := g.middle^;
  FOR x := p^.first TO p^.last DO
    g.top^ := Top(p,x+1);
    g.bottom^ := Bottom(p,x+1);
    IF g.top^ <= g.bottom^ THEN
      angle := g.angle^ + g.columns^[x];
      g.column^ := x;
      g.columnSource^ := R_GetColumn(g.texture^, VAL(INTEGER, angle DIV 4194304));
      (* Keep 16 fractional bits for scaled art, at 1024 columns per turn. *)
      IF R_ArtScale() > 1 THEN R_DrawTexture(g.texture^, VAL(INTEGER, angle DIV 64))
      ELSE draw := g.skyColumn^; draw() END
    END
  END
END Sky;

PROCEDURE Flat(p: Surface);
VAR x, lump: INTEGER;
BEGIN
  lump := R_FlatLump(p^.pic);
  g.spanSource^ := W_CacheLumpNum(lump, 1);
  IF R_ArtScale() > 1 THEN R_SelectFlat(lump,g.spanSource^) END;
  g.distance^ := ABS(p^.height-g.z^);
  light := p^.light DIV 16 + g.extra^;
  IF light < 0 THEN light := 0 ELSIF light > 15 THEN light := 15 END;
  IF g.width^ > Width THEN
    edges[Index(p)].top[p^.first] := 65535;
    edges[Index(p)].top[p^.last+2] := 65535
  ELSE
    p^.top[p^.first] := Empty;
    p^.top[p^.last+2] := Empty
  END;
  FOR x := p^.first TO p^.last+1 DO
    R_MakeSpans(x, Top(p,x), Bottom(p,x), Top(p,x+1), Bottom(p,x+1))
  END;
  W_ReleaseLumpNum(lump)
END Flat;

PROCEDURE ["C"] R_DrawPlanes;
VAR i: INTEGER; p: Surface;
BEGIN
  FOR i := 0 TO used-1 DO
    p := ADR(g.planes^[i]);
    IF p^.first <= p^.last THEN
      IF p^.pic = g.sky^ THEN Sky(p) ELSE Flat(p) END
    END
  END
END R_DrawPlanes;

BEGIN
  BindPlanes(g)
END Planes.
