(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Weapons;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST, size_t;
FROM MapAPI IMPORT GunState, Globals, BindMap, GameMode, StateAt, WeaponsTable,
  WeaponTable, IntPtr, SwingX, SwingY, BulletSlope, P_SetMobjState, P_NoiseAlert,
  S_StartSound, P_Random, FixedMul, R_PointToAngle2, P_AimLineAttack, P_LineAttack,
  P_SpawnPlayerMissile, P_SpawnMobj, P_DamageMobj;
CONST Unit = 65536; Bottom = 128*Unit; Top = 32*Unit; Step = 6*Unit;
      Melee = 64*Unit; Range = 2048*Unit; Quarter = 40000000H;
      NoChange = 10; Unlimited = 5; Cells = 40; Attack = 154; Chain = 52;
TYPE Action = PROCEDURE(View, Overlay);
VAR g: Globals; table: WeaponsTable; swingX, swingY, slope: IntPtr;

PROCEDURE ["C"] P_SetPsprite(p: View; position, n: INTEGER);
VAR gun: Overlay; s: GunState; run: Action;
BEGIN
  gun := ADR(p^.weapons[position]);
  WHILE n # 0 DO
    s := StateAt(n);
    gun^.state := s; gun^.tics := s^.tics;
    IF s^.x # 0 THEN gun^.x := s^.x*Unit; gun^.y := s^.y*Unit END;
    IF s^.action # NIL THEN
      run := CAST(Action,s^.action);
      run(p,gun)
    END;
    (* An action may have replaced or removed this layer. *)
    IF (gun^.state = NIL) OR (gun^.tics # 0) THEN RETURN END;
    n := gun^.state^.next
  END;
  gun^.state := NIL
END P_SetPsprite;

PROCEDURE ["C"] P_CalcSwing(p: View);
VAR i: INTEGER;
BEGIN
  i := (117*g.time^) MOD 8192;
  swingX^ := FixedMul(p^.bob,g.sine^[i]);
  swingY^ := -FixedMul(swingX^,g.sine^[(i+4096) MOD 8192])
END P_CalcSwing;

PROCEDURE ["C"] P_BringUpWeapon(p: View);
VAR up: INTEGER;
BEGIN
  IF p^.pending = NoChange THEN p^.pending := p^.ready END;
  IF p^.pending = 7 THEN S_StartSound(p^.owner,10) END;
  up := table^[p^.pending].up;
  p^.pending := NoChange; p^.weapons[0].y := Bottom;
  P_SetPsprite(p,0,up)
END P_BringUpWeapon;

PROCEDURE Replacement(p: View): INTEGER;
BEGIN
  WITH p^ DO
    IF (owned[5] # 0) AND (ammo[2] # 0) AND (GameMode() # 0) THEN RETURN 5 END;
    IF (owned[8] # 0) AND (ammo[1] > 2) AND (GameMode() = 2) THEN RETURN 8 END;
    IF (owned[3] # 0) AND (ammo[0] # 0) THEN RETURN 3 END;
    IF (owned[2] # 0) AND (ammo[1] # 0) THEN RETURN 2 END;
    IF ammo[0] # 0 THEN RETURN 1 END;
    IF owned[7] # 0 THEN RETURN 7 END;
    IF (owned[4] # 0) AND (ammo[3] # 0) THEN RETURN 4 END;
    IF (owned[6] # 0) AND (ammo[2] > Cells) AND (GameMode() # 0) THEN RETURN 6 END
  END;
  RETURN 0
END Replacement;

PROCEDURE ["C"] P_DropWeapon(p: View);
BEGIN P_SetPsprite(p,0,table^[p^.ready].down) END P_DropWeapon;

PROCEDURE ["C"] P_CheckAmmo(p: View): INTEGER;
VAR ammo, need: INTEGER;
BEGIN
  ammo := table^[p^.ready].ammo;
  CASE p^.ready OF 6: need := Cells | 8: need := 2 ELSE need := 1 END;
  IF (ammo = Unlimited) OR (p^.ammo[ammo] >= need) THEN RETURN 1 END;
  p^.pending := Replacement(p);
  P_DropWeapon(p); RETURN 0
END P_CheckAmmo;

PROCEDURE Animate(p: View; id: INTEGER);
VAR ok: INTEGER;
BEGIN ok := P_SetMobjState(p^.owner,id) END Animate;

PROCEDURE ["C"] P_FireWeapon(p: View);
BEGIN
  IF P_CheckAmmo(p) = 0 THEN RETURN END;
  Animate(p,Attack);
  P_SetPsprite(p,0,table^[p^.ready].attack);
  P_NoiseAlert(p^.owner,p^.owner)
END P_FireWeapon;

PROCEDURE ["C"] A_WeaponReady(p: View; gun: Overlay);
VAR angle: INTEGER;
BEGIN
  IF (p^.owner^.state = StateAt(Attack)) OR (p^.owner^.state = StateAt(Attack+1)) THEN
    Animate(p,149)
  END;
  IF (p^.ready = 7) AND (gun^.state = StateAt(67)) THEN S_StartSound(p^.owner,11) END;
  IF (p^.pending # NoChange) OR (p^.health = 0) THEN P_DropWeapon(p); RETURN END;
  IF NOT ODD(p^.cmd.buttons) THEN p^.attack := 0
  ELSIF (p^.attack = 0) OR ((p^.ready # 4) AND (p^.ready # 6)) THEN
    p^.attack := 1; P_FireWeapon(p); RETURN
  END;
  angle := (g.time^*128) MOD 8192;
  gun^.x := Unit + FixedMul(p^.bob,g.sine^[angle+2048]);
  gun^.y := Top + FixedMul(p^.bob,g.sine^[angle MOD 4096])
END A_WeaponReady;

PROCEDURE ["C"] A_ReFire(p: View; gun: Overlay);
VAR ok: INTEGER;
BEGIN
  IF ODD(p^.cmd.buttons) AND (p^.pending = NoChange) AND (p^.health # 0) THEN
    INC(p^.refire); P_FireWeapon(p)
  ELSE p^.refire := 0; ok := P_CheckAmmo(p) END
END A_ReFire;

PROCEDURE ["C"] A_CheckReload(p: View; gun: Overlay);
VAR ok: INTEGER;
BEGIN ok := P_CheckAmmo(p) END A_CheckReload;

PROCEDURE ["C"] A_Lower(p: View; gun: Overlay);
BEGIN
  INC(gun^.y,Step);
  IF gun^.y < Bottom THEN RETURN END;
  IF p^.state = 1 THEN gun^.y := Bottom
  ELSIF p^.health = 0 THEN P_SetPsprite(p,0,0)
  ELSE p^.ready := p^.pending; P_BringUpWeapon(p) END
END A_Lower;

PROCEDURE ["C"] A_Raise(p: View; gun: Overlay);
BEGIN
  DEC(gun^.y,Step);
  IF gun^.y > Top THEN RETURN END;
  gun^.y := Top;
  P_SetPsprite(p,0,table^[p^.ready].ready)
END A_Raise;

PROCEDURE ["C"] A_GunFlash(p: View; gun: Overlay);
BEGIN Animate(p,Attack+1); P_SetPsprite(p,1,table^[p^.ready].flash) END A_GunFlash;

PROCEDURE ["C"] P_SetupPsprites(p: View);
BEGIN
  p^.weapons[0].state := NIL; p^.weapons[1].state := NIL;
  p^.pending := p^.ready; P_BringUpWeapon(p)
END P_SetupPsprites;

PROCEDURE ["C"] P_MovePsprites(p: View);
VAR i: INTEGER; gun: Overlay;
BEGIN
  FOR i := 0 TO 1 DO
    gun := ADR(p^.weapons[i]);
    IF (gun^.state # NIL) AND (gun^.tics # -1) THEN
      DEC(gun^.tics);
      IF gun^.tics = 0 THEN P_SetPsprite(p,i,gun^.state^.next) END
    END
  END;
  p^.weapons[1].x := p^.weapons[0].x; p^.weapons[1].y := p^.weapons[0].y
END P_MovePsprites;

PROCEDURE Spread(): INTEGER;
VAR first: INTEGER;
BEGIN first := P_Random(); RETURN first-P_Random() END Spread;

PROCEDURE Strike(p: View; saw: BOOLEAN);
VAR m,t: Thing; power, reach, pitch: INTEGER; angle, delta: CARDINAL;
BEGIN
  m := p^.owner;
  power := (P_Random() MOD 10+1)*2;
  IF NOT saw AND (p^.powers[1] # 0) THEN power := power*10 END;
  angle := m^.angle + VAL(CARDINAL,Spread()*262144);
  reach := Melee;
  IF saw THEN INC(reach) END;
  pitch := P_AimLineAttack(m,angle,reach);
  P_LineAttack(m,angle,reach,pitch,power);
  t := g.target^;
  IF t = NIL THEN
    IF saw THEN S_StartSound(m,12) END;
    RETURN
  END;
  IF saw THEN S_StartSound(m,13) ELSE S_StartSound(m,83) END;
  angle := R_PointToAngle2(m^.x,m^.y,t^.x,t^.y);
  IF NOT saw THEN m^.angle := angle; RETURN END;
  delta := angle-m^.angle;
  IF delta > 80000000H THEN
    IF CAST(INTEGER,delta) < -53687091 THEN m^.angle := angle+Quarter DIV 21
    ELSE DEC(m^.angle,Quarter DIV 20) END
  ELSIF delta > Quarter DIV 20 THEN m^.angle := angle-Quarter DIV 21
  ELSE INC(m^.angle,Quarter DIV 20) END;
  INCL(m^.flags,7)
END Strike;

PROCEDURE ["C"] A_Punch(p: View; gun: Overlay);
BEGIN Strike(p,FALSE) END A_Punch;
PROCEDURE ["C"] A_Saw(p: View; gun: Overlay);
BEGIN Strike(p,TRUE) END A_Saw;

PROCEDURE Consume(p: View; count: INTEGER);
VAR i: INTEGER;
BEGIN
  i := table^[p^.ready].ammo;
  IF i < 4 THEN DEC(p^.ammo[i],count) ELSE DEC(p^.limits[i-4],count) END
END Consume;

PROCEDURE ["C"] A_FireMissile(p: View; gun: Overlay);
BEGIN Consume(p,1); P_SpawnPlayerMissile(p^.owner,33) END A_FireMissile;
PROCEDURE ["C"] A_FireBFG(p: View; gun: Overlay);
BEGIN Consume(p,Cells); P_SpawnPlayerMissile(p^.owner,35) END A_FireBFG;
PROCEDURE ["C"] A_FirePlasma(p: View; gun: Overlay);
BEGIN
  Consume(p,1);
  P_SetPsprite(p,1,table^[p^.ready].flash+P_Random() MOD 2);
  P_SpawnPlayerMissile(p^.owner,34)
END A_FirePlasma;

PROCEDURE ["C"] P_BulletSlope(m: Thing);
VAR a: CARDINAL;
BEGIN
  a := m^.angle;
  slope^ := P_AimLineAttack(m,a,Range DIV 2);
  IF g.target^ = NIL THEN slope^ := P_AimLineAttack(m,a+4000000H,Range DIV 2) END;
  IF g.target^ = NIL THEN slope^ := P_AimLineAttack(m,a-4000000H,Range DIV 2) END
END P_BulletSlope;

PROCEDURE ["C"] P_GunShot(m: Thing; accurate: INTEGER);
VAR power: INTEGER; angle: CARDINAL;
BEGIN
  power := 5*(P_Random() MOD 3+1); angle := m^.angle;
  IF accurate = 0 THEN INC(angle,VAL(CARDINAL,Spread()*262144)) END;
  P_LineAttack(m,angle,Range,slope^,power)
END P_GunShot;

PROCEDURE Rounds(p: View; count, flash: INTEGER);
BEGIN
  Animate(p,Attack+1); Consume(p,count);
  P_SetPsprite(p,1,table^[p^.ready].flash+flash);
  P_BulletSlope(p^.owner)
END Rounds;

PROCEDURE ["C"] A_FirePistol(p: View; gun: Overlay);
BEGIN
  S_StartSound(p^.owner,1); Rounds(p,1,0);
  P_GunShot(p^.owner,ORD(p^.refire = 0))
END A_FirePistol;

PROCEDURE ["C"] A_FireShotgun(p: View; gun: Overlay);
VAR i: INTEGER;
BEGIN
  S_StartSound(p^.owner,2); Rounds(p,1,0);
  FOR i := 1 TO 7 DO P_GunShot(p^.owner,0) END
END A_FireShotgun;

PROCEDURE ["C"] A_FireShotgun2(p: View; gun: Overlay);
VAR i, power, pitch: INTEGER; angle: CARDINAL;
BEGIN
  S_StartSound(p^.owner,4); Rounds(p,2,0);
  FOR i := 1 TO 20 DO
    power := 5*(P_Random() MOD 3+1);
    angle := p^.owner^.angle+VAL(CARDINAL,Spread()*524288);
    pitch := slope^+Spread()*32;
    P_LineAttack(p^.owner,angle,Range,pitch,power)
  END
END A_FireShotgun2;

PROCEDURE ["C"] A_FireCGun(p: View; gun: Overlay);
VAR offset: INTEGER;
BEGIN
  S_StartSound(p^.owner,1);
  IF p^.ammo[table^[p^.ready].ammo] = 0 THEN RETURN END;
  offset := VAL(INTEGER,CAST(size_t,gun^.state)-CAST(size_t,StateAt(Chain))) DIV
            VAL(INTEGER,SIZE(gun^.state^));
  Rounds(p,1,offset);
  P_GunShot(p^.owner,ORD(p^.refire = 0))
END A_FireCGun;

PROCEDURE ["C"] A_Light0(p: View; gun: Overlay);
BEGIN p^.extra := 0 END A_Light0;
PROCEDURE ["C"] A_Light1(p: View; gun: Overlay);
BEGIN p^.extra := 1 END A_Light1;
PROCEDURE ["C"] A_Light2(p: View; gun: Overlay);
BEGIN p^.extra := 2 END A_Light2;
PROCEDURE ["C"] A_BFGsound(p: View; gun: Overlay);
BEGIN S_StartSound(p^.owner,9) END A_BFGsound;

PROCEDURE ["C"] A_BFGSpray(m: Thing);
VAR i,j,power,pitch: INTEGER; angle: CARDINAL; t,flash: Thing;
BEGIN
  FOR i := 0 TO 39 DO
    angle := m^.angle-Quarter DIV 2 + VAL(CARDINAL,(Quarter DIV 40)*i);
    pitch := P_AimLineAttack(m^.target,angle,Range DIV 2);
    t := g.target^;
    IF t # NIL THEN
      flash := P_SpawnMobj(t^.x,t^.y,t^.z+t^.height DIV 4,42);
      power := 0;
      FOR j := 1 TO 15 DO INC(power,P_Random() MOD 8+1) END;
      P_DamageMobj(t,m^.target,m^.target,power)
    END
  END
END A_BFGSpray;

PROCEDURE ["C"] WeaponAction(i: INTEGER): ADDRESS;
BEGIN
  CASE i OF
    1: RETURN CAST(ADDRESS,A_Light0)
  | 2: RETURN CAST(ADDRESS,A_WeaponReady)
  | 3: RETURN CAST(ADDRESS,A_Lower)
  | 4: RETURN CAST(ADDRESS,A_Raise)
  | 5: RETURN CAST(ADDRESS,A_Punch)
  | 6: RETURN CAST(ADDRESS,A_ReFire)
  | 7: RETURN CAST(ADDRESS,A_FirePistol)
  | 8: RETURN CAST(ADDRESS,A_Light1)
  | 9: RETURN CAST(ADDRESS,A_FireShotgun)
  | 10: RETURN CAST(ADDRESS,A_Light2)
  | 11: RETURN CAST(ADDRESS,A_FireShotgun2)
  | 12: RETURN CAST(ADDRESS,A_CheckReload)
  | 16: RETURN CAST(ADDRESS,A_FireCGun)
  | 17: RETURN CAST(ADDRESS,A_GunFlash)
  | 18: RETURN CAST(ADDRESS,A_FireMissile)
  | 19: RETURN CAST(ADDRESS,A_Saw)
  | 20: RETURN CAST(ADDRESS,A_FirePlasma)
  | 21: RETURN CAST(ADDRESS,A_BFGsound)
  | 22: RETURN CAST(ADDRESS,A_FireBFG)
  | 23: RETURN CAST(ADDRESS,A_BFGSpray)
  ELSE RETURN NIL END
END WeaponAction;

BEGIN
  BindMap(g); table := WeaponTable();
  swingX := SwingX(); swingY := SwingY(); slope := BulletSlope()
END Weapons.
