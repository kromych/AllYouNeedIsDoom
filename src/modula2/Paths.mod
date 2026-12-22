(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Paths;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, CAST, BITSET32, size_t;
FROM MapAPI IMPORT Area, Thing, Wall, Box, Hit, Intersection, Vertex, Ray, Subsector,
  ThingVisitor, WallVisitor, Traverser, Globals, GridData, BindMap, BindGrid,
  FixedMul, FixedDiv, R_PointInSubsector, WallAt;

CONST
  Unit = 65536; BlockSize = 128 * Unit; NoSector = 3; NoBlockMap = 4;
  Capacity = 189; Infinity = 2147483647;
TYPE Axis = RECORD step, crossing, delta: INTEGER END;
VAR g: Globals; grid: GridData;

PROCEDURE ["C"] P_AproxDistance(dx, dy: INTEGER): INTEGER;
BEGIN
  dx := ABS(dx); dy := ABS(dy);
  IF dx < dy THEN RETURN dx + dy - dx DIV 2 END;
  RETURN dx + dy - dy DIV 2
END P_AproxDistance;

PROCEDURE ["C"] P_MakeDivline(w: Wall; VAR d: Ray);
VAR v: Vertex;
BEGIN
  v := w^.v1;
  d.x := v^.x; d.y := v^.y;
  d.dx := w^.dx; d.dy := w^.dy
END P_MakeDivline;

PROCEDURE Side(x, y: INTEGER; VAR d: Ray; partition: BOOLEAN): INTEGER;
VAR dx, dy, left, right: INTEGER;
BEGIN
  IF d.dx = 0 THEN
    IF x <= d.x THEN RETURN ORD(d.dy > 0) ELSE RETURN ORD(d.dy < 0) END
  ELSIF d.dy = 0 THEN
    IF y <= d.y THEN RETURN ORD(d.dx < 0) ELSE RETURN ORD(d.dx > 0) END
  END;
  dx := x - d.x; dy := y - d.y;
  IF partition THEN
    IF ((d.dy < 0) # (dx < 0)) # ((dy < 0) # (d.dx < 0)) THEN
      RETURN ORD((d.dy < 0) # (dx < 0))
    END;
    left := FixedMul(d.dy DIV 256, dx DIV 256);
    right := FixedMul(dy DIV 256, d.dx DIV 256)
  ELSE
    left := FixedMul(d.dy DIV Unit, dx);
    right := FixedMul(dy, d.dx DIV Unit)
  END;
  RETURN ORD(right >= left)
END Side;

PROCEDURE ["C"] P_PointOnLineSide(x, y: INTEGER; w: Wall): INTEGER;
VAR d: Ray;
BEGIN
  P_MakeDivline(w, d);
  RETURN Side(x, y, d, FALSE)
END P_PointOnLineSide;

PROCEDURE ["C"] P_PointOnDivlineSide(x, y: INTEGER; VAR d: Ray): INTEGER;
BEGIN RETURN Side(x, y, d, TRUE) END P_PointOnDivlineSide;

PROCEDURE ["C"] P_BoxOnLineSide(VAR b: Box; w: Wall): INTEGER;
VAR v: Vertex; first, last: INTEGER;
BEGIN
  v := w^.v1;
  CASE w^.slope OF
    0: first := ORD((b.top > v^.y) # (w^.dx < 0));
       last := ORD((b.bottom > v^.y) # (w^.dx < 0))
  | 1: first := ORD((b.right < v^.x) # (w^.dy < 0));
       last := ORD((b.left < v^.x) # (w^.dy < 0))
  | 2: first := P_PointOnLineSide(b.left, b.top, w);
       last := P_PointOnLineSide(b.right, b.bottom, w)
  | 3: first := P_PointOnLineSide(b.right, b.top, w);
       last := P_PointOnLineSide(b.left, b.bottom, w)
  ELSE RETURN 0
  END;
  IF first = last THEN RETURN first END;
  RETURN -1
END P_BoxOnLineSide;

PROCEDURE ["C"] P_InterceptVector(VAR path, edge: Ray): INTEGER;
VAR num, den: INTEGER;
BEGIN
  den := FixedMul(edge.dy DIV 256, path.dx) - FixedMul(edge.dx DIV 256, path.dy);
  IF den = 0 THEN RETURN 0 END;
  num := FixedMul((edge.x-path.x) DIV 256, edge.dy) +
         FixedMul((path.y-edge.y) DIV 256, edge.dx);
  RETURN FixedDiv(num, den)
END P_InterceptVector;

PROCEDURE ["C"] P_LineOpening(w: Wall);
VAR a, b: Area;
BEGIN
  IF w^.side2 = -1 THEN g.gap^ := 0; RETURN END;
  a := w^.front; b := w^.back;
  g.openTop^ := a^.ceiling;
  IF b^.ceiling < g.openTop^ THEN g.openTop^ := b^.ceiling END;
  IF a^.floor > b^.floor THEN
    g.openBottom^ := a^.floor; g.low^ := b^.floor
  ELSE
    g.openBottom^ := b^.floor; g.low^ := a^.floor
  END;
  g.gap^ := g.openTop^ - g.openBottom^
END P_LineOpening;

PROCEDURE Block(x, y: INTEGER): INTEGER;
BEGIN
  IF (x < 0) OR (y < 0) OR (x >= grid.width^) OR (y >= grid.height^) THEN RETURN -1 END;
  RETURN y * grid.width^ + x
END Block;

PROCEDURE Location(a: Thing): INTEGER;
BEGIN RETURN Block((a^.x - g.orgX^) DIV BlockSize, (a^.y - g.orgY^) DIV BlockSize) END Location;

PROCEDURE ["C"] P_UnsetThingPosition(a: Thing);
VAR i: INTEGER; leaf: Subsector;
BEGIN
  IF NOT (NoSector IN a^.flags) THEN
    IF a^.snext # NIL THEN a^.snext^.sprev := a^.sprev END;
    IF a^.sprev # NIL THEN a^.sprev^.snext := a^.snext
    ELSE leaf := a^.subsector; leaf^^.things := a^.snext END
  END;
  IF NOT (NoBlockMap IN a^.flags) THEN
    IF a^.bnext # NIL THEN a^.bnext^.bprev := a^.bprev END;
    IF a^.bprev # NIL THEN a^.bprev^.bnext := a^.bnext
    ELSE
      i := Location(a);
      IF i >= 0 THEN grid.links^^[i] := a^.bnext END
    END
  END
END P_UnsetThingPosition;

PROCEDURE ["C"] P_SetThingPosition(a: Thing);
VAR i: INTEGER; leaf: Subsector;
BEGIN
  leaf := R_PointInSubsector(a^.x, a^.y);
  a^.subsector := leaf;
  IF NOT (NoSector IN a^.flags) THEN
    a^.sprev := NIL; a^.snext := leaf^^.things;
    IF a^.snext # NIL THEN a^.snext^.sprev := a END;
    leaf^^.things := a
  END;
  IF NOT (NoBlockMap IN a^.flags) THEN
    i := Location(a);
    a^.bprev := NIL; a^.bnext := NIL;
    IF i < 0 THEN RETURN END;
    a^.bnext := grid.links^^[i];
    IF a^.bnext # NIL THEN a^.bnext^.bprev := a END;
    grid.links^^[i] := a
  END
END P_SetThingPosition;

PROCEDURE ["C"] P_BlockLinesIterator(x, y: INTEGER; visit: WallVisitor): INTEGER;
VAR i, j: INTEGER; w: Wall;
BEGIN
  i := Block(x, y);
  IF i < 0 THEN RETURN 1 END;
  j := grid.map^^[i];
  WHILE grid.lump^^[j] # -1 DO
    w := WallAt(grid.lump^^[j]);
    IF w^.valid # g.valid^ THEN
      w^.valid := g.valid^;
      IF visit(w) = 0 THEN RETURN 0 END
    END;
    INC(j)
  END;
  RETURN 1
END P_BlockLinesIterator;

PROCEDURE ["C"] P_BlockThingsIterator(x, y: INTEGER; visit: ThingVisitor): INTEGER;
VAR i: INTEGER; a: Thing;
BEGIN
  i := Block(x, y);
  IF i < 0 THEN RETURN 1 END;
  a := grid.links^^[i];
  WHILE a # NIL DO
    IF visit(a) = 0 THEN RETURN 0 END;
    a := a^.bnext
  END;
  RETURN 1
END P_BlockThingsIterator;

(* Word positions in the original DOS layout. Keep compatibility writes
   inside the variables the game actually uses. *)
PROCEDURE LegacyWord(index, value: INTEGER);
VAR i: INTEGER;
BEGIN
  CASE index OF
    3: g.low^ := value
  | 4: g.openBottom^ := value
  | 5: g.openTop^ := value
  | 6: g.gap^ := value
  | 40: grid.slope^ := value
  | 44..53:
      i := 2 * (index-44);
      grid.starts^[i] := VAL(INTEGER16, value);
      grid.starts^[i+1] := VAL(INTEGER16, value DIV Unit)
  | 55: grid.width^ := value
  | 57: g.orgX^ := value
  | 58: g.orgY^ := value
  | 60: grid.height^ := value
  ELSE
  END
END LegacyWord;

PROCEDURE Count(): INTEGER;
BEGIN
  RETURN VAL(INTEGER, (CAST(size_t, grid.next^) - CAST(size_t, grid.hits))
                     DIV VAL(size_t, SIZE(Intersection)))
END Count;

PROCEDURE Record(fraction, wall: INTEGER; obj: ADDRESS): INTEGER;
VAR i, pos: INTEGER; h: Hit;
BEGIN
  IF fraction < 0 THEN RETURN 1 END;
  i := Count();
  IF i >= Capacity THEN RETURN 0 END;
  h := grid.next^;
  h^.fraction := fraction; h^.isLine := wall; h^.obj := obj;
  IF i > 128 THEN
    pos := 3 * (i-129);
    LegacyWord(pos, fraction); LegacyWord(pos+1, wall);
    LegacyWord(pos+2, VAL(INTEGER, CAST(size_t, obj)))
  END;
  grid.next^ := ADDADR(h, SIZE(Intersection));
  RETURN 1
END Record;

PROCEDURE ["C"] PIT_AddLineIntercepts(w: Wall): INTEGER;
VAR a, b, fraction: INTEGER; v, u: Vertex; edge: Ray;
BEGIN
  WITH grid.path^ DO
    IF (dx > 16*Unit) OR (dx < -16*Unit) OR (dy > 16*Unit) OR (dy < -16*Unit) THEN
      v := w^.v1; u := w^.v2;
      a := P_PointOnDivlineSide(v^.x, v^.y, grid.path^);
      b := P_PointOnDivlineSide(u^.x, u^.y, grid.path^)
    ELSE
      a := P_PointOnLineSide(x, y, w);
      b := P_PointOnLineSide(x+dx, y+dy, w)
    END
  END;
  IF a = b THEN RETURN 1 END;
  P_MakeDivline(w, edge);
  fraction := P_InterceptVector(grid.path^, edge);
  IF (grid.early^ # 0) AND (fraction >= 0) AND (fraction < Unit) AND (w^.back = NIL)
  THEN RETURN 0 END;
  RETURN Record(fraction, 1, w)
END PIT_AddLineIntercepts;

PROCEDURE ["C"] PIT_AddThingIntercepts(a: Thing): INTEGER;
VAR edge: Ray; r, h: INTEGER;
BEGIN
  r := a^.radius;
  h := -r;
  IF ((grid.path^.dx < 0) = (grid.path^.dy < 0)) AND (grid.path^.dx # grid.path^.dy)
  THEN h := r END;
  edge.x := a^.x-r; edge.y := a^.y+h;
  edge.dx := 2*r; edge.dy := -2*h;
  IF P_PointOnDivlineSide(edge.x, edge.y, grid.path^) =
     P_PointOnDivlineSide(a^.x+r, a^.y-h, grid.path^) THEN RETURN 1 END;
  RETURN Record(P_InterceptVector(grid.path^, edge), 0, a)
END PIT_AddThingIntercepts;

PROCEDURE ["C"] P_TraverseIntercepts(visit: Traverser; limit: INTEGER): INTEGER;
VAR n, i, left, best, chosen: INTEGER;
BEGIN
  n := Count();
  FOR left := n TO 1 BY -1 DO
    best := Infinity; chosen := 0;
    FOR i := 0 TO n-1 DO
      IF grid.hits^[i].fraction < best THEN
        best := grid.hits^[i].fraction; chosen := i
      END
    END;
    IF (best > limit) OR (best = Infinity) THEN RETURN 1 END;
    IF visit(ADR(grid.hits^[chosen])) = 0 THEN RETURN 0 END;
    grid.hits^[chosen].fraction := Infinity
  END;
  RETURN 1
END P_TraverseIntercepts;

PROCEDURE Crossings(x, y, finish, dy: INTEGER; VAR axis: Axis);
VAR first, last, partial: INTEGER;
BEGIN
  first := x DIV BlockSize; last := finish DIV BlockSize;
  IF first = last THEN
    axis.step := 0; axis.delta := 256*Unit; partial := Unit
  ELSE
    partial := (x DIV 128) MOD Unit;
    IF last > first THEN axis.step := 1; partial := Unit - partial
    ELSE axis.step := -1 END;
    axis.delta := FixedDiv(dy, ABS(finish-x))
  END;
  axis.crossing := y DIV 128 + FixedMul(partial, axis.delta)
END Crossings;

PROCEDURE ["C"] P_PathTraverse(x, y, x2, y2, flags: INTEGER; visit: Traverser): INTEGER;
VAR across, down: Axis; cx, cy, i: INTEGER; mode: BITSET32;
BEGIN
  mode := CAST(BITSET32, flags);
  grid.early^ := ORD(2 IN mode)*4;
  INC(g.valid^);
  grid.next^ := ADR(grid.hits^[0]);
  IF (x - g.orgX^) MOD BlockSize = 0 THEN INC(x, Unit) END;
  IF (y - g.orgY^) MOD BlockSize = 0 THEN INC(y, Unit) END;
  grid.path^.x := x; grid.path^.y := y;
  grid.path^.dx := x2-x; grid.path^.dy := y2-y;
  DEC(x, g.orgX^); DEC(y, g.orgY^);
  DEC(x2, g.orgX^); DEC(y2, g.orgY^);
  Crossings(x, y, x2, grid.path^.dy, across);
  Crossings(y, x, y2, grid.path^.dx, down);
  cx := x DIV BlockSize; cy := y DIV BlockSize;
  i := 0; LOOP
    INC(i);
    IF (0 IN mode) AND (P_BlockLinesIterator(cx, cy, PIT_AddLineIntercepts) = 0) THEN RETURN 0 END;
    IF (1 IN mode) AND (P_BlockThingsIterator(cx, cy, PIT_AddThingIntercepts) = 0) THEN RETURN 0 END;
    IF (i = 64) OR ((cx = x2 DIV BlockSize) AND (cy = y2 DIV BlockSize)) THEN EXIT END;
    IF across.crossing DIV Unit = cy THEN
      INC(across.crossing, across.delta); INC(cx, across.step)
    ELSIF down.crossing DIV Unit = cx THEN
      INC(down.crossing, down.delta); INC(cy, down.step)
    END
  END;
  RETURN P_TraverseIntercepts(visit, Unit)
END P_PathTraverse;

BEGIN
  BindMap(g);
  BindGrid(grid)
END Paths.
