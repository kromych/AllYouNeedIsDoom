(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Walls;
FROM SYSTEM IMPORT ADR, ADDRESS, CAST, ADDADR, BITSET32, size_t;
FROM MapAPI IMPORT R_ReserveOpenings, R_MarkPlane, R_RenderScale, R_ArtScale, R_DrawTexture, R_DrawGrate,
  Area, Side, Segment, DrawFn, DrawSeg, WallSpan, Clips, FixedMul,
  BspState, BindBsp, ViewData, BindView, WallState, BindWalls,
  R_PointToDist, R_ScaleFromGlobalAngle, R_GetColumn, R_CheckPlane, R_DrawMaskedColumn;

CONST Quarter = 40000000H; Half = 80000000H; Fine = 524288;
      Upper = 1; Lower = 0; UnpegTop = 3; UnpegBottom = 4;
TYPE
  Edge = RECORD y, step: INTEGER END;
  Layer = RECORD texture, origin: INTEGER END;
  Plane = POINTER TO RECORD
    info: ARRAY [1..5] OF INTEGER;
    top, bottom: ARRAY [0..321] OF CARDINAL8
  END;
  Ramp = POINTER TO ARRAY [0..47] OF ADDRESS;
VAR
  v: ViewData; bsp: BspState; w: WallState;
  scale, step, offset: INTEGER;
  center: CARDINAL;
  top, bottom, high, low: Edge;
  upper, lower, middle: Layer;
  masked: Clips;

PROCEDURE Min(a,b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END END Min;
PROCEDURE Max(a,b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END END Max;

PROCEDURE Light(s: Segment);
VAR level: INTEGER;
BEGIN
  level := VAL(INTEGER, s^.front^.light) DIV 16 + v.extra^;
  IF s^.v1^.y = s^.v2^.y THEN DEC(level)
  ELSIF s^.v1^.x = s^.v2^.x THEN INC(level) END;
  v.walls^ := ADR(v.scale^[Max(0, Min(15, level)),0])
END Light;

PROCEDURE Shade(factor: INTEGER);
VAR colors: Ramp; i: INTEGER;
BEGIN
  colors := v.walls^;
  i := factor DIV R_RenderScale() DIV 4096;
  IF (i < 0) OR (i > 47) THEN i := 47 END;
  w.light^ := colors^[i]
END Shade;

PROCEDURE Inverse(factor: INTEGER): INTEGER;
VAR n: CARDINAL;
BEGIN
  n := MAX(CARDINAL) DIV CAST(CARDINAL, factor);
  RETURN CAST(INTEGER, n)
END Inverse;

PROCEDURE ["C"] R_RenderMaskedSegRange(d: DrawSeg; first, last: INTEGER);
VAR s: Segment; f,b: Area; face: Side; col: ADDRESS; tex, x: INTEGER; done: INTEGER16;
BEGIN
  s := d^.line; f := s^.front; b := s^.back; face := s^.side;
  bsp.current^ := s; bsp.front^ := f; bsp.back^ := b;
  tex := w.translation^^[face^.middle];
  Light(s);
  step := d^.step;
  w.scale^ := d^.scale + (first-d^.first)*step;
  w.below^ := d^.below; w.above^ := d^.above;
  IF UnpegBottom IN s^.wall^.flags THEN
    w.mid^ := Max(f^.floor,b^.floor) + w.heights^^[tex]
  ELSE w.mid^ := Min(f^.ceiling,b^.ceiling) END;
  INC(w.mid^, face^.dy - v.z^);
  IF v.fixed^ # NIL THEN w.light^ := v.fixed^ END;
  IF R_ArtScale() = 1 THEN done := 32767 ELSE done := -1 END;
  FOR x := first TO last DO
    w.column^ := x;
    IF d^.columns^[x] # done THEN
      IF v.fixed^ = NIL THEN Shade(w.scale^) END;
      w.top^ := v.cyFrac^ - FixedMul(w.mid^, w.scale^);
      w.inverse^ := Inverse(w.scale^);
      IF R_ArtScale() = 1 THEN
        col := R_GetColumn(tex, d^.columns^[x]);
        R_DrawMaskedColumn(CAST(ADDRESS, CAST(size_t, col)-3))
      ELSE
        w.y1^ := Max(0, d^.above^[x]+1);
        w.y2^ := Min(v.height^-1, d^.below^[x]-1);
        R_DrawGrate(tex, d^.columns^[x])
      END;
      d^.columns^[x] := done
    END;
    INC(w.scale^, step)
  END;
  w.column^ := last+1
END R_RenderMaskedSegRange;

PROCEDURE Mark(p: Plane; x, first, last: INTEGER);
BEGIN
  IF first <= last THEN
    R_MarkPlane(p,x,first,last)
  END
END Mark;

PROCEDURE Draw(VAR layer: Layer; col, first, last: INTEGER);
VAR paint: DrawFn;
BEGIN
  w.y1^ := first; w.y2^ := last; w.mid^ := layer.origin;
  w.source^ := R_GetColumn(layer.texture, col DIV 65536);
  IF R_ArtScale() > 1 THEN R_DrawTexture(layer.texture,col)
  ELSE paint := v.column^; paint() END
END Draw;

PROCEDURE ["C"] R_RenderSegLoop;
VAR x, first, last, y1, y2, col, mid: INTEGER; a: CARDINAL;
BEGIN
  WHILE w.x^ < w.stop^ DO
    x := w.x^;
    first := w.ceilingClip^[x]+1; last := w.floorClip^[x]-1;
    y1 := Max((top.y+4095) DIV 4096, first);
    y2 := Min(bottom.y DIV 4096, last);
    IF w.ceiling^ # 0 THEN Mark(bsp.ceiling^, x, first, Min(y1-1, last)) END;
    IF w.floor^ # 0 THEN Mark(bsp.floor^, x, Max(y2+1, first), last) END;
    col := 0;
    IF w.textured^ # 0 THEN
      a := center + v.columns^[x];
      (* For edge-on walls the reference continues into the adjacent sine table. *)
      a := a DIV Fine;
      IF a < 4096 THEN col := v.tangent^[a] ELSE col := v.sinTable^[a-4096] END;
      col := offset-FixedMul(col, v.distance^);
      Shade(scale);
      w.column^ := x; w.inverse^ := Inverse(scale)
    END;
    IF middle.texture # 0 THEN
      Draw(middle, col, y1, y2);
      w.ceilingClip^[x] := VAL(INTEGER16, v.height^);
      w.floorClip^[x] := -1
    ELSE
      IF upper.texture # 0 THEN
        mid := Min(high.y DIV 4096, last);
        INC(high.y, high.step);
        IF mid >= y1 THEN Draw(upper, col, y1, mid) END;
        w.ceilingClip^[x] := VAL(INTEGER16, Max(mid, y1-1))
      ELSIF w.ceiling^ # 0 THEN w.ceilingClip^[x] := VAL(INTEGER16, y1-1)
      END;
      IF lower.texture # 0 THEN
        mid := Max((low.y+4095) DIV 4096, w.ceilingClip^[x]+1);
        INC(low.y, low.step);
        IF mid <= y2 THEN Draw(lower, col, mid, y2) END;
        w.floorClip^[x] := VAL(INTEGER16, Min(mid, y2+1))
      ELSIF w.floor^ # 0 THEN w.floorClip^[x] := VAL(INTEGER16, y2+1)
      END;
      IF masked # NIL THEN
        (* Scaled columns fit in 15 bits. Reserve -1 for consumed columns. *)
        IF R_ArtScale() = 1 THEN masked^[x] := VAL(INTEGER16, col DIV 65536)
        ELSE masked^[x] := VAL(INTEGER16, (col DIV (65536 DIV R_ArtScale())) MOD 32768) END
      END
    END;
    INC(scale, step);
    INC(top.y, top.step); INC(bottom.y, bottom.step);
    INC(w.x^)
  END
END R_RenderSegLoop;

(* Keep the projected columns indexed by screen x for the sprite pass. *)
PROCEDURE Reserve(first: INTEGER): Clips;
VAR p: ADDRESS;
BEGIN
  p := R_ReserveOpenings(w.stop^-first);
  RETURN CAST(ADDRESS, CAST(size_t,p)-VAL(size_t,first*2))
END Reserve;

PROCEDURE Save(src: Clips; first: INTEGER): Clips;
VAR dst: Clips; x: INTEGER;
BEGIN
  dst := Reserve(first);
  FOR x := first TO w.stop^-1 DO dst^[x] := src^[x] END;
  RETURN dst
END Save;

PROCEDURE Project(VAR e: Edge; height: INTEGER);
BEGIN
  height := height DIV 16;
  e.y := v.cyFrac^ DIV 16 - FixedMul(height, scale);
  e.step := -FixedMul(step, height)
END Project;

PROCEDURE Silhouette(d: DrawSeg; f,b: Area);
BEGIN
  d^.mask := BITSET32{};
  d^.above := NIL; d^.below := NIL;
  IF f^.floor > b^.floor THEN
    INCL(d^.mask, Lower); d^.bottom := f^.floor
  ELSIF b^.floor > v.z^ THEN
    INCL(d^.mask, Lower); d^.bottom := MAX(INTEGER)
  END;
  IF f^.ceiling < b^.ceiling THEN
    INCL(d^.mask, Upper); d^.top := f^.ceiling
  ELSIF b^.ceiling < v.z^ THEN
    INCL(d^.mask, Upper); d^.top := MIN(INTEGER)
  END;
  IF b^.ceiling <= f^.floor THEN
    d^.below := w.negOne; d^.bottom := MAX(INTEGER); INCL(d^.mask, Lower)
  END;
  IF b^.floor >= f^.ceiling THEN
    d^.above := v.heights; d^.top := MIN(INTEGER); INCL(d^.mask, Upper)
  END
END Silhouette;

PROCEDURE Surfaces(d: DrawSeg);
VAR f,b: Area; face: Side; roof, base, hi, lo: INTEGER; unpeg: BOOLEAN;
BEGIN
  f := bsp.front^; b := bsp.back^; face := w.side^;
  unpeg := UnpegBottom IN w.line^^.flags;
  roof := f^.ceiling-v.z^; base := f^.floor-v.z^;
  middle.texture := 0; upper.texture := 0; lower.texture := 0;
  masked := NIL;
  w.floor^ := 1; w.ceiling^ := 1;
  IF b = NIL THEN
    middle.texture := w.translation^^[face^.middle];
    IF unpeg THEN middle.origin := base + w.heights^^[face^.middle]
    ELSE middle.origin := roof END;
    INC(middle.origin, face^.dy);
    d^.mask := BITSET32{Upper,Lower};
    d^.above := v.heights; d^.below := w.negOne;
    d^.bottom := MAX(INTEGER); d^.top := MIN(INTEGER)
  ELSE
    Silhouette(d, f, b);
    hi := b^.ceiling-v.z^; lo := b^.floor-v.z^;
    IF (VAL(INTEGER, f^.ceilingPic) = bsp.sky^) AND (VAL(INTEGER, b^.ceilingPic) = bsp.sky^) THEN roof := hi END;
    IF (b^.ceiling > f^.floor) AND (b^.floor < f^.ceiling) AND (f^.light = b^.light) THEN
      IF (lo = base) AND (b^.floorPic = f^.floorPic) THEN w.floor^ := 0 END;
      IF (hi = roof) AND (b^.ceilingPic = f^.ceilingPic) THEN w.ceiling^ := 0 END
    END;
    IF hi < roof THEN
      upper.texture := w.translation^^[face^.top];
      IF UnpegTop IN w.line^^.flags THEN upper.origin := roof
      ELSE upper.origin := hi+w.heights^^[face^.top] END;
      INC(upper.origin, face^.dy);
      Project(high, hi)
    END;
    IF lo > base THEN
      lower.texture := w.translation^^[face^.bottom];
      IF unpeg THEN lower.origin := roof ELSE lower.origin := lo END;
      INC(lower.origin, face^.dy);
      Project(low, lo)
    END;
    IF face^.middle # 0 THEN masked := Reserve(w.x^) END
  END;
  d^.columns := masked;
  Project(top, roof); Project(bottom, base);
  IF f^.floor >= v.z^ THEN w.floor^ := 0 END;
  IF (f^.ceiling <= v.z^) AND (VAL(INTEGER, f^.ceilingPic) # bsp.sky^) THEN w.ceiling^ := 0 END;
  w.textured^ := CAST(INTEGER, CAST(BITSET32,middle.texture) + CAST(BITSET32,upper.texture)
    + CAST(BITSET32,lower.texture) + CAST(BITSET32,VAL(INTEGER, ORD(masked # NIL))))
END Surfaces;

PROCEDURE ["C"] R_StoreWallRange(first, last: INTEGER);
VAR d: DrawSeg; s: Segment; a, diff: CARDINAL; hyp: INTEGER;
BEGIN
  d := bsp.draw^;
  IF d = ADDADR(bsp.storage, 256*SIZE(WallSpan)) THEN RETURN END;
  s := bsp.current^;
  w.side^ := s^.side; w.line^ := s^.wall;
  INCL(s^.wall^.flags, 8);
  v.normal^ := CAST(CARDINAL,s^.angle) + Quarter;
  diff := v.normal^ - bsp.wallAngle^;
  a := diff;
  IF a > Half THEN a := 0 - a END;
  IF a > Quarter THEN a := Quarter END;
  hyp := R_PointToDist(s^.v1^.x, s^.v1^.y);
  v.distance^ := FixedMul(hyp, v.sinTable^[(Quarter-a) DIV Fine]);
  w.x^ := first; w.stop^ := last+1;
  d^.first := first; d^.last := last; d^.line := s;
  scale := R_ScaleFromGlobalAngle(v.angle^ + v.columns^[first]);
  d^.scale := scale; d^.finalScale := scale;
  IF last > first THEN
    d^.finalScale := R_ScaleFromGlobalAngle(v.angle^ + v.columns^[last]);
    step := (d^.finalScale-scale) / (last-first);
    d^.step := step
  END;
  Surfaces(d);
  IF w.textured^ # 0 THEN
    offset := FixedMul(hyp, v.sinTable^[a DIV Fine]);
    IF diff < Half THEN offset := -offset END;
    INC(offset, w.side^^.dx + s^.distance);
    center := Quarter + v.angle^ - v.normal^;
    IF v.fixed^ = NIL THEN Light(s) END
  END;
  IF w.ceiling^ # 0 THEN bsp.ceiling^ := R_CheckPlane(bsp.ceiling^, first, last) END;
  IF w.floor^ # 0 THEN bsp.floor^ := R_CheckPlane(bsp.floor^, first, last) END;
  R_RenderSegLoop;
  IF masked # NIL THEN
    IF NOT (Upper IN d^.mask) THEN d^.top := MIN(INTEGER) END;
    IF NOT (Lower IN d^.mask) THEN d^.bottom := MAX(INTEGER) END;
    d^.mask := BITSET32{Upper,Lower}
  END;
  IF (Upper IN d^.mask) AND (d^.above = NIL) THEN d^.above := Save(w.ceilingClip, first) END;
  IF (Lower IN d^.mask) AND (d^.below = NIL) THEN d^.below := Save(w.floorClip, first) END;
  bsp.draw^ := ADDADR(d, SIZE(WallSpan))
END R_StoreWallRange;

BEGIN BindView(v); BindBsp(bsp); BindWalls(w)
END Walls.
