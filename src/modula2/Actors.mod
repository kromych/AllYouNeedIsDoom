(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Actors;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, BITSET32, CAST, size_t;
FROM MapAPI IMPORT Actor, Thing, Start, SpawnPoint, Area, View, Subsector, Wall,
  GunState, StateAt, Statistics, Globals, ActorData, ActorInfo, BindMap, BindActors,
  ActorAction, P_Random, P_AproxDistance, FixedMul, P_TryMove, P_SlideMove,
  P_CheckPosition, P_SetThingPosition, P_UnsetThingPosition, P_AddThinker,
  P_RemoveThinker, R_PointInSubsector, R_PointToAngle2, S_StartSound, S_StopSound,
  P_AimLineAttack, PlayerAt, PlayerInGame, ConsolePlayer, GameSkill, GameVersion,
  IsNetGame, DeathMatch, G_PlayerReborn, P_SetupPsprites, ST_Start, HU_Start,
  Z_Malloc, memset, I_Error;
CONST
  Unit = 65536; Limit = 30*Unit; Friction = 0E800H;
  Ground = -2147483647-1; Roof = 2147483647;
  Special = 0; Ambush = 5; Hanging = 8; NoGravity = 9; NoClip = 12;
  Float = 14; Missile = 16; Dropped = 17; Shadow = 18; Corpse = 20;
  InFloat = 21; CountKill = 22; CountItem = 23; SkullFly = 24; NotDM = 25;
TYPE Action = PROCEDURE (Thing);
VAR dummy: Actor;

PROCEDURE Install(m: Thing; s: GunState);
BEGIN
  m^.state := s; m^.tics := s^.tics;
  m^.sprite := s^.sprite; m^.frame := s^.frame
END Install;

PROCEDURE ["C"] P_SetMobjState(m: Thing; state: INTEGER): INTEGER;
VAR s: GunState; run: Action;
BEGIN
  WHILE state # 0 DO
    s := StateAt(state); Install(m,s);
    IF s^.action # NIL THEN
      run := CAST(Action,s^.action); run(m)
    END;
    IF m^.tics # 0 THEN RETURN 1 END;
    state := s^.next
  END;
  m^.state := NIL; P_RemoveMobj(m);
  RETURN 0
END P_SetMobjState;

PROCEDURE Change(m: Thing; state: INTEGER);
VAR live: INTEGER;
BEGIN live := P_SetMobjState(m,state) END Change;

PROCEDURE Shorten(m: Thing);
BEGIN
  DEC(m^.tics,P_Random() MOD 4);
  IF m^.tics < 1 THEN m^.tics := 1 END
END Shorten;

PROCEDURE ["C"] P_ExplodeMissile(m: Thing);
VAR stats: Statistics;
BEGIN
  m^.mx := 0; m^.my := 0; m^.mz := 0;
  stats := ActorInfo(m^.kind);
  Change(m,stats^.death); Shorten(m);
  EXCL(m^.flags,Missile);
  IF m^.stats^.cry # 0 THEN S_StartSound(m,m^.stats^.cry) END
END P_ExplodeMissile;

PROCEDURE Clamp(v: INTEGER): INTEGER;
BEGIN
  IF v < -Limit THEN RETURN -Limit END;
  IF v > Limit THEN RETURN Limit END;
  RETURN v
END Clamp;

PROCEDURE SkyWall(): BOOLEAN;
VAR g: Globals; w: Wall;
BEGIN
  BindMap(g); w := g.limitingWall^;
  RETURN (w # NIL) AND (w^.back # NIL) AND (VAL(INTEGER,w^.back^.ceilingPic) = g.sky^)
END SkyWall;

PROCEDURE Sector(m: Thing): Area;
VAR leaf: Subsector;
BEGIN leaf := m^.subsector; RETURN leaf^ END Sector;

PROCEDURE ["C"] P_XYMovement(m: Thing);
VAR p: View; dx, dy, x, y, i: INTEGER; s: Area;
BEGIN
  IF (m^.mx = 0) AND (m^.my = 0) THEN
    IF SkullFly IN m^.flags THEN
      EXCL(m^.flags,SkullFly); m^.mz := 0; Change(m,m^.stats^.spawn)
    END;
    RETURN
  END;
  p := m^.player;
  dx := Clamp(m^.mx); dy := Clamp(m^.my);
  m^.mx := dx; m^.my := dy;
  REPEAT
    (* The first half truncates towards zero, the remainder rounds down. *)
    IF (dx > Limit DIV 2) OR (dy > Limit DIV 2) THEN
      x := m^.x + dx / 2; y := m^.y + dy / 2;
      dx := dx DIV 2; dy := dy DIV 2
    ELSE
      x := m^.x + dx; y := m^.y + dy; dx := 0; dy := 0
    END;
    IF P_TryMove(m,x,y) = 0 THEN
      IF m^.player # NIL THEN P_SlideMove(m)
      ELSIF Missile IN m^.flags THEN
        IF SkyWall() THEN P_RemoveMobj(m); RETURN END;
        P_ExplodeMissile(m)
      ELSE m^.mx := 0; m^.my := 0
      END
    END
  UNTIL (dx = 0) AND (dy = 0);
  IF (p # NIL) AND (2 IN p^.cheats) THEN m^.mx := 0; m^.my := 0; RETURN END;
  IF (Missile IN m^.flags) OR (SkullFly IN m^.flags) OR (m^.z > m^.floorZ) THEN RETURN END;
  IF (Corpse IN m^.flags) AND ((ABS(m^.mx) > Unit DIV 4) OR (ABS(m^.my) > Unit DIV 4)) THEN
    s := Sector(m); IF m^.floorZ # s^.floor THEN RETURN END
  END;
  IF (ABS(m^.mx) < 4096) AND (ABS(m^.my) < 4096)
     AND ((p = NIL) OR ((p^.cmd.forward = 0) AND (p^.cmd.side = 0))) THEN
    IF p # NIL THEN
      i := 150; LOOP
        IF i > 153 THEN EXIT END;
        IF p^.owner^.state = StateAt(i) THEN Change(p^.owner,149); EXIT END; INC(i)
      END
    END;
    m^.mx := 0; m^.my := 0
  ELSE
    m^.mx := FixedMul(m^.mx,Friction); m^.my := FixedMul(m^.my,Friction)
  END
END P_XYMovement;

PROCEDURE ["C"] P_ZMovement(m: Thing);
VAR p: View; t: Thing; distance, dz: INTEGER; bounce, newer: BOOLEAN;
BEGIN
  p := m^.player;
  IF (p # NIL) AND (m^.z < m^.floorZ) THEN
    DEC(p^.height,m^.floorZ-m^.z); p^.delta := (41*Unit-p^.height) DIV 8
  END;
  INC(m^.z,m^.mz);
  t := m^.target;
  IF (t # NIL) AND (m^.flags * BITSET32{Float,SkullFly,InFloat} = BITSET32{Float}) THEN
    distance := P_AproxDistance(m^.x-t^.x,m^.y-t^.y);
    dz := t^.z + m^.height DIV 2 - m^.z;
    IF (dz < 0) AND (distance < -3*dz) THEN DEC(m^.z,4*Unit)
    ELSIF (dz > 0) AND (distance < 3*dz) THEN INC(m^.z,4*Unit) END
  END;
  IF m^.z <= m^.floorZ THEN
    bounce := SkullFly IN m^.flags; newer := GameVersion() >= 6;
    IF newer AND bounce THEN m^.mz := -m^.mz END;
    IF m^.mz < 0 THEN
      IF (p # NIL) AND (m^.mz < -8*Unit) THEN
        p^.delta := m^.mz DIV 8; S_StartSound(m,34)
      END;
      m^.mz := 0
    END;
    m^.z := m^.floorZ;
    IF NOT newer AND bounce THEN m^.mz := -m^.mz END;
    IF (Missile IN m^.flags) AND NOT (NoClip IN m^.flags) THEN P_ExplodeMissile(m); RETURN END
  ELSIF NOT (NoGravity IN m^.flags) THEN
    IF m^.mz = 0 THEN m^.mz := -2*Unit ELSE DEC(m^.mz,Unit) END
  END;
  IF m^.z + m^.height > m^.ceilingZ THEN
    IF m^.mz > 0 THEN m^.mz := 0 END;
    m^.z := m^.ceilingZ-m^.height;
    IF SkullFly IN m^.flags THEN m^.mz := -m^.mz END;
    IF (Missile IN m^.flags) AND NOT (NoClip IN m^.flags) THEN P_ExplodeMissile(m) END
  END
END P_ZMovement;

PROCEDURE ["C"] P_MobjThinker(m: Thing);
VAR a: ActorData; g: Globals; s: GunState;
BEGIN
  IF (m^.mx # 0) OR (m^.my # 0) OR (SkullFly IN m^.flags) THEN
    P_XYMovement(m);
    IF CAST(size_t,m^.thinker[3]) = MAX(size_t) THEN RETURN END
  END;
  IF (m^.z # m^.floorZ) OR (m^.mz # 0) THEN
    P_ZMovement(m);
    IF CAST(size_t,m^.thinker[3]) = MAX(size_t) THEN RETURN END
  END;
  IF m^.tics # -1 THEN
    DEC(m^.tics);
    IF m^.tics = 0 THEN s := m^.state; Change(m,s^.next) END
  ELSIF CountKill IN m^.flags THEN
    BindActors(a); IF a.respawn^ = 0 THEN RETURN END;
    INC(m^.moveCount); BindMap(g);
    IF (m^.moveCount >= 12*35) AND (g.time^ MOD 32 = 0) AND (P_Random() <= 4) THEN
      P_NightmareRespawn(m)
    END
  END
END P_MobjThinker;

PROCEDURE ["C"] P_SpawnMobj(x, y, z, kind: INTEGER): Thing;
VAR m: Thing; stats: Statistics; s: Area;
BEGIN
  m := Z_Malloc(VAL(INTEGER,SIZE(Actor)),5,NIL);
  m := memset(m,0,SIZE(Actor)); stats := ActorInfo(kind);
  m^.kind := kind; m^.stats := stats;
  m^.x := x; m^.y := y;
  m^.radius := stats^.radius; m^.height := stats^.height;
  m^.flags := CAST(BITSET32,stats^.flags); m^.health := stats^.health;
  IF GameSkill() # 4 THEN m^.reaction := stats^.wait END;
  m^.lastlook := P_Random() MOD 4;
  Install(m,StateAt(stats^.spawn));
  P_SetThingPosition(m); s := Sector(m);
  m^.floorZ := s^.floor; m^.ceilingZ := s^.ceiling;
  IF z = Ground THEN m^.z := m^.floorZ
  ELSIF z = Roof THEN m^.z := m^.ceilingZ-m^.height
  ELSE m^.z := z END;
  m^.thinker[3] := ActorAction(); P_AddThinker(m);
  RETURN m
END P_SpawnMobj;

PROCEDURE ["C"] P_RemoveMobj(m: Thing);
VAR a: ActorData; g: Globals;
BEGIN
  IF (Special IN m^.flags) AND NOT (Dropped IN m^.flags)
     AND (m^.kind # 56) AND (m^.kind # 58) THEN
    BindActors(a); BindMap(g);
    a.queue^[a.head^] := m^.start; a.times^[a.head^] := g.time^;
    a.head^ := (a.head^+1) MOD 128;
    IF a.head^ = a.tail^ THEN a.tail^ := (a.tail^+1) MOD 128 END
  END;
  P_UnsetThingPosition(m); S_StopSound(m); P_RemoveThinker(m)
END P_RemoveMobj;

PROCEDURE Lookup(at: Start): INTEGER;
VAR i: INTEGER; stats: Statistics;
BEGIN
  FOR i := 0 TO 136 DO
    stats := ActorInfo(i);
    IF stats^.number = VAL(INTEGER,at^.kind) THEN RETURN i END
  END;
  I_Error("P_SpawnMapThing: Unknown type %i at (%i, %i)",
          VAL(INTEGER,at^.kind),VAL(INTEGER,at^.x),VAL(INTEGER,at^.y));
  RETURN 0
END Lookup;

PROCEDURE Facing(at: Start): CARDINAL;
BEGIN RETURN VAL(CARDINAL,VAL(INTEGER,at^.angle) / 45)*20000000H END Facing;

PROCEDURE Place(at: Start; kind: INTEGER): Thing;
VAR stats: Statistics; z: INTEGER; m: Thing;
BEGIN
  stats := ActorInfo(kind);
  IF Hanging IN CAST(BITSET32,stats^.flags) THEN z := Roof ELSE z := Ground END;
  m := P_SpawnMobj(VAL(INTEGER,at^.x)*Unit,VAL(INTEGER,at^.y)*Unit,z,kind);
  m^.start := at^; m^.angle := Facing(at);
  RETURN m
END Place;

PROCEDURE ["C"] P_NightmareRespawn(old: Thing);
VAR x, y: INTEGER; at: Start; leaf: Subsector; s: Area; m: Thing;
BEGIN
  at := ADR(old^.start);
  x := VAL(INTEGER,at^.x)*Unit; y := VAL(INTEGER,at^.y)*Unit;
  IF P_CheckPosition(old,x,y) = 0 THEN RETURN END;
  s := Sector(old); S_StartSound(P_SpawnMobj(old^.x,old^.y,s^.floor,39),35);
  leaf := R_PointInSubsector(x,y);
  S_StartSound(P_SpawnMobj(x,y,leaf^^.floor,39),35);
  m := Place(at,old^.kind);
  IF ODD(VAL(INTEGER,at^.options) DIV 8) THEN INCL(m^.flags,Ambush) END;
  m^.reaction := 18; P_RemoveMobj(old)
END P_NightmareRespawn;

PROCEDURE ["C"] P_RespawnSpecials;
VAR a: ActorData; g: Globals; at: Start; x, y: INTEGER; leaf: Subsector; m: Thing;
BEGIN
  IF DeathMatch() # 2 THEN RETURN END;
  BindActors(a); BindMap(g);
  IF (a.head^ = a.tail^) OR (g.time^-a.times^[a.tail^] < 30*35) THEN RETURN END;
  at := ADR(a.queue^[a.tail^]);
  x := VAL(INTEGER,at^.x)*Unit; y := VAL(INTEGER,at^.y)*Unit;
  leaf := R_PointInSubsector(x,y);
  S_StartSound(P_SpawnMobj(x,y,leaf^^.floor,40),90);
  m := Place(at,Lookup(at)); a.tail^ := (a.tail^+1) MOD 128
END P_RespawnSpecials;

PROCEDURE ["C"] P_SpawnPlayer(at: Start);
VAR id, i: INTEGER; p: View; m: Thing;
BEGIN
  id := VAL(INTEGER,at^.kind)-1;
  IF (id < 0) OR (id >= 4) OR (PlayerInGame(id) = 0) THEN RETURN END;
  p := PlayerAt(id);
  IF p^.state = 2 THEN G_PlayerReborn(id) END;
  m := P_SpawnMobj(VAL(INTEGER,at^.x)*Unit,VAL(INTEGER,at^.y)*Unit,Ground,0);
  m^.flags := m^.flags + CAST(BITSET32,id*4000000H);
  m^.angle := Facing(at); m^.player := p; m^.health := p^.health;
  p^.owner := m; p^.state := 0; p^.refire := 0; p^.message := NIL;
  p^.damage := 0; p^.bonus := 0; p^.extra := 0; p^.light := 0; p^.height := 41*Unit;
  P_SetupPsprites(p);
  IF DeathMatch() # 0 THEN FOR i := 0 TO 5 DO p^.keys[i] := 1 END END;
  IF id = ConsolePlayer() THEN ST_Start; HU_Start END
END P_SpawnPlayer;

PROCEDURE ["C"] P_SpawnMapThing(at: Start);
VAR id, skill, bit, kind: INTEGER; a: ActorData; flags, options: BITSET32;
    m: Thing; stats: Statistics;
BEGIN
  id := VAL(INTEGER,at^.kind); BindActors(a);
  IF id = 11 THEN
    IF CAST(size_t,a.next^) < CAST(size_t,a.deathStarts)+100 THEN
      a.next^^ := at^; a.next^ := ADDADR(a.next^,SIZE(SpawnPoint))
    END;
    RETURN
  END;
  IF id <= 0 THEN RETURN END;
  IF id <= 4 THEN
    a.players^[id-1] := at^;
    IF DeathMatch() = 0 THEN P_SpawnPlayer(at) END;
    RETURN
  END;
  options := CAST(BITSET32,VAL(INTEGER,at^.options));
  IF (IsNetGame() = 0) AND (4 IN options) THEN RETURN END;
  skill := GameSkill();
  IF skill < 0 THEN RETURN ELSIF skill <= 1 THEN bit := 0
  ELSIF skill >= 3 THEN bit := 2 ELSE bit := 1 END;
  IF NOT (bit IN options) THEN RETURN END;
  kind := Lookup(at); stats := ActorInfo(kind); flags := CAST(BITSET32,stats^.flags);
  IF (DeathMatch() # 0) AND (NotDM IN flags) THEN RETURN END;
  IF (a.noMonsters^ # 0) AND ((kind = 18) OR (CountKill IN flags)) THEN RETURN END;
  m := Place(at,kind);
  IF m^.tics > 0 THEN m^.tics := 1 + P_Random() MOD m^.tics END;
  IF CountKill IN m^.flags THEN INC(a.kills^) END;
  IF CountItem IN m^.flags THEN INC(a.items^) END;
  IF 3 IN options THEN INCL(m^.flags,Ambush) END
END P_SpawnMapThing;

PROCEDURE Spread(): INTEGER;
VAR first: INTEGER;
BEGIN first := P_Random(); RETURN first-P_Random() END Spread;

PROCEDURE ["C"] P_SpawnPuff(x, y, z: INTEGER);
VAR m: Thing; g: Globals;
BEGIN
  m := P_SpawnMobj(x,y,z+Spread()*1024,37);
  m^.mz := Unit; Shorten(m); BindMap(g);
  IF g.reach^ = 64*Unit THEN Change(m,95) END
END P_SpawnPuff;

PROCEDURE ["C"] P_SpawnBlood(x, y, z, damage: INTEGER);
VAR m: Thing;
BEGIN
  m := P_SpawnMobj(x,y,z+Spread()*1024,38);
  m^.mz := 2*Unit; Shorten(m);
  IF damage < 9 THEN Change(m,92) ELSIF damage <= 12 THEN Change(m,91) END
END P_SpawnBlood;

PROCEDURE ["C"] P_CheckMissileSpawn(m: Thing);
BEGIN
  Shorten(m);
  INC(m^.x,m^.mx DIV 2); INC(m^.y,m^.my DIV 2); INC(m^.z,m^.mz DIV 2);
  IF P_TryMove(m,m^.x,m^.y) = 0 THEN P_ExplodeMissile(m) END
END P_CheckMissileSpawn;

PROCEDURE ["C"] P_SubstNullMobj(m: Thing): Thing;
BEGIN
  IF m # NIL THEN RETURN m END;
  dummy.x := 0; dummy.y := 0; dummy.z := 0; dummy.flags := BITSET32{};
  RETURN ADR(dummy)
END P_SubstNullMobj;

PROCEDURE Projectile(src: Thing; kind: INTEGER): Thing;
VAR m: Thing;
BEGIN
  m := P_SpawnMobj(src^.x,src^.y,src^.z+32*Unit,kind);
  IF m^.stats^.greeting # 0 THEN S_StartSound(m,m^.stats^.greeting) END;
  m^.target := src;
  RETURN m
END Projectile;

PROCEDURE Steer(m: Thing; angle: CARDINAL);
VAR g: Globals; i: INTEGER;
BEGIN
  m^.angle := angle; i := VAL(INTEGER,angle DIV 524288); BindMap(g);
  m^.mx := FixedMul(m^.stats^.speed,g.sine^[i+2048]);
  m^.my := FixedMul(m^.stats^.speed,g.sine^[i])
END Steer;

PROCEDURE ["C"] P_SpawnMissile(src, dest: Thing; kind: INTEGER): Thing;
VAR m: Thing; angle: CARDINAL; time: INTEGER;
BEGIN
  m := Projectile(src,kind);
  angle := R_PointToAngle2(src^.x,src^.y,dest^.x,dest^.y);
  IF Shadow IN dest^.flags THEN angle := angle + CAST(CARDINAL,Spread()*1048576) END;
  Steer(m,angle);
  time := P_AproxDistance(dest^.x-src^.x,dest^.y-src^.y) / m^.stats^.speed;
  IF time < 1 THEN time := 1 END;
  m^.mz := (dest^.z-src^.z) / time; P_CheckMissileSpawn(m);
  RETURN m
END P_SpawnMissile;

PROCEDURE ["C"] P_SpawnPlayerMissile(src: Thing; kind: INTEGER);
VAR m: Thing; angle: CARDINAL; slope: INTEGER; g: Globals;
BEGIN
  angle := src^.angle; BindMap(g);
  slope := P_AimLineAttack(src,angle,1024*Unit);
  IF g.target^ = NIL THEN
    INC(angle,4000000H); slope := P_AimLineAttack(src,angle,1024*Unit)
  END;
  IF g.target^ = NIL THEN
    DEC(angle,8000000H); slope := P_AimLineAttack(src,angle,1024*Unit)
  END;
  IF g.target^ = NIL THEN angle := src^.angle; slope := 0 END;
  m := Projectile(src,kind); Steer(m,angle);
  m^.mz := FixedMul(m^.stats^.speed,slope); P_CheckMissileSpawn(m)
END P_SpawnPlayerMissile;
END Actors.
