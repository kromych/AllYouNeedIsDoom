(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Intermission;
FROM SYSTEM IMPORT ADDRESS, ADR;
FROM MapAPI IMPORT View, Snapshot, PlayerAt, PlayerInGame, GameMode, IsNetGame,
  DeathMatch, W_CacheLumpName, W_ReleaseLumpName, W_CheckNumForName, M_Random,
  DoomFormatInt, G_WorldDone, S_StartSound, S_ChangeMusic, V_DrawPatch;
TYPE
  Point = RECORD x,y: INTEGER END;
  Image = POINTER TO RECORD width,height,left,top: INTEGER16 END;
  Animation = RECORD
    x,y,period,frames,frame,next: INTEGER;
    pics: ARRAY [0..2] OF Image
  END;
  Phase = (Counting,Map,Leaving);
VAR
  wb: Snapshot;
  phase: Phase;
  clock,stage,delay,ep,count,showFrags,elapsed,par: INTEGER;
  pointer,coop,match,commercial: BOOLEAN;
  nodes: ARRAY [0..8] OF Point;
  animations: ARRAY [0..9] OF Animation;
  values,matrix: ARRAY [0..3],[0..3] OF INTEGER;
  totals: ARRAY [0..3] OF INTEGER;
  titles: ARRAY [0..31] OF Image;
  arrows: ARRAY [0..1] OF Image;
  digits: ARRAY [0..9] OF Image;
  badges,labels: ARRAY [0..3] OF Image;
  background,star,dead,splat,minus,percent,colon,finished,entering: Image;
  secret,timeLabel,parLabel,overtime,killers,victims,total: Image;

PROCEDURE Node(n,x,y: INTEGER);
BEGIN nodes[n].x := x; nodes[n].y := y END Node;

PROCEDURE AnimateAt(x,y,period,frames: INTEGER);
BEGIN
  animations[count].x := x; animations[count].y := y;
  animations[count].period := period; animations[count].frames := frames;
  INC(count)
END AnimateAt;

PROCEDURE Layout;
VAR i: INTEGER;
BEGIN
  count := 0;
  IF commercial THEN RETURN END;
  CASE ep OF
    0:
      Node(0,185,164); Node(1,148,143); Node(2,69,122);
      Node(3,209,102); Node(4,116,89); Node(5,166,55);
      Node(6,71,56); Node(7,135,29); Node(8,71,24);
      AnimateAt(224,104,11,3); AnimateAt(184,160,11,3);
      AnimateAt(112,136,11,3); AnimateAt(72,112,11,3);
      AnimateAt(88,96,11,3); AnimateAt(64,48,11,3);
      AnimateAt(192,40,11,3); AnimateAt(136,16,11,3);
      AnimateAt(80,16,11,3); AnimateAt(64,24,11,3)
  | 1:
      Node(0,254,25); Node(1,97,50); Node(2,188,64);
      Node(3,128,78); Node(4,214,92); Node(5,133,130);
      Node(6,208,136); Node(7,148,140); Node(8,235,158);
      FOR i := 0 TO 6 DO AnimateAt(128,136,11,1) END;
      AnimateAt(192,144,11,3); AnimateAt(128,136,11,1)
  | 2:
      Node(0,156,168); Node(1,48,154); Node(2,174,95);
      Node(3,265,75); Node(4,130,48); Node(5,279,23);
      Node(6,198,48); Node(7,140,25); Node(8,281,136);
      AnimateAt(104,168,11,3); AnimateAt(40,136,11,3);
      AnimateAt(160,96,11,3); AnimateAt(104,80,11,3);
      AnimateAt(120,32,11,3); AnimateAt(40,0,8,3)
  ELSE END
END Layout;

PROCEDURE Graphic(name: ARRAY OF CHAR; cache: BOOLEAN): Image;
BEGIN
  IF cache THEN RETURN W_CacheLumpName(name,1) END;
  W_ReleaseLumpName(name); RETURN NIL
END Graphic;

PROCEDURE Indexed(pattern: ARRAY OF CHAR; n: INTEGER; cache: BOOLEAN): Image;
VAR name: ARRAY [0..8] OF CHAR;
BEGIN
  DoomFormatInt(ADR(name),9,pattern,n);
  RETURN Graphic(name,cache)
END Indexed;

PROCEDURE Graphics(cache: BOOLEAN);
VAR i,j: INTEGER; old: Image; obj: ARRAY [0..5] OF CHAR; name: ARRAY [0..8] OF CHAR;
BEGIN
  IF commercial THEN
    FOR i := 0 TO 31 DO titles[i] := Indexed("CWILV%02d",i,cache) END
  ELSE
    FOR i := 0 TO 8 DO
      DoomFormatInt(ADR(name),9,"WILV%02d",ep*10+i);
      IF W_CheckNumForName(ADR(name)) >= 0 THEN titles[i] := Graphic(name,cache)
      ELSE titles[i] := NIL END
    END;
    arrows[0] := Graphic("WIURH0",cache); arrows[1] := Graphic("WIURH1",cache);
    splat := Graphic("WISPLAT",cache);
    FOR i := 0 TO count-1 DO
      FOR j := 0 TO animations[i].frames-1 DO
        IF (ep = 1) AND (i = 8) THEN animations[i].pics[j] := animations[4].pics[j]
        ELSE animations[i].pics[j] := Indexed("WIA%05d",ep*10000+i*100+j,cache) END
      END
    END
  END;
  minus := Graphic("WIMINUS",cache);
  FOR i := 0 TO 9 DO digits[i] := Indexed("WINUM%d",i,cache) END;
  percent := Graphic("WIPCNT",cache); finished := Graphic("WIF",cache);
  entering := Graphic("WIENTER",cache); labels[0] := Graphic("WIOSTK",cache);
  labels[2] := Graphic("WIOSTS",cache); secret := Graphic("WISCRT2",cache);
  obj := "WIOBJ";
  IF (W_CheckNumForName(ADR(obj)) >= 0) AND coop THEN labels[1] := Graphic("WIOBJ",cache)
  ELSE labels[1] := Graphic("WIOSTI",cache) END;
  labels[3] := Graphic("WIFRGS",cache); colon := Graphic("WICOLON",cache);
  timeLabel := Graphic("WITIME",cache); overtime := Graphic("WISUCKS",cache);
  parLabel := Graphic("WIPAR",cache); killers := Graphic("WIKILRS",cache);
  victims := Graphic("WIVCTMS",cache); total := Graphic("WIMSTT",cache);
  FOR i := 0 TO 3 DO
    badges[i] := Indexed("STPB%d",i,cache); old := Indexed("WIBP%d",i+1,cache)
  END;
  IF commercial OR (ep >= 3) THEN background := Graphic("INTERPIC",cache)
  ELSE background := Indexed("WIMAP%d",ep,cache) END
END Graphics;

PROCEDURE Restart;
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO count-1 DO
    animations[i].frame := -1; animations[i].next := clock+1;
    IF ep # 1 THEN INC(animations[i].next,M_Random() MOD animations[i].period) END
  END
END Restart;

PROCEDURE Advance;
VAR i,target: INTEGER; a: POINTER TO Animation;
BEGIN
  FOR i := 0 TO count-1 DO
    a := ADR(animations[i]);
    IF a^.next = clock THEN
      target := i+1;
      IF i = 8 THEN target := 8 END;
      IF ep # 1 THEN
        a^.frame := (a^.frame+1) MOD a^.frames; INC(a^.next,a^.period)
      ELSIF (wb^.next = target) AND ((phase # Counting) OR (i # 7)) THEN
        IF a^.frame+1 < a^.frames THEN INC(a^.frame) END;
        INC(a^.next,a^.period)
      END
    END
  END
END Advance;

PROCEDURE Frags(i: INTEGER): INTEGER;
VAR n,j: INTEGER;
BEGIN
  n := -wb^.players[i].frags[i];
  FOR j := 0 TO 3 DO
    IF (j # i) AND (PlayerInGame(j) # 0) THEN INC(n,wb^.players[i].frags[j]) END
  END;
  RETURN n
END Frags;

PROCEDURE ["C"] WI_Start(stats: Snapshot);
VAR i,j: INTEGER;
BEGIN
  wb := stats;
  IF wb^.kills = 0 THEN wb^.kills := 1 END;
  IF wb^.items = 0 THEN wb^.items := 1 END;
  IF wb^.secrets = 0 THEN wb^.secrets := 1 END;
  IF (GameMode() # 3) AND (wb^.episode > 2) THEN DEC(wb^.episode,3) END;
  ep := wb^.episode; commercial := GameMode() = 2;
  match := DeathMatch() # 0; coop := (IsNetGame() # 0) AND NOT match;
  Layout; Graphics(TRUE);
  star := W_CacheLumpName("STFST01",1); dead := W_CacheLumpName("STFDEAD0",1);
  phase := Counting; clock := 0; stage := 1; delay := 35; elapsed := -1; par := -1;
  FOR i := 0 TO 3 DO
    totals[i] := 0;
    FOR j := 0 TO 3 DO
      matrix[i,j] := 0;
      IF coop THEN values[i,j] := 0 ELSE values[i,j] := -1 END
    END;
    IF coop AND (PlayerInGame(i) # 0) THEN INC(showFrags,Frags(i)) END
  END;
  IF showFrags # 0 THEN showFrags := 1 END;
  Restart
END WI_Start;

PROCEDURE ["C"] WI_End;
BEGIN Graphics(FALSE) END WI_End;

PROCEDURE Pressed(): BOOLEAN;
VAR i,a,u: INTEGER; skip: BOOLEAN; p: View;
BEGIN
  skip := FALSE;
  FOR i := 0 TO 3 DO
    IF PlayerInGame(i) # 0 THEN
      p := PlayerAt(i);
      a := p^.cmd.buttons MOD 2; u := p^.cmd.buttons DIV 2 MOD 2;
      IF ((a # 0) AND (p^.attack = 0)) OR ((u # 0) AND (p^.used = 0)) THEN skip := TRUE END;
      p^.attack := a; p^.used := u
    END
  END;
  RETURN skip
END Pressed;

PROCEDURE Limit(n: INTEGER): INTEGER;
BEGIN
  IF n < -99 THEN RETURN -99 ELSIF n > 99 THEN RETURN 99 ELSE RETURN n END
END Limit;

PROCEDURE CountMatrix(skip: BOOLEAN; VAR ready: BOOLEAN);
VAR i,j,n: INTEGER;
BEGIN
  FOR i := 0 TO 3 DO
    IF PlayerInGame(i) # 0 THEN
      FOR j := 0 TO 3 DO
        IF PlayerInGame(j) # 0 THEN
          n := wb^.players[i].frags[j];
          IF skip THEN matrix[i,j] := n
          ELSIF matrix[i,j] # n THEN
            IF n < 0 THEN DEC(matrix[i,j]) ELSE INC(matrix[i,j]) END;
            matrix[i,j] := Limit(matrix[i,j]); ready := FALSE
          END
        END
      END;
      totals[i] := Frags(i);
      IF NOT skip THEN totals[i] := Limit(totals[i]) END
    END
  END
END CountMatrix;

PROCEDURE Count(VAR value: INTEGER; goal,step: INTEGER; skip: BOOLEAN; VAR ready: BOOLEAN);
BEGIN
  INC(value,step);
  IF skip OR (value >= goal) THEN value := goal ELSE ready := FALSE END
END Count;

PROCEDURE Column(j: INTEGER; skip: BOOLEAN; VAR ready: BOOLEAN);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO 3 DO
    IF (coop AND (PlayerInGame(i) # 0)) OR (NOT coop AND (i = wb^.local)) THEN
      CASE j OF
        0: Count(values[i,0],wb^.players[i].kills*100 DIV wb^.kills,2,skip,ready)
      | 1: Count(values[i,1],wb^.players[i].items*100 DIV wb^.items,2,skip,ready)
      | 2: Count(values[i,2],wb^.players[i].secrets*100 DIV wb^.secrets,2,skip,ready)
      | 3:
          IF coop THEN Count(values[i,3],Frags(i),1,skip,ready)
          ELSE
            Count(elapsed,wb^.players[i].time DIV 35,3,skip,ready);
            Count(par,wb^.par DIV 35,3,skip,ready)
          END
      ELSE END
    END
  END
END Column;

PROCEDURE Leave;
BEGIN phase := Leaving; delay := 10 END Leave;

PROCEDURE Statistics(skip: BOOLEAN);
VAR last,j: INTEGER; ready: BOOLEAN;
BEGIN
  ready := TRUE;
  IF match THEN last := 4 ELSE last := 10 END;
  IF stage = last THEN
    IF NOT skip THEN RETURN END;
    IF match THEN S_StartSound(NIL,31) ELSE S_StartSound(NIL,3) END;
    IF commercial THEN Leave ELSE phase := Map; delay := 140; Restart END
  ELSIF skip THEN
    IF match THEN CountMatrix(TRUE,ready)
    ELSE FOR j := 0 TO 3 DO Column(j,TRUE,ready) END END;
    stage := last; S_StartSound(NIL,82)
  ELSIF ODD(stage) THEN
    DEC(delay);
    IF delay = 0 THEN INC(stage); delay := 35 END
  ELSE
    IF clock MOD 4 = 0 THEN S_StartSound(NIL,1) END;
    IF match THEN CountMatrix(FALSE,ready) ELSE Column(stage DIV 2-1,FALSE,ready) END;
    IF ready THEN
      IF coop AND (stage = 8) THEN S_StartSound(NIL,57) ELSE S_StartSound(NIL,82) END;
      IF coop AND (stage = 6) AND (showFrags = 0) THEN INC(stage,2) END;
      INC(stage)
    END
  END
END Statistics;

PROCEDURE ["C"] WI_Ticker;
VAR skip: BOOLEAN;
BEGIN
  INC(clock);
  IF clock = 1 THEN
    IF commercial THEN S_ChangeMusic(67,1) ELSE S_ChangeMusic(28,1) END
  END;
  skip := Pressed(); Advance;
  CASE phase OF
    Counting: Statistics(skip)
  | Map:
      DEC(delay);
      IF skip OR (delay = 0) THEN Leave ELSE pointer := delay MOD 32 < 20 END
  | Leaving: DEC(delay); IF delay = 0 THEN G_WorldDone END
  END
END WI_Ticker;

PROCEDURE Number(VAR x: INTEGER; y,n,width: INTEGER);
VAR neg: BOOLEAN;
BEGIN
  neg := n < 0; IF neg THEN n := -n END;
  IF n = 1994 THEN x := 0; RETURN END;
  REPEAT
    DEC(x,VAL(INTEGER,digits[0]^.width)); V_DrawPatch(x,y,digits[n MOD 10]);
    n := n DIV 10; DEC(width)
  UNTIL (width = 0) OR ((width < 0) AND (n = 0));
  IF neg THEN DEC(x,8); V_DrawPatch(x,y,minus) END
END Number;

PROCEDURE Percentage(x,y,n: INTEGER);
BEGIN
  IF n >= 0 THEN V_DrawPatch(x,y,percent); Number(x,y,n,-1) END
END Percentage;

PROCEDURE Duration(x,t: INTEGER);
BEGIN
  IF t < 0 THEN RETURN END;
  IF t > 3599 THEN V_DrawPatch(x-VAL(INTEGER,overtime^.width),168,overtime); RETURN END;
  Number(x,168,t MOD 60,2); DEC(x,VAL(INTEGER,colon^.width)); V_DrawPatch(x,168,colon);
  IF t >= 60 THEN Number(x,168,t DIV 60,2) END
END Duration;

PROCEDURE Solo;
VAR i,y: INTEGER;
BEGIN
  y := 50;
  FOR i := 0 TO 2 DO
    IF i = 2 THEN V_DrawPatch(50,y,secret) ELSE V_DrawPatch(50,y,labels[i]) END;
    Percentage(270,y,values[wb^.local,i]);
    INC(y,3*VAL(INTEGER,digits[0]^.height) DIV 2)
  END;
  V_DrawPatch(16,168,timeLabel); Duration(144,elapsed);
  IF ep < 3 THEN V_DrawPatch(176,168,parLabel); Duration(304,par) END
END Solo;

PROCEDURE Cooperative;
VAR origin,i,j,x,y: INTEGER;
BEGIN
  origin := 32+VAL(INTEGER,star^.width) DIV 2+32*(1-showFrags);
  FOR j := 0 TO 2+showFrags DO
    V_DrawPatch(origin+64*(j+1)-VAL(INTEGER,labels[j]^.width),50,labels[j])
  END;
  y := 50+VAL(INTEGER,labels[0]^.height);
  FOR i := 0 TO 3 DO
    IF PlayerInGame(i) # 0 THEN
      x := origin-VAL(INTEGER,badges[i]^.width);
      V_DrawPatch(x,y,badges[i]);
      IF i = wb^.local THEN V_DrawPatch(x,y,star) END;
      FOR j := 0 TO 2 DO Percentage(origin+64*(j+1)-VAL(INTEGER,percent^.width),y+10,values[i,j]) END;
      IF showFrags # 0 THEN x := origin+256; Number(x,y+10,values[i,3],-1) END;
      INC(y,33)
    END
  END
END Cooperative;

PROCEDURE Scores;
VAR i,j,x,w: INTEGER;
BEGIN
  V_DrawPatch(269-VAL(INTEGER,total^.width) DIV 2,45,total);
  V_DrawPatch(10,100,killers); V_DrawPatch(5,50,victims);
  FOR i := 0 TO 3 DO
    IF PlayerInGame(i) # 0 THEN
      x := 42-VAL(INTEGER,badges[i]^.width) DIV 2;
      V_DrawPatch(x+40*(i+1),35,badges[i]); V_DrawPatch(x,68+33*i,badges[i]);
      IF i = wb^.local THEN V_DrawPatch(x+40*(i+1),35,dead); V_DrawPatch(x,68+33*i,star) END
    END
  END;
  w := VAL(INTEGER,digits[0]^.width);
  FOR i := 0 TO 3 DO
    IF PlayerInGame(i) # 0 THEN
      FOR j := 0 TO 3 DO
        IF PlayerInGame(j) # 0 THEN x := 82+40*j+w; Number(x,78+33*i,matrix[i,j],2) END
      END;
      x := 269+w; Number(x,78+33*i,totals[i],2)
    END
  END
END Scores;

PROCEDURE Marker(n: INTEGER; arrow: BOOLEAN);
VAR p: Image; i,x,y,l,t: INTEGER;
BEGIN
  IF (n < 0) OR (n > 8) THEN RETURN END;
  x := nodes[n].x; y := nodes[n].y;
  FOR i := 0 TO 1 DO
    IF arrow THEN p := arrows[i] ELSE p := splat END;
    l := x-VAL(INTEGER,p^.left); t := y-VAL(INTEGER,p^.top);
    IF (l >= 0) AND (t >= 0) AND (l+VAL(INTEGER,p^.width) < 320) AND (t+VAL(INTEGER,p^.height) < 200) THEN
      V_DrawPatch(x,y,p); RETURN
    END;
    IF NOT arrow THEN RETURN END
  END
END Marker;

PROCEDURE Center(y: INTEGER; image: Image);
BEGIN V_DrawPatch((320-VAL(INTEGER,image^.width)) DIV 2,y,image) END Center;

PROCEDURE ["C"] WI_Drawer;
VAR i,n,last: INTEGER; title: Image;
BEGIN
  V_DrawPatch(0,0,background);
  FOR i := 0 TO count-1 DO
    n := animations[i].frame;
    IF n >= 0 THEN V_DrawPatch(animations[i].x,animations[i].y,animations[i].pics[n]) END
  END;
  IF commercial THEN n := 32 ELSE n := 9 END;
  IF phase = Counting THEN
    IF (wb^.last >= 0) AND (wb^.last < n) AND (titles[wb^.last] # NIL) THEN
      title := titles[wb^.last];
      Center(2,title); Center(2+5*VAL(INTEGER,title^.height) DIV 4,finished)
    END;
    IF match THEN Scores ELSIF coop THEN Cooperative ELSE Solo END
  ELSE
    IF phase = Leaving THEN pointer := TRUE END;
    IF NOT commercial AND (ep < 3) THEN
      last := wb^.last;
      IF last = 8 THEN last := wb^.next-1 END;
      FOR i := 0 TO last DO Marker(i,FALSE) END;
      IF wb^.secret # 0 THEN Marker(8,FALSE) END;
      IF pointer THEN Marker(wb^.next,TRUE) END
    END;
    IF commercial AND (wb^.next = 30) THEN RETURN END;
    IF (wb^.next >= 0) AND (wb^.next < n) AND (titles[wb^.next] # NIL) THEN
      title := titles[wb^.next]; Center(2,entering); Center(2+5*VAL(INTEGER,title^.height) DIV 4,title)
    END
  END
END WI_Drawer;
END Intermission.
