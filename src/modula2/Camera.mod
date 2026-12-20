(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Camera;
FROM SYSTEM IMPORT ADDRESS, ADDADR, CAST;
FROM MapAPI IMPORT R_BeginView, R_EndView, R_RenderScale, Box, Branch, Segment, View, Leaf, Ray, ViewData, BindView,
  BranchAt, LeafAt, FixedMul, FixedDiv, SlopeDiv, putchar, R_InitData, R_InitPlanes,
  R_InitSkyMap, R_InitTranslationTables, R_InitBuffer, R_ClearClipSegs, R_ClearDrawSegs,
  R_ClearPlanes, R_ClearSprites, R_RenderBSPNode, R_DrawPlanes, R_DrawMasked, NetUpdate;

CONST Unit = 65536; Fine = 524288; Quarter = 40000000H; Half = 80000000H; South = 0C0000000H;
VAR g: ViewData;

PROCEDURE ["C"] R_AddPointToBox(x, y: INTEGER; VAR b: Box);
BEGIN
  IF x < b.left THEN b.left := x END;
  IF x > b.right THEN b.right := x END;
  IF y < b.bottom THEN b.bottom := y END;
  IF y > b.top THEN b.top := y END
END R_AddPointToBox;

PROCEDURE Side(x, y: INTEGER; VAR r: Ray): INTEGER;
VAR left, right: BOOLEAN;
BEGIN
  IF r.dx = 0 THEN
    IF x <= r.x THEN RETURN ORD(r.dy > 0) ELSE RETURN ORD(r.dy < 0) END
  ELSIF r.dy = 0 THEN
    IF y <= r.y THEN RETURN ORD(r.dx < 0) ELSE RETURN ORD(r.dx > 0) END
  END;
  DEC(x, r.x); DEC(y, r.y);
  left := (r.dy < 0) # (x < 0); right := (r.dx < 0) # (y < 0);
  IF left # right THEN RETURN ORD(left) END;
  RETURN ORD(FixedMul(y, r.dx DIV Unit) >= FixedMul(r.dy DIV Unit, x))
END Side;

PROCEDURE ["C"] R_PointOnSide(x, y: INTEGER; n: Branch): INTEGER;
BEGIN RETURN Side(x, y, n^.plane) END R_PointOnSide;

PROCEDURE ["C"] R_PointOnSegSide(x, y: INTEGER; s: Segment): INTEGER;
VAR r: Ray;
BEGIN
  r.x := s^.v1^.x; r.y := s^.v1^.y;
  r.dx := s^.v2^.x - r.x; r.dy := s^.v2^.y - r.y;
  RETURN Side(x, y, r)
END R_PointOnSegSide;

PROCEDURE ["C"] R_PointInSubsector(x, y: INTEGER): Leaf;
VAR n: Branch; i: INTEGER;
BEGIN
  IF g.nodes^ = 0 THEN RETURN LeafAt(0) END;
  i := g.nodes^-1;
  WHILE i < 32768 DO
    n := BranchAt(i);
    i := VAL(INTEGER, n^.child[R_PointOnSide(x, y, n)])
  END;
  RETURN LeafAt(i-32768)
END R_PointInSubsector;

PROCEDURE ["C"] R_PointToAngle(x, y: INTEGER): CARDINAL;
VAR a: CARDINAL; dx, dy: INTEGER;
BEGIN
  DEC(x, g.x^); DEC(y, g.y^);
  IF (x = 0) AND (y = 0) THEN RETURN 0 END;
  dx := ABS(x); dy := ABS(y);
  IF dx > dy THEN
    a := g.angles^[SlopeDiv(CAST(CARDINAL, dy), CAST(CARDINAL, dx))];
    IF x < 0 THEN
      IF y < 0 THEN RETURN Half + a ELSE RETURN Half - 1 - a END
    ELSIF y < 0 THEN RETURN 0 - a
    ELSE RETURN a END
  ELSE
    a := g.angles^[SlopeDiv(CAST(CARDINAL, dx), CAST(CARDINAL, dy))];
    IF y < 0 THEN
      IF x < 0 THEN RETURN South - 1 - a ELSE RETURN South + a END
    ELSIF x < 0 THEN RETURN Quarter + a
    ELSE RETURN Quarter - 1 - a END
  END
END R_PointToAngle;

PROCEDURE ["C"] R_PointToAngle2(x, y, tx, ty: INTEGER): CARDINAL;
BEGIN
  g.x^ := x; g.y^ := y;
  RETURN R_PointToAngle(tx, ty)
END R_PointToAngle2;

PROCEDURE ["C"] R_PointToDist(x, y: INTEGER): INTEGER;
VAR dx, dy, t: INTEGER; a: CARDINAL;
BEGIN
  dx := ABS(x-g.x^); dy := ABS(y-g.y^);
  IF dy > dx THEN t := dy; dy := dx; dx := t END;
  IF dx = 0 THEN RETURN 0 END;
  a := g.angles^[FixedDiv(dy, dx) DIV 32] + Quarter;
  RETURN FixedDiv(dx, g.sinTable^[a DIV Fine])
END R_PointToDist;

PROCEDURE Clamp(x, lo, hi: INTEGER): INTEGER;
BEGIN
  IF x < lo THEN RETURN lo ELSIF x > hi THEN RETURN hi ELSE RETURN x END
END Clamp;

PROCEDURE ["C"] R_ScaleFromGlobalAngle(a: CARDINAL): INTEGER;
VAR b, c: CARDINAL; num, den: INTEGER;
BEGIN
  b := Quarter + a - g.normal^;
  c := Quarter + a - g.angle^;
  num := FixedMul(g.projection^, g.sinTable^[b DIV Fine]);
  IF g.detail^ # 0 THEN num := num*2 END;
  den := FixedMul(g.distance^, g.sinTable^[c DIV Fine]);
  IF den <= num DIV Unit THEN RETURN 64*Unit END;
  RETURN Clamp(FixedDiv(num, den), 256, 64*Unit)
END R_ScaleFromGlobalAngle;

(* The sine and slope tables are available at load time. *)
PROCEDURE ["C"] R_InitPointToAngle;
BEGIN END R_InitPointToAngle;
PROCEDURE ["C"] R_InitTables;
BEGIN END R_InitTables;

PROCEDURE ["C"] R_InitTextureMapping;
VAR i, x, focal, t: INTEGER;
BEGIN
  focal := FixedDiv(g.cxFrac^, g.tangent^[3072]);
  FOR i := 0 TO 4095 DO
    t := g.tangent^[i];
    IF t > 2*Unit THEN x := -1
    ELSIF t < -2*Unit THEN x := g.width^+1
    ELSE x := (g.cxFrac^ - FixedMul(t, focal) + Unit-1) DIV Unit END;
    g.screen^[i] := Clamp(x, -1, g.width^+1)
  END;
  i := 0;
  FOR x := g.width^ TO 0 BY -1 DO
    WHILE g.screen^[i] > x DO INC(i) END;
    g.columns^[x] := VAL(CARDINAL, i)*Fine - Quarter
  END;
  FOR i := 0 TO 4095 DO g.screen^[i] := Clamp(g.screen^[i], 0, g.width^) END;
  g.clip^ := g.columns^[0]
END R_InitTextureMapping;

PROCEDURE Shade(light, attenuation: INTEGER): ADDRESS;
VAR level: INTEGER;
BEGIN
  level := Clamp((15-light)*4 - attenuation DIV 2, 0, 31);
  RETURN ADDADR(g.maps^, level*256)
END Shade;

PROCEDURE ["C"] R_InitLightTables;
VAR i, j, scale: INTEGER;
BEGIN
  FOR j := 0 TO 127 DO
    scale := FixedDiv(160*Unit, (j+1)*1048576) DIV 4096;
    FOR i := 0 TO 15 DO g.depth^[i,j] := Shade(i, scale) END
  END
END R_InitLightTables;

PROCEDURE ["C"] R_SetViewSize(blocks, detail: INTEGER);
BEGIN
  g.pending^ := 1; g.setBlocks^ := blocks; g.setDetail^ := detail
END R_SetViewSize;

PROCEDURE ["C"] R_ExecuteSetViewSize;
VAR i, j, dy, cosine: INTEGER;
BEGIN
  g.pending^ := 0;
  IF g.setBlocks^ = 11 THEN g.scaled^ := 320; g.height^ := 200
  ELSE
    g.scaled^ := g.setBlocks^ * 32;
    g.height^ := g.setBlocks^ * 168 DIV 80 * 8
  END;
  g.scaled^ := g.scaled^ * R_RenderScale();
  g.height^ := g.height^ * R_RenderScale();
  g.detail^ := g.setDetail^;
  IF g.detail^ = 0 THEN
    g.width^ := g.scaled^;
    g.column^ := g.normalDraw[0]; g.fuzz^ := g.normalDraw[1];
    g.translate^ := g.normalDraw[2]; g.span^ := g.normalDraw[3]
  ELSE
    g.width^ := g.scaled^ DIV 2;
    g.column^ := g.lowDraw[0]; g.fuzz^ := g.lowDraw[1];
    g.translate^ := g.lowDraw[2]; g.span^ := g.lowDraw[3]
  END;
  g.base^ := g.column^;
  g.cx^ := g.width^ DIV 2; g.cy^ := g.height^ DIV 2;
  g.cxFrac^ := g.cx^ * Unit; g.cyFrac^ := g.cy^ * Unit;
  g.projection^ := g.cxFrac^;
  R_InitBuffer(g.scaled^, g.height^);
  R_InitTextureMapping;
  g.sprite^ := g.width^ * Unit DIV 320;
  g.inverse^ := 320*Unit DIV g.width^;
  FOR i := 0 TO g.width^-1 DO
    g.heights^[i] := VAL(INTEGER16, g.height^);
    cosine := g.cosTable^^[g.columns^[i] DIV Fine];
    g.distances^[i] := FixedDiv(Unit, ABS(cosine))
  END;
  FOR i := 0 TO g.height^-1 DO
    dy := ABS((i-g.cy^)*Unit + Unit DIV 2);
    g.slopes^[i] := FixedDiv(g.scaled^ * (Unit DIV 2), dy)
  END;
  FOR i := 0 TO 15 DO
    FOR j := 0 TO 47 DO
      g.scale^[i,j] := Shade(i, j*320*R_RenderScale() DIV g.scaled^)
    END
  END
END R_ExecuteSetViewSize;

PROCEDURE ["C"] R_Init;
VAR rc: INTEGER;
BEGIN
  R_InitData; rc := putchar(46);
  R_InitPointToAngle; rc := putchar(46);
  R_InitTables; rc := putchar(46);
  R_SetViewSize(g.blocks^, g.resolution^);
  R_InitPlanes; rc := putchar(46);
  R_InitLightTables; rc := putchar(46);
  R_InitSkyMap; R_InitTranslationTables; rc := putchar(46);
  g.frames^ := 0
END R_Init;

PROCEDURE ["C"] R_SetupFrame(p: View);
VAR i: INTEGER; a: CARDINAL;
BEGIN
  g.viewer^ := p; g.x^ := p^.owner^.x; g.y^ := p^.owner^.y; g.z^ := p^.z;
  g.angle^ := p^.owner^.angle + CAST(CARDINAL, g.offset^);
  g.extra^ := p^.extra;
  a := g.angle^ DIV Fine;
  g.sine^ := g.sinTable^[a]; g.cosine^ := g.cosTable^^[a];
  g.leaves^ := 0;
  IF p^.light = 0 THEN g.fixed^ := NIL
  ELSE
    g.fixed^ := ADDADR(g.maps^, p^.light * 256);
    g.walls^ := g.bright;
    FOR i := 0 TO 47 DO g.bright^[i] := g.fixed^ END
  END;
  INC(g.frames^); INC(g.valid^)
END R_SetupFrame;

PROCEDURE ["C"] R_RenderPlayerView(p: View);
VAR enhanced: BOOLEAN;
BEGIN
  enhanced := (g.setBlocks^ >= 10) AND (g.setDetail^ = 0) AND (R_BeginView() # 0);
  IF enhanced THEN R_ExecuteSetViewSize END;
  R_SetupFrame(p);
  R_ClearClipSegs; R_ClearDrawSegs; R_ClearPlanes; R_ClearSprites;
  NetUpdate; R_RenderBSPNode(g.nodes^-1);
  NetUpdate; R_DrawPlanes;
  NetUpdate; R_DrawMasked;
  IF enhanced THEN R_EndView(g.height^); R_ExecuteSetViewSize END;
  NetUpdate
END R_RenderPlayerView;

BEGIN BindView(g)
END Camera.
