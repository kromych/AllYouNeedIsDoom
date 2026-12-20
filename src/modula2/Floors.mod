(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Floors;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST;
FROM MapAPI IMPORT Area, Wall, Floor, FloorPtr, IntPtr, Side, Thing,
  P_ChangeSector, P_RemoveThinker, P_AddThinker, P_FindSectorFromLineTag,
  P_FindHighestFloorSurrounding, P_FindLowestFloorSurrounding,
  P_FindNextHighestFloor, P_FindLowestCeilingSurrounding, LevelTime,
  SectorAt, SectorIndex, TextureHeight, getSide, twoSided, S_StartSound, Z_Malloc;

CONST
  Unit = 65536; LevelSpecial = 6; Stone = 22; Stop = 19;
  Moving = 0; Crushed = 1; Past = 2;
  Lower = 0; Lowest = 1; QuickDown = 2; Raise = 3; Nearest = 4;
  Texture = 5; Replace = 6; Step = 7; Copy = 8; Crush = 9;
  QuickUp = 10; Donut = 11; Large = 12;
VAR time: IntPtr;

PROCEDURE ["C"] T_MovePlane(s: Area; speed, dest, crush, plane, dir: INTEGER): INTEGER;
VAR height: IntPtr; old, next, blocked: INTEGER; past: BOOLEAN;
BEGIN
  IF plane = 1 THEN height := ADR(s^.ceiling) ELSE height := ADR(s^.floor) END;
  old := height^;
  next := old + dir * speed;
  IF dir < 0 THEN past := next < dest ELSE past := next > dest END;
  IF past THEN height^ := dest ELSE height^ := next END;
  blocked := P_ChangeSector(s, crush);
  IF (blocked # 0) AND (past OR (plane = 0) OR (dir < 0)) THEN
    IF past OR (crush = 0) OR ((plane = 0) AND (dir < 0)) THEN
      height^ := old;
      blocked := P_ChangeSector(s, crush)
    END;
    IF NOT past THEN RETURN Crushed END
  END;
  IF past THEN RETURN Past ELSE RETURN Moving END
END T_MovePlane;

PROCEDURE ["C"] T_MoveFloor(ptr: ADDRESS);
VAR f: FloorPtr; s: Area; result: INTEGER;
BEGIN
  f := ptr;
  s := f^.sector;
  result := T_MovePlane(s, f^.speed, f^.dest, f^.crush, 0, f^.direction);
  IF time^ MOD 8 = 0 THEN S_StartSound(CAST(Thing, ADR(s^.origin)), Stone) END;
  IF result # Past THEN RETURN END;
  s^.action := NIL;
  IF ((f^.direction = 1) AND (f^.kind = Donut)) OR
     ((f^.direction = -1) AND (f^.kind = Replace)) THEN
    s^.special := VAL(INTEGER16, f^.special);
    s^.floorPic := f^.picture
  END;
  P_RemoveThinker(f);
  S_StartSound(CAST(Thing, ADR(s^.origin)), Stop)
END T_MoveFloor;


PROCEDURE Attach(s: Area): FloorPtr;
VAR f: FloorPtr;
BEGIN
  f := Z_Malloc(VAL(INTEGER, SIZE(Floor)), LevelSpecial, NIL);
  P_AddThinker(f);
  s^.action := f;
  f^.node.tick := T_MoveFloor;
  f^.sector := s;
  f^.direction := 1;
  RETURN f
END Attach;

PROCEDURE Shortest(i, count: INTEGER): INTEGER;
VAR j, k, height, value: INTEGER; face: Side;
BEGIN
  height := MAX(INTEGER);
  FOR j := 0 TO count - 1 DO
    IF twoSided(i, j) # 0 THEN
      FOR k := 0 TO 1 DO
        face := getSide(i, j, k);
        IF face^.bottom >= 0 THEN
          value := TextureHeight(face^.bottom);
          IF value < height THEN height := value END
        END
      END
    END
  END;
  RETURN height
END Shortest;

PROCEDURE Replacement(i: INTEGER; f: FloorPtr);
VAR j: INTEGER; s: Area; face: Side;
BEGIN
  s := f^.sector;
  f^.picture := s^.floorPic;
  j := 0;
  (* Vanilla takes the next loop bound from the last sector visited. *)
  WHILE j < s^.count DO
    IF twoSided(i, j) # 0 THEN
      face := getSide(i, j, 0);
      IF face^.sector = f^.sector THEN face := getSide(i, j, 1) END;
      s := face^.sector;
      IF s^.floor = f^.dest THEN
        f^.picture := s^.floorPic;
        f^.special := s^.special;
        RETURN
      END
    END;
    INC(j)
  END
END Replacement;

PROCEDURE ["C"] EV_DoFloor(w: Wall; kind: INTEGER): INTEGER;
VAR i, added: INTEGER; s: Area; f: FloorPtr;
BEGIN
  added := 0;
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    IF s^.action = NIL THEN
      f := Attach(s);
      f^.kind := kind; f^.crush := 0; f^.speed := Unit;
      CASE kind OF
        Lower, QuickDown:
          f^.direction := -1;
          f^.dest := P_FindHighestFloorSurrounding(s);
          IF kind = QuickDown THEN
            f^.speed := Unit * 4;
            IF f^.dest # s^.floor THEN INC(f^.dest, 8 * Unit) END
          END
      | Lowest, Replace:
          f^.direction := -1;
          f^.dest := P_FindLowestFloorSurrounding(s);
          IF kind = Replace THEN Replacement(i, f) END
      | Raise, Crush:
          f^.dest := P_FindLowestCeilingSurrounding(s);
          IF f^.dest > s^.ceiling THEN f^.dest := s^.ceiling END;
          IF kind = Crush THEN f^.crush := 1; DEC(f^.dest, 8 * Unit) END
      | Nearest, QuickUp:
          f^.dest := P_FindNextHighestFloor(s, s^.floor);
          IF kind = QuickUp THEN f^.speed := Unit * 4 END
      | Step, Copy:
          f^.dest := s^.floor + 24 * Unit;
          IF kind = Copy THEN
            s^.floorPic := w^.front^.floorPic; s^.special := w^.front^.special
          END
      | Large: f^.dest := s^.floor + 512 * Unit
      | Texture: f^.dest := s^.floor + Shortest(i, s^.count)
      ELSE
      END;
      added := 1
    END;
    i := P_FindSectorFromLineTag(w, i)
  END;
  RETURN added
END EV_DoFloor;

PROCEDURE NextStep(s: Area; picture: INTEGER16; step: INTEGER; VAR height: INTEGER): Area;
VAR j: INTEGER; edge: Wall;
BEGIN
  FOR j := 0 TO s^.count - 1 DO
    edge := s^.lines^[j];
    IF (2 IN edge^.flags) AND (edge^.front = s) AND (edge^.back^.floorPic = picture) THEN
      INC(height, step);
      IF edge^.back^.action = NIL THEN RETURN edge^.back END
    END
  END;
  RETURN NIL
END NextStep;

PROCEDURE ["C"] EV_BuildStairs(w: Wall; fast: INTEGER): INTEGER;
VAR speed, step, height, i, added: INTEGER; picture: INTEGER16; s: Area; f: FloorPtr;
BEGIN
  IF fast = 0 THEN speed := Unit DIV 4; step := 8 * Unit
  ELSE speed := 4 * Unit; step := 16 * Unit
  END;
  added := 0;
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    IF s^.action = NIL THEN
      added := 1;
      picture := s^.floorPic;
      height := s^.floor + step;
      WHILE s # NIL DO
        i := SectorIndex(s);
        f := Attach(s);
        f^.speed := speed;
        f^.dest := height;
        s := NextStep(s, picture, step, height)
      END
    END;
    i := P_FindSectorFromLineTag(w, i)
  END;
  RETURN added
END EV_BuildStairs;

BEGIN
  time := LevelTime()
END Floors.
