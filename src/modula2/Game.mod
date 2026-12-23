(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Game;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, CAST, BITSET32, size_t;
FROM MapAPI IMPORT DesktopPreference, Command, SpawnPoint, MapEvent, Thing, View, GunState, Statistics,
  GameBindings, BindGame, Keys, ControlAddresses, ActorData, BindActors, SaveData, BindSave,
  Ammo, AmmoLimits, Snapshot, DemoBytes, Subsector, PlayerAt, StateAt, ActorInfo,
  GameMode, GameVersion, P_SetupLevel, P_SpawnPlayer, P_SpawnMobj, P_RemoveMobj,
  P_CheckPosition, P_Random, M_ClearRandom, R_PointInSubsector, R_FlatNumForName,
  R_TextureNumForName, R_ExecuteSetViewSize, R_FillBackScreen, S_StartSound, S_PauseSound,
  S_ResumeSound, M_StartControlPanel, HU_dequeueChatChar, HU_Responder, ST_Responder,
  AM_Responder, F_Responder, P_Ticker, ST_Ticker, AM_Ticker, HU_Ticker, WI_Ticker,
  F_Ticker, D_PageTicker, D_AdvanceDemo, AM_Stop, F_StartFinale, WI_Start, WI_End, StatCopy,
  V_ScreenShot, Z_CheckHeap, Z_Malloc, Z_Free, W_CacheLumpName, W_CheckNumForName,
  W_LumpLength, W_ReleaseLumpName, I_Error, I_GetTime, I_Quit, M_StringCopy,
  M_CheckParm, M_CheckParmWithArgs, M_WriteFile, DoomTempPath, DoomFormatText,
  DoomCheckFile, DoomSealFile, DoomReplaceFile, free, puts, M_LoadResult, D_StartTitle, D_DoAdvanceDemo,
  fopen, fclose, ftell, remove, memcpy, memset, strlen, atoi, Argument,
  P_SaveGameFile, P_ReadSaveGameHeader, P_ReadSaveGameEOF,
  P_WriteSaveGameHeader, P_WriteSaveGameEOF, P_ArchivePlayers, P_ArchiveWorld,
  P_ArchiveThinkers, P_ArchiveSpecials, P_UnArchivePlayers, P_UnArchiveWorld,
  P_UnArchiveThinkers, P_UnArchiveSpecials, DoomFormatPair, DoomDemoWarning, DoomReportTime;
TYPE
  Click = RECORD held: BOOLEAN; age,times: INTEGER END;
  Text = POINTER TO ARRAY [0..65535] OF CHAR;
VAR
  g: GameBindings; k: Keys;
  oldState,skill,episode,map,slot,startTime: INTEGER;
  turbo: ARRAY [0..3] OF BOOLEAN;
  notice: ARRAY [0..79] OF CHAR;
  controlTip,saved,shot: ARRAY [0..31] OF CHAR;
  consistency: ARRAY [0..3],[0..127] OF CARDINAL8;
  bodies: ARRAY [0..31] OF Thing;
  secretExit: BOOLEAN;
  saveName: ARRAY [0..4095] OF CHAR;
  description: ARRAY [0..31] OF CHAR;
  demoName: ADDRESS; playName: Text;
  keys: ARRAY [0..255] OF BOOLEAN;
  mouse,joy: BITSET32;
  joyX,joyY,joySide,turnHeld,carry,nextWeapon: INTEGER;
  moveClick,strafeClick: Click;

PROCEDURE Bind;
BEGIN BindGame(g); k := ControlAddresses() END Bind;
PROCEDURE Down(key: INTEGER): BOOLEAN;
BEGIN RETURN (key >= 0) AND (key < 256) AND keys[key] END Down;
PROCEDURE Button(mask: BITSET32; i: INTEGER): BOOLEAN;
BEGIN RETURN (i >= 0) AND (i < 32) AND (i IN mask) END Button;
PROCEDURE Axis(n: INTEGER): INTEGER;
BEGIN IF n < 0 THEN RETURN -1 ELSIF n > 0 THEN RETURN 1 ELSE RETURN 0 END END Axis;
PROCEDURE Clamp(n,b: INTEGER): INTEGER;
BEGIN IF n < -b THEN RETURN -b ELSIF n > b THEN RETURN b ELSE RETURN n END END Clamp;

PROCEDURE Available(p: View; weapon: INTEGER): BOOLEAN;
BEGIN
  IF (weapon = 8) AND ((g.mission^ = 0) OR (g.mission^ = 4)) THEN RETURN FALSE END;
  IF ((weapon = 5) OR (weapon = 6)) AND (g.mission^ = 0) AND (GameMode() = 0) THEN RETURN FALSE END;
  IF (weapon = 0) AND (p^.owned[7] # 0) AND (p^.powers[1] = 0) THEN RETURN FALSE END;
  RETURN p^.owned[weapon] # 0
END Available;

PROCEDURE WeaponKey(): INTEGER;
VAR p: View; i,j,current: INTEGER; order: ARRAY [0..8] OF INTEGER;
BEGIN
  IF (g.state^ = 0) AND (nextWeapon # 0) THEN
    order[0] := 0; order[1] := 7; order[2] := 1; order[3] := 2; order[4] := 8;
    order[5] := 3; order[6] := 4; order[7] := 5; order[8] := 6;
    p := PlayerAt(g.local^); current := p^.pending;
    IF current = 10 THEN current := p^.ready END;
    i := 0; WHILE (i < 9) AND (order[i] # current) DO INC(i) END;
    j := 0;
    REPEAT i := (i+9+nextWeapon) MOD 9; INC(j) UNTIL Available(p,order[i]) OR (j = 9);
    IF order[i] = 7 THEN RETURN 0 ELSIF order[i] = 8 THEN RETURN 2 ELSE RETURN order[i] END
  END;
  FOR i := 1 TO 8 DO IF Down(k^.weapons[i]^) THEN RETURN i-1 END END;
  RETURN -1
END WeaponKey;

PROCEDURE DoubleClick(VAR c: Click; pressed: BOOLEAN): BOOLEAN;
BEGIN
  IF (c.held # pressed) AND (c.age > 1) THEN
    c.held := pressed;
    IF pressed THEN INC(c.times) END;
    IF c.times = 2 THEN c.times := 0; RETURN TRUE END;
    c.age := 0
  ELSE
    INC(c.age,g.dup^);
    IF c.age > 20 THEN c.held := FALSE; c.times := 0 END
  END;
  RETURN FALSE
END DoubleClick;

PROCEDURE ["C"] G_CmdChecksum(VAR cmd: Command): INTEGER;
VAR w: POINTER TO ARRAY [0..3] OF INTEGER;
BEGIN w := ADR(cmd); RETURN w^[0]+w^[1]+w^[2] END G_CmdChecksum;

PROCEDURE ["C"] G_BuildTiccmd(VAR cmd: Command; tic: INTEGER);
VAR held,strafe,moving: BOOLEAN; ignored: ADDRESS;
    speed,ts,dx,forward,side,turn,weapon,desired: INTEGER; flags: BITSET32;
BEGIN
  Bind; ignored := memset(ADR(cmd),0,16);
  cmd.check := consistency[g.local^,tic MOD 128];
  held := Button(mouse,k^.mouseStrafe^) OR Button(joy,k^.joyStrafe^);
  strafe := Down(k^.strafe^) OR held;
  speed := 0;
  IF (k^.speed^ >= 256) OR (k^.joySpeed^ >= 20) OR Down(k^.speed^) OR
      Button(joy,k^.joySpeed^) THEN speed := 1 END;
  IF DesktopPreference(17,0) # 0 THEN speed := 1-speed END;
  IF (joyX # 0) OR Down(k^.right^) OR Down(k^.left^) THEN INC(turnHeld,g.dup^) ELSE turnHeld := 0 END;
  IF turnHeld < 6 THEN ts := 2 ELSE ts := speed END;
  dx := Axis(joyX); turn := 0; side := 0;
  IF Down(k^.right^) THEN INC(dx) END;
  IF Down(k^.left^) THEN DEC(dx) END;
  IF strafe THEN side := dx*g.side^[speed] ELSE turn := -dx*g.turn^[ts] END;
  forward := -Axis(joyY)*g.forward^[speed];
  IF Down(k^.up^) THEN INC(forward,g.forward^[speed]) END;
  IF Down(k^.down^) THEN DEC(forward,g.forward^[speed]) END;
  IF Down(k^.strafeLeft^) OR Button(joy,k^.joyLeft^) OR Button(mouse,k^.mouseLeft^) OR
    (joySide < 0) THEN DEC(side,g.side^[speed]) END;
  IF Down(k^.strafeRight^) OR Button(joy,k^.joyRight^) OR Button(mouse,k^.mouseRight^) OR
    (joySide > 0) THEN INC(side,g.side^[speed]) END;
  cmd.chat := HU_dequeueChatChar(); flags := BITSET32{};
  IF Down(k^.fire^) OR Button(mouse,k^.mouseFire^) OR Button(joy,k^.joyFire^) THEN INCL(flags,0) END;
  IF Down(k^.use^) OR Button(mouse,k^.mouseUse^) OR Button(joy,k^.joyUse^) THEN
    INCL(flags,1); moveClick.times := 0
  END;
  weapon := WeaponKey(); nextWeapon := 0;
  IF weapon >= 0 THEN flags := flags + CAST(BITSET32,4+8*weapon) END;
  moving := Button(mouse,k^.mouseForward^);
  IF moving THEN INC(forward,g.forward^[speed]) END;
  IF Button(mouse,k^.mouseBack^) THEN DEC(forward,g.forward^[speed]) END;
  IF k^.doubleClick^ # 0 THEN
    IF DoubleClick(moveClick,moving) THEN INCL(flags,1) END;
    IF DoubleClick(strafeClick,held) THEN INCL(flags,1) END
  END;
  INC(forward,g.dy^);
  IF strafe THEN INC(side,2*g.dx^) ELSE DEC(turn,8*g.dx^) END;
  IF g.dx^ = 0 THEN g.speed^ := 0 END;
  g.dx^ := 0; g.dy^ := 0;
  cmd.forward := VAL(INTEGER8,Clamp(forward,g.forward^[1]));
  cmd.side := VAL(INTEGER8,Clamp(side,g.forward^[1]));
  IF g.sendPause^ # 0 THEN g.sendPause^ := 0; flags := BITSET32{0,7} END;
  IF g.sendSave^ # 0 THEN g.sendSave^ := 0; flags := CAST(BITSET32,130+slot*4) END;
  cmd.buttons := VAL(CARDINAL8,CAST(CARDINAL,flags));
  cmd.turn := VAL(INTEGER16,turn);
  IF g.low^ # 0 THEN
    desired := VAL(INTEGER,VAL(INTEGER16,turn+carry));
    cmd.turn := VAL(INTEGER16,((desired+128) DIV 256)*256);
    carry := VAL(INTEGER,VAL(INTEGER16,desired-VAL(INTEGER,cmd.turn)))
  END
END G_BuildTiccmd;

PROCEDURE Buttons(VAR current: BITSET32; bits,n,back,ahead: INTEGER);
VAR i: INTEGER; mask: BITSET32;
BEGIN
  mask := CAST(BITSET32,bits);
  FOR i := 0 TO n-1 DO
    IF (i IN mask) AND NOT (i IN current) THEN
      IF i = back THEN nextWeapon := -1 ELSIF i = ahead THEN nextWeapon := 1 END
    END
  END;
  current := mask
END Buttons;

PROCEDURE ["C"] G_Responder(VAR e: MapEvent): INTEGER;
VAR code: INTEGER;
BEGIN
  Bind; code := e.code;
  IF (g.state^ = 0) AND (e.kind = 0) AND (code = k^.spy^) AND
    ((g.single^ # 0) OR (g.dm^ = 0)) THEN
    REPEAT g.display^ := (g.display^+1) MOD 4
    UNTIL (g.active^[g.display^] # 0) OR (g.display^ = g.local^);
    RETURN 1
  END;
  IF (g.action^ = 0) AND (g.single^ = 0) AND ((g.playback^ # 0) OR (g.state^ = 3)) THEN
    IF (e.kind = 0) OR (((e.kind = 2) OR (e.kind = 3)) AND (code # 0)) THEN
      M_StartControlPanel; RETURN 1
    END;
    RETURN 0
  END;
  IF (g.state^ = 0) AND ((HU_Responder(e) # 0) OR (ST_Responder(e) # 0) OR
     (AM_Responder(e) # 0)) THEN RETURN 1 END;
  IF (g.state^ = 2) AND (F_Responder(e) # 0) THEN RETURN 1 END;
  CASE e.kind OF
    0:
      IF code = k^.prevWeapon^ THEN nextWeapon := -1
      ELSIF code = k^.nextWeapon^ THEN nextWeapon := 1 END;
      IF code = k^.pause^ THEN g.sendPause^ := 1
      ELSIF (code >= 0) AND (code < 256) THEN keys[code] := TRUE END
  | 1:
      IF (code >= 0) AND (code < 256) THEN keys[code] := FALSE END;
      RETURN 0
  | 2:
      IF g.test^ # 0 THEN g.speed^ := ABS(e.key) END;
      Buttons(mouse,code,8,k^.mousePrev^,k^.mouseNext^);
      g.dx^ := e.key*(g.sensitivity^+5) / 10; g.dy^ := e.x*(g.sensitivity^+5) / 10
  | 3:
      Buttons(joy,code,20,k^.joyPrev^,k^.joyNext^);
      joyX := e.key; joyY := e.x; joySide := e.y
  ELSE RETURN 0 END;
  RETURN 1
END G_Responder;

PROCEDURE ["C"] G_PlayerReborn(i: INTEGER);
VAR p: View; counts: ARRAY [0..3] OF INTEGER; limits: Ammo; ignored: ADDRESS;
    kills,items,secrets,j: INTEGER;
BEGIN
  p := PlayerAt(i); kills := p^.kills; items := p^.items; secrets := p^.secrets;
  FOR j := 0 TO 3 DO counts[j] := p^.frags[j] END;
  ignored := memset(p,0,SIZE(p^));
  p^.kills := kills; p^.items := items; p^.secrets := secrets;
  limits := AmmoLimits();
  FOR j := 0 TO 3 DO p^.frags[j] := counts[j]; p^.limits[j] := limits^[j] END;
  p^.used := 1; p^.attack := 1; p^.health := 100;
  p^.ready := 1; p^.pending := 1; p^.owned[0] := 1; p^.owned[1] := 1; p^.ammo[0] := 50
END G_PlayerReborn;

PROCEDURE ["C"] G_InitPlayer(i: INTEGER);
BEGIN G_PlayerReborn(i) END G_InitPlayer;

PROCEDURE ["C"] G_CheckSpot(i: INTEGER; VAR start: SpawnPoint): INTEGER;
VAR x,y,j,n,dx,dy,angle: INTEGER; p: View; m,fog: Thing; leaf: Subsector;
BEGIN
  Bind; p := PlayerAt(i); m := p^.owner;
  x := VAL(INTEGER,start.x)*65536; y := VAL(INTEGER,start.y)*65536;
  IF m = NIL THEN
    FOR j := 0 TO i-1 DO
      p := PlayerAt(j);
      IF (p^.owner # NIL) AND (p^.owner^.x = x) AND (p^.owner^.y = y) THEN RETURN 0 END
    END;
    RETURN 1
  END;
  IF P_CheckPosition(m,x,y) = 0 THEN RETURN 0 END;
  n := g.bodies^ MOD 32;
  IF g.bodies^ >= 32 THEN P_RemoveMobj(bodies[n]) END;
  bodies[n] := m; INC(g.bodies^);
  leaf := R_PointInSubsector(x,y);
  angle := (VAL(INTEGER,start.angle) / 45)*1024;
  CASE angle OF
    0,1024,2048,3072: dx := g.sine^[angle+2048]; dy := g.sine^[angle]
  | 4096,5120: dx := g.tangent^[angle-2048]; dy := g.tangent^[angle-4096]
  | 6144,7168: dx := g.sine^[angle-6144]; dy := g.tangent^[angle-4096]
  ELSE I_Error("G_CheckSpot: unexpected angle %d",angle); RETURN 0 END;
  fog := P_SpawnMobj(x+20*dx,y+20*dy,leaf^^.floor,39);
  p := PlayerAt(g.local^);
  IF p^.z # 1 THEN S_StartSound(fog,35) END;
  RETURN 1
END G_CheckSpot;

PROCEDURE ["C"] G_DeathMatchSpawnPlayer(i: INTEGER);
VAR a: ActorData; n,j,s: INTEGER;
BEGIN
  BindActors(a);
  n := VAL(INTEGER,CAST(size_t,a.next^)-CAST(size_t,a.deathStarts)) DIV 10;
  IF n < 4 THEN I_Error("Only %i deathmatch spots, 4 required",n) END;
  FOR j := 1 TO 20 DO
    s := P_Random() MOD n;
    IF G_CheckSpot(i,a.deathStarts^[s]) # 0 THEN
      a.deathStarts^[s].kind := VAL(INTEGER16,i+1);
      P_SpawnPlayer(a.deathStarts^[s]); RETURN
    END
  END;
  P_SpawnPlayer(a.players^[i])
END G_DeathMatchSpawnPlayer;

PROCEDURE ["C"] G_DoReborn(i: INTEGER);
VAR p: View; a: ActorData; j: INTEGER;
BEGIN
  Bind;
  IF g.net^ = 0 THEN g.action^ := 1; RETURN END;
  p := PlayerAt(i); p^.owner^.player := NIL;
  IF g.dm^ # 0 THEN G_DeathMatchSpawnPlayer(i); RETURN END;
  BindActors(a);
  IF G_CheckSpot(i,a.players^[i]) # 0 THEN P_SpawnPlayer(a.players^[i]); RETURN END;
  FOR j := 0 TO 3 DO
    IF G_CheckSpot(i,a.players^[j]) # 0 THEN
      a.players^[j].kind := VAL(INTEGER16,i+1); P_SpawnPlayer(a.players^[j]);
      a.players^[j].kind := VAL(INTEGER16,j+1); RETURN
    END
  END;
  P_SpawnPlayer(a.players^[i])
END G_DoReborn;

PROCEDURE Sky;
VAR n: INTEGER; name: ARRAY [0..4] OF CHAR;
BEGIN
  n := g.episode^;
  IF GameMode() = 2 THEN
    IF g.map^ < 12 THEN n := 1 ELSIF g.map^ < 21 THEN n := 2 ELSE n := 3 END
  END;
  IF (n < 1) OR (n > 4) THEN n := 1 END;
  name := "SKY1"; name[3] := CHR(48+n);
  g.sky^ := R_TextureNumForName(ADR(name))
END Sky;

PROCEDURE ["C"] G_DoLoadLevel;
VAR i,j: INTEGER; p: View; name: ARRAY [0..6] OF CHAR;
BEGIN
  Bind; name := "F_SKY1"; g.skyFlat^ := R_FlatNumForName(ADR(name));
  IF (GameMode() = 2) AND ((GameVersion() = 8) OR (GameVersion() = 9)) THEN Sky END;
  g.start^ := g.tic^;
  IF g.wipe^ = 0 THEN g.wipe^ := -1 END;
  g.state^ := 0;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i); turbo[i] := FALSE;
    IF (g.active^[i] # 0) AND (p^.state = 1) THEN p^.state := 2 END;
    FOR j := 0 TO 3 DO p^.frags[j] := 0 END
  END;
  P_SetupLevel(g.episode^,g.map^,0,g.skill^);
  g.display^ := g.local^; g.action^ := 0; Z_CheckHeap;
  FOR i := 0 TO 255 DO keys[i] := FALSE END;
  joyX := 0; joyY := 0; joySide := 0; g.dx^ := 0; g.dy^ := 0;
  g.sendPause^ := 0; g.sendSave^ := 0; g.paused^ := 0;
  mouse := BITSET32{}; joy := BITSET32{};
  IF g.test^ # 0 THEN p := PlayerAt(g.local^); controlTip := "Press escape to quit."; p^.message := ADR(controlTip) END
END G_DoLoadLevel;

PROCEDURE ["C"] G_InitNew(level,ep,number: INTEGER);
VAR fast: BOOLEAN; i: INTEGER; p: View; s: GunState; info: Statistics;
BEGIN
  Bind;
  IF g.paused^ # 0 THEN g.paused^ := 0; S_ResumeSound END;
  IF level > 4 THEN level := 4 END;
  IF GameVersion() >= 6 THEN
    IF ep = 0 THEN ep := 4 END
  ELSIF ep < 1 THEN ep := 1 ELSIF ep > 3 THEN ep := 3 END;
  IF (GameMode() = 0) AND (ep > 1) THEN ep := 1 END;
  IF number < 1 THEN number := 1 END;
  IF (number > 9) AND (GameMode() # 2) THEN number := 9 END;
  M_ClearRandom;
  IF (level = 4) OR (g.respawnFlag^ # 0) THEN g.respawn^ := 1 ELSE g.respawn^ := 0 END;
  fast := (g.fast^ # 0) OR ((level = 4) AND (g.skill^ # 4));
  IF fast OR ((level # 4) AND (g.skill^ = 4)) THEN
    FOR i := 477 TO 489 DO
      s := StateAt(i);
      IF fast THEN s^.tics := s^.tics DIV 2 ELSE s^.tics := s^.tics*2 END
    END;
    info := ActorInfo(16);
    IF fast THEN info^.speed := 20*65536 ELSE info^.speed := 15*65536 END;
    FOR i := 31 TO 32 DO
      info := ActorInfo(i);
      IF fast THEN info^.speed := 20*65536 ELSE info^.speed := 10*65536 END
    END
  END;
  FOR i := 0 TO 3 DO p := PlayerAt(i); p^.state := 2 END;
  g.user^ := 1; g.paused^ := 0; g.playback^ := 0; g.automap^ := 0; g.view^ := 1;
  g.episode^ := ep; g.map^ := number; g.skill^ := level;
  Sky; G_DoLoadLevel
END G_InitNew;

PROCEDURE ResetSession;
VAR i: INTEGER;
BEGIN
  g.playback^ := 0; g.netDemo^ := 0; g.net^ := 0; g.dm^ := 0;
  FOR i := 1 TO 3 DO g.active^[i] := 0 END;
  g.respawnFlag^ := 0; g.fast^ := 0; g.noMonsters^ := 0; g.local^ := 0
END ResetSession;

PROCEDURE ["C"] G_DeferedInitNew(level,ep,number: INTEGER);
BEGIN Bind; skill := level; episode := ep; map := number; g.action^ := 2 END G_DeferedInitNew;
PROCEDURE ["C"] G_DoNewGame;
BEGIN Bind; ResetSession; G_InitNew(skill,episode,map); g.action^ := 0 END G_DoNewGame;
PROCEDURE ["C"] G_ScreenShot;
BEGIN Bind; g.action^ := 9 END G_ScreenShot;
PROCEDURE ["C"] G_ExitLevel;
BEGIN Bind; secretExit := FALSE; g.action^ := 6 END G_ExitLevel;
PROCEDURE ["C"] G_SecretExitLevel;
VAR name: ARRAY [0..5] OF CHAR;
BEGIN
  Bind; name := "map31";
  secretExit := (GameMode() # 2) OR (W_CheckNumForName(ADR(name)) >= 0); g.action^ := 6
END G_SecretExitLevel;

PROCEDURE ["C"] G_PlayerFinishLevel(i: INTEGER);
VAR j: INTEGER; p: View;
BEGIN
  p := PlayerAt(i);
  FOR j := 0 TO 5 DO p^.powers[j] := 0; p^.keys[j] := 0 END;
  EXCL(p^.owner^.flags,18);
  p^.extra := 0; p^.light := 0; p^.damage := 0; p^.bonus := 0
END G_PlayerFinishLevel;

PROCEDURE ParSeconds(ep,n: INTEGER): INTEGER;
BEGIN
  IF (GameMode() = 2) OR (ep >= 4) THEN
    IF GameMode() # 2 THEN INC(n) END;
    CASE n OF
      1,32: RETURN 30 | 2,5,10: RETURN 90 | 3,4,7,8,31: RETURN 120
    | 6,12,13,14,16,18,20,22,24,25: RETURN 150
    | 9: RETURN 270 | 11,15,19: RETURN 210 | 17,28: RETURN 420
    | 21: RETURN 240 | 23,30: RETURN 180 | 26,29: RETURN 300 | 27: RETURN 330
    ELSE RETURN 0 END
  END;
  CASE ep*10+n OF
    11,18,28,38: RETURN 30 | 12: RETURN 75 | 13,24: RETURN 120
  | 14,21,22,23,25,31,33,35,36: RETURN 90 | 15,19,37: RETURN 165
  | 16,17: RETURN 180 | 26: RETURN 360 | 27: RETURN 240 | 29: RETURN 170
  | 32: RETURN 45 | 34: RETURN 150 | 39: RETURN 135
  ELSE RETURN 0 END
END ParSeconds;

PROCEDURE Destination(): INTEGER;
BEGIN
  IF GameMode() = 2 THEN
    IF secretExit THEN
      IF g.map^ = 15 THEN RETURN 30 ELSIF g.map^ = 31 THEN RETURN 31 END;
      RETURN g.results^.next
    END;
    IF (g.map^ = 31) OR (g.map^ = 32) THEN RETURN 15 END
  ELSIF secretExit THEN RETURN 8
  ELSIF g.map^ = 9 THEN
    CASE g.episode^ OF
      1,6: RETURN 3 | 2: RETURN 5 | 3,5: RETURN 6 | 4: RETURN 2
    ELSE RETURN 7 END
  END;
  RETURN g.map^
END Destination;

PROCEDURE ["C"] G_DoCompleted;
VAR i,j: INTEGER; p: View; wb: Snapshot;
BEGIN
  Bind; g.action^ := 0;
  FOR i := 0 TO 3 DO IF g.active^[i] # 0 THEN G_PlayerFinishLevel(i) END END;
  IF g.automap^ # 0 THEN AM_Stop END;
  IF GameMode() # 2 THEN
    IF (g.map^ = 8) OR ((GameVersion() = 9) AND (g.map^ = 5)) THEN
      IF g.episode^ > 4 THEN D_StartTitle; D_DoAdvanceDemo ELSE g.action^ := 7 END;
      RETURN
    END;
    IF g.map^ = 9 THEN FOR i := 0 TO 3 DO p := PlayerAt(i); p^.secret := 1 END END
  END;
  wb := g.results; p := PlayerAt(g.local^);
  wb^.secret := p^.secret; wb^.episode := g.episode^-1; wb^.last := g.map^-1;
  wb^.next := Destination();
  wb^.kills := g.kills^; wb^.items := g.items^; wb^.secrets := g.secrets^; wb^.frags := 0;
  wb^.par := 35*ParSeconds(g.episode^,g.map^); wb^.local := g.local^;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i);
    wb^.players[i].active := g.active^[i]; wb^.players[i].kills := p^.kills;
    wb^.players[i].items := p^.items; wb^.players[i].secrets := p^.secrets;
    wb^.players[i].time := g.time^;
    FOR j := 0 TO 3 DO wb^.players[i].frags[j] := p^.frags[j] END
  END;
  g.state^ := 1; g.view^ := 0; g.automap^ := 0; StatCopy(wb); WI_Start(wb)
END G_DoCompleted;

PROCEDURE ["C"] G_WorldDone;
VAR p: View;
BEGIN
  Bind; g.action^ := 8;
  IF secretExit THEN p := PlayerAt(g.local^); p^.secret := 1 END;
  IF GameMode() = 2 THEN
    CASE g.map^ OF
      6,11,20,30: F_StartFinale
    | 15,31: IF secretExit THEN F_StartFinale END
    ELSE END
  END
END G_WorldDone;
PROCEDURE ["C"] G_DoWorldDone;
BEGIN
  Bind; g.state^ := 0; g.map^ := g.results^.next+1; G_DoLoadLevel; g.action^ := 0; g.view^ := 1
END G_DoWorldDone;

PROCEDURE ["C"] G_LoadGame(path: ADDRESS);
VAR ok: INTEGER;
BEGIN Bind; ok := M_StringCopy(ADR(saveName),path,4096); g.action^ := 3 END G_LoadGame;

PROCEDURE RejectLoad;
VAR p: View; rc: INTEGER;
BEGIN
  M_LoadResult(0);
  saved := "Save unavailable.";
  rc := puts("Save unavailable or incompatible.");
  IF g.user^ # 0 THEN p := PlayerAt(g.local^); p^.message := ADR(saved)
  ELSE D_StartTitle; D_DoAdvanceDemo END
END RejectLoad;

PROCEDURE ["C"] G_DoLoadGame;
VAR s: SaveData; f: ADDRESS; savedTime,ok: INTEGER;
BEGIN
  Bind; BindSave(s); g.action^ := 0;
  f := fopen(ADR(saveName),"rb"); s.stream^ := f;
  IF f = NIL THEN RejectLoad; RETURN END;
  s.error^ := 0;
  IF (DoomCheckFile(f) = 0) OR (P_ReadSaveGameHeader() = 0) THEN
    ok := fclose(f); s.stream^ := NIL; RejectLoad; RETURN
  END;
  savedTime := g.time^; G_InitNew(g.skill^,g.episode^,g.map^); g.time^ := savedTime;
  P_UnArchivePlayers; P_UnArchiveWorld; P_UnArchiveThinkers; P_UnArchiveSpecials;
  IF P_ReadSaveGameEOF() = 0 THEN I_Error("Bad savegame") END;
  ok := fclose(f); s.stream^ := NIL;
  IF g.resize^ # 0 THEN R_ExecuteSetViewSize END;
  R_FillBackScreen; M_LoadResult(1)
END G_DoLoadGame;

PROCEDURE ["C"] G_CanSave(): INTEGER;
VAR p: View;
BEGIN
  Bind; p := PlayerAt(g.local^);
  RETURN ORD((g.state^ = 0) AND ((g.net^ # 0) OR ((p^.state = 0) AND (p^.health > 0))))
END G_CanSave;

PROCEDURE ["C"] G_SaveGame(i: INTEGER; name: ADDRESS);
VAR ok: INTEGER;
BEGIN Bind; slot := i; ok := M_StringCopy(ADR(description),name,32); g.sendSave^ := 1 END G_SaveGame;

PROCEDURE ["C"] G_DoSaveGame;
VAR s: SaveData; temp,path,f: ADDRESS; ok: INTEGER; p: View; complete: BOOLEAN;
BEGIN
  Bind; g.action^ := 0;
  IF G_CanSave() = 0 THEN RETURN END;
  BindSave(s); path := P_SaveGameFile(slot); temp := DoomTempPath(path);
  p := PlayerAt(g.local^); saved := "Save failed."; p^.message := ADR(saved);
  f := fopen(temp,"w+b");
  IF f = NIL THEN ok := puts("Cannot create save file."); free(temp); RETURN END;
  s.stream^ := f; s.error^ := 0;
  P_WriteSaveGameHeader(ADR(description));
  P_ArchivePlayers; P_ArchiveWorld; P_ArchiveThinkers; P_ArchiveSpecials; P_WriteSaveGameEOF;
  complete := (s.error^ = 0) AND ((g.saveLimit^ = 0) OR (ftell(f) <= 180224)) AND (DoomSealFile(f) # 0);
  ok := fclose(f); s.stream^ := NIL;
  IF complete AND (ok = 0) AND (DoomReplaceFile(temp,path) = 0) THEN
    description[0] := 0C; saved := "game saved."; R_FillBackScreen
  ELSE
    ok := remove(temp); ok := puts("Save failed. Previous slot unchanged.")
  END;
  free(temp)
END G_DoSaveGame;

PROCEDURE ["C"] G_VanillaVersionCode(): INTEGER;
BEGIN
  CASE GameVersion() OF
    0: I_Error("Doom 1.2 does not have a version code!"); RETURN 0
  | 1: RETURN 106 | 2: RETURN 107 | 3: RETURN 108 ELSE RETURN 109 END
END G_VanillaVersionCode;

PROCEDURE Warn(n: INTEGER);
VAR desc: ARRAY [0..15] OF CHAR;
BEGIN
  CASE n OF
    0,1,2,3,4: desc := "v1.0/v1.1/v1.2"
  | 104: desc := "v1.4" | 105: desc := "v1.5" | 106: desc := "v1.6/v1.666"
  | 107: desc := "v1.7/v1.7a" | 108: desc := "v1.8" | 109: desc := "v1.9"
  ELSE DoomFormatPair(ADR(desc),16,"%i.%i (unknown)",n DIV 100,n MOD 100) END;
  DoomDemoWarning(n,G_VanillaVersionCode(),desc)
END Warn;

PROCEDURE Distance(a,b: DemoBytes): INTEGER;
BEGIN RETURN VAL(INTEGER,CAST(size_t,a)-CAST(size_t,b)) END Distance;

PROCEDURE ["C"] G_RecordDemo(name: ADDRESS);
VAR n,i,bytes: INTEGER; fmt: ARRAY [0..7] OF CHAR;
BEGIN
  Bind; g.user^ := 0; n := VAL(INTEGER,strlen(name))+5;
  demoName := Z_Malloc(n,1,NIL); fmt := "%s.lmp";
  DoomFormatText(demoName,VAL(size_t,n),ADR(fmt),name);
  i := M_CheckParmWithArgs("-maxdemo",1); bytes := 131072;
  IF i # 0 THEN bytes := atoi(Argument(i+1))*1024 END;
  IF bytes < 32 THEN I_Error("Invalid demo buffer size") END;
  g.buffer^ := Z_Malloc(bytes,1,NIL); g.limit^ := ADDADR(g.buffer^,bytes);
  g.recording^ := 1
END G_RecordDemo;

PROCEDURE ["C"] G_BeginRecording;
VAR i: INTEGER; b: DemoBytes;
BEGIN
  Bind; b := g.buffer^;
  IF M_CheckParm("-longtics") # 0 THEN g.longTics^ := 1; b^[0] := 111
  ELSE g.longTics^ := 0; b^[0] := VAL(CARDINAL8,G_VanillaVersionCode()) END;
  g.low^ := 1-g.longTics^;
  b^[1] := VAL(CARDINAL8,g.skill^); b^[2] := VAL(CARDINAL8,g.episode^);
  b^[3] := VAL(CARDINAL8,g.map^); b^[4] := VAL(CARDINAL8,g.dm^);
  b^[5] := VAL(CARDINAL8,g.respawnFlag^); b^[6] := VAL(CARDINAL8,g.fast^);
  b^[7] := VAL(CARDINAL8,g.noMonsters^); b^[8] := VAL(CARDINAL8,g.local^);
  FOR i := 0 TO 3 DO b^[9+i] := VAL(CARDINAL8,g.active^[i]) END;
  g.cursor^ := ADDADR(b,13)
END G_BeginRecording;

PROCEDURE ["C"] G_DeferedPlayDemo(name: ADDRESS);
BEGIN Bind; playName := name; g.action^ := 5 END G_DeferedPlayDemo;

PROCEDURE ["C"] G_TimeDemo(name: ADDRESS);
BEGIN
  Bind; g.noDraw^ := M_CheckParm("-nodraw"); g.timing^ := 1; g.singleTics^ := 1;
  G_DeferedPlayDemo(name)
END G_TimeDemo;

PROCEDURE ["C"] G_DoPlayDemo;
VAR i,n,v: INTEGER; b: DemoBytes;
BEGIN
  Bind; g.action^ := 0;
  b := W_CacheLumpName(playName^,1); g.buffer^ := b;
  n := W_LumpLength(W_CheckNumForName(playName));
  IF n < 13 THEN I_Error("Truncated demo header") END;
  g.limit^ := ADDADR(b,n); v := b^[0];
  IF v = G_VanillaVersionCode() THEN g.longTics^ := 0
  ELSIF v = 111 THEN g.longTics^ := 1 ELSE Warn(v) END;
  g.dm^ := b^[4]; g.respawnFlag^ := b^[5]; g.fast^ := b^[6];
  g.noMonsters^ := b^[7]; g.local^ := b^[8];
  IF g.local^ >= 4 THEN I_Error("Invalid demo player") END;
  FOR i := 0 TO 3 DO g.active^[i] := b^[9+i] END;
  g.cursor^ := ADDADR(b,13);
  IF (g.active^[1] # 0) OR (M_CheckParm("-solo-net") > 0) OR (M_CheckParm("-netdemo") > 0) THEN
    g.net^ := 1; g.netDemo^ := 1
  END;
  g.cache^ := 0;
  G_InitNew(VAL(INTEGER,b^[1]),VAL(INTEGER,b^[2]),VAL(INTEGER,b^[3]));
  g.cache^ := 1; startTime := I_GetTime(); g.user^ := 0; g.playback^ := 1
END G_DoPlayDemo;

PROCEDURE ["C"] G_CheckDemoStatus(): INTEGER;
VAR elapsed,ok: INTEGER; b: DemoBytes; fps: SHORTREAL;
BEGIN
  Bind;
  IF g.timing^ # 0 THEN
    elapsed := I_GetTime()-startTime; g.timing^ := 0; g.playback^ := 0;
    fps := FLOAT(g.tic^)*35.0/FLOAT(elapsed);
    DoomReportTime(g.tic^,elapsed,fps)
  END;
  IF g.playback^ # 0 THEN
    W_ReleaseLumpName(playName^); ResetSession;
    IF g.single^ # 0 THEN I_Quit ELSE D_AdvanceDemo END;
    RETURN 1
  END;
  IF g.recording^ # 0 THEN
    b := g.cursor^; b^[0] := 128; g.cursor^ := ADDADR(b,1);
    ok := M_WriteFile(demoName,g.buffer^,Distance(g.cursor^,g.buffer^));
    Z_Free(g.buffer^); g.recording^ := 0; I_Error("Demo %s recorded",demoName)
  END;
  RETURN 0
END G_CheckDemoStatus;

PROCEDURE ["C"] G_ReadDemoTiccmd(VAR cmd: Command);
VAR left,n,ok,turn: INTEGER; b: DemoBytes;
BEGIN
  Bind; b := g.cursor^; left := Distance(g.limit^,b);
  IF (left <= 0) OR (b^[0] = 128) THEN ok := G_CheckDemoStatus(); RETURN END;
  n := 4+g.longTics^;
  IF left < n THEN I_Error("Truncated demo command") END;
  cmd.forward := CAST(INTEGER8,b^[0]); cmd.side := CAST(INTEGER8,b^[1]);
  turn := VAL(INTEGER,b^[n-2])*256;
  IF g.longTics^ # 0 THEN INC(turn,VAL(INTEGER,b^[2])) END;
  cmd.turn := VAL(INTEGER16,turn); cmd.buttons := b^[n-1]; g.cursor^ := ADDADR(b,n)
END G_ReadDemoTiccmd;

PROCEDURE ["C"] G_WriteDemoTiccmd(VAR cmd: Command);
VAR n,len,ok: INTEGER; b,p: DemoBytes; ignored: ADDRESS;
BEGIN
  Bind;
  IF Down(k^.demoQuit^) THEN ok := G_CheckDemoStatus() END;
  b := g.cursor^; n := 4+g.longTics^;
  b^[0] := CAST(CARDINAL8,cmd.forward); b^[1] := CAST(CARDINAL8,cmd.side);
  IF g.longTics^ # 0 THEN b^[2] := VAL(CARDINAL8,cmd.turn) END;
  b^[n-2] := VAL(CARDINAL8,VAL(INTEGER,cmd.turn) DIV 256); b^[n-1] := cmd.buttons;
  IF Distance(g.limit^,b) < 16 THEN
    IF g.demoLimit^ # 0 THEN ok := G_CheckDemoStatus(); RETURN END;
    len := Distance(g.limit^,g.buffer^);
    p := Z_Malloc(2*len,1,NIL); ignored := memcpy(p,g.buffer^,VAL(size_t,len));
    g.cursor^ := ADDADR(p,Distance(b,g.buffer^)); Z_Free(g.buffer^);
    g.buffer^ := p; g.limit^ := ADDADR(p,2*len)
  END;
  G_ReadDemoTiccmd(cmd)
END G_WriteDemoTiccmd;

PROCEDURE RunActions;
VAR p: View;
BEGIN
  WHILE g.action^ # 0 DO
    CASE g.action^ OF
      1: G_DoLoadLevel | 2: G_DoNewGame | 3: G_DoLoadGame | 4: G_DoSaveGame
    | 5: G_DoPlayDemo | 6: G_DoCompleted | 7: F_StartFinale | 8: G_DoWorldDone
    | 9: V_ScreenShot("DOOM%02i.%s"); p := PlayerAt(g.local^); shot := "screen shot";
         p^.message := ADR(shot); g.action^ := 0
    ELSE I_Error("Invalid game action") END
  END
END RunActions;

PROCEDURE RunCommand(i,index: INTEGER);
VAR p,local: View; expected: INTEGER; fmt: ARRAY [0..15] OF CHAR;
BEGIN
  p := PlayerAt(i); p^.cmd := g.commands^^[i];
  IF g.playback^ # 0 THEN G_ReadDemoTiccmd(p^.cmd) END;
  IF g.recording^ # 0 THEN G_WriteDemoTiccmd(p^.cmd) END;
  IF p^.cmd.forward > 50 THEN turbo[i] := TRUE END;
  IF (g.tic^ MOD 32 = 0) AND (g.tic^ DIV 32 MOD 4 = i) AND turbo[i] THEN
    fmt := "%s is turbo!";
    DoomFormatText(ADR(notice),80,ADR(fmt),g.names^[i]);
    local := PlayerAt(g.local^); local^.message := ADR(notice); turbo[i] := FALSE
  END;
  IF (g.net^ # 0) AND (g.netDemo^ = 0) AND (g.tic^ MOD g.dup^ = 0) THEN
    expected := consistency[i,index];
    IF (g.tic^ > 128) AND (VAL(INTEGER,p^.cmd.check) # expected) THEN
      I_Error("consistency failure (%i should be %i)",VAL(INTEGER,p^.cmd.check),expected)
    END;
    IF p^.owner # NIL THEN consistency[i,index] := VAL(CARDINAL8,p^.owner^.x)
    ELSE consistency[i,index] := VAL(CARDINAL8,g.random^) END
  END
END RunCommand;

PROCEDURE ["C"] G_Ticker;
VAR i,index,flags: INTEGER; p: View;
BEGIN
  Bind;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i);
    IF (g.active^[i] # 0) AND (p^.state = 2) THEN G_DoReborn(i) END
  END;
  RunActions; index := g.tic^ DIV g.dup^ MOD 128;
  FOR i := 0 TO 3 DO IF g.active^[i] # 0 THEN RunCommand(i,index) END END;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i); flags := p^.cmd.buttons;
    IF (g.active^[i] # 0) AND (flags >= 128) THEN
      CASE flags MOD 4 OF
        1: g.paused^ := 1-g.paused^;
           IF g.paused^ # 0 THEN S_PauseSound ELSE S_ResumeSound END
      | 2: IF description[0] = 0C THEN description := "NET GAME" END;
           slot := flags DIV 4 MOD 8; g.action^ := 4
      ELSE END
    END
  END;
  IF (oldState = 1) AND (g.state^ # 1) THEN WI_End END;
  oldState := g.state^;
  CASE g.state^ OF
    0: P_Ticker; ST_Ticker; AM_Ticker; HU_Ticker
  | 1: WI_Ticker | 2: F_Ticker | 3: D_PageTicker
  ELSE END
END G_Ticker;
END Game.
