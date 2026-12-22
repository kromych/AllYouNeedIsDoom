(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Status;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, BITSET32, CAST, size_t;
FROM MapAPI IMPORT BarData, BarNumber, BarPercent, BarIcon, BindStatus,
  View, Thing, IntPtr, MapEvent, WeaponsTable, WeaponTable, PlayerAt, ConsolePlayer,
  IsNetGame, GameMode, GameSkill, GameVersion, DeathMatch, AutomapActive,
  STlib_init, STlib_initNum, STlib_initPercent, STlib_initMultIcon, STlib_initBinIcon,
  STlib_updateNum, STlib_updatePercent, STlib_updateMultIcon, STlib_updateBinIcon,
  W_GetNumForName, W_CacheLumpName, W_CacheLumpNum, W_ReleaseLumpName,
  V_UseBuffer, V_RestoreBuffer, V_DrawPatch, V_CopyRect, I_SetPalette, Z_Malloc,
  R_PointToAngle2, M_Random, cht_CheckCheat, cht_GetParam, DoomFormatInt,
  DoomFormatHex3, S_ChangeMusic, P_GivePower, G_DeferedInitNew;
VAR
  b: BarData; p: View; active,first: BOOLEAN;
  playpal, palette, visible, solo, showArms, showFrags: INTEGER;
  bar, sign, backdrop, panel: ADDRESS;
  tall, small: ARRAY [0..9] OF ADDRESS;
  keys: ARRAY [0..5] OF ADDRESS;
  faces: ARRAY [0..41] OF ADDRESS;
  arms: ARRAY [0..5],[0..1] OF ADDRESS;
  ready, frags: BarNumber;
  health, armor: BarPercent;
  background, face: BarIcon;
  weapons: ARRAY [0..5] OF BarIcon;
  boxes: ARRAY [0..2] OF BarIcon;
  ammo, limits: ARRAY [0..3] OF BarNumber;
  score, oldHealth, duration, expression, roll, priority, delay, empty: INTEGER;
  owned: ARRAY [0..8] OF INTEGER;
  slots: ARRAY [0..2] OF INTEGER;
  position: ARRAY [0..51] OF CHAR;

PROCEDURE ["C"] ST_refreshBackground;
BEGIN
  IF visible = 0 THEN RETURN END;
  V_UseBuffer(b.screen^); V_DrawPatch(0,0,bar);
  IF IsNetGame() # 0 THEN V_DrawPatch(143,0,backdrop) END;
  V_RestoreBuffer; V_CopyRect(0,0,b.screen^,320,32,0,168)
END ST_refreshBackground;

PROCEDURE Give(all: BOOLEAN);
VAR i: INTEGER;
BEGIN
  p^.armor := 200; p^.protection := 2;
  FOR i := 0 TO 8 DO p^.owned[i] := 1 END;
  FOR i := 0 TO 3 DO p^.ammo[i] := p^.limits[i] END;
  IF all THEN
    FOR i := 0 TO 5 DO p^.keys[i] := 1 END;
    p^.message := b.text^[3]
  ELSE p^.message := b.text^[2] END
END Give;

PROCEDURE Numbers(code: ADDRESS; VAR a,d: INTEGER);
VAR buf: ARRAY [0..2] OF CHAR;
BEGIN
  cht_GetParam(code,ADR(buf)); a := ORD(buf[0])-48; d := ORD(buf[1])-48
END Numbers;

PROCEDURE Music;
VAR a,d,n: INTEGER;
BEGIN
  Numbers(b.music,a,d); p^.message := b.text^[4];
  IF (GameMode() = 2) OR (GameVersion() < 6) THEN
    n := 10*a+d;
    IF n > 35 THEN p^.message := b.text^[5] ELSE S_ChangeMusic(32+n,1) END
  ELSE
    n := (a-1)*9+d-1;
    IF n > 31 THEN p^.message := b.text^[5] ELSE S_ChangeMusic(1+n,1) END
  END
END Music;

PROCEDURE ChangeLevel;
VAR ep,map: INTEGER;
BEGIN
  Numbers(b.warp,ep,map);
  IF GameMode() = 2 THEN INC(map,ep*10); ep := 1 END;
  IF GameVersion() = 9 THEN ep := 1 END;
  IF (ep < 1) OR (map < 1) THEN RETURN END;
  CASE GameMode() OF
    0: IF (ep > 1) OR (map > 9) THEN RETURN END
  | 1: IF (ep > 3) OR (map > 9) THEN RETURN END
  | 2: IF (ep > 1) OR (map > 40) THEN RETURN END
  | 3: IF (ep > 4) OR (map > 9) THEN RETURN END
  ELSE END;
  p^.message := b.text^[11]; G_DeferedInitNew(GameSkill(),ep,map)
END ChangeLevel;

PROCEDURE Codes(ch: CHAR);
VAR clip: ADDRESS; i,ok: INTEGER; m: Thing; local: View;
BEGIN
  IF (b.mission^ = 0) OR (b.mission^ = 4) THEN clip := b.clip ELSE clip := b.clip2 END;
  IF cht_CheckCheat(b.god,ch) # 0 THEN
    p^.cheats := p^.cheats / BITSET32{1};
    IF 1 IN p^.cheats THEN
      IF p^.owner # NIL THEN p^.owner^.health := 100 END;
      p^.health := 100; p^.message := b.text^[0]
    ELSE p^.message := b.text^[1] END
  ELSIF cht_CheckCheat(b.ammo,ch) # 0 THEN Give(FALSE)
  ELSIF cht_CheckCheat(b.keys,ch) # 0 THEN Give(TRUE)
  ELSIF cht_CheckCheat(b.music,ch) # 0 THEN Music
  ELSIF cht_CheckCheat(clip,ch) # 0 THEN
    p^.cheats := p^.cheats / BITSET32{0};
    IF 0 IN p^.cheats THEN p^.message := b.text^[6] ELSE p^.message := b.text^[7] END
  END;
  FOR i := 0 TO 5 DO
    IF cht_CheckCheat(b.powers[i],ch) # 0 THEN
      IF p^.powers[i] = 0 THEN ok := P_GivePower(p,i)
      ELSIF i = 1 THEN p^.powers[i] := 0 ELSE p^.powers[i] := 1 END;
      p^.message := b.text^[8]
    END
  END;
  IF cht_CheckCheat(b.powers[6],ch) # 0 THEN p^.message := b.text^[9]
  ELSIF cht_CheckCheat(b.saw,ch) # 0 THEN
    p^.owned[7] := 1; p^.powers[0] := 1; p^.message := b.text^[10]
  ELSIF cht_CheckCheat(b.pos,ch) # 0 THEN
    local := PlayerAt(ConsolePlayer()); m := local^.owner;
    DoomFormatHex3(ADR(position),52,"ang=0x%x;x,y=(0x%x,0x%x)",m^.angle,
                   CAST(CARDINAL,m^.x),CAST(CARDINAL,m^.y));
    p^.message := ADR(position)
  END
END Codes;

PROCEDURE ["C"] ST_GodMode(): INTEGER;
VAR local: View;
BEGIN local := PlayerAt(ConsolePlayer()); RETURN ORD(1 IN local^.cheats) END ST_GodMode;

PROCEDURE ["C"] ST_Responder(VAR e: MapEvent): INTEGER;
VAR ch: CHAR;
BEGIN
  IF (e.kind = 1) AND (e.code = 616D6500H) THEN first := TRUE END;
  IF (e.kind = 0) AND (IsNetGame() = 0) THEN
    BindStatus(b); ch := CHR(e.key MOD 256);
    IF GameSkill() # 4 THEN Codes(ch) END;
    IF cht_CheckCheat(b.warp,ch) # 0 THEN ChangeLevel END
  END;
  RETURN 0
END ST_Responder;

PROCEDURE ["C"] ST_calcPainOffset(): INTEGER;
VAR hp: INTEGER;
BEGIN
  hp := p^.health;
  IF hp > 100 THEN hp := 100 END;
  RETURN 8*((100-hp)*5 DIV 101)
END ST_calcPainOffset;

PROCEDURE Show(rank,index,time: INTEGER);
BEGIN priority := rank; expression := index; duration := time END Show;

PROCEDURE Direction(t: Thing): INTEGER;
VAR m: Thing; angle,diff: CARDINAL; right: BOOLEAN;
BEGIN
  m := p^.owner; angle := R_PointToAngle2(m^.x,m^.y,t^.x,t^.y);
  IF angle > m^.angle THEN diff := angle-m^.angle; right := diff > 80000000H
  ELSE diff := m^.angle-angle; right := diff <= 80000000H END;
  IF diff < 20000000H THEN RETURN 7 END;
  IF right THEN RETURN 3 END;
  RETURN 4
END Direction;

PROCEDURE ["C"] ST_updateFaceWidget;
VAR i,frame: INTEGER; grin: BOOLEAN;
BEGIN
  IF p^.health = 0 THEN Show(9,41,1) END;
  IF (priority < 9) AND (p^.bonus # 0) THEN
    grin := FALSE;
    FOR i := 0 TO 8 DO
      IF owned[i] # p^.owned[i] THEN grin := TRUE; owned[i] := p^.owned[i] END
    END;
    IF grin THEN Show(8,ST_calcPainOffset()+6,70) END
  END;
  IF (priority < 8) AND (p^.damage # 0) THEN
    IF (p^.attacker # NIL) AND (p^.attacker # p^.owner) THEN
      IF p^.health-oldHealth > 20 THEN frame := 5 ELSE frame := Direction(p^.attacker) END;
      Show(7,ST_calcPainOffset()+frame,35)
    ELSIF priority < 7 THEN
      IF p^.health-oldHealth > 20 THEN Show(7,ST_calcPainOffset()+5,35)
      ELSE Show(6,ST_calcPainOffset()+7,35) END
    END
  END;
  IF priority < 6 THEN
    IF p^.attack = 0 THEN delay := 0
    ELSIF delay = 0 THEN delay := 70
    ELSIF delay = 1 THEN Show(5,ST_calcPainOffset()+7,1)
    ELSE DEC(delay) END
  END;
  IF (priority < 5) AND ((1 IN p^.cheats) OR (p^.powers[0] # 0)) THEN Show(4,40,1) END;
  IF duration = 0 THEN Show(0,ST_calcPainOffset()+roll MOD 3,17) END;
  DEC(duration)
END ST_updateFaceWidget;

PROCEDURE Ammunition(): IntPtr;
VAR table: WeaponsTable; kind: INTEGER;
BEGIN
  table := WeaponTable(); kind := table^[p^.ready].ammo;
  IF kind = 5 THEN RETURN ADR(empty) END;
  RETURN ADR(p^.ammo[kind])
END Ammunition;

PROCEDURE Visibility;
BEGIN
  IF DeathMatch() = 0 THEN showArms := visible; showFrags := 0
  ELSE showArms := 0; showFrags := visible END
END Visibility;

PROCEDURE ["C"] ST_updateWidgets;
VAR i: INTEGER;
BEGIN
  ready.value := Ammunition(); ready.data := p^.ready;
  FOR i := 0 TO 2 DO
    IF p^.keys[i+3] # 0 THEN slots[i] := i+3
    ELSIF p^.keys[i] # 0 THEN slots[i] := i ELSE slots[i] := -1 END
  END;
  ST_updateFaceWidget; solo := ORD(DeathMatch() = 0); Visibility;
  score := 0;
  FOR i := 0 TO 3 DO
    IF i = ConsolePlayer() THEN DEC(score,p^.frags[i]) ELSE INC(score,p^.frags[i]) END
  END
END ST_updateWidgets;
PROCEDURE ["C"] ST_Ticker;
BEGIN roll := M_Random(); ST_updateWidgets; oldHealth := p^.health END ST_Ticker;

PROCEDURE ["C"] ST_doPaletteStuff;
VAR count,red,n: INTEGER; colors: ADDRESS;
BEGIN
  count := p^.damage;
  IF p^.powers[1] # 0 THEN
    red := 12-p^.powers[1] DIV 64;
    IF red > count THEN count := red END
  END;
  n := 0;
  IF count # 0 THEN
    n := 1+(count+7) DIV 8;
    IF n > 8 THEN n := 8 END;
    IF GameVersion() = 9 THEN n := 13 END
  ELSIF p^.bonus # 0 THEN
    n := 9+(p^.bonus+7) DIV 8;
    IF n > 12 THEN n := 12 END
  ELSIF (p^.powers[3] > 128) OR (3 IN CAST(BITSET32,p^.powers[3])) THEN n := 13 END;
  IF palette = n THEN RETURN END;
  palette := n; colors := W_CacheLumpNum(playpal,8);
  I_SetPalette(ADDADR(colors,VAL(size_t,n*768)))
END ST_doPaletteStuff;

PROCEDURE ["C"] ST_drawWidgets(refresh: INTEGER);
VAR i: INTEGER;
BEGIN
  Visibility; STlib_updateNum(ready,refresh);
  FOR i := 0 TO 3 DO STlib_updateNum(ammo[i],refresh); STlib_updateNum(limits[i],refresh) END;
  STlib_updatePercent(health,refresh); STlib_updatePercent(armor,refresh);
  STlib_updateBinIcon(background,refresh);
  FOR i := 0 TO 5 DO STlib_updateMultIcon(weapons[i],refresh) END;
  STlib_updateMultIcon(face,refresh);
  FOR i := 0 TO 2 DO STlib_updateMultIcon(boxes[i],refresh) END;
  STlib_updateNum(frags,refresh)
END ST_drawWidgets;
PROCEDURE ["C"] ST_doRefresh;
BEGIN first := FALSE; ST_refreshBackground; ST_drawWidgets(1) END ST_doRefresh;
PROCEDURE ["C"] ST_diffDraw;
BEGIN ST_drawWidgets(0) END ST_diffDraw;
PROCEDURE ["C"] ST_Drawer(full,refresh: INTEGER);
BEGIN
  visible := ORD((full = 0) OR (AutomapActive() # 0));
  ST_doPaletteStuff;
  IF first OR (refresh # 0) THEN ST_doRefresh ELSE ST_diffDraw END
END ST_Drawer;

PROCEDURE Graphic(name: ARRAY OF CHAR; cache: BOOLEAN): ADDRESS;
BEGIN
  IF cache THEN RETURN W_CacheLumpName(name,1) END;
  W_ReleaseLumpName(name); RETURN NIL
END Graphic;
PROCEDURE Numbered(pattern: ARRAY OF CHAR; i: INTEGER; cache: BOOLEAN): ADDRESS;
VAR name: ARRAY [0..8] OF CHAR;
BEGIN
  DoomFormatInt(ADR(name),9,pattern,i);
  RETURN Graphic(name,cache)
END Numbered;

PROCEDURE Graphics(cache: BOOLEAN);
VAR i,j,base: INTEGER;
BEGIN
  FOR i := 0 TO 9 DO
    tall[i] := Numbered("STTNUM%d",i,cache); small[i] := Numbered("STYSNUM%d",i,cache)
  END;
  sign := Graphic("STTPRCNT",cache);
  FOR i := 0 TO 5 DO keys[i] := Numbered("STKEYS%d",i,cache) END;
  panel := Graphic("STARMS",cache);
  FOR i := 0 TO 5 DO
    arms[i,0] := Numbered("STGNUM%d",i+2,cache); arms[i,1] := small[i+2]
  END;
  backdrop := Numbered("STFB%d",ConsolePlayer(),cache); bar := Graphic("STBAR",cache);
  FOR i := 0 TO 4 DO
    base := i*8;
    FOR j := 0 TO 2 DO faces[base+j] := Numbered("STFST%02d",10*i+j,cache) END;
    faces[base+3] := Numbered("STFTR%d0",i,cache);
    faces[base+4] := Numbered("STFTL%d0",i,cache);
    faces[base+5] := Numbered("STFOUCH%d",i,cache);
    faces[base+6] := Numbered("STFEVL%d",i,cache);
    faces[base+7] := Numbered("STFKILL%d",i,cache)
  END;
  faces[40] := Graphic("STFGOD0",cache); faces[41] := Graphic("STFDEAD0",cache)
END Graphics;
PROCEDURE ["C"] ST_loadGraphics;
BEGIN Graphics(TRUE) END ST_loadGraphics;
PROCEDURE ["C"] ST_unloadGraphics;
BEGIN Graphics(FALSE) END ST_unloadGraphics;
PROCEDURE ["C"] ST_loadData;
BEGIN playpal := W_GetNumForName("PLAYPAL"); ST_loadGraphics END ST_loadData;
PROCEDURE ["C"] ST_unloadData;
BEGIN ST_unloadGraphics END ST_unloadData;

PROCEDURE ["C"] ST_initData;
VAR i: INTEGER;
BEGIN
  BindStatus(b); first := TRUE; p := PlayerAt(ConsolePlayer());
  visible := 1; expression := 0; palette := -1; oldHealth := -1; empty := 1994;
  FOR i := 0 TO 8 DO owned[i] := p^.owned[i] END;
  FOR i := 0 TO 2 DO slots[i] := -1 END;
  STlib_init
END ST_initData;

PROCEDURE ["C"] ST_createWidgets;
VAR i,y: INTEGER;
BEGIN
  STlib_initNum(ready,44,171,ADR(tall),Ammunition(),ADR(visible),3); ready.data := p^.ready;
  STlib_initPercent(health,90,171,ADR(tall),ADR(p^.health),ADR(visible),sign);
  STlib_initBinIcon(background,104,168,panel,ADR(solo),ADR(visible));
  FOR i := 0 TO 5 DO
    STlib_initMultIcon(weapons[i],111+(i MOD 3)*12,172+(i DIV 3)*10,
                       ADR(arms[i,0]),ADR(p^.owned[i+1]),ADR(showArms))
  END;
  STlib_initNum(frags,138,171,ADR(tall),ADR(score),ADR(showFrags),2);
  STlib_initMultIcon(face,143,168,ADR(faces),ADR(expression),ADR(visible));
  STlib_initPercent(armor,221,171,ADR(tall),ADR(p^.armor),ADR(visible),sign);
  FOR i := 0 TO 2 DO
    STlib_initMultIcon(boxes[i],239,171+i*10,ADR(keys),ADR(slots[i]),ADR(visible))
  END;
  FOR i := 0 TO 3 DO
    CASE i OF 0: y := 173 | 1: y := 179 | 2: y := 191 ELSE y := 185 END;
    STlib_initNum(ammo[i],288,y,ADR(small),ADR(p^.ammo[i]),ADR(visible),3);
    STlib_initNum(limits[i],314,y,ADR(small),ADR(p^.limits[i]),ADR(visible),3)
  END
END ST_createWidgets;
PROCEDURE ["C"] ST_Stop;
BEGIN
  IF active THEN I_SetPalette(W_CacheLumpNum(playpal,8)); active := FALSE END
END ST_Stop;
PROCEDURE ["C"] ST_Start;
BEGIN ST_Stop; ST_initData; ST_createWidgets; active := TRUE END ST_Start;
PROCEDURE ["C"] ST_Init;
BEGIN BindStatus(b); ST_loadData; b.screen^ := Z_Malloc(320*32,1,NIL) END ST_Init;
END Status.
