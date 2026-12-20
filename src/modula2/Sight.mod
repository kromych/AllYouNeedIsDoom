(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Sight;
FROM SYSTEM IMPORT BITSET8, CAST;
FROM MapAPI IMPORT Thing, Ray, Wall, Area, Vertex, Leaf, Segment, Branch,
  SightState, BindSight, SectorIndex, LeafAt, SegmentAt, BranchAt, FixedMul, FixedDiv;
CONST Unit = 65536; LeafBit = 32768; TwoSided = 2;
VAR g: SightState;

PROCEDURE ["C"] P_DivlineSide(x, y: INTEGER; VAR line: Ray): INTEGER;
VAR left, right: INTEGER;
BEGIN
  IF line.dx = 0 THEN
    IF x = line.x THEN RETURN 2 END;
    IF x < line.x THEN RETURN ORD(line.dy > 0) ELSE RETURN ORD(line.dy < 0) END
  ELSIF line.dy = 0 THEN
    (* Vanilla compares x with the horizontal partition's y. *)
    IF x = line.y THEN RETURN 2 END;
    IF y <= line.y THEN RETURN ORD(line.dx < 0) ELSE RETURN ORD(line.dx > 0) END
  END;
  left := (line.dy DIV Unit) * ((x - line.x) DIV Unit);
  right := ((y - line.y) DIV Unit) * (line.dx DIV Unit);
  IF left = right THEN RETURN 2 END;
  RETURN ORD(right > left)
END P_DivlineSide;

PROCEDURE ["C"] P_InterceptVector2(VAR path, wall: Ray): INTEGER;
VAR den, num: INTEGER;
BEGIN
  den := FixedMul(wall.dy DIV 256, path.dx) - FixedMul(wall.dx DIV 256, path.dy);
  IF den = 0 THEN RETURN 0 END;
  num := FixedMul((wall.x - path.x) DIV 256, wall.dy) +
         FixedMul((path.y - wall.y) DIV 256, wall.dx);
  RETURN FixedDiv(num, den)
END P_InterceptVector2;

PROCEDURE Clear(seg: Segment): BOOLEAN;
VAR w: Wall; a, b: Vertex; wall: Ray; front, back: Area;
    top, bottom, fraction, slope: INTEGER;
BEGIN
  w := seg^.wall;
  IF w^.valid = g.valid^ THEN RETURN TRUE END;
  w^.valid := g.valid^;
  a := w^.v1; b := w^.v2;
  IF P_DivlineSide(a^.x, a^.y, g.path^) = P_DivlineSide(b^.x, b^.y, g.path^) THEN
    RETURN TRUE
  END;
  wall := Ray{a^.x, a^.y, b^.x - a^.x, b^.y - a^.y};
  IF P_DivlineSide(g.path^.x, g.path^.y, wall) = P_DivlineSide(g.x^, g.y^, wall) THEN
    RETURN TRUE
  END;
  IF (w^.back = NIL) OR NOT (TwoSided IN w^.flags) THEN RETURN FALSE END;
  front := seg^.front; back := seg^.back;
  IF (front^.floor = back^.floor) AND (front^.ceiling = back^.ceiling) THEN RETURN TRUE END;
  bottom := front^.floor; top := front^.ceiling;
  IF back^.floor > bottom THEN bottom := back^.floor END;
  IF back^.ceiling < top THEN top := back^.ceiling END;
  IF bottom >= top THEN RETURN FALSE END;
  fraction := P_InterceptVector2(g.path^, wall);
  IF front^.floor # back^.floor THEN
    slope := FixedDiv(bottom - g.eye^, fraction);
    IF slope > g.bottom^ THEN g.bottom^ := slope END
  END;
  IF front^.ceiling # back^.ceiling THEN
    slope := FixedDiv(top - g.eye^, fraction);
    IF slope < g.top^ THEN g.top^ := slope END
  END;
  RETURN g.top^ > g.bottom^
END Clear;

PROCEDURE ["C"] P_CrossSubsector(i: INTEGER): INTEGER;
VAR sub: Leaf; j: INTEGER;
BEGIN
  sub := LeafAt(i);
  FOR j := 0 TO VAL(INTEGER, sub^.count) - 1 DO
    IF NOT Clear(SegmentAt(VAL(INTEGER, sub^.first) + j)) THEN RETURN 0 END
  END;
  RETURN 1
END P_CrossSubsector;

PROCEDURE ["C"] P_CrossBSPNode(i: INTEGER): INTEGER;
VAR node: Branch; near: INTEGER;
BEGIN
  IF i = -1 THEN RETURN P_CrossSubsector(0) END;
  IF i >= LeafBit THEN RETURN P_CrossSubsector(i - LeafBit) END;
  node := BranchAt(i);
  near := P_DivlineSide(g.path^.x, g.path^.y, node^.plane) MOD 2;
  IF P_CrossBSPNode(VAL(INTEGER, node^.child[near])) = 0 THEN RETURN 0 END;
  IF near = P_DivlineSide(g.x^, g.y^, node^.plane) THEN RETURN 1 END;
  RETURN P_CrossBSPNode(VAL(INTEGER, node^.child[1 - near]))
END P_CrossBSPNode;

PROCEDURE ["C"] P_CheckSight(a, b: Thing): INTEGER;
VAR start, finish: Leaf; pair: INTEGER;
BEGIN
  start := a^.subsector; finish := b^.subsector;
  pair := SectorIndex(start^.sector) * g.sectors^ + SectorIndex(finish^.sector);
  IF (pair MOD 8) IN CAST(BITSET8, g.reject^^[pair DIV 8]) THEN
    INC(g.counts^[0]);
    RETURN 0
  END;
  INC(g.counts^[1]);
  INC(g.valid^);
  g.eye^ := a^.z + a^.height - a^.height DIV 4;
  g.top^ := b^.z + b^.height - g.eye^;
  g.bottom^ := b^.z - g.eye^;
  g.x^ := b^.x; g.y^ := b^.y;
  g.path^ := Ray{a^.x, a^.y, b^.x - a^.x, b^.y - a^.y};
  RETURN P_CrossBSPNode(g.nodes^ - 1)
END P_CheckSight;

BEGIN
  BindSight(g)
END Sight.
