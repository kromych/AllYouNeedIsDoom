(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Finale;
FROM SYSTEM IMPORT ADR, ADDADR, size_t;
FROM FinaleIO IMPORT Data, Flag, Text, Pixels, Patch, State, Actor, Sprite, Frame,
  BindFinale, StateAt, GameMode, GameVersion, PlayerButtons, strlen, toupper, memcpy,
  S_StartMusic, S_ChangeMusic, S_StartSound, W_CacheLumpName, W_CacheLumpNum, R_CacheFlat,
  V_MarkRect, V_DrawPatch, V_DrawPatchFlipped;
CONST Story = 0; Art = 1; Cast = 2; Cache = 8; Level = 5; HeroAttack = 154;
TYPE CastList = ARRAY [0..16] OF INTEGER;
     Chapters = ARRAY [0..5] OF INTEGER;
     Name = ARRAY [0..8] OF CHAR;
VAR f: Data; order: CastList; maps: Chapters; flats: ARRAY [0..9] OF Name;
    lastStage: INTEGER;

PROCEDURE ["C"] F_StartFinale;
VAR mission, finish, i: INTEGER;
BEGIN
  f.action^ := 0; f.state^ := 2; f.view^ := 0; f.map^ := 0;
  mission := f.mission^;
  IF mission = 4 THEN mission := 0 ELSIF mission = 5 THEN mission := 1 END;
  IF mission = 0 THEN
    S_ChangeMusic(31,1);
    IF GameVersion() = 9 THEN finish := 5 ELSE finish := 8 END;
    i := f.episode^-1;
    IF (i >= 0) AND (i < 4) AND (f.level^ = finish) THEN
      f.text^ := f.stories^[i]; f.flat^ := ADR(flats[i])
    END
  ELSE
    S_ChangeMusic(65,1);
    FOR i := 0 TO 5 DO
      IF (mission >= 1) AND (mission <= 3) AND (f.level^ = maps[i]) THEN
        f.text^ := f.stories^[4+(mission-1)*6+i]; f.flat^ := ADR(flats[4+i])
      END
    END
  END;
  f.stage^ := Story; f.count^ := 0
END F_StartFinale;

PROCEDURE Effect(id: INTEGER);
BEGIN IF id # 0 THEN S_StartSound(NIL,id) END END Effect;

PROCEDURE ["C"] F_StartCast;
BEGIN
  f.wipe^ := -1; f.actor^ := 0;
  f.current^ := StateAt(f.actors^[order[0]].see);
  f.tics^ := f.current^^.tics;
  f.death^ := 0; f.stage^ := Cast; f.frames^ := 0;
  f.melee^ := 0; f.attacking^ := 0;
  S_ChangeMusic(63,1)
END F_StartCast;

PROCEDURE AttackSound(n: INTEGER): INTEGER;
BEGIN
  CASE n OF
    HeroAttack: RETURN 4
  | 185: RETURN 1
  | 218, 417, 418, 419, 616, 617: RETURN 2
  | 256: RETURN 54
  | 336: RETURN 56
  | 338: RETURN 53
  | 340: RETURN 107
  | 377, 380, 383, 505, 538, 567: RETURN 16
  | 454: RETURN 55
  | 486: RETURN 52
  | 590, 710: RETURN 51
  | 648: RETURN 8
  | 685, 687, 689: RETURN 14
  ELSE RETURN 0 END
END AttackSound;

PROCEDURE EndAttack;
BEGIN
  f.attacking^ := 0; f.frames^ := 0;
  f.current^ := StateAt(f.actors^[order[f.actor^]].see)
END EndAttack;

PROCEDURE ["C"] F_CastTicker;
VAR n: INTEGER; a: POINTER TO Actor; current: State;
BEGIN
  DEC(f.tics^);
  IF f.tics^ > 0 THEN RETURN END;
  current := f.current^;
  IF (current^.tics = -1) OR (current^.next = 0) THEN
    f.actor^ := (f.actor^+1) MOD 17;
    f.death^ := 0;
    a := ADR(f.actors^[order[f.actor^]]);
    Effect(a^.greeting); f.current^ := StateAt(a^.see); f.frames^ := 0
  ELSIF current = StateAt(HeroAttack) THEN
    EndAttack
  ELSE
    n := current^.next; f.current^ := StateAt(n); INC(f.frames^);
    Effect(AttackSound(n))
  END;
  a := ADR(f.actors^[order[f.actor^]]);
  IF f.frames^ = 12 THEN
    f.attacking^ := 1;
    IF f.melee^ # 0 THEN n := a^.melee ELSE n := a^.missile END;
    f.melee^ := 1-f.melee^;
    IF n = 0 THEN
      IF f.melee^ # 0 THEN n := a^.melee ELSE n := a^.missile END
    END;
    f.current^ := StateAt(n)
  END;
  IF (f.attacking^ # 0) AND ((f.frames^ = 24) OR (f.current^ = StateAt(a^.see))) THEN
    EndAttack
  END;
  f.tics^ := f.current^^.tics;
  IF f.tics^ = -1 THEN f.tics^ := 15 END
END F_CastTicker;

PROCEDURE ["C"] F_CastResponder(event: ADDRESS): INTEGER;
VAR kind: Flag; a: POINTER TO Actor;
BEGIN
  kind := event;
  IF kind^ # 0 THEN RETURN 0 END;
  IF f.death^ # 0 THEN RETURN 1 END;
  a := ADR(f.actors^[order[f.actor^]]);
  f.death^ := 1;
  f.current^ := StateAt(a^.death); f.tics^ := f.current^^.tics;
  f.frames^ := 0; f.attacking^ := 0;
  Effect(a^.cry); RETURN 1
END F_CastResponder;

PROCEDURE ["C"] F_Responder(event: ADDRESS): INTEGER;
BEGIN
  IF f.stage^ = Cast THEN RETURN F_CastResponder(event) END;
  RETURN 0
END F_Responder;

PROCEDURE ["C"] F_Ticker;
VAR i: INTEGER;
BEGIN
  IF (GameMode() = 2) AND (f.count^ > 50) THEN
    i := 0;
    WHILE (i < 4) AND (PlayerButtons(i) = 0) DO INC(i) END;
    IF i < 4 THEN
      IF f.level^ = 30 THEN F_StartCast ELSE f.action^ := 8 END
    END
  END;
  INC(f.count^);
  IF f.stage^ = Cast THEN F_CastTicker; RETURN END;
  IF (GameMode() # 2) AND (f.stage^ = Story) AND
      (VAL(size_t,f.count^) > strlen(f.text^)*3+250) THEN
    f.count^ := 0; f.stage^ := Art; f.wipe^ := -1;
    IF f.episode^ = 3 THEN S_StartMusic(30) END
  END
END F_Ticker;

PROCEDURE Glyph(ch: CHAR): Patch;
VAR i: INTEGER;
BEGIN
  i := toupper(ORD(ch))-33;
  IF (i < 0) OR (i >= 63) THEN RETURN NIL END;
  RETURN f.font^[i]
END Glyph;

PROCEDURE ["C"] F_TextWrite;
VAR x, y, i, count: INTEGER; flat, rc: ADDRESS; p: Patch; ch: CHAR;
BEGIN
  flat := R_CacheFlat(f.flat^);
  FOR y := 0 TO 199 DO
    FOR x := 0 TO 319 BY 64 DO
      rc := memcpy(ADDADR(f.video^,320*y+x),ADDADR(flat,64*(y MOD 64)),64)
    END
  END;
  V_MarkRect(0,0,320,200);
  x := 10; y := 10; i := 0; count := (VAL(INTEGER,f.count^)-10) DIV 3;
  WHILE i < count DO
    ch := f.text^^[i]; INC(i);
    IF ch = 0C THEN RETURN END;
    IF ch = 12C THEN x := 10; INC(y,11)
    ELSE
      p := Glyph(ch);
      IF p = NIL THEN INC(x,4)
      ELSE
        IF x + VAL(INTEGER,p^.width) > 320 THEN RETURN END;
        V_DrawPatch(x,y,p); INC(x,p^.width)
      END
    END
  END
END F_TextWrite;

PROCEDURE ["C"] F_CastPrint(name: ADDRESS);
VAR s: Text; x, pass, i: INTEGER; p: Patch;
BEGIN
  s := name; x := 0;
  FOR pass := 0 TO 1 DO
    IF pass = 1 THEN x := 160-x DIV 2 END;
    i := 0;
    WHILE s^[i] # 0C DO
      p := Glyph(s^[i]); INC(i);
      IF p = NIL THEN INC(x,4)
      ELSE
        IF pass = 1 THEN V_DrawPatch(x,180,p) END;
        INC(x,p^.width)
      END
    END
  END
END F_CastPrint;

PROCEDURE ["C"] F_CastDrawer;
VAR spr: POINTER TO Sprite; frame: POINTER TO Frame; index: INTEGER; patch: ADDRESS;
BEGIN
  V_DrawPatch(0,0,W_CacheLumpName("BOSSBACK",Cache));
  F_CastPrint(f.names^[f.actor^]);
  spr := ADR(f.sprites^^[f.current^^.sprite]);
  index := f.current^^.frame MOD 32768;
  IF index >= spr^.count THEN RETURN END;
  frame := ADR(spr^.frames^[index]);
  patch := W_CacheLumpNum(f.first^ + VAL(INTEGER,frame^.lumps[0]),Cache);
  IF frame^.flips[0] # 0 THEN V_DrawPatchFlipped(160,170,patch)
  ELSE V_DrawPatch(160,170,patch) END
END F_CastDrawer;

PROCEDURE ["C"] F_DrawPatchCol(x: INTEGER; patch: ADDRESS; col: INTEGER);
VAR p: Patch; post: Pixels; top,n,j: INTEGER;
BEGIN
  p := patch; post := ADDADR(p,p^.columns[col]);
  WHILE post^[0] # 255 DO
    top := post^[0]; n := post^[1]; j := 0;
    WHILE (j < n) AND (top+j < 200) DO
      f.video^^[x+320*(top+j)] := post^[3+j]; INC(j)
    END;
    post := ADDADR(post,n+4)
  END
END F_DrawPatchCol;

(* Each half of the panorama can have its own widescreen margins. *)
PROCEDURE PageStart(p: Patch): INTEGER;
BEGIN
  IF p^.width > 320 THEN RETURN (VAL(INTEGER,p^.width)-320) DIV 2 END;
  RETURN 0
END PageStart;

PROCEDURE ["C"] F_BunnyScroll;
VAR left, right: Patch; leftStart, rightStart, x, scroll, stage: INTEGER; name: Name;
BEGIN
  left := W_CacheLumpName("PFUB2",Level);
  right := W_CacheLumpName("PFUB1",Level);
  leftStart := PageStart(left);
  rightStart := PageStart(right);
  V_MarkRect(0,0,320,200);
  scroll := 320 - (VAL(INTEGER,f.count^)-230) DIV 2;
  IF scroll > 320 THEN scroll := 320 ELSIF scroll < 0 THEN scroll := 0 END;
  FOR x := 0 TO 319 DO
    IF x+scroll < 320 THEN F_DrawPatchCol(x,left,leftStart+x+scroll)
    ELSE F_DrawPatchCol(x,right,rightStart+x+scroll-320) END
  END;
  IF f.count^ < 1130 THEN RETURN END;
  IF f.count^ < 1180 THEN stage := 0; lastStage := 0
  ELSE
    stage := VAL(INTEGER,(f.count^-1180) DIV 5);
    IF stage > 6 THEN stage := 6 END;
    IF stage > lastStage THEN Effect(1); lastStage := stage END
  END;
  name := "END0"; name[3] := CHR(48+stage);
  V_DrawPatch(108,68,W_CacheLumpName(name,Cache))
END F_BunnyScroll;

PROCEDURE Artwork;
VAR name: Name;
BEGIN
  CASE f.episode^ OF
    1: IF GameMode() = 3 THEN name := "CREDIT" ELSE name := "HELP2" END
  | 2: name := "VICTORY2"
  | 3: F_BunnyScroll; RETURN
  | 4: name := "ENDPIC"
  ELSE RETURN END;
  V_DrawPatch(0,0,W_CacheLumpName(name,Cache))
END Artwork;

PROCEDURE ["C"] F_Drawer;
BEGIN
  CASE f.stage^ OF
    Story: F_TextWrite
  | Art: Artwork
  | Cast: F_CastDrawer
  ELSE END
END F_Drawer;

BEGIN
  BindFinale(f);
  order := CastList{1,2,10,11,12,18,14,17,15,20,22,5,8,3,19,21,0};
  maps := Chapters{6,11,20,30,15,31};
  flats[0] := "FLOOR4_8"; flats[1] := "SFLR6_1";
  flats[2] := "MFLR8_4"; flats[3] := "MFLR8_3";
  flats[4] := "SLIME16"; flats[5] := "RROCK14"; flats[6] := "RROCK07";
  flats[7] := "RROCK17"; flats[8] := "RROCK13"; flats[9] := "RROCK19"
END Finale.
