(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Specials;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST;
FROM MapAPI IMPORT Area, Wall, Side, Thing, View, Subsector, Ints, SpecialData, BindSpecials,
  SwitchData, SwitchState, CeilingTable, PlatformTable, Ceilings, Platforms, Floor, FloorPtr,
  SectorAt, WallAt, SwitchSide, I_Error, R_CheckTextureNumForName, R_CheckFlatNumForName,
  R_TextureNumForName, R_FlatNumForName, EV_DoDoor, EV_DoFloor, EV_DoCeiling, EV_DoPlat,
  EV_BuildStairs, EV_LightTurnOn, EV_StartLightStrobing, EV_TurnTagLightsOff, EV_StopPlat,
  EV_CeilingCrushStop, EV_Teleport, G_ExitLevel, G_SecretExitLevel, P_ChangeSwitchTexture,
  P_DamageMobj, P_Random, S_StartSound, P_SpawnLightFlash, P_SpawnStrobeFlash,
  P_SpawnGlowingLight, P_SpawnFireFlicker, P_SpawnDoorCloseIn30, P_SpawnDoorRaiseIn5Mins,
  Z_Malloc, P_AddThinker, FloorAction, M_CheckParmWithArgs, M_StrToInt, Argument,
  DeathMatch, DoomWarnInt, memset, DoomDesktop, MenuData, BindMenus;
CONST Unit = 65536;
TYPE
  Cycle = RECORD wall: BOOLEAN; base, count: INTEGER END;
  Plane = (Ground,Roof,Light);
VAR
  secret: ARRAY [0..31] OF CHAR;
  cycles: ARRAY [0..21] OF Cycle;
  count: INTEGER;

PROCEDURE Animate(wall: BOOLEAN; first, last: ARRAY OF CHAR);
VAR base, final: INTEGER;
BEGIN
  IF wall THEN
    base := R_CheckTextureNumForName(ADR(first[0]));
    IF base = -1 THEN RETURN END;
    final := R_TextureNumForName(ADR(last[0]))
  ELSE
    base := R_CheckFlatNumForName(ADR(first[0]));
    IF base = -1 THEN RETURN END;
    final := R_FlatNumForName(ADR(last[0]))
  END;
  IF final <= base THEN
    I_Error("P_InitPicAnims: bad cycle from %s to %s",ADR(first[0]),ADR(last[0]))
  END;
  cycles[count].wall := wall; cycles[count].base := base;
  cycles[count].count := final-base+1; INC(count)
END Animate;

PROCEDURE ["C"] P_InitPicAnims;
BEGIN
  count := 0;
  Animate(FALSE,"NUKAGE1","NUKAGE3"); Animate(FALSE,"FWATER1","FWATER4");
  Animate(FALSE,"SWATER1","SWATER4"); Animate(FALSE,"LAVA1","LAVA4");
  Animate(FALSE,"BLOOD1","BLOOD3"); Animate(FALSE,"RROCK05","RROCK08");
  Animate(FALSE,"SLIME01","SLIME04"); Animate(FALSE,"SLIME05","SLIME08");
  Animate(FALSE,"SLIME09","SLIME12");
  Animate(TRUE,"BLODGR1","BLODGR4"); Animate(TRUE,"SLADRIP1","SLADRIP3");
  Animate(TRUE,"BLODRIP1","BLODRIP4"); Animate(TRUE,"FIREWALA","FIREWALL");
  Animate(TRUE,"GSTFONT1","GSTFONT3"); Animate(TRUE,"FIRELAV3","FIRELAVA");
  Animate(TRUE,"FIREMAG1","FIREMAG3"); Animate(TRUE,"FIREBLU1","FIREBLU2");
  Animate(TRUE,"ROCKRED1","ROCKRED3"); Animate(TRUE,"BFALL1","BFALL4");
  Animate(TRUE,"SFALL1","SFALL4"); Animate(TRUE,"WFALL1","WFALL4");
  Animate(TRUE,"DBRAIN1","DBRAIN4")
END P_InitPicAnims;

PROCEDURE ["C"] getSide(s, i, n: INTEGER): Side;
VAR area: Area; w: Wall;
BEGIN
  area := SectorAt(s); w := area^.lines^[i];
  IF n = 0 THEN RETURN SwitchSide(w^.side1) ELSE RETURN SwitchSide(w^.side2) END
END getSide;

PROCEDURE ["C"] getSector(s, i, n: INTEGER): Area;
VAR face: Side;
BEGIN face := getSide(s,i,n); RETURN face^.sector END getSector;

PROCEDURE ["C"] twoSided(s, i: INTEGER): INTEGER;
VAR area: Area;
BEGIN
  area := SectorAt(s);
  IF 2 IN area^.lines^[i]^.flags THEN RETURN 4 ELSE RETURN 0 END
END twoSided;

PROCEDURE ["C"] getNextSector(w: Wall; s: Area): Area;
BEGIN
  IF NOT (2 IN w^.flags) THEN RETURN NIL END;
  IF w^.front = s THEN RETURN w^.back END;
  RETURN w^.front
END getNextSector;

PROCEDURE ["C"] P_FindSectorFromLineTag(w: Wall; after: INTEGER): INTEGER;
VAR g: SpecialData; s: Area; i: INTEGER;
BEGIN
  BindSpecials(g);
  FOR i := after+1 TO g.areas^-1 DO
    s := SectorAt(i); IF s^.tag = w^.tag THEN RETURN i END
  END;
  RETURN -1
END P_FindSectorFromLineTag;

PROCEDURE Extreme(s: Area; which: Plane; high: BOOLEAN; value: INTEGER): INTEGER;
VAR i,n: INTEGER; other: Area;
BEGIN
  FOR i := 0 TO s^.count-1 DO
    other := getNextSector(s^.lines^[i],s);
    IF other # NIL THEN
      CASE which OF
        Ground: n := other^.floor
      | Roof: n := other^.ceiling
      | Light: n := other^.light
      END;
      IF (high AND (n > value)) OR (NOT high AND (n < value)) THEN value := n END
    END
  END;
  RETURN value
END Extreme;

PROCEDURE ["C"] P_FindLowestFloorSurrounding(s: Area): INTEGER;
BEGIN RETURN Extreme(s,Ground,FALSE,s^.floor) END P_FindLowestFloorSurrounding;
PROCEDURE ["C"] P_FindHighestFloorSurrounding(s: Area): INTEGER;
BEGIN RETURN Extreme(s,Ground,TRUE,-500*Unit) END P_FindHighestFloorSurrounding;
PROCEDURE ["C"] P_FindLowestCeilingSurrounding(s: Area): INTEGER;
BEGIN RETURN Extreme(s,Roof,FALSE,2147483647) END P_FindLowestCeilingSurrounding;
PROCEDURE ["C"] P_FindHighestCeilingSurrounding(s: Area): INTEGER;
BEGIN RETURN Extreme(s,Roof,TRUE,0) END P_FindHighestCeilingSurrounding;
PROCEDURE ["C"] P_FindMinSurroundingLight(s: Area; max: INTEGER): INTEGER;
BEGIN RETURN Extreme(s,Light,FALSE,max) END P_FindMinSurroundingLight;

PROCEDURE ["C"] P_FindNextHighestFloor(s: Area; current: INTEGER): INTEGER;
VAR i, found, threshold, best: INTEGER; other: Area;
BEGIN
  threshold := current; best := current; found := 0;
  FOR i := 0 TO s^.count-1 DO
    other := getNextSector(s^.lines^[i],s);
    IF (other # NIL) AND (other^.floor > threshold) THEN
      (* Vanilla overwrote the threshold on the 22nd match. *)
      IF found = 21 THEN threshold := other^.floor
      ELSIF found = 22 THEN I_Error("Sector with more than 22 adjoining sectors. Vanilla will crash here")
      END;
      IF (found = 0) OR (other^.floor < best) THEN best := other^.floor END;
      INC(found)
    END
  END;
  RETURN best
END P_FindNextHighestFloor;

PROCEDURE MonsterCanCross(kind,code: INTEGER): BOOLEAN;
BEGIN
  IF (kind = 16) OR ((kind >= 31) AND (kind <= 35)) THEN RETURN FALSE END;
  CASE code OF 4,10,39,88,97,125,126: RETURN TRUE ELSE RETURN FALSE END
END MonsterCanCross;

PROCEDURE ["C"] P_CrossSpecialLine(i, from: INTEGER; m: Thing);
VAR w: Wall; code, rc: INTEGER;
BEGIN
  w := WallAt(i); code := w^.special;
  IF (m^.player = NIL) AND NOT MonsterCanCross(m^.kind,code) THEN RETURN END;
  CASE code OF
    2,86: rc := EV_DoDoor(w,3)
  | 3,75: rc := EV_DoDoor(w,2)
  | 4,90: rc := EV_DoDoor(w,0)
  | 5,91: rc := EV_DoFloor(w,3)
  | 6,77: rc := EV_DoCeiling(w,4)
  | 8: rc := EV_BuildStairs(w,0)
  | 10,88: rc := EV_DoPlat(w,1,0)
  | 12,80: EV_LightTurnOn(w,0)
  | 13,81: EV_LightTurnOn(w,255)
  | 16,76: rc := EV_DoDoor(w,1)
  | 17: EV_StartLightStrobing(w)
  | 19,83: rc := EV_DoFloor(w,0)
  | 22,95: rc := EV_DoPlat(w,3,0)
  | 25,73: rc := EV_DoCeiling(w,3)
  | 30,96: rc := EV_DoFloor(w,5)
  | 35,79: EV_LightTurnOn(w,35)
  | 36,98: rc := EV_DoFloor(w,2)
  | 37,84: rc := EV_DoFloor(w,6)
  | 38,82: rc := EV_DoFloor(w,1)
  | 39,97: rc := EV_Teleport(w,from,m)
  | 40: rc := EV_DoCeiling(w,1); rc := EV_DoFloor(w,1)
  | 44,72: rc := EV_DoCeiling(w,2)
  | 52: G_ExitLevel; RETURN
  | 53,87: rc := EV_DoPlat(w,0,0)
  | 54,89: EV_StopPlat(w)
  | 56,94: rc := EV_DoFloor(w,9)
  | 57,74: rc := EV_CeilingCrushStop(w)
  | 58,92: rc := EV_DoFloor(w,7)
  | 59,93: rc := EV_DoFloor(w,8)
  | 100: rc := EV_BuildStairs(w,1)
  | 104: EV_TurnTagLightsOff(w)
  | 108,105: rc := EV_DoDoor(w,5)
  | 109,106: rc := EV_DoDoor(w,6)
  | 110,107: rc := EV_DoDoor(w,7)
  | 119,128: rc := EV_DoFloor(w,4)
  | 121,120: rc := EV_DoPlat(w,4,0)
  | 124: G_SecretExitLevel; RETURN
  | 125,126:
      IF m^.player # NIL THEN RETURN END;
      rc := EV_Teleport(w,from,m)
  | 130,129: rc := EV_DoFloor(w,10)
  | 141: rc := EV_DoCeiling(w,5)
  ELSE RETURN END;
  CASE code OF
    72..98,105..107,120,126,128,129: RETURN
  ELSE w^.special := 0 END
END P_CrossSpecialLine;

PROCEDURE ["C"] P_ShootSpecialLine(m: Thing; w: Wall);
VAR rc: INTEGER;
BEGIN
  IF (m^.player = NIL) AND (w^.special # 46) THEN RETURN END;
  CASE w^.special OF
    24: rc := EV_DoFloor(w,3); P_ChangeSwitchTexture(w,0)
  | 46: rc := EV_DoDoor(w,3); P_ChangeSwitchTexture(w,1)
  | 47: rc := EV_DoPlat(w,3,0); P_ChangeSwitchTexture(w,0)
  ELSE END
END P_ShootSpecialLine;

PROCEDURE ["C"] P_PlayerInSpecialSector(p: View);
VAR m: Thing; leaf: Subsector; s: Area; g: SpecialData; menu: MenuData; suit,due: BOOLEAN;
BEGIN
  m := p^.owner; leaf := m^.subsector; s := leaf^;
  IF m^.z # s^.floor THEN RETURN END;
  BindSpecials(g); suit := p^.powers[3] # 0; due := g.time^ MOD 32 = 0;
  CASE s^.special OF
    5: IF NOT suit AND due THEN P_DamageMobj(m,NIL,NIL,10) END
  | 7: IF NOT suit AND due THEN P_DamageMobj(m,NIL,NIL,5) END
  | 4,16: IF (NOT suit OR (P_Random() < 5)) AND due THEN P_DamageMobj(m,NIL,NIL,20) END
  | 9: INC(p^.secrets); s^.special := 0;
      IF (DoomDesktop() # 0) AND (p^.message = NIL) THEN
        BindMenus(menu);
        IF menu.messages^ # 0 THEN secret := "A secret is revealed!"; p^.message := ADR(secret) END
      END
  | 11:
      EXCL(p^.cheats,1);
      IF due THEN P_DamageMobj(m,NIL,NIL,20) END;
      IF p^.health <= 10 THEN G_ExitLevel END
  ELSE I_Error("P_PlayerInSpecialSector: unknown special %i",VAL(INTEGER,s^.special))
  END
END P_PlayerInSpecialSector;

PROCEDURE ["C"] P_UpdateSpecials;
VAR g: SpecialData; buttons: SwitchData; i,j,base,n: INTEGER; dest: Ints;
    w: Wall; s: Side; ignored: ADDRESS;
BEGIN
  BindSpecials(g);
  IF g.timer^ = 1 THEN
    DEC(g.remaining^); IF g.remaining^ = 0 THEN G_ExitLevel END
  END;
  FOR i := 0 TO count-1 DO
    IF cycles[i].wall THEN dest := g.textures^ ELSE dest := g.pictures^ END;
    base := cycles[i].base; n := cycles[i].count;
    FOR j := base TO base+n-1 DO dest^[j] := base + (g.time^ / 8 + j) REM n END
  END;
  FOR i := 0 TO VAL(INTEGER,g.count^)-1 DO
    w := g.scrolling^[i];
    IF w^.special = 48 THEN s := SwitchSide(w^.side1); INC(s^.dx,Unit) END
  END;
  SwitchState(buttons);
  FOR i := 0 TO 15 DO
    WITH buttons.buttons^[i] DO
      IF time # 0 THEN
        DEC(time);
        IF time = 0 THEN
          s := SwitchSide(wall^.side1);
          CASE where OF
            0: s^.top := VAL(INTEGER16,texture)
          | 1: s^.middle := VAL(INTEGER16,texture)
          | 2: s^.bottom := VAL(INTEGER16,texture)
          ELSE END;
          S_StartSound(CAST(Thing,ADR(origin)),23);
          ignored := memset(ADR(buttons.buttons^[i]),0,SIZE(buttons.buttons^[i]))
        END
      END
    END
  END
END P_UpdateSpecials;

VAR configured: BOOLEAN; fallbackHeight, fallbackFlat: INTEGER;

PROCEDURE DonutDefaults;
VAR p,rc: INTEGER; g: SpecialData;
BEGIN
  IF configured THEN RETURN END;
  configured := TRUE; fallbackHeight := 0; fallbackFlat := 22;
  p := M_CheckParmWithArgs("-donut",2);
  IF p <= 0 THEN RETURN END;
  rc := M_StrToInt(Argument(p+1),fallbackHeight);
  rc := M_StrToInt(Argument(p+2),fallbackFlat);
  BindSpecials(g);
  IF fallbackFlat >= g.flats^ THEN
    DoomWarnInt('DonutOverrun: The second parameter for "-donut" switch should be greater than 0 and less than number of flats (%d). Using default value (22) instead. \n',g.flats^);
    fallbackFlat := 22
  END
END DonutDefaults;

PROCEDURE Attach(s: Area; dir,dest: INTEGER; flat: INTEGER16);
VAR f: FloorPtr;
BEGIN
  f := Z_Malloc(VAL(INTEGER,SIZE(Floor)),6,NIL);
  P_AddThinker(f); s^.action := f; f^.node.tick := FloorAction();
  f^.crush := 0; f^.direction := dir; f^.sector := s;
  f^.speed := Unit DIV 2; f^.dest := dest;
  IF dir = 1 THEN
    f^.kind := 11; f^.picture := flat; f^.special := 0
  ELSE f^.kind := 0 END
END Attach;

PROCEDURE ["C"] EV_DoDonut(w: Wall): INTEGER;
VAR pillar,ring,other: Area; result,i,j,h: INTEGER; flat: INTEGER16;
BEGIN
  result := 0; i := -1;
  LOOP
    i := P_FindSectorFromLineTag(w,i); IF i < 0 THEN EXIT END;
    pillar := SectorAt(i);
    IF pillar^.action = NIL THEN
      result := 1; ring := getNextSector(pillar^.lines^[0],pillar);
      IF ring = NIL THEN
        DoomWarnInt("EV_DoDonut: linedef had no second sidedef! Unexpected behavior may occur in Vanilla Doom. \n",0);
        EXIT
      END;
      j := 0;
      LOOP
        IF j >= ring^.count THEN EXIT END;
        other := ring^.lines^[j]^.back;
        IF other # pillar THEN
          IF other = NIL THEN
            DoomWarnInt("EV_DoDonut: WARNING: emulating buffer overrun due to NULL back sector. Unexpected behavior may occur in Vanilla Doom.\n",0);
            DonutDefaults; h := fallbackHeight; flat := VAL(INTEGER16,fallbackFlat)
          ELSE h := other^.floor; flat := other^.floorPic END;
          Attach(ring,1,h,flat); Attach(pillar,-1,h,0);
          EXIT
        END;
        INC(j)
      END
    END
  END;
  RETURN result
END EV_DoDonut;

PROCEDURE ["C"] P_SpawnSpecials;
VAR g: SpecialData; i,n: INTEGER; s: Area; w: Wall; buttons: SwitchData;
    roofs: Ceilings; lifts: Platforms; ignored: ADDRESS;
BEGIN
  BindSpecials(g);
  g.timer^ := ORD((g.limit^ > 0) AND (DeathMatch() # 0));
  IF g.timer^ # 0 THEN g.remaining^ := g.limit^*60*35 END;
  FOR i := 0 TO g.areas^-1 DO
    s := SectorAt(i);
    CASE s^.special OF
      1: P_SpawnLightFlash(s)
    | 2: P_SpawnStrobeFlash(s,15,0)
    | 3: P_SpawnStrobeFlash(s,35,0)
    | 4: P_SpawnStrobeFlash(s,15,0); s^.special := 4
    | 8: P_SpawnGlowingLight(s)
    | 9: INC(g.secrets^)
    | 10: P_SpawnDoorCloseIn30(s)
    | 12: P_SpawnStrobeFlash(s,35,1)
    | 13: P_SpawnStrobeFlash(s,15,1)
    | 14: P_SpawnDoorRaiseIn5Mins(s,i)
    | 17: P_SpawnFireFlicker(s)
    ELSE END
  END;
  n := 0;
  FOR i := 0 TO g.lines^-1 DO
    w := WallAt(i);
    IF w^.special = 48 THEN
      IF n >= 64 THEN I_Error("Too many scrolling wall linedefs! (Vanilla limit is 64)") END;
      g.scrolling^[n] := w; INC(n)
    END
  END;
  g.count^ := VAL(INTEGER16,n);
  roofs := CeilingTable(); lifts := PlatformTable();
  FOR i := 0 TO 29 DO roofs^[i] := NIL; lifts^[i] := NIL END;
  SwitchState(buttons);
  ignored := memset(buttons.buttons,0,SIZE(buttons.buttons^))
END P_SpawnSpecials;
END Specials.
