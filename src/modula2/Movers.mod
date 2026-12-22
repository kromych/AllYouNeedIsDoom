(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Movers;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST, size_t;
FROM MapAPI IMPORT Wall, Area, Thing, Ceiling, Platform, Roof, Lift, Ceilings, Platforms,
  View, Mover, P_FindLowestCeilingSurrounding, write,
  IntPtr, CeilingTable, PlatformTable, LevelTime, SectorAt, SideSector, Z_Malloc,
  P_AddThinker, P_RemoveThinker, P_FindSectorFromLineTag,
  P_FindHighestCeilingSurrounding, P_FindHighestFloorSurrounding,
  P_FindLowestFloorSurrounding, P_FindNextHighestFloor, T_MovePlane,
  S_StartSound, P_Random, I_Error;

CONST
  Unit = 65536; WaitTime = 3*35; LevelSpecial = 6;
  Start = 18; Stop = 19; Stone = 22;
  Crushed = 1; Past = 2;
  Lower = 0; Raise = 1; Press = 2; Crush = 3; Fast = 4; Silent = 5;
  Cycle = 0; ReturnLift = 1; Change = 2; Nearest = 3; Express = 4;
  Up = 0; Down = 1; Waiting = 2; Stopped = 3;
VAR ceilings: Ceilings; lifts: Platforms; time: IntPtr;

PROCEDURE Sound(s: Area; id: INTEGER);
BEGIN S_StartSound(CAST(Thing, ADR(s^.origin)), id) END Sound;

PROCEDURE ["C"] P_AddActiveCeiling(c: Roof);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO HIGH(ceilings^) DO
    IF ceilings^[i] = NIL THEN ceilings^[i] := c; RETURN END
  END
END P_AddActiveCeiling;

PROCEDURE ["C"] P_RemoveActiveCeiling(c: Roof);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO HIGH(ceilings^) DO
    IF ceilings^[i] = c THEN
      c^.sector^.action := NIL;
      P_RemoveThinker(c);
      ceilings^[i] := NIL;
      RETURN
    END
  END
END P_RemoveActiveCeiling;

PROCEDURE ["C"] EV_CeilingCrushStop(w: Wall): INTEGER;
VAR i, changed: INTEGER; c: Roof;
BEGIN
  changed := 0;
  FOR i := 0 TO HIGH(ceilings^) DO
    c := ceilings^[i];
    IF (c # NIL) AND (c^.tag = VAL(INTEGER, w^.tag)) AND (c^.direction # 0) THEN
      c^.saved := c^.direction;
      c^.direction := 0;
      c^.node.tick := NIL;
      changed := 1
    END
  END;
  RETURN changed
END EV_CeilingCrushStop;

PROCEDURE ["C"] P_ActivateInStasisCeiling(w: Wall);
VAR i: INTEGER; c: Roof;
BEGIN
  FOR i := 0 TO HIGH(ceilings^) DO
    c := ceilings^[i];
    IF (c # NIL) AND (c^.tag = VAL(INTEGER, w^.tag)) AND (c^.direction = 0) THEN
      c^.direction := c^.saved;
      c^.node.tick := T_MoveCeiling
    END
  END
END P_ActivateInStasisCeiling;

PROCEDURE ["C"] T_MoveCeiling(ptr: ADDRESS);
VAR c: Roof; result: INTEGER;
BEGIN
  c := ptr;
  CASE c^.direction OF
    1: result := T_MovePlane(c^.sector, c^.speed, c^.high, 0, 1, 1)
  | -1: result := T_MovePlane(c^.sector, c^.speed, c^.low, c^.crush, 1, -1)
  ELSE RETURN
  END;
  IF (time^ MOD 8 = 0) AND (c^.kind # Silent) THEN Sound(c^.sector, Stone) END;
  IF result = Past THEN
    IF c^.kind < Crush THEN P_RemoveActiveCeiling(c); RETURN END;
    IF c^.kind = Silent THEN Sound(c^.sector, Stop) END;
    IF (c^.direction < 0) AND (c^.kind # Fast) THEN c^.speed := Unit END;
    c^.direction := -c^.direction
  ELSIF (c^.direction < 0) AND (result = Crushed) THEN
    CASE c^.kind OF
      Press, Crush, Silent: c^.speed := Unit DIV 8
    ELSE
    END
  END
END T_MoveCeiling;

PROCEDURE ["C"] EV_DoCeiling(w: Wall; kind: INTEGER): INTEGER;
VAR i, added: INTEGER; s: Area; c: Roof;
BEGIN
  IF kind >= Crush THEN P_ActivateInStasisCeiling(w) END;
  added := 0;
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    IF s^.action = NIL THEN
      c := Z_Malloc(VAL(INTEGER, SIZE(Ceiling)), LevelSpecial, NIL);
      P_AddThinker(c);
      c^.node.tick := T_MoveCeiling;
      c^.sector := s; s^.action := c;
      c^.tag := s^.tag; c^.kind := kind;
      c^.crush := ORD(kind >= Crush);
      c^.speed := Unit;
      IF kind = Fast THEN c^.speed := 2 * Unit END;
      IF kind = Raise THEN
        c^.direction := 1;
        c^.high := P_FindHighestCeilingSurrounding(s)
      ELSE
        c^.direction := -1;
        IF kind >= Crush THEN c^.high := s^.ceiling END;
        c^.low := s^.floor;
        IF kind # Lower THEN INC(c^.low, 8 * Unit) END
      END;
      P_AddActiveCeiling(c);
      added := 1
    END;
    i := P_FindSectorFromLineTag(w, i)
  END;
  RETURN added
END EV_DoCeiling;

PROCEDURE ["C"] P_AddActivePlat(p: Lift);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO HIGH(lifts^) DO
    IF lifts^[i] = NIL THEN lifts^[i] := p; RETURN END
  END;
  I_Error("P_AddActivePlat: no more plats!")
END P_AddActivePlat;

PROCEDURE ["C"] P_RemoveActivePlat(p: Lift);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO HIGH(lifts^) DO
    IF lifts^[i] = p THEN
      p^.sector^.action := NIL;
      P_RemoveThinker(p);
      lifts^[i] := NIL;
      RETURN
    END
  END;
  I_Error("P_RemoveActivePlat: can't find plat!")
END P_RemoveActivePlat;

PROCEDURE ["C"] EV_StopPlat(w: Wall);
VAR i: INTEGER; p: Lift;
BEGIN
  FOR i := 0 TO HIGH(lifts^) DO
    p := lifts^[i];
    IF (p # NIL) AND (p^.tag = VAL(INTEGER, w^.tag)) AND (p^.status # Stopped) THEN
      p^.saved := p^.status;
      p^.status := Stopped;
      p^.node.tick := NIL
    END
  END
END EV_StopPlat;

PROCEDURE ["C"] P_ActivateInStasis(tag: INTEGER);
VAR i: INTEGER; p: Lift;
BEGIN
  FOR i := 0 TO HIGH(lifts^) DO
    p := lifts^[i];
    IF (p # NIL) AND (p^.tag = tag) AND (p^.status = Stopped) THEN
      p^.status := p^.saved;
      p^.node.tick := T_PlatRaise
    END
  END
END P_ActivateInStasis;

PROCEDURE ["C"] T_PlatRaise(ptr: ADDRESS);
VAR p: Lift; s: Area; result: INTEGER; finished: BOOLEAN;
BEGIN
  p := ptr; s := p^.sector;
  CASE p^.status OF
    Waiting:
      DEC(p^.count);
      IF p^.count = 0 THEN
        IF s^.floor = p^.low THEN p^.status := Up ELSE p^.status := Down END;
        Sound(s, Start)
      END;
      RETURN
  | Up:
      result := T_MovePlane(s, p^.speed, p^.high, p^.crush, 0, 1);
      IF ((p^.kind = Change) OR (p^.kind = Nearest)) AND (time^ MOD 8 = 0) THEN
        Sound(s, Stone)
      END;
      IF (result = Crushed) AND (p^.crush = 0) THEN
        p^.count := p^.wait; p^.status := Down; Sound(s, Start)
      END;
      IF result # Past THEN RETURN END
  | Down:
      IF T_MovePlane(s, p^.speed, p^.low, 0, 0, -1) # Past THEN RETURN END
  ELSE RETURN
  END;
  finished := (p^.status = Up) AND (p^.kind # Cycle);
  p^.count := p^.wait; p^.status := Waiting;
  Sound(s, Stop);
  IF finished THEN P_RemoveActivePlat(p) END
END T_PlatRaise;

PROCEDURE ["C"] EV_DoPlat(w: Wall; kind, amount: INTEGER): INTEGER;
VAR i, added: INTEGER; s, front: Area; p: Lift;
BEGIN
  IF kind = Cycle THEN P_ActivateInStasis(w^.tag) END;
  added := 0;
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    IF s^.action = NIL THEN
      p := Z_Malloc(VAL(INTEGER, SIZE(Platform)), LevelSpecial, NIL);
      P_AddThinker(p);
      p^.node.tick := T_PlatRaise;
      p^.sector := s; s^.action := p;
      p^.kind := kind; p^.tag := w^.tag; p^.crush := 0;
      IF (kind = Change) OR (kind = Nearest) THEN
        front := SideSector(w^.side1);
        s^.floorPic := front^.floorPic;
        p^.speed := Unit DIV 2; p^.wait := 0; p^.status := Up;
        IF kind = Nearest THEN
          p^.high := P_FindNextHighestFloor(s, s^.floor);
          s^.special := 0
        ELSE p^.high := s^.floor + amount * Unit
        END;
        Sound(s, Stone)
      ELSE
        p^.low := P_FindLowestFloorSurrounding(s);
        IF p^.low > s^.floor THEN p^.low := s^.floor END;
        p^.wait := WaitTime;
        IF kind = Cycle THEN
          p^.speed := Unit;
          p^.high := P_FindHighestFloorSurrounding(s);
          IF p^.high < s^.floor THEN p^.high := s^.floor END;
          p^.status := P_Random() MOD 2
        ELSE
          IF kind = Express THEN p^.speed := 8 * Unit ELSE p^.speed := 4 * Unit END;
          p^.high := s^.floor; p^.status := Down
        END;
        Sound(s, Start)
      END;
      P_AddActivePlat(p);
      added := 1
    END;
    i := P_FindSectorFromLineTag(w, i)
  END;
  RETURN added
END EV_DoPlat;

(* Vertical doors share sector ownership with lifts and ceilings. *)
CONST
  Normal = 0; Reopen = 1; Close = 2; Open = 3; Delay = 4;
  FastRaise = 5; FastOpen = 6; FastClose = 7;
  Opening = 20; Closing = 21; Oof = 34; QuickOpen = 88; QuickClose = 89;
  Blue = 0; Yellow = 1; Red = 2;
TYPE Door = RECORD
       node: Mover; kind: INTEGER; area: Area;
       top, speed, direction, wait, count: INTEGER
     END;
     DoorPtr = POINTER TO Door;
     Message = ARRAY [0..47] OF CHAR;
VAR lockedDoor, lockedObject: ARRAY [0..2] OF Message;

PROCEDURE NewDoor(s: Area; kind, direction: INTEGER): DoorPtr;
VAR d: DoorPtr;
BEGIN
  d := Z_Malloc(VAL(INTEGER, SIZE(Door)), LevelSpecial, NIL);
  P_AddThinker(d);
  s^.action := d;
  d^.node.tick := T_VerticalDoor;
  d^.kind := kind; d^.area := s; d^.direction := direction;
  IF kind >= FastRaise THEN d^.speed := 8*Unit ELSE d^.speed := 2*Unit END;
  d^.wait := 150;
  RETURN d
END NewDoor;

PROCEDURE FinishDoor(d: DoorPtr);
BEGIN d^.area^.action := NIL; P_RemoveThinker(d) END FinishDoor;

PROCEDURE ["C"] T_VerticalDoor(ptr: ADDRESS);
VAR d: DoorPtr; s: Area; result: INTEGER;
BEGIN
  d := ptr;
  s := d^.area;
  CASE d^.direction OF
    0:
      DEC(d^.count);
      IF d^.count # 0 THEN RETURN END;
      CASE d^.kind OF
        Normal: d^.direction := -1; Sound(s, Closing)
      | FastRaise: d^.direction := -1; Sound(s, QuickClose)
      | Reopen: d^.direction := 1; Sound(s, Opening)
      ELSE
      END
  | 2:
      DEC(d^.count);
      IF (d^.count = 0) AND (d^.kind = Delay) THEN
        d^.direction := 1; d^.kind := Normal; Sound(s, Opening)
      END
  | -1:
      result := T_MovePlane(s, d^.speed, s^.floor, 0, 1, -1);
      IF result = Past THEN
        CASE d^.kind OF
          FastRaise, FastClose: FinishDoor(d); Sound(s, QuickClose)
        | Normal, Close: FinishDoor(d)
        | Reopen: d^.direction := 0; d^.count := 30*35
        ELSE
        END
      ELSIF (result = Crushed) AND (d^.kind # Close) AND (d^.kind # FastClose) THEN
        d^.direction := 1; Sound(s, Opening)
      END
  | 1:
      IF T_MovePlane(s, d^.speed, d^.top, 0, 1, 1) # Past THEN RETURN END;
      CASE d^.kind OF
        FastRaise, Normal: d^.direction := 0; d^.count := d^.wait
      | Reopen, FastOpen, Open: FinishDoor(d)
      ELSE
      END
  ELSE
  END
END T_VerticalDoor;

PROCEDURE ["C"] EV_DoDoor(w: Wall; kind: INTEGER): INTEGER;
VAR i, started: INTEGER; s: Area; d: DoorPtr;
BEGIN
  started := 0;
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    IF s^.action = NIL THEN
      started := 1;
      d := NewDoor(s, kind, 1);
      IF kind = Reopen THEN d^.top := s^.ceiling
      ELSE d^.top := P_FindLowestCeilingSurrounding(s) - 4*Unit
      END;
      CASE kind OF
        FastClose: d^.direction := -1; Sound(s, QuickClose)
      | Close, Reopen: d^.direction := -1; Sound(s, Closing)
      | FastRaise, FastOpen: IF d^.top # s^.ceiling THEN Sound(s, QuickOpen) END
      | Normal, Open: IF d^.top # s^.ceiling THEN Sound(s, Opening) END
      ELSE
      END
    END;
    i := P_FindSectorFromLineTag(w, i)
  END;
  RETURN started
END EV_DoDoor;

PROCEDURE HasKey(p: View; color: INTEGER; VAR msg: Message): BOOLEAN;
BEGIN
  IF p = NIL THEN RETURN FALSE END;
  IF (p^.keys[color] # 0) OR (p^.keys[color+3] # 0) THEN RETURN TRUE END;
  p^.message := ADR(msg);
  S_StartSound(NIL, Oof);
  RETURN FALSE
END HasKey;

PROCEDURE ["C"] EV_DoLockedDoor(w: Wall; kind: INTEGER; m: Thing): INTEGER;
VAR p: View; color: INTEGER;
BEGIN
  p := m^.player;
  IF p = NIL THEN RETURN 0 END;
  CASE w^.special OF
    99, 133: color := Blue
  | 134, 135: color := Red
  | 136, 137: color := Yellow
  ELSE RETURN EV_DoDoor(w, kind)
  END;
  IF NOT HasKey(p, color, lockedObject[color]) THEN RETURN 0 END;
  RETURN EV_DoDoor(w, kind)
END EV_DoLockedDoor;

PROCEDURE ["C"] EV_VerticalDoor(w: Wall; m: Thing);
CONST Warning = "EV_VerticalDoor: Tried to close something that wasn't a door.";
VAR p: View; s: Area; d: DoorPtr; lift: Lift; kind: INTEGER; once: BOOLEAN;
    text: ARRAY [0..63] OF CHAR; rc: size_t;
BEGIN
  p := m^.player;
  CASE w^.special OF
    26, 32: IF NOT HasKey(p, Blue, lockedDoor[Blue]) THEN RETURN END
  | 27, 34: IF NOT HasKey(p, Yellow, lockedDoor[Yellow]) THEN RETURN END
  | 28, 33: IF NOT HasKey(p, Red, lockedDoor[Red]) THEN RETURN END
  ELSE
  END;
  s := SideSector(w^.side2);
  CASE w^.special OF
    31..34: kind := Open
  | 117: kind := FastRaise
  | 118: kind := FastOpen
  ELSE kind := Normal
  END;
  once := (kind = Open) OR (kind = FastOpen);
  IF (s^.action # NIL) AND NOT once THEN
    d := s^.action;
    IF d^.direction = -1 THEN d^.direction := 1
    ELSIF p # NIL THEN
      IF d^.node.tick = T_PlatRaise THEN
        lift := s^.action; lift^.wait := -1
      ELSE
        IF d^.node.tick # T_VerticalDoor THEN
          text := Warning; text[LENGTH(Warning)] := CHR(10);
          rc := write(2, text, VAL(size_t, LENGTH(Warning)+1))
        END;
        d^.direction := -1
      END
    END;
    RETURN
  END;
  IF kind >= FastRaise THEN Sound(s, QuickOpen) ELSE Sound(s, Opening) END;
  d := NewDoor(s, kind, 1);
  IF once THEN w^.special := 0 END;
  d^.top := P_FindLowestCeilingSurrounding(s) - 4*Unit
END EV_VerticalDoor;

PROCEDURE ["C"] P_SpawnDoorCloseIn30(s: Area);
VAR d: DoorPtr;
BEGIN
  d := NewDoor(s, Normal, 0);
  s^.special := 0;
  d^.count := 30*35
END P_SpawnDoorCloseIn30;

PROCEDURE ["C"] P_SpawnDoorRaiseIn5Mins(s: Area; index: INTEGER);
VAR d: DoorPtr;
BEGIN
  d := NewDoor(s, Delay, 2);
  s^.special := 0;
  d^.top := P_FindLowestCeilingSurrounding(s) - 4*Unit;
  d^.count := 5*60*35
END P_SpawnDoorRaiseIn5Mins;

BEGIN
  ceilings := CeilingTable();
  lifts := PlatformTable();
  time := LevelTime();
  lockedDoor[Blue] := "You need a blue key to open this door";
  lockedDoor[Yellow] := "You need a yellow key to open this door";
  lockedDoor[Red] := "You need a red key to open this door";
  lockedObject[Blue] := "You need a blue key to activate this object";
  lockedObject[Yellow] := "You need a yellow key to activate this object";
  lockedObject[Red] := "You need a red key to activate this object"
END Movers.
