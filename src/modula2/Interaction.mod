(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Interaction;
FROM SYSTEM IMPORT BITSET32;
FROM MapAPI IMPORT Ammo, AmmoCounts, AmmoClips, AmmoLimits, Notices, PickupText, WeaponsTable,
  WeaponTable, PlayerAt, ConsolePlayer, IsNetGame, GameSkill, DeathMatch, AutomapActive, AM_Stop,
  P_DropWeapon, P_RemoveMobj, P_SpawnMobj, P_SetMobjState, I_Tactile, S_StartSound,
  I_Error, P_Random, GameMode, GameVersion, R_PointToAngle2, FixedMul, Globals,
  BindMap, StateAt, Subsector;
CONST Unit = 65536; Bonus = 6; Shootable = 2; Dropped = 17; Shadow = 18;
      CountKill = 22; CountItem = 23; SkullFly = 24;
TYPE Keys = ARRAY [0..5] OF INTEGER;
     Kinds = ARRAY [0..3] OF INTEGER;
     Guns = ARRAY [0..6] OF INTEGER;
VAR g: Globals; weapons: WeaponsTable; limits, sizes: Ammo; messages: Notices;
    keys: Keys; kinds: Kinds; guns: Guns;

PROCEDURE ["C"] P_GiveAmmo(p: View; kind, clips: INTEGER): INTEGER;
VAR old, n: INTEGER;
BEGIN
  IF kind = 5 THEN RETURN 0 END;
  IF (kind < 0) OR (kind >= 4) THEN I_Error("P_GiveAmmo: bad type %i",kind); RETURN 0 END;
  old := p^.ammo[kind];
  IF old = p^.limits[kind] THEN RETURN 0 END;
  IF clips = 0 THEN n := sizes^[kind] DIV 2 ELSE n := clips*sizes^[kind] END;
  IF (GameSkill() = 0) OR (GameSkill() = 4) THEN n := n*2 END;
  p^.ammo[kind] := old+n;
  IF p^.ammo[kind] > p^.limits[kind] THEN p^.ammo[kind] := p^.limits[kind] END;
  IF old # 0 THEN RETURN 1 END;
  WITH p^ DO
    CASE kind OF
      0: IF ready = 0 THEN
           IF owned[3] # 0 THEN pending := 3 ELSE pending := 1 END
         END
    | 1: IF (ready <= 1) AND (owned[2] # 0) THEN pending := 2 END
    | 2: IF (ready <= 1) AND (owned[5] # 0) THEN pending := 5 END
    | 3: IF (ready = 0) AND (owned[4] # 0) THEN pending := 4 END
    ELSE END
  END;
  RETURN 1
END P_GiveAmmo;

PROCEDURE ["C"] P_GiveWeapon(p: View; w, dropped: INTEGER): INTEGER;
VAR fuel, n, more: INTEGER;
BEGIN
  fuel := weapons^[w].ammo;
  IF (IsNetGame() # 0) AND (DeathMatch() # 2) AND (dropped = 0) THEN
    IF p^.owned[w] # 0 THEN RETURN 0 END;
    INC(p^.bonus,Bonus); p^.owned[w] := 1;
    IF DeathMatch() # 0 THEN n := 5 ELSE n := 2 END;
    more := P_GiveAmmo(p,fuel,n);
    p^.pending := w;
    IF p = PlayerAt(ConsolePlayer()) THEN S_StartSound(NIL,33) END;
    RETURN 0
  END;
  IF dropped # 0 THEN n := 1 ELSE n := 2 END;
  more := P_GiveAmmo(p,fuel,n);
  IF p^.owned[w] # 0 THEN RETURN more END;
  p^.owned[w] := 1; p^.pending := w;
  RETURN 1
END P_GiveWeapon;

PROCEDURE ["C"] P_GiveBody(p: View; n: INTEGER): INTEGER;
BEGIN
  IF p^.health >= 100 THEN RETURN 0 END;
  INC(p^.health,n);
  IF p^.health > 100 THEN p^.health := 100 END;
  p^.owner^.health := p^.health; RETURN 1
END P_GiveBody;

PROCEDURE ["C"] P_GiveArmor(p: View; kind: INTEGER): INTEGER;
BEGIN
  IF p^.armor >= kind*100 THEN RETURN 0 END;
  p^.protection := kind; p^.armor := kind*100; RETURN 1
END P_GiveArmor;

PROCEDURE ["C"] P_GiveCard(p: View; key: INTEGER);
BEGIN
  IF p^.keys[key] # 0 THEN RETURN END;
  p^.bonus := Bonus; p^.keys[key] := 1
END P_GiveCard;

PROCEDURE ["C"] P_GivePower(p: View; i: INTEGER): INTEGER;
VAR ok: INTEGER;
BEGIN
  CASE i OF
    0: p^.powers[i] := 30*35
  | 1: ok := P_GiveBody(p,100); p^.powers[i] := 1
  | 2: p^.powers[i] := 60*35; INCL(p^.owner^.flags,Shadow)
  | 3: p^.powers[i] := 60*35
  | 4: IF p^.powers[i] # 0 THEN RETURN 0 END; p^.powers[i] := 1
  | 5: p^.powers[i] := 120*35
  ELSE RETURN 0 END;
  RETURN 1
END P_GivePower;

PROCEDURE ["C"] P_TouchSpecialThing(item, m: Thing);
VAR dz, s, effect, msg, n, i, ok: INTEGER; p: View; dropped: BOOLEAN;
BEGIN
  dz := item^.z-m^.z;
  IF (dz > m^.height) OR (dz < -8*Unit) OR (m^.health <= 0) OR (m^.player = NIL) THEN RETURN END;
  p := m^.player; s := item^.sprite; dropped := Dropped IN item^.flags;
  effect := 32; msg := s-55;
  CASE s OF
    55,56: IF P_GiveArmor(p,s-54) = 0 THEN RETURN END
  | 60,70:
      IF s = 60 THEN INC(p^.health) ELSE INC(p^.health,100); effect := 93 END;
      IF p^.health > 200 THEN p^.health := 200 END;
      p^.owner^.health := p^.health
  | 61:
      INC(p^.armor);
      IF p^.armor > 200 THEN p^.armor := 200 END;
      IF p^.protection = 0 THEN p^.protection := 1 END
  | 62..67:
      i := keys[s-62];
      IF p^.keys[i] = 0 THEN p^.message := messages^[msg] END;
      P_GiveCard(p,i);
      IF IsNetGame() # 0 THEN RETURN END;
      msg := -1
  | 68,69:
      IF s = 68 THEN n := 10 ELSE n := 25 END;
      IF P_GiveBody(p,n) = 0 THEN RETURN END;
      IF (s = 69) AND (p^.health < 25) THEN msg := 39 END
  | 74:
      IF GameMode() # 2 THEN RETURN END;
      p^.health := 200; p^.owner^.health := 200;
      ok := P_GiveArmor(p,2); effect := 93
  | 71..73,75..77:
      IF s < 74 THEN i := s-71 ELSE i := s-72 END;
      IF P_GivePower(p,i) = 0 THEN RETURN END;
      IF (s = 72) AND (p^.ready # 0) THEN p^.pending := 0 END;
      effect := 93
  | 78..85:
      IF ODD(s) THEN n := 5 ELSE n := 1 END;
      IF (s = 78) AND dropped THEN n := 0 END;
      IF P_GiveAmmo(p,kinds[(s-78) DIV 2],n) = 0 THEN RETURN END
  | 86:
      FOR i := 0 TO 3 DO
        IF p^.backpack = 0 THEN p^.limits[i] := p^.limits[i]*2 END;
        ok := P_GiveAmmo(p,i,1)
      END;
      p^.backpack := 1
  | 87..93:
      IF dropped AND ((s = 88) OR (s >= 92)) THEN n := 1 ELSE n := 0 END;
      IF P_GiveWeapon(p,guns[s-87],n) = 0 THEN RETURN END;
      effect := 33
  ELSE I_Error("P_SpecialThing: Unknown gettable thing"); RETURN END;
  IF msg >= 0 THEN p^.message := messages^[msg] END;
  IF CountItem IN item^.flags THEN INC(p^.items) END;
  P_RemoveMobj(item); INC(p^.bonus,Bonus);
  IF p = PlayerAt(ConsolePlayer()) THEN S_StartSound(NIL,effect) END
END P_TouchSpecialThing;

PROCEDURE Index(p: View): INTEGER;
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO 3 DO IF PlayerAt(i) = p THEN RETURN i END END;
  RETURN 0
END Index;

PROCEDURE ["C"] P_KillMobj(source, target: Thing);
VAR killer, p: View; ok, kind: INTEGER; item: Thing;
BEGIN
  target^.flags := target^.flags-BITSET32{Shootable,14,SkullFly};
  IF target^.kind # 18 THEN EXCL(target^.flags,9) END;
  target^.flags := target^.flags+BITSET32{20,10};
  target^.height := target^.height DIV 4;
  p := target^.player;
  IF (source # NIL) AND (source^.player # NIL) THEN
    killer := source^.player;
    IF CountKill IN target^.flags THEN INC(killer^.kills) END;
    IF p # NIL THEN INC(killer^.frags[Index(p)]) END
  ELSIF (IsNetGame() = 0) AND (CountKill IN target^.flags) THEN
    killer := PlayerAt(0); INC(killer^.kills)
  END;
  IF p # NIL THEN
    IF source = NIL THEN INC(p^.frags[Index(p)]) END;
    EXCL(target^.flags,1);
    p^.state := 1; P_DropWeapon(p);
    IF (p = PlayerAt(ConsolePlayer())) AND (AutomapActive() # 0) THEN AM_Stop END
  END;
  IF (target^.health < -target^.stats^.health) AND (target^.stats^.extreme # 0) THEN
    ok := P_SetMobjState(target,target^.stats^.extreme)
  ELSE ok := P_SetMobjState(target,target^.stats^.death) END;
  DEC(target^.tics,P_Random() MOD 4);
  IF target^.tics < 1 THEN target^.tics := 1 END;
  IF GameVersion() = 9 THEN RETURN END;
  CASE target^.kind OF
    1,23: kind := 63
  | 2: kind := 77
  | 10: kind := 73
  ELSE RETURN END;
  item := P_SpawnMobj(target^.x,target^.y,MIN(INTEGER),kind);
  INCL(item^.flags,Dropped)
END P_KillMobj;

PROCEDURE Knockback(t, from, source: Thing; amount: INTEGER);
VAR p: View; angle: CARDINAL; thrust: INTEGER;
BEGIN
  IF 12 IN t^.flags THEN RETURN END;
  IF source # NIL THEN
    p := source^.player;
    IF (p # NIL) AND (p^.ready = 7) THEN RETURN END
  END;
  angle := R_PointToAngle2(from^.x,from^.y,t^.x,t^.y);
  thrust := (amount*(Unit DIV 8)*100) / t^.stats^.mass;
  IF (amount < 40) AND (amount > t^.health) AND (t^.z-from^.z > 64*Unit) AND ODD(P_Random()) THEN
    INC(angle,80000000H); thrust := thrust*4
  END;
  angle := angle DIV 524288;
  INC(t^.mx,FixedMul(thrust,g.sine^[angle+2048]));
  INC(t^.my,FixedMul(thrust,g.sine^[angle]))
END Knockback;

PROCEDURE ["C"] P_DamageMobj(target, inflictor, source: Thing; amount: INTEGER);
VAR p: View; leaf: Subsector; saved, pulse, ok: INTEGER;
BEGIN
  IF NOT (Shootable IN target^.flags) OR (target^.health <= 0) THEN RETURN END;
  IF SkullFly IN target^.flags THEN
    target^.mx := 0; target^.my := 0; target^.mz := 0
  END;
  p := target^.player;
  IF (p # NIL) AND (GameSkill() = 0) THEN amount := amount DIV 2 END;
  IF inflictor # NIL THEN Knockback(target,inflictor,source,amount) END;
  IF p # NIL THEN
    leaf := target^.subsector;
    IF (leaf^^.special = 11) AND (amount >= target^.health) THEN amount := target^.health-1 END;
    IF (amount < 1000) AND ((1 IN p^.cheats) OR (p^.powers[0] # 0)) THEN RETURN END;
    IF p^.protection # 0 THEN
      IF p^.protection = 1 THEN saved := amount DIV 3 ELSE saved := amount DIV 2 END;
      IF p^.armor <= saved THEN saved := p^.armor; p^.protection := 0 END;
      DEC(p^.armor,saved); DEC(amount,saved)
    END;
    DEC(p^.health,amount);
    IF p^.health < 0 THEN p^.health := 0 END;
    p^.attacker := source; INC(p^.damage,amount);
    IF p^.damage > 100 THEN p^.damage := 100 END;
    IF p = PlayerAt(ConsolePlayer()) THEN
      pulse := amount;
      IF pulse > 100 THEN pulse := 100 END;
      I_Tactile(40,10,40+2*pulse)
    END
  END;
  DEC(target^.health,amount);
  IF target^.health <= 0 THEN P_KillMobj(source,target); RETURN END;
  IF (P_Random() < target^.stats^.chance) AND NOT (SkullFly IN target^.flags) THEN
    INCL(target^.flags,6);
    ok := P_SetMobjState(target,target^.stats^.pain)
  END;
  target^.reaction := 0;
  IF ((target^.threshold = 0) OR (target^.kind = 3)) AND
     (source # NIL) AND (source # target) AND (source^.kind # 3) THEN
    target^.target := source; target^.threshold := 100;
    IF (target^.state = StateAt(target^.stats^.spawn)) AND (target^.stats^.see # 0) THEN
      ok := P_SetMobjState(target,target^.stats^.see)
    END
  END
END P_DamageMobj;

BEGIN
  BindMap(g); weapons := WeaponTable(); messages := PickupText();
  limits := AmmoLimits(); sizes := AmmoClips();
  limits^ := AmmoCounts{200,50,300,50}; sizes^ := AmmoCounts{10,4,20,1};
  keys := Keys{0,2,1,3,5,4}; kinds := Kinds{0,3,2,1}; guns := Guns{6,3,7,4,5,2,8}
END Interaction.
