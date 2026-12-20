(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Map;
FROM SYSTEM IMPORT BITSET32, CAST, ADDRESS;
FROM MapAPI IMPORT Thing, Wall, Area, Player, Box, Hit, Subsector, Globals, ThingVisitor,
  GroundFlag, GameMode, StateAt, IntPtr, P_MovePsprites, P_PlayerInSpecialSector,
  Node, View, ThinkerHead, SectorAt, GameVersion, P_FindSectorFromLineTag, ActorAction,
  Traverser, BindMap, LineIndex, Argument, M_CheckParmWithArgs, M_StrToInt,
  P_BlockThingsIterator, P_BlockLinesIterator, P_PathTraverse, R_PointInSubsector,
  P_PointOnLineSide, P_BoxOnLineSide, P_LineOpening, P_UnsetThingPosition,
  P_SetThingPosition, P_SetMobjState, P_DamageMobj, P_TouchSpecialThing,
  P_CrossSpecialLine, P_ShootSpecialLine, P_UseSpecialLine, P_SpawnPuff,
  P_SpawnBlood, P_SpawnMobj, P_RemoveMobj, P_SubstNullMobj, P_CheckSight,
  S_StartSound, P_Random, R_PointToAngle2, P_AproxDistance, FixedMul, FixedDiv;

CONST
  Unit = 65536; Step = 24 * Unit; Margin = 32 * Unit;
  BlockSize = 128 * Unit; Fine = 524288; HalfTurn = 80000000H;
  (* Bit positions in mobj_t.flags *)
  Special = 0; Solid = 1; Shootable = 2; DropOff = 10; PickUp = 11;
  NoClip = 12; Float = 14; Teleport = 15; Missile = 16; Dropped = 17;
  NoBlood = 19; SkullFly = 24;
  Bruiser = 15; Knight = 17; Spider = 19; Cyborg = 21;
  Blood = 38; Gibs = 895; NoWay = 81;

VAR
  g: Globals;
  mover, slider, shooter, user, bomb, source: Thing;
  flags: BITSET32;
  bounds: Box;
  tx, ty, drop, magic, crush, noFit: INTEGER;
  nearest, shootZ, aim, damage, blast: INTEGER;
  obstruction: Wall;

PROCEDURE Smaller(a, b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END END Smaller;

PROCEDURE Larger(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END END Larger;

PROCEDURE BlockX(x: INTEGER): INTEGER;
BEGIN RETURN (x - g.orgX^) DIV BlockSize END BlockX;

PROCEDURE BlockY(y: INTEGER): INTEGER;
BEGIN RETURN (y - g.orgY^) DIV BlockSize END BlockY;

PROCEDURE BeginMove(m: Thing; x, y: INTEGER);
VAR area: Area; sub: Subsector;
BEGIN
  mover := m; flags := m^.flags;
  tx := x; ty := y;
  bounds := Box{y + m^.radius, y - m^.radius, x - m^.radius, x + m^.radius};
  sub := R_PointInSubsector(x, y); area := sub^;
  g.limitingWall^ := NIL;
  g.floorZ^ := area^.floor;
  drop := area^.floor;
  g.ceilingZ^ := area^.ceiling;
  INC(g.valid^);
  g.count^ := 0
END BeginMove;

PROCEDURE Place(m: Thing; x, y: INTEGER);
BEGIN
  P_UnsetThingPosition(m);
  m^.floorZ := g.floorZ^;
  m^.ceilingZ := g.ceilingZ^;
  m^.x := x; m^.y := y;
  P_SetThingPosition(m)
END Place;

PROCEDURE Scan(visit: ThingVisitor): BOOLEAN;
VAR x, y, top, bottom, right: INTEGER;
BEGIN
  top := BlockY(bounds.top + Margin);
  bottom := BlockY(bounds.bottom - Margin);
  right := BlockX(bounds.right + Margin);
  FOR x := BlockX(bounds.left - Margin) TO right DO
    FOR y := bottom TO top DO
      IF P_BlockThingsIterator(x, y, visit) = 0 THEN RETURN FALSE END
    END
  END;
  RETURN TRUE
END Scan;

PROCEDURE Overlaps(other: Thing): BOOLEAN;
VAR reach: INTEGER;
BEGIN
  reach := other^.radius + mover^.radius;
  RETURN (other # mover) AND (ABS(other^.x - tx) < reach) AND (ABS(other^.y - ty) < reach)
END Overlaps;

PROCEDURE Stomp(other: Thing): INTEGER;
BEGIN
  IF NOT (Shootable IN other^.flags) OR NOT Overlaps(other) THEN RETURN 1 END;
  IF (mover^.player = NIL) AND (g.map^ # 30) THEN RETURN 0 END;
  P_DamageMobj(other, mover, mover, 10000);
  RETURN 1
END Stomp;

PROCEDURE ["C"] P_TeleportMove(m: Thing; x, y: INTEGER): INTEGER;
BEGIN
  BeginMove(m, x, y);
  IF NOT Scan(Stomp) THEN RETURN 0 END;
  Place(m, x, y);
  RETURN 1
END P_TeleportMove;

(* Simulate the original eight-entry array's spill into adjacent DOS data. *)
PROCEDURE Overrun(w: Wall);
VAR p, address, ignored: INTEGER;
BEGIN
  IF magic = 0 THEN
    p := M_CheckParmWithArgs("-spechit", 1);
    IF p > 0 THEN ignored := M_StrToInt(Argument(p+1), magic)
    ELSE magic := 01C09C98H
    END
  END;
  address := magic + LineIndex(w) * 62;
  CASE g.count^ OF
    9: bounds.top := address
  | 10: bounds.bottom := address
  | 11: bounds.left := address
  | 12: bounds.right := address
  | 13: crush := address
  | 14: noFit := address
  ELSE
  END
END Overrun;

PROCEDURE CheckWall(w: Wall): INTEGER;
BEGIN
  IF (bounds.right <= w^.bounds.left) OR (bounds.left >= w^.bounds.right) OR
     (bounds.top <= w^.bounds.bottom) OR (bounds.bottom >= w^.bounds.top) OR
     (P_BoxOnLineSide(bounds, w) # -1) THEN RETURN 1 END;
  IF w^.back = NIL THEN RETURN 0 END;
  IF NOT (Missile IN mover^.flags) THEN
    IF (0 IN w^.flags) OR ((mover^.player = NIL) AND (1 IN w^.flags)) THEN RETURN 0 END
  END;
  P_LineOpening(w);
  IF g.openTop^ < g.ceilingZ^ THEN
    g.ceilingZ^ := g.openTop^;
    g.limitingWall^ := w
  END;
  g.floorZ^ := Larger(g.floorZ^, g.openBottom^);
  drop := Smaller(drop, g.low^);
  IF w^.special # 0 THEN
    g.specials^[g.count^] := w;
    INC(g.count^);
    IF g.count^ > 8 THEN Overrun(w) END
  END;
  RETURN 1
END CheckWall;

PROCEDURE SameSpecies(a, b: INTEGER): BOOLEAN;
BEGIN
  RETURN (a = b) OR ((a = Knight) AND (b = Bruiser)) OR ((a = Bruiser) AND (b = Knight))
END SameSpecies;

PROCEDURE CheckThing(other: Thing): INTEGER;
VAR solid: BOOLEAN; owner: Thing; ignored: INTEGER;
BEGIN
  IF (other^.flags * BITSET32{Solid, Special, Shootable} = BITSET32{}) OR
     NOT Overlaps(other) THEN RETURN 1 END;
  IF SkullFly IN mover^.flags THEN
    P_DamageMobj(other, mover, mover, (1 + P_Random() MOD 8) * mover^.stats^.damage);
    EXCL(mover^.flags, SkullFly);
    mover^.mx := 0; mover^.my := 0; mover^.mz := 0;
    ignored := P_SetMobjState(mover, mover^.stats^.spawn);
    RETURN 0
  END;
  solid := Solid IN other^.flags;
  IF Missile IN mover^.flags THEN
    IF (mover^.z > other^.z + other^.height) OR (mover^.z + mover^.height < other^.z)
    THEN RETURN 1 END;
    owner := mover^.target;
    IF owner = other THEN RETURN 1 END;
    IF (owner # NIL) AND (other^.kind # 0) AND SameSpecies(owner^.kind, other^.kind)
    THEN RETURN 0 END;
    IF Shootable IN other^.flags THEN
      P_DamageMobj(other, mover, owner, (1 + P_Random() MOD 8) * mover^.stats^.damage);
      RETURN 0
    END
  ELSIF (Special IN other^.flags) AND (PickUp IN flags) THEN
    P_TouchSpecialThing(other, mover)
  END;
  IF solid THEN RETURN 0 ELSE RETURN 1 END
END CheckThing;

PROCEDURE ["C"] P_CheckPosition(m: Thing; x, y: INTEGER): INTEGER;
VAR bx, by, top, bottom: INTEGER;
BEGIN
  BeginMove(m, x, y);
  IF NoClip IN flags THEN RETURN 1 END;
  IF NOT Scan(CheckThing) THEN RETURN 0 END;
  bottom := BlockY(bounds.bottom); top := BlockY(bounds.top);
  FOR bx := BlockX(bounds.left) TO BlockX(bounds.right) DO
    FOR by := bottom TO top DO
      IF P_BlockLinesIterator(bx, by, CheckWall) = 0 THEN RETURN 0 END
    END
  END;
  RETURN 1
END P_CheckPosition;

PROCEDURE ["C"] P_TryMove(m: Thing; x, y: INTEGER): INTEGER;
VAR oldX, oldY, before: INTEGER; w: Wall;
BEGIN
  g.floatOK^ := 0;
  IF P_CheckPosition(m, x, y) = 0 THEN RETURN 0 END;
  IF NOT (NoClip IN m^.flags) THEN
    IF g.ceilingZ^ - g.floorZ^ < m^.height THEN RETURN 0 END;
    g.floatOK^ := 1;
    IF NOT (Teleport IN m^.flags) AND
       ((g.ceilingZ^ - m^.z < m^.height) OR (g.floorZ^ - m^.z > Step)) THEN RETURN 0 END;
    IF (m^.flags * BITSET32{DropOff, Float} = BITSET32{}) AND (g.floorZ^ - drop > Step)
    THEN RETURN 0 END
  END;
  oldX := m^.x; oldY := m^.y;
  Place(m, x, y);
  IF m^.flags * BITSET32{Teleport, NoClip} = BITSET32{} THEN
    WHILE g.count^ > 0 DO
      DEC(g.count^);
      w := g.specials^[g.count^];
      before := P_PointOnLineSide(oldX, oldY, w);
      IF (before # P_PointOnLineSide(m^.x, m^.y, w)) AND (w^.special # 0) THEN
        P_CrossSpecialLine(LineIndex(w), before, m)
      END
    END;
    g.count^ := -1
  END;
  RETURN 1
END P_TryMove;

PROCEDURE ["C"] P_ThingHeightClip(m: Thing): INTEGER;
VAR onFloor: BOOLEAN; ignored: INTEGER;
BEGIN
  onFloor := m^.z = m^.floorZ;
  ignored := P_CheckPosition(m, m^.x, m^.y);
  m^.floorZ := g.floorZ^;
  m^.ceilingZ := g.ceilingZ^;
  IF onFloor THEN m^.z := m^.floorZ
  ELSIF m^.z + m^.height > m^.ceilingZ THEN m^.z := m^.ceilingZ - m^.height
  END;
  IF m^.ceilingZ - m^.floorZ < m^.height THEN RETURN 0 ELSE RETURN 1 END
END P_ThingHeightClip;

(* Wall sliding. Probe the three leading corners and keep the nearest hit. *)
PROCEDURE SlideHit(hit: Hit): INTEGER;
VAR w: Wall;
BEGIN
  w := hit^.obj;
  IF NOT (2 IN w^.flags) THEN
    IF P_PointOnLineSide(slider^.x, slider^.y, w) # 0 THEN RETURN 1 END
  ELSE
    P_LineOpening(w);
    IF (g.gap^ >= slider^.height) AND (g.openTop^ - slider^.z >= slider^.height)
       AND (g.openBottom^ - slider^.z <= Step) THEN RETURN 1 END
  END;
  IF hit^.fraction < nearest THEN nearest := hit^.fraction; obstruction := w END;
  RETURN 0
END SlideHit;

PROCEDURE Probe(x, y: INTEGER);
VAR ignored: INTEGER;
BEGIN
  ignored := P_PathTraverse(x, y, x + slider^.mx, y + slider^.my, 1, SlideHit)
END Probe;

PROCEDURE Cos(a: CARDINAL): INTEGER;
BEGIN RETURN g.sine^[a + 2048] END Cos;

PROCEDURE Project(m: Thing; w: Wall; dx, dy: INTEGER);
VAR along, delta: CARDINAL; length: INTEGER;
BEGIN
  CASE w^.slope OF
    0: m^.mx := dx; m^.my := 0
  | 1: m^.mx := 0; m^.my := dy
  ELSE
    along := R_PointToAngle2(0, 0, w^.dx, w^.dy);
    IF P_PointOnLineSide(m^.x, m^.y, w) = 1 THEN INC(along, HalfTurn) END;
    delta := R_PointToAngle2(0, 0, dx, dy) - along;
    IF delta > HalfTurn THEN INC(delta, HalfTurn) END;
    along := along DIV Fine;
    length := FixedMul(P_AproxDistance(dx, dy), Cos(delta DIV Fine));
    m^.mx := FixedMul(length, Cos(along));
    m^.my := FixedMul(length, g.sine^[along])
  END
END Project;

PROCEDURE ["C"] P_SlideMove(m: Thing);
VAR rx, ry, advance, rest, attempt, ignored: INTEGER;
BEGIN
  slider := m;
  attempt := 0;
  LOOP
    IF attempt = 2 THEN EXIT END;
    INC(attempt);
    rx := m^.radius; ry := rx;
    IF m^.mx <= 0 THEN rx := -rx END;
    IF m^.my <= 0 THEN ry := -ry END;
    nearest := Unit + 1;
    Probe(m^.x + rx, m^.y + ry);
    Probe(m^.x - rx, m^.y + ry);
    Probe(m^.x + rx, m^.y - ry);
    IF nearest = Unit + 1 THEN EXIT END;
    advance := nearest - 800H;
    IF (advance > 0) AND (P_TryMove(m, m^.x + FixedMul(m^.mx, advance),
                                      m^.y + FixedMul(m^.my, advance)) = 0) THEN EXIT END;
    rest := Smaller(Unit, Unit - nearest);
    IF rest <= 0 THEN RETURN END;
    Project(m, obstruction, FixedMul(m^.mx, rest), FixedMul(m^.my, rest));
    IF P_TryMove(m, m^.x + m^.mx, m^.y + m^.my) # 0 THEN RETURN END
  END;
  IF P_TryMove(m, m^.x, m^.y + m^.my) = 0 THEN
    ignored := P_TryMove(m, m^.x + m^.mx, m^.y)
  END
END P_SlideMove;

PROCEDURE FloorChanges(w: Wall): BOOLEAN;
BEGIN RETURN (w^.back = NIL) OR (w^.front^.floor # w^.back^.floor) END FloorChanges;

PROCEDURE CeilingChanges(w: Wall): BOOLEAN;
BEGIN RETURN (w^.back = NIL) OR (w^.front^.ceiling # w^.back^.ceiling) END CeilingChanges;

PROCEDURE AimHit(hit: Hit): INTEGER;
VAR w: Wall; m: Thing; dist, top, bottom: INTEGER;
BEGIN
  dist := FixedMul(g.reach^, hit^.fraction);
  IF hit^.isLine # 0 THEN
    w := hit^.obj;
    IF NOT (2 IN w^.flags) THEN RETURN 0 END;
    P_LineOpening(w);
    IF g.openBottom^ >= g.openTop^ THEN RETURN 0 END;
    IF FloorChanges(w) THEN
      g.bottomSlope^ := Larger(g.bottomSlope^, FixedDiv(g.openBottom^ - shootZ, dist))
    END;
    IF CeilingChanges(w) THEN
      g.topSlope^ := Smaller(g.topSlope^, FixedDiv(g.openTop^ - shootZ, dist))
    END;
    IF g.topSlope^ <= g.bottomSlope^ THEN RETURN 0 ELSE RETURN 1 END
  END;
  m := hit^.obj;
  IF (m = shooter) OR NOT (Shootable IN m^.flags) THEN RETURN 1 END;
  top := FixedDiv(m^.z + m^.height - shootZ, dist);
  IF top < g.bottomSlope^ THEN RETURN 1 END;
  bottom := FixedDiv(m^.z - shootZ, dist);
  IF bottom > g.topSlope^ THEN RETURN 1 END;
  aim := (Smaller(top, g.topSlope^) + Larger(bottom, g.bottomSlope^)) / 2;
  g.target^ := m;
  RETURN 0
END AimHit;

PROCEDURE Passes(w: Wall; dist: INTEGER): BOOLEAN;
BEGIN
  IF NOT (2 IN w^.flags) THEN RETURN FALSE END;
  P_LineOpening(w);
  IF FloorChanges(w) AND (FixedDiv(g.openBottom^ - shootZ, dist) > aim) THEN RETURN FALSE END;
  IF CeilingChanges(w) AND (FixedDiv(g.openTop^ - shootZ, dist) < aim) THEN RETURN FALSE END;
  RETURN TRUE
END Passes;

PROCEDURE ShootHit(hit: Hit): INTEGER;
VAR w: Wall; m: Thing; dist, fraction, x, y, z: INTEGER;
BEGIN
  dist := FixedMul(g.reach^, hit^.fraction);
  IF hit^.isLine # 0 THEN
    w := hit^.obj;
    IF w^.special # 0 THEN P_ShootSpecialLine(shooter, w) END;
    IF Passes(w, dist) THEN RETURN 1 END;
    fraction := hit^.fraction - FixedDiv(4 * Unit, g.reach^)
  ELSE
    m := hit^.obj;
    IF (m = shooter) OR NOT (Shootable IN m^.flags) THEN RETURN 1 END;
    IF (FixedDiv(m^.z + m^.height - shootZ, dist) < aim) OR
       (FixedDiv(m^.z - shootZ, dist) > aim) THEN RETURN 1 END;
    fraction := hit^.fraction - FixedDiv(10 * Unit, g.reach^)
  END;
  x := g.trace^.x + FixedMul(g.trace^.dx, fraction);
  y := g.trace^.y + FixedMul(g.trace^.dy, fraction);
  z := shootZ + FixedMul(aim, FixedMul(fraction, g.reach^));
  IF hit^.isLine # 0 THEN
    IF VAL(INTEGER, w^.front^.ceilingPic) = g.sky^ THEN
      IF z > w^.front^.ceiling THEN RETURN 0 END;
      IF (w^.back # NIL) AND (VAL(INTEGER, w^.back^.ceilingPic) = g.sky^) THEN RETURN 0 END
    END;
    P_SpawnPuff(x, y, z)
  ELSE
    IF NoBlood IN m^.flags THEN P_SpawnPuff(x, y, z)
    ELSE P_SpawnBlood(x, y, z, damage)
    END;
    IF damage # 0 THEN P_DamageMobj(m, shooter, shooter, damage) END
  END;
  RETURN 0
END ShootHit;

PROCEDURE Fire(m: Thing; angle: CARDINAL; reach: INTEGER; visit: Traverser);
VAR x, y, ignored: INTEGER;
BEGIN
  angle := angle DIV Fine;
  shooter := m;
  shootZ := m^.z + m^.height DIV 2 + 8*Unit;
  g.reach^ := reach;
  x := m^.x + (reach DIV Unit)*Cos(angle);
  y := m^.y + (reach DIV Unit)*g.sine^[angle];
  ignored := P_PathTraverse(m^.x, m^.y, x, y, 3, visit)
END Fire;

PROCEDURE ["C"] P_AimLineAttack(m: Thing; angle: CARDINAL; reach: INTEGER): INTEGER;
BEGIN
  g.topSlope^ := 100*Unit DIV 160;
  g.bottomSlope^ := -g.topSlope^;
  g.target^ := NIL;
  Fire(P_SubstNullMobj(m), angle, reach, AimHit);
  IF g.target^ = NIL THEN RETURN 0 ELSE RETURN aim END
END P_AimLineAttack;

PROCEDURE ["C"] P_LineAttack(m: Thing; angle: CARDINAL; reach, slope, power: INTEGER);
BEGIN
  aim := slope;
  damage := power;
  Fire(m, angle, reach, ShootHit)
END P_LineAttack;

PROCEDURE UseHit(hit: Hit): INTEGER;
VAR w: Wall; ignored: INTEGER;
BEGIN
  w := hit^.obj;
  IF w^.special = 0 THEN
    P_LineOpening(w);
    IF g.gap^ > 0 THEN RETURN 1 END;
    S_StartSound(user, NoWay)
  ELSE
    ignored := P_UseSpecialLine(user, w, P_PointOnLineSide(user^.x, user^.y, w))
  END;
  RETURN 0
END UseHit;

PROCEDURE ["C"] P_UseLines(p: Player);
VAR a: CARDINAL; ignored: INTEGER;
BEGIN
  user := p^;
  a := user^.angle DIV Fine;
  ignored := P_PathTraverse(user^.x, user^.y,
    user^.x + 64*Cos(a), user^.y + 64*g.sine^[a], 1, UseHit)
END P_UseLines;

PROCEDURE BlastHit(m: Thing): INTEGER;
VAR d: INTEGER;
BEGIN
  IF NOT (Shootable IN m^.flags) OR (m^.kind = Cyborg) OR (m^.kind = Spider) THEN RETURN 1 END;
  d := Larger(ABS(m^.x - bomb^.x), ABS(m^.y - bomb^.y));
  d := Larger(0, (d - m^.radius) DIV Unit);
  IF (d < blast) AND (P_CheckSight(m, bomb) # 0) THEN P_DamageMobj(m, bomb, source, blast - d) END;
  RETURN 1
END BlastHit;

PROCEDURE ["C"] P_RadiusAttack(spot, owner: Thing; amount: INTEGER);
VAR d, x, y, left, right, ignored: INTEGER;
BEGIN
  bomb := spot; source := owner; blast := amount;
  d := amount * Unit;
  left := BlockX(spot^.x - d); right := BlockX(spot^.x + d);
  FOR y := BlockY(spot^.y - d) TO BlockY(spot^.y + d) DO
    FOR x := left TO right DO ignored := P_BlockThingsIterator(x, y, BlastHit) END
  END
END P_RadiusAttack;

PROCEDURE Scatter(): INTEGER;
VAR first: INTEGER;
BEGIN first := P_Random(); RETURN (first - P_Random()) * 4096 END Scatter;

PROCEDURE ChangeHit(m: Thing): INTEGER;
VAR spray: Thing; ignored: INTEGER;
BEGIN
  IF P_ThingHeightClip(m) # 0 THEN RETURN 1 END;
  IF m^.health <= 0 THEN
    ignored := P_SetMobjState(m, Gibs);
    EXCL(m^.flags, Solid);
    m^.height := 0; m^.radius := 0
  ELSIF Dropped IN m^.flags THEN
    P_RemoveMobj(m)
  ELSIF Shootable IN m^.flags THEN
    noFit := 1;
    IF (crush # 0) AND (g.time^ MOD 4 = 0) THEN
      P_DamageMobj(m, NIL, NIL, 10);
      spray := P_SpawnMobj(m^.x, m^.y, m^.z + m^.height / 2, Blood);
      spray^.mx := Scatter();
      spray^.my := Scatter()
    END
  END;
  RETURN 1
END ChangeHit;

PROCEDURE ["C"] P_ChangeSector(s: Area; crunch: INTEGER): INTEGER;
VAR x, y, ignored: INTEGER;
BEGIN
  noFit := 0; crush := crunch;
  FOR x := s^.blocks.left TO s^.blocks.right DO
    FOR y := s^.blocks.bottom TO s^.blocks.top DO
      ignored := P_BlockThingsIterator(x, y, ChangeHit)
    END
  END;
  RETURN noFit
END P_ChangeSector;
(* p_telept. Final Doom's first release keeps the incoming height. *)
PROCEDURE Arrive(m, dest: Thing): INTEGER;
CONST Final = 7; Fog = 39; TeleportSound = 35;
VAR x, y, z, a: INTEGER; p: View;
BEGIN
  x := m^.x; y := m^.y; z := m^.z;
  IF P_TeleportMove(m, dest^.x, dest^.y) = 0 THEN RETURN 0 END;
  IF GameVersion() # Final THEN m^.z := m^.floorZ END;
  p := m^.player;
  IF p # NIL THEN p^.z := m^.z + p^.height END;
  S_StartSound(P_SpawnMobj(x, y, z, Fog), TeleportSound);
  a := VAL(INTEGER, dest^.angle DIV Fine);
  x := dest^.x + 20 * g.sine^[a + 2048];
  y := dest^.y + 20 * g.sine^[a];
  S_StartSound(P_SpawnMobj(x, y, m^.z, Fog), TeleportSound);
  IF p # NIL THEN m^.reaction := 18 END;
  m^.angle := dest^.angle;
  m^.mx := 0; m^.my := 0; m^.mz := 0;
  RETURN 1
END Arrive;

PROCEDURE ["C"] EV_Teleport(w: Wall; side: INTEGER; m: Thing): INTEGER;
CONST Destination = 41;
VAR head, t: Node; i: INTEGER; dest: Thing; sub: Subsector;
    tickActor: ADDRESS;
BEGIN
  IF (Missile IN m^.flags) OR (side = 1) THEN RETURN 0 END;
  head := ThinkerHead();
  tickActor := ActorAction();
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    t := head^.next;
    WHILE t # head DO
      IF t^.action = tickActor THEN
        dest := CAST(Thing, t);
        IF dest^.kind = Destination THEN
          sub := dest^.subsector;
          IF sub^ = SectorAt(i) THEN RETURN Arrive(m, dest) END
        END
      END;
      t := t^.next
    END;
    i := P_FindSectorFromLineTag(w, i)
  END;
  RETURN 0
END EV_Teleport;


(* Player commands, view bobbing, weapon selection and power timers. *)
CONST
  Eye = 41*Unit; QuarterTurn = 40000000H; FiveDegrees = 40000000H DIV 18;
  Idle = 149; Running = 150;
  JustAttacked = 7; Shadow = 18;
  Fist = 0; Shotgun = 2; Plasma = 5; BFG = 6; Saw = 7; Double = 8;
  Invulnerable = 0; Strength = 1; Invisible = 2; Suit = 3; Infrared = 5;
VAR ground: IntPtr;

PROCEDURE ["C"] P_Thrust(p: View; dir: CARDINAL; amount: INTEGER);
VAR a: CARDINAL; m: Thing;
BEGIN
  m := p^.owner;
  a := dir DIV Fine;
  INC(m^.mx, FixedMul(amount, Cos(a)));
  INC(m^.my, FixedMul(amount, g.sine^[a]))
END P_Thrust;

PROCEDURE ["C"] P_CalcHeight(p: View);
VAR m: Thing; speed, a, swing: INTEGER;
BEGIN
  m := p^.owner;
  speed := FixedMul(m^.mx, m^.mx) + FixedMul(m^.my, m^.my);
  p^.bob := Smaller(speed DIV 4, 16 * Unit);
  IF (2 IN p^.cheats) OR (ground^ = 0) THEN
    p^.z := m^.z + p^.height;
    RETURN
  END;
  a := (409 * g.time^) MOD 8192;
  swing := FixedMul(p^.bob / 2, g.sine^[a]);
  IF p^.state = 0 THEN
    INC(p^.height, p^.delta);
    IF p^.height > Eye THEN p^.height := Eye; p^.delta := 0 END;
    IF p^.height < Eye DIV 2 THEN
      p^.height := Eye DIV 2;
      IF p^.delta <= 0 THEN p^.delta := 1 END
    END;
    IF p^.delta # 0 THEN
      INC(p^.delta, Unit DIV 4);
      IF p^.delta = 0 THEN p^.delta := 1 END
    END
  END;
  p^.z := Smaller(m^.z + p^.height + swing, m^.ceilingZ - 4*Unit)
END P_CalcHeight;

PROCEDURE ["C"] P_MovePlayer(p: View);
VAR m: Thing; forward, side, result: INTEGER;
BEGIN
  m := p^.owner;
  forward := p^.cmd.forward;
  side := p^.cmd.side;
  INC(m^.angle, VAL(CARDINAL, p^.cmd.turn) * 65536);
  ground^ := ORD(m^.z <= m^.floorZ);
  IF ground^ # 0 THEN
    IF forward # 0 THEN P_Thrust(p, m^.angle, forward*2048) END;
    IF side # 0 THEN P_Thrust(p, m^.angle - QuarterTurn, side*2048) END
  END;
  IF ((forward # 0) OR (side # 0)) AND (m^.state = StateAt(Idle)) THEN
    result := P_SetMobjState(m, Running)
  END
END P_MovePlayer;

PROCEDURE ["C"] P_DeathThink(p: View);
VAR m, enemy: Thing; angle, delta: CARDINAL; fade: BOOLEAN;
BEGIN
  P_MovePsprites(p);
  m := p^.owner;
  p^.height := Larger(6*Unit, p^.height-Unit);
  p^.delta := 0;
  ground^ := ORD(m^.z <= m^.floorZ);
  P_CalcHeight(p);
  fade := TRUE;
  enemy := p^.attacker;
  IF (enemy # NIL) AND (enemy # m) THEN
    angle := R_PointToAngle2(m^.x, m^.y, enemy^.x, enemy^.y);
    delta := angle - m^.angle;
    IF (delta < FiveDegrees) OR (delta > 0FFFFFFFFH - FiveDegrees + 1) THEN
      m^.angle := angle
    ELSE
      fade := FALSE;
      IF delta < HalfTurn THEN INC(m^.angle, FiveDegrees)
      ELSE DEC(m^.angle, FiveDegrees)
      END
    END
  END;
  IF fade AND (p^.damage # 0) THEN DEC(p^.damage) END;
  IF ODD(p^.cmd.buttons DIV 2) THEN p^.state := 2 END
END P_DeathThink;

PROCEDURE SelectWeapon(p: View);
VAR w, mode: INTEGER;
BEGIN
  w := VAL(INTEGER, p^.cmd.buttons) DIV 8 MOD 8;
  mode := GameMode();
  IF (w = Fist) AND (p^.owned[Saw] # 0) AND
      NOT ((p^.ready = Saw) AND (p^.powers[Strength] # 0)) THEN w := Saw END;
  IF (mode = 2) AND (w = Shotgun) AND (p^.owned[Double] # 0) AND
     (p^.ready # Double) THEN w := Double END;
  IF (mode = 0) AND ((w = Plasma) OR (w = BFG)) THEN RETURN END;
  IF (p^.owned[w] # 0) AND (p^.ready # w) THEN p^.pending := w END
END SelectWeapon;

PROCEDURE CountDown(VAR n: INTEGER);
BEGIN IF n # 0 THEN DEC(n) END END CountDown;

PROCEDURE Powers(p: View);
VAR remaining, color: INTEGER;
BEGIN
  IF p^.powers[Strength] # 0 THEN INC(p^.powers[Strength]) END;
  CountDown(p^.powers[Invulnerable]);
  IF p^.powers[Invisible] # 0 THEN
    DEC(p^.powers[Invisible]);
    IF p^.powers[Invisible] = 0 THEN EXCL(p^.owner^.flags, Shadow) END
  END;
  CountDown(p^.powers[Infrared]);
  CountDown(p^.powers[Suit]);
  CountDown(p^.damage);
  CountDown(p^.bonus);
  remaining := p^.powers[Invulnerable]; color := 32;
  IF remaining = 0 THEN remaining := p^.powers[Infrared]; color := 1 END;
  IF (remaining > 128) OR ODD(remaining DIV 8) THEN p^.light := color
  ELSE p^.light := 0
  END
END Powers;

PROCEDURE ["C"] P_PlayerThink(p: View);
VAR m: Thing; sub: Subsector;
BEGIN
  m := p^.owner;
  IF 0 IN p^.cheats THEN INCL(m^.flags, NoClip) ELSE EXCL(m^.flags, NoClip) END;
  IF JustAttacked IN m^.flags THEN
    p^.cmd.turn := 0; p^.cmd.forward := 100; p^.cmd.side := 0;
    EXCL(m^.flags, JustAttacked)
  END;
  IF p^.state = 1 THEN P_DeathThink(p); RETURN END;
  IF m^.reaction # 0 THEN DEC(m^.reaction) ELSE P_MovePlayer(p) END;
  P_CalcHeight(p);
  sub := m^.subsector;
  IF sub^^.special # 0 THEN P_PlayerInSpecialSector(p) END;
  IF p^.cmd.buttons >= 128 THEN p^.cmd.buttons := 0 END;
  IF ODD(p^.cmd.buttons DIV 4) THEN SelectWeapon(p) END;
  IF ODD(p^.cmd.buttons DIV 2) THEN
    IF p^.used = 0 THEN P_UseLines(CAST(Player, p)); p^.used := 1 END
  ELSE p^.used := 0
  END;
  P_MovePsprites(p);
  Powers(p)
END P_PlayerThink;

BEGIN
  BindMap(g);
  ground := GroundFlag()
END Map.
