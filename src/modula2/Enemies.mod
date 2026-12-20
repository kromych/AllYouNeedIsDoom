(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Enemies;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST, BITSET32;
FROM MapAPI IMPORT Thing, GunState, View, Overlay, Area, Subsector, Node, Statistics,
  Wall, Line, Globals, BindMap, PlayerAt, PlayerInGame, ActorAction, ThinkerHead,
  SideSector, ActorInfo, GameSkill, GameVersion, GameMode, Episode, GameTick,
  IsNetGame, FastMonsters, P_SetMobjState, P_Random, P_AproxDistance, FixedMul,
  P_TryMove, P_UseSpecialLine, P_CheckPosition, P_CheckSight, P_LineOpening,
  P_SpawnMissile, P_SpawnMobj, P_SpawnPuff, P_SubstNullMobj, P_UnsetThingPosition,
  P_SetThingPosition, P_DamageMobj, P_AimLineAttack, P_LineAttack, P_RadiusAttack,
  P_TeleportMove, P_RemoveMobj, P_BlockThingsIterator, R_PointToAngle2, S_StartSound,
  EV_DoFloor, EV_DoDoor, G_ExitLevel, A_ReFire, I_Error;
CONST
  Unit = 65536; Range = 2048*Unit; Quarter = 40000000H; Half = 80000000H;
  East = 0; North = 2; West = 4; South = 6; None = 8;
  Vile = 3; Revenant = 5; Baron = 15; Skull = 18; Spider = 19; Cyber = 21;
  Shootable = 2; Ambush = 5; JustHit = 6; JustAttacked = 7; Float = 14;
  Shadow = 18; Corpse = 20; InFloat = 21; SkullFly = 24;
VAR
  source, body: Thing;
  nextX, nextY: INTEGER;
  spots: ARRAY [0..31] OF Thing;
  count, current: INTEGER; easy: BOOLEAN;

PROCEDURE Change(m: Thing; state: INTEGER);
VAR active: INTEGER;
BEGIN active := P_SetMobjState(m,state) END Change;

PROCEDURE ["C"] P_RecursiveSound(s: Area; blocks: INTEGER);
VAR g: Globals; i: INTEGER; w: Wall; other: Area;
BEGIN
  BindMap(g);
  IF (s^.valid = g.valid^) AND (s^.soundTraversed <= blocks+1) THEN RETURN END;
  s^.valid := g.valid^; s^.soundTraversed := blocks+1; s^.soundTarget := source;
  FOR i := 0 TO s^.count-1 DO
    w := s^.lines^[i];
    IF 2 IN w^.flags THEN
      P_LineOpening(w);
      IF g.gap^ > 0 THEN
        other := SideSector(w^.side1);
        IF other = s THEN other := SideSector(w^.side2) END;
        IF NOT (6 IN w^.flags) THEN P_RecursiveSound(other,blocks)
        ELSIF blocks = 0 THEN P_RecursiveSound(other,1)
        END
      END
    END
  END
END P_RecursiveSound;

PROCEDURE ["C"] P_NoiseAlert(target, emitter: Thing);
VAR g: Globals; leaf: Subsector;
BEGIN
  BindMap(g); source := target; INC(g.valid^);
  leaf := emitter^.subsector; P_RecursiveSound(leaf^,0)
END P_NoiseAlert;

PROCEDURE ["C"] P_CheckMeleeRange(m: Thing): INTEGER;
VAR t: Thing;
BEGIN
  t := m^.target;
  IF (t = NIL) OR (P_AproxDistance(t^.x-m^.x,t^.y-m^.y) >= 44*Unit+t^.stats^.radius) THEN RETURN 0 END;
  RETURN P_CheckSight(m,t)
END P_CheckMeleeRange;

PROCEDURE ["C"] P_CheckMissileRange(m: Thing): INTEGER;
VAR d: INTEGER; t: Thing;
BEGIN
  t := m^.target;
  IF P_CheckSight(m,t) = 0 THEN RETURN 0 END;
  IF JustHit IN m^.flags THEN EXCL(m^.flags,JustHit); RETURN 1 END;
  IF m^.reaction # 0 THEN RETURN 0 END;
  d := P_AproxDistance(m^.x-t^.x,m^.y-t^.y)-64*Unit;
  IF m^.stats^.melee = 0 THEN DEC(d,128*Unit) END;
  d := d DIV Unit;
  CASE m^.kind OF
    Vile: IF d > 896 THEN RETURN 0 END
  | Revenant: IF d < 196 THEN RETURN 0 END; d := d DIV 2
  | Cyber,Spider,Skull: d := d DIV 2
  ELSE END;
  IF d > 200 THEN d := 200 END;
  IF (m^.kind = Cyber) AND (d > 160) THEN d := 160 END;
  RETURN ORD(P_Random() >= d)
END P_CheckMissileRange;

PROCEDURE Step(dir: INTEGER): INTEGER;
BEGIN
  CASE dir OF
    East: RETURN Unit
  | 1,7: RETURN 47000
  | West: RETURN -Unit
  | 3,5: RETURN -47000
  ELSE RETURN 0
  END
END Step;

PROCEDURE Destination(m: Thing; VAR x,y: INTEGER);
BEGIN
  x := m^.x + Step(m^.direction)*m^.stats^.speed;
  y := m^.y + Step((m^.direction+6) MOD 8)*m^.stats^.speed
END Destination;

PROCEDURE ["C"] P_Move(m: Thing): INTEGER;
VAR x,y,opened: INTEGER; g: Globals;
BEGIN
  IF m^.direction = None THEN RETURN 0 END;
  IF (m^.direction < 0) OR (m^.direction > 7) THEN I_Error("Weird actor->movedir!") END;
  Destination(m,x,y);
  IF P_TryMove(m,x,y) # 0 THEN
    EXCL(m^.flags,InFloat);
    IF NOT (Float IN m^.flags) THEN m^.z := m^.floorZ END;
    RETURN 1
  END;
  BindMap(g);
  IF (Float IN m^.flags) AND (g.floatOK^ # 0) THEN
    IF m^.z < g.floorZ^ THEN INC(m^.z,4*Unit) ELSE DEC(m^.z,4*Unit) END;
    INCL(m^.flags,InFloat); RETURN 1
  END;
  IF g.count^ <= 0 THEN RETURN 0 END;
  m^.direction := None; opened := 0;
  WHILE g.count^ > 0 DO
    DEC(g.count^);
    IF P_UseSpecialLine(m,g.specials^[g.count^],0) # 0 THEN opened := 1 END
  END;
  g.count^ := -1;
  RETURN opened
END P_Move;

PROCEDURE ["C"] P_TryWalk(m: Thing): INTEGER;
BEGIN
  IF P_Move(m) = 0 THEN RETURN 0 END;
  m^.moveCount := P_Random() MOD 16; RETURN 1
END P_TryWalk;

PROCEDURE Try(m: Thing; dir,avoid: INTEGER): BOOLEAN;
BEGIN
  IF (dir = None) OR (dir = avoid) THEN RETURN FALSE END;
  m^.direction := dir; RETURN P_TryWalk(m) # 0
END Try;

PROCEDURE ["C"] P_NewChaseDir(m: Thing);
VAR dx,dy,x,y,old,back,i,d: INTEGER; ascending: BOOLEAN;
BEGIN
  IF m^.target = NIL THEN I_Error("P_NewChaseDir: called with no target") END;
  old := m^.direction; back := None;
  IF old # None THEN back := (old+4) MOD 8 END;
  dx := m^.target^.x-m^.x; dy := m^.target^.y-m^.y;
  x := None; y := None;
  IF dx > 10*Unit THEN x := East ELSIF dx < -10*Unit THEN x := West END;
  IF dy > 10*Unit THEN y := North ELSIF dy < -10*Unit THEN y := South END;
  IF (x # None) AND (y # None) THEN
    IF (x = East) AND (y = South) THEN d := 7 ELSE d := (x+y) DIV 2 END;
    IF Try(m,d,back) THEN RETURN END
  END;
  IF (P_Random() > 200) OR (ABS(dy) > ABS(dx)) THEN d := x; x := y; y := d END;
  IF Try(m,x,back) OR Try(m,y,back) OR Try(m,old,None) THEN RETURN END;
  ascending := ODD(P_Random());
  FOR i := 0 TO 7 DO
    IF ascending THEN d := i ELSE d := 7-i END;
    IF Try(m,d,back) THEN RETURN END
  END;
  IF NOT Try(m,back,None) THEN m^.direction := None END
END P_NewChaseDir;

PROCEDURE Visible(m,t: Thing; around: INTEGER): BOOLEAN;
VAR angle: CARDINAL;
BEGIN
  IF P_CheckSight(m,t) = 0 THEN RETURN FALSE END;
  IF around # 0 THEN RETURN TRUE END;
  angle := R_PointToAngle2(m^.x,m^.y,t^.x,t^.y)-m^.angle;
  RETURN (angle <= Quarter) OR (angle >= 0C0000000H) OR
         (P_AproxDistance(t^.x-m^.x,t^.y-m^.y) <= 64*Unit)
END Visible;

PROCEDURE ["C"] P_LookForPlayers(m: Thing; around: INTEGER): INTEGER;
VAR p: View; seen,i,stop,n: INTEGER;
BEGIN
  seen := 0; stop := (m^.lastlook+3) MOD 4;
  FOR n := 1 TO 12 DO
    i := m^.lastlook;
    IF PlayerInGame(i) # 0 THEN
      IF (seen = 2) OR (i = stop) THEN RETURN 0 END;
      INC(seen); p := PlayerAt(i);
      IF (p^.health > 0) AND Visible(m,p^.owner,around) THEN
        m^.target := p^.owner; RETURN 1
      END
    END;
    m^.lastlook := (i+1) MOD 4
  END;
  RETURN 0
END P_LookForPlayers;

PROCEDURE Voice(m: Thing; id,base: INTEGER);
BEGIN
  IF id = 0 THEN RETURN END;
  IF (id >= base) AND (id < base+3) THEN id := base+P_Random() MOD 3
  ELSIF (id >= base+3) AND (id < base+5) THEN id := base+3+P_Random() MOD 2 END;
  IF (m^.kind = Cyber) OR (m^.kind = Spider) THEN S_StartSound(NIL,id)
  ELSE S_StartSound(m,id)
  END
END Voice;

PROCEDURE ["C"] A_Look(m: Thing);
VAR leaf: Subsector; t: Thing; heard: BOOLEAN;
BEGIN
  m^.threshold := 0; leaf := m^.subsector; t := leaf^^.soundTarget; heard := FALSE;
  IF (t # NIL) AND (Shootable IN t^.flags) THEN
    m^.target := t;
    heard := NOT (Ambush IN m^.flags) OR (P_CheckSight(m,t) # 0)
  END;
  IF NOT heard AND (P_LookForPlayers(m,0) = 0) THEN RETURN END;
  Voice(m,m^.stats^.greeting,36); Change(m,m^.stats^.see)
END A_Look;

PROCEDURE ["C"] A_Chase(m: Thing);
VAR turn: INTEGER; info: Statistics;
BEGIN
  IF m^.reaction # 0 THEN DEC(m^.reaction) END;
  IF m^.threshold # 0 THEN
    IF (m^.target = NIL) OR (m^.target^.health <= 0) THEN m^.threshold := 0
    ELSE DEC(m^.threshold) END
  END;
  IF m^.direction < 8 THEN
    m^.angle := m^.angle DIV 20000000H * 20000000H;
    turn := CAST(INTEGER,m^.angle-VAL(CARDINAL,m^.direction)*20000000H);
    IF turn > 0 THEN DEC(m^.angle,20000000H) ELSIF turn < 0 THEN INC(m^.angle,20000000H) END
  END;
  info := m^.stats;
  IF (m^.target = NIL) OR NOT (Shootable IN m^.target^.flags) THEN
    IF P_LookForPlayers(m,1) = 0 THEN Change(m,info^.spawn) END;
    RETURN
  END;
  IF JustAttacked IN m^.flags THEN
    EXCL(m^.flags,JustAttacked);
    IF (GameSkill() # 4) AND (FastMonsters() = 0) THEN P_NewChaseDir(m) END;
    RETURN
  END;
  IF (info^.melee # 0) AND (P_CheckMeleeRange(m) # 0) THEN
    IF info^.attack # 0 THEN S_StartSound(m,info^.attack) END;
    Change(m,info^.melee); RETURN
  END;
  IF (info^.missile # 0) AND ((GameSkill() >= 4) OR (FastMonsters() # 0) OR
     (m^.moveCount = 0)) AND (P_CheckMissileRange(m) # 0) THEN
    Change(m,info^.missile); INCL(m^.flags,JustAttacked); RETURN
  END;
  IF (IsNetGame() # 0) AND (m^.threshold = 0) AND (P_CheckSight(m,m^.target) = 0)
      AND (P_LookForPlayers(m,1) # 0) THEN RETURN END;
  DEC(m^.moveCount);
  IF (m^.moveCount < 0) OR (P_Move(m) = 0) THEN P_NewChaseDir(m) END;
  IF (info^.activeSound # 0) AND (P_Random() < 3) THEN S_StartSound(m,info^.activeSound) END
END A_Chase;

PROCEDURE Jitter(): INTEGER;
VAR first: INTEGER;
BEGIN first := P_Random(); RETURN first-P_Random() END Jitter;

PROCEDURE ["C"] A_FaceTarget(m: Thing);
VAR t: Thing;
BEGIN
  t := m^.target;
  IF t = NIL THEN RETURN END;
  EXCL(m^.flags,Ambush);
  m^.angle := R_PointToAngle2(m^.x,m^.y,t^.x,t^.y);
  IF Shadow IN t^.flags THEN INC(m^.angle,CAST(CARDINAL,Jitter()*2097152)) END
END A_FaceTarget;

PROCEDURE Gun(m: Thing; shots: INTEGER; pistol: BOOLEAN);
VAR slope,i: INTEGER; base,angle: CARDINAL;
BEGIN
  IF m^.target = NIL THEN RETURN END;
  IF NOT pistol THEN S_StartSound(m,2) END;
  A_FaceTarget(m); base := m^.angle; slope := P_AimLineAttack(m,base,Range);
  IF pistol THEN S_StartSound(m,1) END;
  FOR i := 1 TO shots DO
    angle := base+CAST(CARDINAL,Jitter()*1048576);
    P_LineAttack(m,angle,Range,slope,(P_Random() MOD 5+1)*3)
  END
END Gun;

PROCEDURE ["C"] A_PosAttack(m: Thing);
BEGIN Gun(m,1,TRUE) END A_PosAttack;
PROCEDURE ["C"] A_SPosAttack(m: Thing);
BEGIN Gun(m,3,FALSE) END A_SPosAttack;
PROCEDURE ["C"] A_CPosAttack(m: Thing);
BEGIN Gun(m,1,FALSE) END A_CPosAttack;

PROCEDURE RepeatAttack(m: Thing; limit: INTEGER);
BEGIN
  A_FaceTarget(m);
  IF P_Random() < limit THEN RETURN END;
  IF (m^.target = NIL) OR (m^.target^.health <= 0) OR (P_CheckSight(m,m^.target) = 0) THEN
    Change(m,m^.stats^.see)
  END
END RepeatAttack;
PROCEDURE ["C"] A_CPosRefire(m: Thing);
BEGIN RepeatAttack(m,40) END A_CPosRefire;
PROCEDURE ["C"] A_SpidRefire(m: Thing);
BEGIN RepeatAttack(m,10) END A_SpidRefire;

PROCEDURE Strike(m: Thing; projectile,die,scale,cue: INTEGER);
VAR shot: Thing;
BEGIN
  IF m^.target = NIL THEN RETURN END;
  IF projectile # 16 THEN A_FaceTarget(m) END;
  IF (die # 0) AND (P_CheckMeleeRange(m) # 0) THEN
    IF cue # 0 THEN S_StartSound(m,cue) END;
    P_DamageMobj(m^.target,m,m,(P_Random() MOD die+1)*scale)
  ELSIF projectile # 0 THEN shot := P_SpawnMissile(m,m^.target,projectile)
  END
END Strike;

PROCEDURE ["C"] A_BspiAttack(m: Thing);
BEGIN Strike(m,36,0,0,0) END A_BspiAttack;
PROCEDURE ["C"] A_TroopAttack(m: Thing);
BEGIN Strike(m,31,8,3,55) END A_TroopAttack;
PROCEDURE ["C"] A_SargAttack(m: Thing);
BEGIN Strike(m,0,10,4,0) END A_SargAttack;
PROCEDURE ["C"] A_HeadAttack(m: Thing);
BEGIN Strike(m,32,6,10,0) END A_HeadAttack;
PROCEDURE ["C"] A_CyberAttack(m: Thing);
BEGIN Strike(m,33,0,0,0) END A_CyberAttack;
PROCEDURE ["C"] A_BruisAttack(m: Thing);
BEGIN Strike(m,16,8,10,55) END A_BruisAttack;
PROCEDURE ["C"] A_SkelFist(m: Thing);
BEGIN Strike(m,0,10,6,53) END A_SkelFist;
PROCEDURE ["C"] A_SkelWhoosh(m: Thing);
BEGIN IF m^.target # NIL THEN A_FaceTarget(m); S_StartSound(m,56) END END A_SkelWhoosh;

PROCEDURE ["C"] A_SkelMissile(m: Thing);
VAR shot: Thing;
BEGIN
  IF m^.target = NIL THEN RETURN END;
  A_FaceTarget(m); INC(m^.z,16*Unit);
  shot := P_SpawnMissile(m,m^.target,6); DEC(m^.z,16*Unit);
  INC(shot^.x,shot^.mx); INC(shot^.y,shot^.my); shot^.tracer := m^.target
END A_SkelMissile;

PROCEDURE Fly(m: Thing; speed: INTEGER);
VAR i: INTEGER; g: Globals;
BEGIN
  BindMap(g); i := VAL(INTEGER,m^.angle DIV 524288);
  m^.mx := FixedMul(speed,g.sine^[i+2048]); m^.my := FixedMul(speed,g.sine^[i])
END Fly;

PROCEDURE Flight(m,t: Thing; speed: INTEGER): INTEGER;
VAR n: INTEGER;
BEGIN
  n := P_AproxDistance(t^.x-m^.x,t^.y-m^.y) / speed;
  IF n < 1 THEN RETURN 1 END;
  RETURN n
END Flight;

PROCEDURE Shorten(m: Thing; n: INTEGER);
BEGIN DEC(m^.tics,P_Random() MOD n); IF m^.tics < 1 THEN m^.tics := 1 END END Shorten;

PROCEDURE ["C"] A_Tracer(m: Thing);
VAR smoke,t: Thing; exact: CARDINAL; slope: INTEGER;
BEGIN
  IF GameTick() MOD 4 # 0 THEN RETURN END;
  P_SpawnPuff(m^.x,m^.y,m^.z); smoke := P_SpawnMobj(m^.x-m^.mx,m^.y-m^.my,m^.z,7);
  smoke^.mz := Unit; Shorten(smoke,4);
  t := m^.tracer;
  IF (t = NIL) OR (t^.health <= 0) THEN RETURN END;
  exact := R_PointToAngle2(m^.x,m^.y,t^.x,t^.y);
  IF exact-m^.angle > Half THEN
    DEC(m^.angle,0C000000H);
    IF exact-m^.angle < Half THEN m^.angle := exact END
  ELSIF exact # m^.angle THEN
    INC(m^.angle,0C000000H);
    IF exact-m^.angle > Half THEN m^.angle := exact END
  END;
  Fly(m,m^.stats^.speed);
  slope := (t^.z+40*Unit-m^.z) / Flight(m,t,m^.stats^.speed);
  IF slope < m^.mz THEN DEC(m^.mz,Unit DIV 8) ELSE INC(m^.mz,Unit DIV 8) END
END A_Tracer;

PROCEDURE ["C"] PIT_VileCheck(m: Thing): INTEGER;
VAR radius,ok: INTEGER; info: Statistics;
BEGIN
  IF NOT (Corpse IN m^.flags) OR (m^.tics # -1) OR (m^.stats^.raise = 0) THEN RETURN 1 END;
  info := ActorInfo(Vile); radius := m^.stats^.radius+info^.radius;
  IF (ABS(m^.x-nextX) > radius) OR (ABS(m^.y-nextY) > radius) THEN RETURN 1 END;
  body := m; m^.mx := 0; m^.my := 0; m^.height := m^.height*4;
  ok := P_CheckPosition(m,m^.x,m^.y); m^.height := m^.height DIV 4;
  RETURN ORD(ok = 0)
END PIT_VileCheck;

PROCEDURE Revive(m: Thing);
VAR old: Thing; info: Statistics;
BEGIN
  old := m^.target; m^.target := body; A_FaceTarget(m); m^.target := old;
  Change(m,266); S_StartSound(body,31); info := body^.stats;
  Change(body,info^.raise); body^.height := body^.height*4;
  body^.flags := CAST(BITSET32,info^.flags); body^.health := info^.health;
  body^.target := NIL
END Revive;

PROCEDURE ["C"] A_VileChase(m: Thing);
CONST Block = 128*Unit; Margin = 64*Unit;
VAR g: Globals; x,y,i,j: INTEGER;
BEGIN
  IF m^.direction # None THEN
    BindMap(g); Destination(m,nextX,nextY);
    x := nextX-g.orgX^; y := nextY-g.orgY^;
    FOR i := (x-Margin) DIV Block TO (x+Margin) DIV Block DO
      FOR j := (y-Margin) DIV Block TO (y+Margin) DIV Block DO
        IF P_BlockThingsIterator(i,j,PIT_VileCheck) = 0 THEN Revive(m); RETURN END
      END
    END
  END;
  A_Chase(m)
END A_VileChase;

PROCEDURE ["C"] A_VileStart(m: Thing);
BEGIN S_StartSound(m,54) END A_VileStart;

PROCEDURE Place(f,t: Thing; angle: CARDINAL; offset: INTEGER);
VAR g: Globals; i: INTEGER;
BEGIN
  BindMap(g); i := VAL(INTEGER,angle DIV 524288);
  f^.x := t^.x+FixedMul(offset,g.sine^[i+2048]);
  f^.y := t^.y+FixedMul(offset,g.sine^[i])
END Place;

PROCEDURE ["C"] A_Fire(m: Thing);
VAR t: Thing;
BEGIN
  t := m^.tracer;
  IF (t = NIL) OR (P_CheckSight(P_SubstNullMobj(m^.target),t) = 0) THEN RETURN END;
  P_UnsetThingPosition(m); Place(m,t,t^.angle,24*Unit); m^.z := t^.z; P_SetThingPosition(m)
END A_Fire;

PROCEDURE ["C"] A_StartFire(m: Thing);
BEGIN S_StartSound(m,92); A_Fire(m) END A_StartFire;
PROCEDURE ["C"] A_FireCrackle(m: Thing);
BEGIN S_StartSound(m,91); A_Fire(m) END A_FireCrackle;

PROCEDURE ["C"] A_VileTarget(m: Thing);
VAR t,f: Thing;
BEGIN
  t := m^.target;
  IF t = NIL THEN RETURN END;
  A_FaceTarget(m);
  (* The original passes x for both coordinates before moving the flame. *)
  f := P_SpawnMobj(t^.x,t^.x,t^.z,4);
  m^.tracer := f; f^.target := m; f^.tracer := t; A_Fire(f)
END A_VileTarget;

PROCEDURE ["C"] A_VileAttack(m: Thing);
VAR t,f: Thing;
BEGIN
  t := m^.target;
  IF t = NIL THEN RETURN END;
  A_FaceTarget(m);
  IF P_CheckSight(m,t) = 0 THEN RETURN END;
  S_StartSound(m,82); P_DamageMobj(t,m,m,20);
  t^.mz := 1000*Unit / t^.stats^.mass; f := m^.tracer;
  IF f # NIL THEN Place(f,t,m^.angle,-24*Unit); P_RadiusAttack(f,m,70) END
END A_VileAttack;

PROCEDURE ["C"] A_FatRaise(m: Thing);
BEGIN A_FaceTarget(m); S_StartSound(m,99) END A_FatRaise;

PROCEDURE Fireball(m,t: Thing; turn: INTEGER);
VAR a: Thing;
BEGIN
  a := P_SpawnMissile(m,t,9);
  IF turn # 0 THEN INC(a^.angle,CAST(CARDINAL,turn*4000000H)); Fly(a,a^.stats^.speed) END
END Fireball;

PROCEDURE Volley(m: Thing; turn,left,right: INTEGER);
VAR t: Thing;
BEGIN
  A_FaceTarget(m); INC(m^.angle,CAST(CARDINAL,turn*4000000H));
  t := P_SubstNullMobj(m^.target); Fireball(m,t,left); Fireball(m,t,right)
END Volley;
PROCEDURE ["C"] A_FatAttack1(m: Thing);
BEGIN Volley(m,2,0,2) END A_FatAttack1;
PROCEDURE ["C"] A_FatAttack2(m: Thing);
BEGIN Volley(m,-2,0,-4) END A_FatAttack2;
PROCEDURE ["C"] A_FatAttack3(m: Thing);
BEGIN Volley(m,0,-1,1) END A_FatAttack3;

PROCEDURE ["C"] A_SkullAttack(m: Thing);
VAR t: Thing;
BEGIN
  t := m^.target;
  IF t = NIL THEN RETURN END;
  INCL(m^.flags,SkullFly); S_StartSound(m,m^.stats^.attack); A_FaceTarget(m);
  Fly(m,20*Unit); m^.mz := (t^.z+t^.height DIV 2-m^.z) / Flight(m,t,20*Unit)
END A_SkullAttack;

PROCEDURE ["C"] A_PainShootSkull(m: Thing; angle: CARDINAL);
VAR head,p: Node; total,i,d,x,y: INTEGER; a: Thing; g: Globals; info: Statistics;
BEGIN
  head := ThinkerHead(); p := head^.next; total := 0;
  WHILE p # head DO
    IF p^.action = ActorAction() THEN
      a := CAST(Thing,p);
      IF a^.kind = Skull THEN INC(total) END
    END;
    p := p^.next
  END;
  IF total > 20 THEN RETURN END;
  BindMap(g); i := VAL(INTEGER,angle DIV 524288); info := ActorInfo(Skull);
  d := 4*Unit+3*(m^.stats^.radius+info^.radius) DIV 2;
  x := m^.x+FixedMul(d,g.sine^[i+2048]); y := m^.y+FixedMul(d,g.sine^[i]);
  a := P_SpawnMobj(x,y,m^.z+8*Unit,Skull);
  IF P_TryMove(a,x,y) = 0 THEN P_DamageMobj(a,m,m,10000); RETURN END;
  a^.target := m^.target; A_SkullAttack(a)
END A_PainShootSkull;

PROCEDURE ["C"] A_Fall(m: Thing);
BEGIN EXCL(m^.flags,1) END A_Fall;
PROCEDURE ["C"] A_PainAttack(m: Thing);
BEGIN IF m^.target # NIL THEN A_FaceTarget(m); A_PainShootSkull(m,m^.angle) END END A_PainAttack;
PROCEDURE ["C"] A_PainDie(m: Thing);
BEGIN
  A_Fall(m); A_PainShootSkull(m,m^.angle+Quarter);
  A_PainShootSkull(m,m^.angle+Half); A_PainShootSkull(m,m^.angle-Quarter)
END A_PainDie;
PROCEDURE ["C"] A_Scream(m: Thing);
BEGIN Voice(m,m^.stats^.cry,59) END A_Scream;
PROCEDURE ["C"] A_XScream(m: Thing);
BEGIN S_StartSound(m,31) END A_XScream;
PROCEDURE ["C"] A_Pain(m: Thing);
BEGIN IF m^.stats^.hurt # 0 THEN S_StartSound(m,m^.stats^.hurt) END END A_Pain;
PROCEDURE ["C"] A_Explode(m: Thing);
BEGIN P_RadiusAttack(m,m^.target,128) END A_Explode;

PROCEDURE Last(m: Thing): BOOLEAN;
VAR head,p: Node; t: Thing;
BEGIN
  head := ThinkerHead(); p := head^.next;
  WHILE p # head DO
    IF p^.action = ActorAction() THEN
      t := CAST(Thing,p);
      IF (t # m) AND (t^.kind = m^.kind) AND (t^.health > 0) THEN RETURN FALSE END
    END;
    p := p^.next
  END;
  RETURN TRUE
END Last;

PROCEDURE ["C"] A_KeenDie(m: Thing);
VAR w: Line; opened: INTEGER;
BEGIN
  A_Fall(m);
  IF Last(m) THEN w.tag := 666; opened := EV_DoDoor(ADR(w),3) END
END A_KeenDie;

PROCEDURE Boss(kind,map,ep: INTEGER): BOOLEAN;
BEGIN
  IF GameMode() = 2 THEN RETURN (map = 7) AND ((kind = 8) OR (kind = 20)) END;
  IF GameVersion() < 6 THEN RETURN (map = 8) AND ((kind # Baron) OR (ep = 1)) END;
  CASE ep OF
    1: RETURN (map = 8) AND (kind = Baron)
  | 2: RETURN (map = 8) AND (kind = Cyber)
  | 3: RETURN (map = 8) AND (kind = Spider)
  | 4: RETURN ((map = 6) AND (kind = Cyber)) OR ((map = 8) AND (kind = Spider))
  ELSE RETURN map = 8
  END
END Boss;

PROCEDURE ["C"] A_BossDeath(m: Thing);
VAR i,ep,level,ok: INTEGER; g: Globals; alive: BOOLEAN; w: Line; p: View;
BEGIN
  BindMap(g); ep := Episode(); level := g.map^;
  IF NOT Boss(m^.kind,level,ep) THEN RETURN END;
  alive := FALSE;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i);
    IF (PlayerInGame(i) # 0) AND (p^.health > 0) THEN alive := TRUE END
  END;
  IF NOT alive OR NOT Last(m) THEN RETURN END;
  w.tag := 666;
  IF (GameMode() = 2) AND (m^.kind = 20) THEN w.tag := 667; ok := EV_DoFloor(ADR(w),5)
  ELSIF (GameMode() = 2) OR (ep = 1) OR ((ep = 4) AND (level = 8)) THEN ok := EV_DoFloor(ADR(w),1)
  ELSIF (ep = 4) AND (level = 6) THEN ok := EV_DoDoor(ADR(w),6)
  ELSE G_ExitLevel
  END
END A_BossDeath;

PROCEDURE ["C"] A_Hoof(m: Thing);
BEGIN S_StartSound(m,84); A_Chase(m) END A_Hoof;
PROCEDURE ["C"] A_Metal(m: Thing);
BEGIN S_StartSound(m,85); A_Chase(m) END A_Metal;
PROCEDURE ["C"] A_BabyMetal(m: Thing);
BEGIN S_StartSound(m,79); A_Chase(m) END A_BabyMetal;
PROCEDURE ["C"] A_OpenShotgun2(p: View; layer: Overlay);
BEGIN S_StartSound(p^.owner,5) END A_OpenShotgun2;
PROCEDURE ["C"] A_LoadShotgun2(p: View; layer: Overlay);
BEGIN S_StartSound(p^.owner,7) END A_LoadShotgun2;
PROCEDURE ["C"] A_CloseShotgun2(p: View; layer: Overlay);
BEGIN S_StartSound(p^.owner,6); A_ReFire(p,layer) END A_CloseShotgun2;

PROCEDURE ["C"] A_BrainAwake(m: Thing);
VAR head,p: Node; t: Thing;
BEGIN
  count := 0; current := 0; head := ThinkerHead(); p := head^.next;
  WHILE (p # head) AND (count < 32) DO
    IF p^.action = ActorAction() THEN
      t := CAST(Thing,p);
      IF t^.kind = 27 THEN spots[count] := t; INC(count) END
    END;
    p := p^.next
  END;
  S_StartSound(NIL,96)
END A_BrainAwake;

PROCEDURE ["C"] A_BrainPain(m: Thing);
BEGIN S_StartSound(NIL,97) END A_BrainPain;
PROCEDURE ["C"] A_BrainDie(m: Thing);
BEGIN G_ExitLevel END A_BrainDie;

PROCEDURE Burst(x,y: INTEGER);
VAR part: Thing;
BEGIN
  part := P_SpawnMobj(x,y,128+P_Random()*2*Unit,33);
  part^.mz := P_Random()*512; Change(part,799); Shorten(part,8)
END Burst;
PROCEDURE ["C"] A_BrainScream(m: Thing);
VAR x: INTEGER;
BEGIN
  FOR x := -196 TO 319 BY 8 DO Burst(m^.x+x*Unit,m^.y-320*Unit) END;
  S_StartSound(NIL,98)
END A_BrainScream;
PROCEDURE ["C"] A_BrainExplode(m: Thing);
BEGIN Burst(m^.x+Jitter()*2048,m^.y) END A_BrainExplode;

PROCEDURE ["C"] A_BrainSpit(m: Thing);
VAR t,cube: Thing; s: GunState;
BEGIN
  easy := NOT easy;
  IF ((GameSkill() <= 1) AND NOT easy) OR (count = 0) THEN RETURN END;
  t := spots[current]; current := (current+1) MOD count;
  cube := P_SpawnMissile(m,t,28); cube^.target := t; s := cube^.state;
  IF cube^.my # 0 THEN cube^.reaction := (t^.y-m^.y) / cube^.my / s^.tics END;
  S_StartSound(NIL,94)
END A_BrainSpit;

PROCEDURE Reinforcement(r: INTEGER): INTEGER;
BEGIN
  IF r < 50 THEN RETURN 11 ELSIF r < 90 THEN RETURN 12
  ELSIF r < 120 THEN RETURN 13 ELSIF r < 130 THEN RETURN 22
  ELSIF r < 160 THEN RETURN 14 ELSIF r < 162 THEN RETURN Vile
  ELSIF r < 172 THEN RETURN Revenant ELSIF r < 192 THEN RETURN 20
  ELSIF r < 222 THEN RETURN 8 ELSIF r < 246 THEN RETURN 17
  ELSE RETURN Baron END
END Reinforcement;

PROCEDURE ["C"] A_SpawnFly(m: Thing);
VAR t,fog,a: Thing; moved: INTEGER;
BEGIN
  DEC(m^.reaction);
  IF m^.reaction # 0 THEN RETURN END;
  t := P_SubstNullMobj(m^.target);
  fog := P_SpawnMobj(t^.x,t^.y,t^.z,29); S_StartSound(fog,35);
  a := P_SpawnMobj(t^.x,t^.y,t^.z,Reinforcement(P_Random()));
  IF P_LookForPlayers(a,1) # 0 THEN Change(a,a^.stats^.see) END;
  moved := P_TeleportMove(a,a^.x,a^.y); P_RemoveMobj(m)
END A_SpawnFly;
PROCEDURE ["C"] A_SpawnSound(m: Thing);
BEGIN S_StartSound(m,95); A_SpawnFly(m) END A_SpawnSound;
PROCEDURE ["C"] A_PlayerScream(m: Thing);
BEGIN
  IF (GameMode() = 2) AND (m^.health < -50) THEN S_StartSound(m,58)
  ELSE S_StartSound(m,57) END
END A_PlayerScream;

PROCEDURE ["C"] EnemyAction(i: INTEGER): ADDRESS;
BEGIN
  CASE i OF
    13: RETURN CAST(ADDRESS,A_OpenShotgun2)
  | 14: RETURN CAST(ADDRESS,A_LoadShotgun2)
  | 15: RETURN CAST(ADDRESS,A_CloseShotgun2)
  | 24: RETURN CAST(ADDRESS,A_Explode)
  | 25: RETURN CAST(ADDRESS,A_Pain)
  | 26: RETURN CAST(ADDRESS,A_PlayerScream)
  | 27: RETURN CAST(ADDRESS,A_Fall)
  | 28: RETURN CAST(ADDRESS,A_XScream)
  | 29: RETURN CAST(ADDRESS,A_Look)
  | 30: RETURN CAST(ADDRESS,A_Chase)
  | 31: RETURN CAST(ADDRESS,A_FaceTarget)
  | 32: RETURN CAST(ADDRESS,A_PosAttack)
  | 33: RETURN CAST(ADDRESS,A_Scream)
  | 34: RETURN CAST(ADDRESS,A_SPosAttack)
  | 35: RETURN CAST(ADDRESS,A_VileChase)
  | 36: RETURN CAST(ADDRESS,A_VileStart)
  | 37: RETURN CAST(ADDRESS,A_VileTarget)
  | 38: RETURN CAST(ADDRESS,A_VileAttack)
  | 39: RETURN CAST(ADDRESS,A_StartFire)
  | 40: RETURN CAST(ADDRESS,A_Fire)
  | 41: RETURN CAST(ADDRESS,A_FireCrackle)
  | 42: RETURN CAST(ADDRESS,A_Tracer)
  | 43: RETURN CAST(ADDRESS,A_SkelWhoosh)
  | 44: RETURN CAST(ADDRESS,A_SkelFist)
  | 45: RETURN CAST(ADDRESS,A_SkelMissile)
  | 46: RETURN CAST(ADDRESS,A_FatRaise)
  | 47: RETURN CAST(ADDRESS,A_FatAttack1)
  | 48: RETURN CAST(ADDRESS,A_FatAttack2)
  | 49: RETURN CAST(ADDRESS,A_FatAttack3)
  | 50: RETURN CAST(ADDRESS,A_BossDeath)
  | 51: RETURN CAST(ADDRESS,A_CPosAttack)
  | 52: RETURN CAST(ADDRESS,A_CPosRefire)
  | 53: RETURN CAST(ADDRESS,A_TroopAttack)
  | 54: RETURN CAST(ADDRESS,A_SargAttack)
  | 55: RETURN CAST(ADDRESS,A_HeadAttack)
  | 56: RETURN CAST(ADDRESS,A_BruisAttack)
  | 57: RETURN CAST(ADDRESS,A_SkullAttack)
  | 58: RETURN CAST(ADDRESS,A_Metal)
  | 59: RETURN CAST(ADDRESS,A_SpidRefire)
  | 60: RETURN CAST(ADDRESS,A_BabyMetal)
  | 61: RETURN CAST(ADDRESS,A_BspiAttack)
  | 62: RETURN CAST(ADDRESS,A_Hoof)
  | 63: RETURN CAST(ADDRESS,A_CyberAttack)
  | 64: RETURN CAST(ADDRESS,A_PainAttack)
  | 65: RETURN CAST(ADDRESS,A_PainDie)
  | 66: RETURN CAST(ADDRESS,A_KeenDie)
  | 67: RETURN CAST(ADDRESS,A_BrainPain)
  | 68: RETURN CAST(ADDRESS,A_BrainScream)
  | 69: RETURN CAST(ADDRESS,A_BrainDie)
  | 70: RETURN CAST(ADDRESS,A_BrainAwake)
  | 71: RETURN CAST(ADDRESS,A_BrainSpit)
  | 72: RETURN CAST(ADDRESS,A_SpawnSound)
  | 73: RETURN CAST(ADDRESS,A_SpawnFly)
  | 74: RETURN CAST(ADDRESS,A_BrainExplode)
  ELSE RETURN NIL END
END EnemyAction;
END Enemies.
