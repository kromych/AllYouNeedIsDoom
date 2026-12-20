(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Bsp;
FROM SYSTEM IMPORT ADR, CAST;
FROM MapAPI IMPORT Span, Box, Area, Segment, Side, Branch, Leaf, BspState,
  BindBsp, LeafAt, SegmentAt, BranchAt, R_PointToAngle, R_PointOnSide,
  R_StoreWallRange, R_FindPlane, R_AddSprites;

CONST Quarter = 40000000H; Half = 80000000H; Fine = 524288;
TYPE Pair = ARRAY [0..3] OF INTEGER;
     Corners = ARRAY [0..10] OF Pair;
CONST Edge = Corners {
  Pair{3,0,2,1}, Pair{3,0,2,0}, Pair{3,1,2,0}, Pair{0,0,0,0},
  Pair{2,0,2,1}, Pair{0,0,0,0}, Pair{3,1,3,0}, Pair{0,0,0,0},
  Pair{2,0,3,1}, Pair{2,1,3,1}, Pair{2,1,3,0}
};
VAR g: BspState; count: INTEGER;

PROCEDURE ["C"] R_ClearDrawSegs;
BEGIN g.draw^ := g.storage END R_ClearDrawSegs;

PROCEDURE ["C"] R_ClearClipSegs;
BEGIN
  g.ranges^[0] := Span{-2147483647, -1};
  g.ranges^[1] := Span{g.width^, 2147483647};
  count := 2;
  g.limit^ := ADR(g.ranges^[count])
END R_ClearClipSegs;

(* Draw uncovered gaps, then replace the touched posts with a single
   interval unless the wall is a window. *)
PROCEDURE Clip(first, last: INTEGER; solid: BOOLEAN);
VAR i, j, k, cursor, right: INTEGER; p: Span;
BEGIN
  i := 0;
  WHILE g.ranges^[i].last < first-1 DO INC(i) END;
  j := i; cursor := first; right := last;
  WHILE (j < count) AND (g.ranges^[j].first <= last+1) AND (cursor <= last) DO
    p := g.ranges^[j];
    IF cursor < p.first THEN R_StoreWallRange(cursor, p.first-1) END;
    INC(j);
    IF p.last >= last THEN right := p.last; cursor := last+1
    ELSE cursor := p.last+1 END
  END;
  IF cursor <= last THEN R_StoreWallRange(cursor, last) END;
  IF NOT solid THEN RETURN END;
  IF j = i THEN
    FOR k := count TO i+1 BY -1 DO g.ranges^[k] := g.ranges^[k-1] END
  ELSE
    IF g.ranges^[i].first < first THEN first := g.ranges^[i].first END;
    FOR k := j TO count-1 DO g.ranges^[i+1+k-j] := g.ranges^[k] END
  END;
  g.ranges^[i].first := first; g.ranges^[i].last := right;
  count := count+1-(j-i);
  g.limit^ := ADR(g.ranges^[count])
END Clip;

PROCEDURE ["C"] R_ClipSolidWallSegment(first, last: INTEGER);
BEGIN Clip(first, last, TRUE) END R_ClipSolidWallSegment;

PROCEDURE ["C"] R_ClipPassWallSegment(first, last: INTEGER);
BEGIN Clip(first, last, FALSE) END R_ClipPassWallSegment;

PROCEDURE Project(a, b: CARDINAL; VAR visible: Span): BOOLEAN;
VAR arc, width, delta: CARDINAL;
BEGIN
  arc := a-b; width := 2*g.clip^;
  a := a-g.angle^; b := b-g.angle^;
  delta := a+g.clip^;
  IF delta > width THEN
    IF delta-width >= arc THEN RETURN FALSE END;
    a := g.clip^
  END;
  delta := g.clip^-b;
  IF delta > width THEN
    IF delta-width >= arc THEN RETURN FALSE END;
    b := 0-g.clip^
  END;
  a := a+Quarter; b := b+Quarter;
  visible.first := g.screen^[a DIV Fine];
  visible.last := g.screen^[b DIV Fine]-1;
  RETURN visible.first <= visible.last
END Project;

PROCEDURE ["C"] R_AddLine(s: Segment);
VAR a, b, angle: CARDINAL; visible: Span; front, back: Area; face: Side;
BEGIN
  g.current^ := s;
  a := R_PointToAngle(s^.v1^.x, s^.v1^.y);
  b := R_PointToAngle(s^.v2^.x, s^.v2^.y);
  angle := a-b;
  IF angle >= Half THEN RETURN END;
  g.wallAngle^ := a;
  IF NOT Project(a, b, visible) THEN RETURN END;
  front := g.front^; back := s^.back; g.back^ := back;
  IF (back = NIL) OR (back^.ceiling <= front^.floor) OR (back^.floor >= front^.ceiling) THEN
    Clip(visible.first, visible.last, TRUE); RETURN
  END;
  face := s^.side;
  IF (back^.floor = front^.floor) AND (back^.ceiling = front^.ceiling) AND
     (back^.floorPic = front^.floorPic) AND (back^.ceilingPic = front^.ceilingPic) AND
     (back^.light = front^.light) AND (face^.middle = 0) THEN RETURN END;
  Clip(visible.first, visible.last, FALSE)
END R_AddLine;

PROCEDURE ["C"] R_CheckBBox(VAR box: Box): INTEGER;
VAR col, row, i: INTEGER; bounds, corners: Pair; a, b, arc: CARDINAL; visible: Span;
BEGIN
  IF g.x^ <= box.left THEN col := 0 ELSIF g.x^ < box.right THEN col := 1 ELSE col := 2 END;
  IF g.y^ >= box.top THEN row := 0 ELSIF g.y^ > box.bottom THEN row := 1 ELSE row := 2 END;
  IF (col = 1) AND (row = 1) THEN RETURN 1 END;
  bounds := Pair{box.top, box.bottom, box.left, box.right};
  corners := Edge[4*row+col];
  a := R_PointToAngle(bounds[corners[0]], bounds[corners[1]]);
  b := R_PointToAngle(bounds[corners[2]], bounds[corners[3]]);
  arc := a-b;
  IF arc >= Half THEN RETURN 1 END;
  IF NOT Project(a, b, visible) THEN RETURN 0 END;
  i := 0;
  WHILE g.ranges^[i].last < visible.last DO INC(i) END;
  RETURN ORD(visible.first < g.ranges^[i].first)
END R_CheckBBox;

PROCEDURE ["C"] R_Subsector(index: INTEGER);
VAR sub: Leaf; s: Area; i: INTEGER;
BEGIN
  INC(g.leaves^);
  sub := LeafAt(index);
  s := sub^.sector;
  g.front^ := s;
  g.floor^ := NIL; g.ceiling^ := NIL;
  IF s^.floor < g.z^ THEN g.floor^ := R_FindPlane(s^.floor, s^.floorPic, s^.light) END;
  IF (s^.ceiling > g.z^) OR (VAL(INTEGER, s^.ceilingPic) = g.sky^) THEN
    g.ceiling^ := R_FindPlane(s^.ceiling, s^.ceilingPic, s^.light)
  END;
  R_AddSprites(s);
  FOR i := 0 TO VAL(INTEGER, sub^.count)-1 DO R_AddLine(SegmentAt(VAL(INTEGER, sub^.first)+i)) END
END R_Subsector;

PROCEDURE ["C"] R_RenderBSPNode(index: INTEGER);
VAR n: Branch; side: INTEGER;
BEGIN
  IF index = -1 THEN R_Subsector(0); RETURN END;
  IF index >= 32768 THEN R_Subsector(index-32768); RETURN END;
  n := BranchAt(index);
  side := R_PointOnSide(g.x^, g.y^, n);
  R_RenderBSPNode(n^.child[side]);
  side := 1-side;
  IF R_CheckBBox(n^.bounds[side]) # 0 THEN R_RenderBSPNode(n^.child[side]) END
END R_RenderBSPNode;

BEGIN
  BindBsp(g)
END Bsp.
