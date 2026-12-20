(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Menus;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST, BITSET32;
FROM MapAPI IMPORT MenuData, BindMenus, MenuText, Keys, ControlAddresses, MapEvent,
  View, PlayerAt, ConsolePlayer, IsNetGame, GameMode, GameVersion, GameTick, AutomapActive,
  W_CacheLumpName, V_DrawPatch, I_SetPalette, M_StringCopy, DoomFormatText, P_SaveGameFile,
  fopen, fread, fclose, strcmp, toupper, strlen, G_LoadGame, G_CanSave, G_SaveGame, G_ScreenShot,
  DoomCheckFile, DoomDesktop,
  G_DeferedInitNew, D_StartTitle, R_SetViewSize, S_SetSfxVolume, S_SetMusicVolume,
  S_StartSound, I_WaitVBL, I_GetTime, I_Quit, I_Error;
TYPE
  Page = (Main,Episode,Skill,Options,Sound,Load,Save,Help,More);
  Menu = RECORD
    x,y,rows,last: INTEGER;
    parent: Page;
    keys: ARRAY [0..8] OF CHAR
  END;
  Description = ARRAY [0..23] OF CHAR;
VAR
  m: MenuData; k: Keys;
  menus: ARRAY [Main..More] OF Menu;
  page: Page;
  item,episode,slot,cursor,question: INTEGER;
  editing,initialized,choosingQuickLoad: BOOLEAN;
  names: ARRAY [0..5] OF Description;
  present: ARRAY [0..5] OF BOOLEAN;
  old: Description;
  message: MenuText;
  prompt: ARRAY [0..159] OF CHAR;
  joyWait,mouseWait,dx,dy: INTEGER;

PROCEDURE Define(p,parent: Page; x,y,rows: INTEGER; keys: ARRAY OF CHAR);
VAR i: INTEGER;
BEGIN
  menus[p].parent := parent; menus[p].x := x; menus[p].y := y; menus[p].rows := rows;
  i := 0;
  WHILE i < rows DO
    IF (keys[i] # ' ') THEN menus[p].keys[i] := keys[i]
    ELSE menus[p].keys[i] := 0C END;
    INC(i)
  END
END Define;
PROCEDURE Select(p: Page);
BEGIN choosingQuickLoad := FALSE; page := p; item := menus[p].last END Select;

PROCEDURE ["C"] M_Init;
BEGIN
  BindMenus(m); k := ControlAddresses();
  Define(Main,Main,97,64,6,"nolsrq");
  Define(Episode,Main,48,63,4,"ktit");
  Define(Skill,Episode,48,63,5,"ihhun");
  Define(Options,Main,60,37,8,"emgs m s");
  Define(Sound,Options,80,64,4,"s m ");
  Define(Load,Main,80,54,6,"123456"); Define(Save,Main,80,54,6,"123456");
  Define(Help,Main,280,185,1," "); Define(More,Help,330,175,1," ");
  IF GameMode() = 2 THEN
    Define(Main,Main,97,72,5,"nolsq"); menus[Skill].parent := Main
  END;
  IF GameVersion() < 6 THEN menus[Episode].rows := 3 END;
  IF NOT initialized THEN menus[Skill].last := 2; initialized := TRUE END;
  Select(Main); m.active^ := 0; m.skull^ := 0; m.timer^ := 10;
  question := -1; m.quick^ := -1
END M_Init;

PROCEDURE ["C"] M_Ticker;
BEGIN
  BindMenus(m); DEC(m.timer^);
  IF m.timer^ <= 0 THEN m.skull^ := 1-m.skull^; m.timer^ := 8 END
END M_Ticker;

PROCEDURE ["C"] M_StartControlPanel;
BEGIN
  IF m.active^ # 0 THEN RETURN END;
  m.active^ := 1; Select(Main)
END M_StartControlPanel;
PROCEDURE ["C"] M_ClearMenus;
BEGIN m.active^ := 0 END M_ClearMenus;

PROCEDURE Status(): INTEGER;
BEGIN
  IF (page = Load) AND NOT present[item] THEN RETURN 0 END;
  IF page = Options THEN
    IF (item = 4) OR (item = 6) THEN RETURN -1 END;
    IF (item = 3) OR (item = 5) THEN RETURN 2 END
  ELSIF page = Sound THEN
    IF ODD(item) THEN RETURN -1 ELSE RETURN 2 END
  END;
  RETURN 1
END Status;

PROCEDURE Ask(n: INTEGER);
VAR i: INTEGER; line: MenuText;
BEGIN
  question := n; m.active^ := 1; message := m.text^[n];
  IF (n = 3) OR (n = 6) THEN
    DoomFormatText(ADR(prompt),80,message,ADR(names[m.quick^])); message := ADR(prompt)
  ELSIF n = 14 THEN
    i := GameTick() MOD 8;
    IF (m.mission^ = 0) OR (m.mission^ = 4) THEN line := m.quit1^[i]
    ELSE line := m.quit2^[i] END;
    DoomFormatText(ADR(prompt),160,message,line); message := ADR(prompt)
  END
END Ask;

PROCEDURE Slots;
VAR i,ok: INTEGER; f: ADDRESS;
BEGIN
  FOR i := 0 TO 5 DO
    f := fopen(P_SaveGameFile(i),"rb"); present[i] := FALSE;
    IF f # NIL THEN
      present[i] := (DoomCheckFile(f) # 0) AND (fread(ADR(names[i]),1,24,f) = 24);
      ok := fclose(f); names[i,23] := 0C
    END;
    IF NOT present[i] THEN ok := M_StringCopy(ADR(names[i]),m.text^[0],24) END
  END
END Slots;
PROCEDURE SaveSlot(i: INTEGER);
BEGIN
  G_SaveGame(i,ADR(names[i])); M_ClearMenus;
  IF m.quick^ = -2 THEN m.quick^ := i END
END SaveSlot;
PROCEDURE LoadSlot(i: INTEGER);
BEGIN G_LoadGame(P_SaveGameFile(i)); M_ClearMenus END LoadSlot;
PROCEDURE QuickSave;
BEGIN
  IF (m.user^ = 0) OR (G_CanSave() = 0) THEN S_StartSound(NIL,34)
  ELSE
    IF m.quick^ >= 0 THEN Ask(3)
    ELSE M_StartControlPanel; Slots; Select(Save); m.quick^ := -2 END
  END
END QuickSave;
PROCEDURE QuickLoad;
BEGIN
  IF IsNetGame() # 0 THEN Ask(4)
  ELSIF m.quick^ >= 0 THEN Ask(6)
  ELSIF DoomDesktop() = 0 THEN Ask(5)
  ELSE M_StartControlPanel; Select(Load); Slots; choosingQuickLoad := TRUE END
END QuickLoad;

PROCEDURE ["C"] M_LoadResult(success: INTEGER);
BEGIN
  IF choosingQuickLoad AND (success # 0) THEN m.quick^ := menus[Load].last END;
  choosingQuickLoad := FALSE
END M_LoadResult;

PROCEDURE QuitSound(): INTEGER;
VAR i: INTEGER;
BEGIN
  i := GameTick() DIV 4 MOD 8;
  IF GameMode() = 2 THEN
    CASE i OF
      0: RETURN 80 | 1: RETURN 93 | 2: RETURN 95 | 3: RETURN 31
    | 4: RETURN 56 | 5: RETURN 72 | 6: RETURN 78 ELSE RETURN 52 END
  ELSE
    CASE i OF
      0: RETURN 57 | 1: RETURN 26 | 2: RETURN 27 | 3: RETURN 31
    | 4: RETURN 35 | 5: RETURN 36 | 6: RETURN 38 ELSE RETURN 52 END
  END
END QuitSound;

PROCEDURE Answer(key: INTEGER): INTEGER;
VAR n: INTEGER;
BEGIN
  n := question;
  IF ((n = 3) OR (n = 6) OR (n = 8) OR (n = 13) OR (n = 14)) AND
    (key # 32) AND (key # 27) AND (key # k^.confirm^) AND (key # k^.cancel^) THEN RETURN 0 END;
  question := -1;
  IF key = k^.confirm^ THEN
    CASE n OF
      3: SaveSlot(m.quick^); S_StartSound(NIL,24)
    | 6: LoadSlot(m.quick^); S_StartSound(NIL,24)
    | 8: G_DeferedInitNew(4,episode+1,1)
    | 13: menus[page].last := item; M_ClearMenus; D_StartTitle
    | 14:
        IF IsNetGame() = 0 THEN S_StartSound(NIL,QuitSound()); I_WaitVBL(105) END;
        I_Quit
    ELSE END
  END;
  M_ClearMenus; S_StartSound(NIL,24); RETURN 1
END Answer;

PROCEDURE Width(s: MenuText): INTEGER;
VAR i,c,w: INTEGER;
BEGIN
  i := 0; w := 0;
  WHILE s^[i] # 0C DO
    c := toupper(ORD(s^[i]))-33;
    IF (c < 0) OR (c >= 63) THEN INC(w,4)
    ELSE INC(w,VAL(INTEGER,m.font^[c]^.width)) END;
    INC(i)
  END;
  RETURN w
END Width;

PROCEDURE Edit(key,ch: INTEGER);
VAR c: INTEGER;
BEGIN
  CASE key OF
    127: IF cursor > 0 THEN DEC(cursor); names[slot,cursor] := 0C END
  | 27: editing := FALSE; names[slot] := old
  | 13: editing := FALSE; IF names[slot,0] # 0C THEN SaveSlot(slot) END
  ELSE
    IF m.vanilla^ # 0 THEN ch := key END;
    c := toupper(ch);
    IF (c >= 32) AND (c <= 95) AND (cursor < 23) AND (Width(ADR(names[slot])) < 176) THEN
      names[slot,cursor] := CHR(c); INC(cursor); names[slot,cursor] := 0C
    END
  END
END Edit;

PROCEDURE LoadMenu;
BEGIN
  IF IsNetGame() # 0 THEN Ask(1) ELSE Select(Load); Slots END
END LoadMenu;
PROCEDURE SaveMenu;
BEGIN
  IF (m.user^ = 0) OR (G_CanSave() = 0) THEN Ask(2) ELSE Select(Save); Slots END
END SaveMenu;
PROCEDURE EndGame;
BEGIN
  IF m.user^ = 0 THEN S_StartSound(NIL,34) ELSIF IsNetGame() # 0 THEN Ask(12) ELSE Ask(13) END
END EndGame;

PROCEDURE Messages;
VAR p: View;
BEGIN
  p := PlayerAt(ConsolePlayer()); m.messages^ := 1-m.messages^;
  p^.message := m.text^[10+m.messages^]; m.urgent^ := 1
END Messages;
PROCEDURE Detail;
VAR p: View;
BEGIN
  p := PlayerAt(ConsolePlayer()); m.detail^ := 1-m.detail^;
  R_SetViewSize(m.blocks^,m.detail^); p^.message := m.text^[15+m.detail^]
END Detail;

PROCEDURE Slide(VAR value: INTEGER; step,low,high: INTEGER);
BEGIN
  IF ((step < 0) AND (value > low)) OR ((step > 0) AND (value < high)) THEN INC(value,step) END
END Slide;
PROCEDURE SizeView(step: INTEGER);
BEGIN Slide(m.blocks^,step,3,11); R_SetViewSize(m.blocks^,m.detail^) END SizeView;
PROCEDURE Adjust(step: INTEGER);
BEGIN
  IF page = Sound THEN
    IF item = 0 THEN Slide(m.sfx^,step,0,15); S_SetSfxVolume(m.sfx^*8)
    ELSE Slide(m.music^,step,0,15); S_SetMusicVolume(m.music^*8) END
  ELSIF item = 3 THEN SizeView(step)
  ELSE Slide(m.sensitivity^,step,0,9) END
END Adjust;

PROCEDURE Choose;
BEGIN
  CASE page OF
    Main:
      CASE item OF
        0: IF (IsNetGame() # 0) AND (m.demo^ = 0) THEN Ask(7)
           ELSIF (GameMode() = 2) OR (GameVersion() = 9) THEN Select(Skill)
           ELSE Select(Episode) END
      | 1: Select(Options)
      | 2: LoadMenu
      | 3: SaveMenu
      | 4: IF GameMode() = 2 THEN Ask(14) ELSE Select(Help) END
      | 5: Ask(14)
      ELSE END
  | Episode:
      IF (GameMode() = 0) AND (item # 0) THEN Ask(9); Select(Help); RETURN END;
      IF (GameMode() = 1) AND (item > 2) THEN episode := 0 ELSE episode := item END;
      Select(Skill)
  | Skill:
      IF item = 4 THEN Ask(8) ELSE G_DeferedInitNew(item,episode+1,1); M_ClearMenus END
  | Options:
      CASE item OF
        0: EndGame | 1: Messages | 2: Detail | 7: Select(Sound)
      ELSE END
  | Load: LoadSlot(item)
  | Save:
      slot := item; editing := TRUE; old := names[slot];
      IF strcmp(ADR(names[slot]),m.text^[0]) = 0 THEN names[slot,0] := 0C END;
      cursor := VAL(INTEGER,strlen(ADR(names[slot])))
  | Help:
      IF (GameVersion() <= 4) AND (GameMode() # 2) THEN Select(More) ELSE Select(Main) END
  | More: Select(Main)
  ELSE END
END Choose;

PROCEDURE Shortcut(key: INTEGER): INTEGER;
VAR p: View;
BEGIN
  IF (key = k^.decrease^) OR (key = k^.increase^) THEN
    IF (AutomapActive() # 0) OR (m.chat^ # 0) THEN RETURN 0 END;
    IF key = k^.decrease^ THEN SizeView(-1) ELSE SizeView(1) END;
    S_StartSound(NIL,22); RETURN 1
  ELSIF key = k^.help^ THEN
    M_StartControlPanel;
    IF GameMode() = 3 THEN Select(More) ELSE Select(Help) END;
    item := 0
  ELSIF (key = k^.save^) OR (key = k^.load^) THEN
    M_StartControlPanel; S_StartSound(NIL,23);
    IF key = k^.save^ THEN SaveMenu ELSE LoadMenu END;
    RETURN 1
  ELSIF key = k^.volume^ THEN M_StartControlPanel; Select(Sound); item := 0
  ELSIF key = k^.detail^ THEN Detail
  ELSIF key = k^.quickSave^ THEN S_StartSound(NIL,23); QuickSave; RETURN 1
  ELSIF key = k^.endGame^ THEN S_StartSound(NIL,23); EndGame; RETURN 1
  ELSIF key = k^.messages^ THEN Messages
  ELSIF key = k^.quickLoad^ THEN S_StartSound(NIL,23); QuickLoad; RETURN 1
  ELSIF key = k^.quit^ THEN S_StartSound(NIL,23); Ask(14); RETURN 1
  ELSIF key = k^.gamma^ THEN
    m.gamma^ := (m.gamma^+1) MOD 5; p := PlayerAt(ConsolePlayer());
    p^.message := m.text^[17+m.gamma^]; I_SetPalette(W_CacheLumpName("PLAYPAL",8)); RETURN 1
  ELSIF key = k^.activate^ THEN M_StartControlPanel
  ELSE RETURN 0 END;
  S_StartSound(NIL,23); RETURN 1
END Shortcut;

PROCEDURE Translate(VAR e: MapEvent): INTEGER;
VAR key,now: INTEGER; buttons: BITSET32;
BEGIN
  IF e.kind = 0 THEN RETURN e.code END;
  key := -1; now := I_GetTime(); buttons := CAST(BITSET32,e.code);
  IF (e.kind = 3) AND (joyWait < now) THEN
    IF e.x # 0 THEN
      IF e.x < 0 THEN key := k^.menuUp^ ELSE key := k^.menuDown^ END;
      joyWait := now+5
    END;
    IF e.key # 0 THEN
      IF e.key < 0 THEN key := k^.menuLeft^ ELSE key := k^.menuRight^ END;
      joyWait := now+2
    END;
    IF 0 IN buttons THEN key := k^.forward^; joyWait := now+5 END;
    IF 1 IN buttons THEN key := k^.back^; joyWait := now+5 END;
    IF (k^.joyMenu^ >= 0) AND (k^.joyMenu^ < 32) AND (k^.joyMenu^ IN buttons) THEN
      key := k^.activate^; joyWait := now+5
    END
  ELSIF (e.kind = 2) AND (mouseWait < now) THEN
    INC(dx,e.key); INC(dy,e.x);
    IF (dy < -30) OR (dy > 30) THEN
      IF dy < 0 THEN key := k^.menuDown^ ELSE key := k^.menuUp^ END;
      dy := 0; mouseWait := now+5
    END;
    IF (dx < -30) OR (dx > 30) THEN
      IF dx < 0 THEN key := k^.menuLeft^ ELSE key := k^.menuRight^ END;
      dx := 0; mouseWait := now+5
    END;
    IF 0 IN buttons THEN key := k^.forward^; mouseWait := now+15 END;
    IF 1 IN buttons THEN key := k^.back^; mouseWait := now+15 END
  END;
  RETURN key
END Translate;

PROCEDURE ["C"] M_MenuPreference(i: INTEGER): ADDRESS;
VAR settings: MenuData;
BEGIN
  BindMenus(settings);
  CASE i OF
    3: RETURN settings.music | 4: RETURN settings.sfx | 5: RETURN settings.sensitivity
  | 6: RETURN settings.blocks | 7: RETURN settings.detail | 8: RETURN settings.messages
  | 9: RETURN settings.gamma
  ELSE RETURN NIL
  END
END M_MenuPreference;

PROCEDURE ["C"] M_Responder(VAR e: MapEvent): INTEGER;
VAR key,ch,n,step,kind,i,j: INTEGER;
BEGIN
  IF m.testing^ # 0 THEN
    IF (e.kind = 4) OR ((e.kind = 0) AND ((e.code = k^.activate^) OR (e.code = k^.quit^))) THEN
      I_Quit; RETURN 1
    END;
    RETURN 0
  END;
  IF e.kind = 4 THEN
    IF (m.active^ # 0) AND (question = 14) THEN RETURN Answer(k^.confirm^) END;
    S_StartSound(NIL,23); Ask(14); RETURN 1
  END;
  key := Translate(e); ch := 0;
  IF e.kind = 0 THEN ch := e.key END;
  IF key = -1 THEN RETURN 0 END;
  IF editing THEN Edit(key,ch); RETURN 1 END;
  IF question >= 0 THEN RETURN Answer(key) END;
  IF ((m.dev^ # 0) AND (key = k^.help^)) OR ((key # 0) AND (key = k^.screenshot^)) THEN
    G_ScreenShot; RETURN 1
  END;
  IF m.active^ = 0 THEN RETURN Shortcut(key) END;
  n := menus[page].rows;
  IF (key = k^.menuDown^) OR (key = k^.menuUp^) THEN
    IF key = k^.menuDown^ THEN step := 1 ELSE step := n-1 END;
    REPEAT item := (item+step) MOD n; S_StartSound(NIL,19) UNTIL Status() # -1
  ELSIF (key = k^.menuLeft^) OR (key = k^.menuRight^) THEN
    IF Status() = 2 THEN
      S_StartSound(NIL,22);
      IF key = k^.menuLeft^ THEN Adjust(-1) ELSE Adjust(1) END
    END
  ELSIF key = k^.forward^ THEN
    kind := Status();
    IF kind > 0 THEN
      menus[page].last := item;
      IF kind = 2 THEN Adjust(1); S_StartSound(NIL,22) ELSE Choose; S_StartSound(NIL,1) END
    END
  ELSIF key = k^.activate^ THEN
    menus[page].last := item; M_ClearMenus; S_StartSound(NIL,24)
  ELSIF key = k^.back^ THEN
    menus[page].last := item;
    IF page # Main THEN Select(menus[page].parent); S_StartSound(NIL,23) END
  ELSE
    IF (ch = 0) AND (key # 255) AND (key # 186) AND (key # 197) AND (key # 198) THEN RETURN 0 END;
    FOR i := 1 TO n DO
      j := (item+i) MOD n;
      IF VAL(INTEGER,ORD(menus[page].keys[j])) = ch THEN item := j; S_StartSound(NIL,19); RETURN 1 END
    END;
    RETURN 0
  END;
  RETURN 1
END M_Responder;

PROCEDURE Write(left,top: INTEGER; s: MenuText);
VAR x,y,i,c,w: INTEGER;
BEGIN
  x := left; y := top; i := 0;
  WHILE s^[i] # 0C DO
    c := toupper(ORD(s^[i]))-33; INC(i);
    IF c = -23 THEN x := left; INC(y,12)
    ELSIF (c < 0) OR (c >= 63) THEN INC(x,4)
    ELSE
      w := m.font^[c]^.width;
      IF x+w > 320 THEN RETURN END;
      V_DrawPatch(x,y,m.font^[c]); INC(x,w)
    END
  END
END Write;

PROCEDURE Dialog;
VAR lines,h,top,i,n: INTEGER; line: ARRAY [0..79] OF CHAR;
BEGIN
  lines := 1; i := 0;
  WHILE message^[i] # 0C DO
    IF message^[i] = 12C THEN INC(lines) END;
    INC(i)
  END;
  h := m.font^[0]^.height; top := 100-lines*h DIV 2; i := 0;
  WHILE message^[i] # 0C DO
    n := 0;
    WHILE (message^[i] # 0C) AND (message^[i] # 12C) AND (n < 79) DO
      line[n] := message^[i]; INC(n); INC(i)
    END;
    IF message^[i] = 12C THEN INC(i) END;
    line[n] := 0C; Write(160-Width(ADR(line)) DIV 2,top,ADR(line)); INC(top,h)
  END
END Dialog;

PROCEDURE Pic(x,y: INTEGER; name: ARRAY OF CHAR);
BEGIN V_DrawPatch(x,y,W_CacheLumpName(name,8)) END Pic;
PROCEDURE Slider(x,y,n,value: INTEGER);
VAR i: INTEGER;
BEGIN
  Pic(x,y,"M_THERML");
  FOR i := 1 TO n DO Pic(x+8*i,y,"M_THERMM") END;
  Pic(x+8*(n+1),y,"M_THERMR"); Pic(x+8*(value+1),y,"M_THERMO")
END Slider;

PROCEDURE DrawSlots;
VAR i,j,y: INTEGER; caret: ARRAY [0..1] OF CHAR;
BEGIN
  IF page = Load THEN Pic(72,28,"M_LOADG") ELSE Pic(72,28,"M_SAVEG") END;
  FOR i := 0 TO 5 DO
    y := 54+16*i;
    Pic(72,y+7,"M_LSLEFT");
    FOR j := 0 TO 23 DO Pic(80+8*j,y+7,"M_LSCNTR") END;
    Pic(272,y+7,"M_LSRGHT"); Write(80,y,ADR(names[i]))
  END;
  IF (page = Save) AND editing THEN
    caret := "_"; Write(80+Width(ADR(names[slot])),54+16*slot,ADR(caret))
  END
END DrawSlots;

PROCEDURE DrawHelp;
BEGIN
  m.help^ := 1;
  IF page = More THEN Pic(0,0,"HELP1"); RETURN END;
  menus[Help].x := 330; menus[Help].y := 175;
  CASE GameVersion() OF
    1,2,3,4,5:
      IF GameMode() = 2 THEN menus[Help].y := 165; Pic(0,0,"HELP")
      ELSE menus[Help].x := 280; menus[Help].y := 185; Pic(0,0,"HELP2") END
  | 6,9: Pic(0,0,"HELP1")
  | 7,8: Pic(0,0,"HELP")
  ELSE I_Error("Unhandled game version")
  END
END DrawHelp;

PROCEDURE DrawMain;
VAR y: INTEGER;
BEGIN
  y := menus[Main].y;
  Pic(94,2,"M_DOOM");
  Pic(97,y,"M_NGAME"); Pic(97,y+16,"M_OPTION");
  Pic(97,y+32,"M_LOADG"); Pic(97,y+48,"M_SAVEG");
  IF menus[Main].rows = 6 THEN Pic(97,y+64,"M_RDTHIS"); INC(y,16) END;
  Pic(97,y+64,"M_QUITG")
END DrawMain;

PROCEDURE DrawOptions;
BEGIN
  Pic(108,15,"M_OPTTTL");
  IF m.detail^ = 0 THEN Pic(235,69,"M_GDHIGH") ELSE Pic(235,69,"M_GDLOW") END;
  IF m.messages^ = 0 THEN Pic(180,53,"M_MSGOFF") ELSE Pic(180,53,"M_MSGON") END;
  Slider(60,133,10,m.sensitivity^); Slider(60,101,9,m.blocks^-3);
  Pic(60,37,"M_ENDGAM"); Pic(60,53,"M_MESSG"); Pic(60,69,"M_DETAIL");
  Pic(60,85,"M_SCRNSZ"); Pic(60,117,"M_MSENS"); Pic(60,149,"M_SVOL")
END DrawOptions;

PROCEDURE ["C"] M_Drawer;
VAR x,y: INTEGER;
BEGIN
  m.help^ := 0;
  IF question >= 0 THEN Dialog; RETURN END;
  IF m.active^ = 0 THEN RETURN END;
  CASE page OF
    Main: DrawMain
  | Episode:
      Pic(54,38,"M_EPISOD"); Pic(48,63,"M_EPI1"); Pic(48,79,"M_EPI2"); Pic(48,95,"M_EPI3");
      IF menus[Episode].rows = 4 THEN Pic(48,111,"M_EPI4") END
  | Skill:
      Pic(96,14,"M_NEWG"); Pic(54,38,"M_SKILL");
      Pic(48,63,"M_JKILL"); Pic(48,79,"M_ROUGH"); Pic(48,95,"M_HURT");
      Pic(48,111,"M_ULTRA"); Pic(48,127,"M_NMARE")
  | Options: DrawOptions
  | Sound:
      Pic(60,38,"M_SVOL"); Slider(80,80,16,m.sfx^); Slider(80,112,16,m.music^);
      Pic(80,64,"M_SFXVOL"); Pic(80,96,"M_MUSVOL")
  | Load,Save: DrawSlots
  | Help,More: DrawHelp
  END;
  x := menus[page].x-32; y := menus[page].y-5+16*item;
  IF m.skull^ = 0 THEN Pic(x,y,"M_SKULL1") ELSE Pic(x,y,"M_SKULL2") END
END M_Drawer;
END Menus.
