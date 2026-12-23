(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Main;
FROM SYSTEM IMPORT ADDRESS, ADR;
FROM MapAPI IMPORT R_ResetView, GameBindings, BindGame, StartupData, BindStartup, EventPtr,
  View, PlayerAt, D_PopEvent, M_Responder, G_Responder, R_ExecuteSetViewSize, wipe_StartScreen,
  wipe_EndScreen, wipe_ScreenWipe, HU_Erase, AM_Drawer, ST_Drawer, WI_Drawer, F_Drawer,
  I_UpdateNoBlit, DG_DropMouse, R_RenderPlayerView, HU_Drawer, I_SetPalette, R_FillBackScreen,
  R_DrawViewBorder, V_DrawMouseSpeedBox, V_DrawPatchDirect, V_DrawPatch, M_Drawer,
  NetUpdate, I_FinishUpdate, I_GetTime, I_Sleep, W_CacheLumpName, W_CheckNumForName,
  M_ApplyPlatformDefaults, I_BindVideoVariables, I_BindJoystickVariables,
  I_BindSoundVariables, M_BindBaseControls, M_BindWeaponControls, M_BindMapControls,
  M_BindMenuControls, M_BindChatControls, M_BindVariable, DoomFormatInt,
  I_StartFrame, TryRunTics, S_UpdateSounds, G_BeginRecording, I_SetWindowTitle,
  I_GraphicsCheckCommandLine, I_SetGrabMouseCallback, I_InitGraphics, I_EnableLoadingDisk,
  V_RestoreBuffer, D_StartGameLoop, puts, S_StartMusic, G_DeferedPlayDemo, strcasecmp,
  strncasecmp, strcmp, M_CheckParm, M_CheckParmWithArgs, I_Error, DoomPrintText,
  DoomPrintPair, DoomPrintInt, I_Endoom, exit, I_AtExit, I_PrintBanner, Z_Init,
  I_DisplayFPSDots, DoomPathSeparator, M_SetConfigDir, ArgumentCount, Argument,
  V_Init, M_SetConfigFilenames, M_LoadDefaults, M_SaveDefaults, D_FindIWAD, W_AddFile,
  W_CheckCorrectIWAD, W_ParseCommandLine, M_StringEndsWith, M_StringCopy, DoomFormatText,
  G_CheckDemoStatus, W_GenerateHashTable, M_GetSaveGameDir, D_SaveGameIWADName, LumpAt,
  I_PrintDivider, I_PrintStartupBanner, I_CheckIsScreensaver, I_InitTimer, I_InitJoystick,
  I_InitSound, I_InitMusic, D_ConnectNetGame, M_Init, R_Init, P_Init, S_Init,
  D_CheckNetGame, HU_Init, ST_Init, StatDump, G_RecordDemo, G_TimeDemo, P_SaveGameFile,
  G_LoadGame, G_InitNew, memcpy;
TYPE
  Text = POINTER TO ARRAY [0..65535] OF CHAR;
  Name = ARRAY [0..8] OF CHAR;
VAR
  g: GameBindings;
  d: StartupData;
  hadView,hadMenu,hadHelp,previous,borders: INTEGER;
  fullscreen,displayed: BOOLEAN;
  page,demo: Name;
  description: ARRAY [0..63] OF CHAR;

PROCEDURE Bind;
BEGIN BindGame(g); BindStartup(d) END Bind;

PROCEDURE Log(i: INTEGER);
VAR s: Text; ignored: INTEGER;
BEGIN s := d.text^[i]; ignored := puts(s^) END Log;

PROCEDURE ["C"] D_ProcessEvents;
VAR e: EventPtr; ignored: INTEGER;
BEGIN
  Bind;
  IF d.store^ # 0 THEN RETURN END;
  LOOP
    e := D_PopEvent(); IF e = NIL THEN EXIT END;
    IF M_Responder(e^) = 0 THEN ignored := G_Responder(e^) END
  END
END D_ProcessEvents;

PROCEDURE ["C"] D_PageDrawer;
VAR name: Text;
BEGIN Bind; name := d.page^; V_DrawPatch(0,0,W_CacheLumpName(name^,8)) END D_PageDrawer;

PROCEDURE Transition;
VAR last,now,delta,finished: INTEGER;
BEGIN
  R_ResetView;
  finished := wipe_EndScreen(0,0,320,200);
  last := I_GetTime()-1;
  REPEAT
    REPEAT now := I_GetTime(); delta := now-last; I_Sleep(1) UNTIL delta > 0;
    last := now;
    finished := wipe_ScreenWipe(1,0,0,320,200,delta);
    I_UpdateNoBlit; M_Drawer; I_FinishUpdate
  UNTIL finished # 0;
  DG_DropMouse
END Transition;

PROCEDURE ["C"] D_Display;
VAR wipe,redraw: BOOLEAN; y,ignored: INTEGER;
BEGIN
  Bind;
  IF g.noDraw^ # 0 THEN RETURN END;
  IF NOT displayed THEN previous := -1; displayed := TRUE END;
  IF g.resize^ # 0 THEN R_ExecuteSetViewSize; previous := -1; borders := 3 END;
  R_ResetView;
  wipe := g.state^ # g.wipe^;
  IF wipe THEN ignored := wipe_StartScreen(0,0,320,200) END;
  CASE g.state^ OF
    0:
      IF g.tic^ # 0 THEN
        HU_Erase;
        IF g.automap^ # 0 THEN AM_Drawer END;
        redraw := wipe OR ((d.height^ # 200) AND fullscreen) OR ((hadHelp # 0) AND (d.help^ = 0));
        ST_Drawer(ORD(d.height^ = 200),ORD(redraw)); fullscreen := d.height^ = 200
      END
  | 1: WI_Drawer
  | 2: F_Drawer
  | 3: D_PageDrawer
  ELSE END;
  I_UpdateNoBlit;
  IF (g.state^ = 0) AND (g.tic^ # 0) THEN
    IF g.automap^ = 0 THEN R_RenderPlayerView(PlayerAt(g.display^)) END;
    HU_Drawer
  END;
  IF (g.state^ # previous) AND (g.state^ # 0) THEN I_SetPalette(W_CacheLumpName("PLAYPAL",8)) END;
  IF (g.state^ = 0) AND (previous # 0) THEN hadView := 0; R_FillBackScreen END;
  IF (g.state^ = 0) AND (g.automap^ = 0) AND (d.width^ # 320) THEN
    IF (d.menu^ # 0) OR (hadMenu # 0) OR (hadView = 0) THEN borders := 3 END;
    IF borders # 0 THEN R_DrawViewBorder; DEC(borders) END
  END;
  IF g.test^ # 0 THEN V_DrawMouseSpeedBox(g.speed^) END;
  hadMenu := d.menu^; hadView := g.view^; hadHelp := d.help^;
  previous := g.state^; g.wipe^ := previous;
  IF g.paused^ # 0 THEN
    y := 4; IF g.automap^ = 0 THEN INC(y,d.y^) END;
    V_DrawPatchDirect(d.x^+(d.width^-68) DIV 2,y,W_CacheLumpName("M_PAUSE",8))
  END;
  M_Drawer; NetUpdate;
  IF wipe THEN Transition ELSE I_FinishUpdate END
END D_Display;

PROCEDURE ["C"] D_BindVariables;
VAR i: INTEGER; key: ARRAY [0..11] OF CHAR;
BEGIN
  Bind; M_ApplyPlatformDefaults;
  I_BindVideoVariables; I_BindJoystickVariables; I_BindSoundVariables;
  M_BindBaseControls; M_BindWeaponControls; M_BindMapControls; M_BindMenuControls;
  M_BindChatControls(4);
  d.keys^[0] := ORD("g"); d.keys^[1] := ORD("i");
  d.keys^[2] := ORD("b"); d.keys^[3] := ORD("r");
  M_BindVariable("mouse_sensitivity",g.sensitivity);
  M_BindVariable("sfx_volume",d.sfx); M_BindVariable("music_volume",d.music);
  M_BindVariable("show_messages",d.messages); M_BindVariable("screenblocks",d.blocks);
  M_BindVariable("detaillevel",d.detail); M_BindVariable("snd_channels",d.channels);
  M_BindVariable("vanilla_savegame_limit",g.saveLimit);
  M_BindVariable("vanilla_demo_limit",g.demoLimit);
  M_BindVariable("show_endoom",d.endoom);
  FOR i := 0 TO 9 DO
    DoomFormatInt(ADR(key),12,"chatmacro%i",i);
    M_BindVariable(key,ADR(d.macros^[i]))
  END
END D_BindVariables;

PROCEDURE ["C"] D_GrabMouseCallback(): INTEGER;
BEGIN
  Bind;
  RETURN ORD((d.drone^ = 0) AND (d.menu^ = 0) AND (g.paused^ = 0) AND (g.state^ = 0)
    AND (g.playback^ = 0) AND (d.advance^ = 0))
END D_GrabMouseCallback;

PROCEDURE ["C"] doomgeneric_Tick;
VAR p: View;
BEGIN
  Bind; I_StartFrame; TryRunTics; p := PlayerAt(g.local^); S_UpdateSounds(p^.owner);
  IF d.visible^ # 0 THEN D_Display END
END doomgeneric_Tick;

PROCEDURE ["C"] D_DoomLoop;
BEGIN
  Bind;
  IF (d.bfg^ # 0) AND ((g.recording^ # 0) OR (g.action^ = 5) OR (g.net^ # 0)) THEN Log(0) END;
  IF g.recording^ # 0 THEN G_BeginRecording END;
  d.started^ := 1; TryRunTics;
  I_SetWindowTitle(d.description^); I_GraphicsCheckCommandLine;
  I_SetGrabMouseCallback(D_GrabMouseCallback); I_InitGraphics; I_EnableLoadingDisk;
  V_RestoreBuffer; R_ExecuteSetViewSize; D_StartGameLoop;
  IF g.test^ # 0 THEN g.wipe^ := g.state^ END;
  doomgeneric_Tick
END D_DoomLoop;

PROCEDURE ["C"] D_AdvanceDemo;
BEGIN Bind; d.advance^ := 1 END D_AdvanceDemo;

PROCEDURE ["C"] D_PageTicker;
BEGIN Bind; DEC(d.ticks^); IF d.ticks^ < 0 THEN D_AdvanceDemo END END D_PageTicker;

PROCEDURE ["C"] D_StartTitle;
BEGIN Bind; g.action^ := 0; d.sequence^ := -1; D_AdvanceDemo END D_StartTitle;

PROCEDURE ShowTitle;
BEGIN
  g.state^ := 3; page := "TITLEPIC"; d.page^ := ADR(page);
  IF d.mode^ = 2 THEN d.ticks^ := 385; S_StartMusic(66)
  ELSE d.ticks^ := 170; S_StartMusic(29) END
END ShowTitle;

PROCEDURE Find(s: ARRAY OF CHAR): INTEGER;
BEGIN RETURN W_CheckNumForName(ADR(s[0])) END Find;

PROCEDURE ["C"] D_DoAdvanceDemo;
VAR count: INTEGER; name: Name; p: View;
BEGIN
  Bind; p := PlayerAt(g.local^); p^.state := 0;
  d.advance^ := 0; g.user^ := 0; g.paused^ := 0; g.action^ := 0;
  count := 6;
  IF (d.version^ = 6) OR (d.version^ = 7) THEN count := 7 END;
  d.sequence^ := (d.sequence^+1) MOD count;
  CASE d.sequence^ OF
    0: ShowTitle
  | 1: demo := "demo1"; G_DeferedPlayDemo(ADR(demo))
  | 2: d.ticks^ := 200; g.state^ := 3; page := "CREDIT"; d.page^ := ADR(page)
  | 3: demo := "demo2"; G_DeferedPlayDemo(ADR(demo))
  | 4:
      IF d.mode^ = 2 THEN ShowTitle ELSE
        g.state^ := 3; d.ticks^ := 200;
        IF d.mode^ = 3 THEN page := "CREDIT" ELSE page := "HELP2" END;
        d.page^ := ADR(page)
      END
  | 5: demo := "demo3"; G_DeferedPlayDemo(ADR(demo))
  | 6: demo := "demo4"; G_DeferedPlayDemo(ADR(demo))
  ELSE END;
  name := "TITLEPIC";
  IF (d.bfg^ # 0) AND (d.page^ # NIL) AND (strcasecmp(d.page^,ADR(name)) = 0)
     AND (Find("titlepic") < 0) THEN page := "INTERPIC"; d.page^ := ADR(page) END
END D_DoAdvanceDemo;

PROCEDURE FirstGame(): BOOLEAN;
BEGIN RETURN (g.mission^ = 0) OR (g.mission^ = 4) END FirstGame;

PROCEDURE Error(i: INTEGER);
VAR s: Text;
BEGIN s := d.text^[i]; I_Error(s^) END Error;

PROCEDURE ["C"] D_IdentifyVersion;
VAR i: CARDINAL; p: INTEGER; name: ADDRESS; sequel,episode,pack: Name;
BEGIN
  Bind;
  IF g.mission^ = 9 THEN
    sequel := "MAP01"; episode := "E1M1"; i := 0;
    LOOP IF i >= d.count^ THEN EXIT END;
      name := LumpAt(i);
      IF strncasecmp(name,ADR(sequel),8) = 0 THEN g.mission^ := 1; EXIT END;
      IF strncasecmp(name,ADR(episode),8) = 0 THEN g.mission^ := 0; EXIT END;
      INC(i)
    END;
    IF g.mission^ = 9 THEN Error(22) END
  END;
  IF FirstGame() THEN
    IF Find("E4M1") > 0 THEN d.mode^ := 3
    ELSIF Find("E3M1") > 0 THEN d.mode^ := 1
    ELSE d.mode^ := 0 END;
    RETURN
  END;
  d.mode^ := 2; p := M_CheckParmWithArgs("-pack",1);
  IF p # 0 THEN
    name := Argument(p+1);
    pack := "doom2"; IF strcasecmp(name,ADR(pack)) = 0 THEN g.mission^ := 1; RETURN END;
    pack := "tnt"; IF strcasecmp(name,ADR(pack)) = 0 THEN g.mission^ := 2; RETURN END;
    pack := "plutonia"; IF strcasecmp(name,ADR(pack)) = 0 THEN g.mission^ := 3; RETURN END;
    Log(23); I_Error("Unknown mission pack name: %s",name)
  END
END D_IdentifyVersion;

PROCEDURE ["C"] D_SetGameDescription;
VAR freedoom: BOOLEAN;
BEGIN
  Bind; freedoom := Find("FREEDOOM") >= 0; description := "Unknown";
  IF FirstGame() THEN
    IF freedoom THEN description := "Freedoom: Phase 1"
    ELSIF d.mode^ = 3 THEN description := "The Ultimate DOOM"
    ELSIF d.mode^ = 1 THEN description := "DOOM Registered"
    ELSIF d.mode^ = 0 THEN description := "DOOM Shareware" END
  ELSIF freedoom THEN
    IF Find("FREEDM") >= 0 THEN description := "FreeDM" ELSE description := "Freedoom: Phase 2" END
  ELSE
    CASE g.mission^ OF
      1,5: description := "DOOM 2: Hell on Earth"
    | 2: description := "DOOM 2: TNT - Evilution"
    | 3: description := "DOOM 2: Plutonia Experiment"
    ELSE END
  END;
  d.description^ := ADR(description)
END D_SetGameDescription;

PROCEDURE Version;
VAR p,i,j: INTEGER; arg: ADDRESS; fmt: ARRAY [0..15] OF CHAR;
BEGIN
  p := M_CheckParmWithArgs("-gameversion",1);
  IF p # 0 THEN
    arg := Argument(p+1); i := 1;
    WHILE (i < 10) AND (strcmp(arg,d.versions^[i]) # 0) DO INC(i) END;
    IF i = 10 THEN
      Log(24); fmt := " %s (%s) "; fmt[0] := 11C; fmt[8] := 12C;
      FOR j := 1 TO 9 DO DoomPrintPair(fmt,d.versions^[j],d.labels^[j]) END;
      I_Error("Unknown game version '%s'",arg)
    END;
    d.version^ := i
  ELSIF g.mission^ = 4 THEN d.version^ := 9
  ELSIF g.mission^ = 5 THEN d.version^ := 5
  ELSIF d.mode^ = 3 THEN d.version^ := 6
  ELSIF (d.mode^ = 2) AND (g.mission^ # 1) THEN d.version^ := 7
  ELSE d.version^ := 4 END;
  IF (d.version^ < 6) AND (d.mode^ = 3) THEN d.mode^ := 1 END;
  IF (d.version^ < 7) AND (d.mode^ = 2) AND ((g.mission^ = 2) OR (g.mission^ = 3)) THEN
    g.mission^ := 1
  END
END Version;

PROCEDURE ["C"] PrintGameVersion;
BEGIN
  Bind;
  IF (d.version^ > 0) AND (d.version^ < 10) THEN DoomPrintText(d.text^[27],d.labels^[d.version^]) END
END PrintGameVersion;

(* The pinned build has no DeHackEd replacements. *)
PROCEDURE ["C"] PrintDehackedBanners;
BEGIN END PrintDehackedBanners;

PROCEDURE Farewell;
BEGIN
  Bind;
  IF (d.endoom^ = 0) OR (d.started^ = 0) OR (d.saver^ # 0) OR (M_CheckParm("-testcontrols") > 0) THEN RETURN END;
  I_Endoom(W_CacheLumpName("ENDOOM",1)); exit(0)
END Farewell;

PROCEDURE FinishDemo;
VAR ignored: INTEGER;
BEGIN ignored := G_CheckDemoStatus() END FinishDemo;

PROCEDURE Add(name: ADDRESS): BOOLEAN;
VAR fmt: ARRAY [0..15] OF CHAR;
BEGIN
  fmt := " adding %s "; fmt[10] := 12C;
  DoomPrintText(ADR(fmt),name);
  RETURN W_AddFile(name) # NIL
END Add;

PROCEDURE HasValue(i: INTEGER): BOOLEAN;
VAR s: Text;
BEGIN
  IF i >= ArgumentCount() THEN RETURN FALSE END;
  s := Argument(i);
  RETURN (s^[0] # "-") OR ((s^[1] >= "0") AND (s^[1] <= "9"))
END HasValue;

PROCEDURE Number(p,offset,low,high: INTEGER): INTEGER;
VAR s: Text; i,n,digit: INTEGER;
BEGIN
  IF p+offset >= ArgumentCount() THEN I_Error("Missing number for %s",Argument(p)) END;
  s := Argument(p+offset);
  n := 0; i := 0;
  WHILE s^[i] # 0C DO
    digit := ORD(s^[i])-48;
    IF (digit < 0) OR (digit > 9) OR (n*10+digit > high) THEN
      I_Error("Invalid number for %s",Argument(p))
    END;
    n := n*10+digit; INC(i)
  END;
  IF (i = 0) OR (n < low) THEN I_Error("Invalid number for %s",Argument(p)) END;
  RETURN n
END Number;

PROCEDURE Turbo;
VAR p,scale,i: INTEGER; fmt: ARRAY [0..31] OF CHAR;
BEGIN
  p := M_CheckParm("-turbo"); IF p = 0 THEN RETURN END;
  scale := 200;
  IF HasValue(p+1) THEN scale := Number(p,1,0,1000000) END;
  IF scale < 10 THEN scale := 10 ELSIF scale > 400 THEN scale := 400 END;
  fmt := "turbo scale: %i%% "; fmt[17] := 12C; DoomPrintInt(fmt,scale);
  FOR i := 0 TO 1 DO
    g.forward^[i] := g.forward^[i]*scale DIV 100;
    g.side^[i] := g.side^[i]*scale DIV 100
  END
END Turbo;

PROCEDURE LoadDemo;
VAR p,ignored: INTEGER; path: ARRAY [0..255] OF CHAR; name,src: ADDRESS;
    fmt: ARRAY [0..31] OF CHAR;
BEGIN
  p := M_CheckParmWithArgs("-playdemo",1);
  IF p = 0 THEN p := M_CheckParmWithArgs("-timedemo",1) END;
  IF p = 0 THEN RETURN END;
  name := Argument(p+1);
  IF M_StringEndsWith(name,".lmp") # 0 THEN ignored := M_StringCopy(ADR(path),name,256)
  ELSE fmt := "%s.lmp"; DoomFormatText(ADR(path),256,ADR(fmt),name) END;
  IF Add(ADR(path)) AND (d.count^ > 0) THEN
    src := memcpy(ADR(demo),LumpAt(d.count^-1),8); demo[8] := 0C
  ELSE ignored := M_StringCopy(ADR(demo),name,9) END;
  fmt := "Playing demo %s. "; fmt[16] := 12C; DoomPrintText(ADR(fmt),ADR(path))
END LoadDemo;

PROCEDURE CheckModified;
VAR ep,i: INTEGER; name: Name;
BEGIN
  IF d.mode^ = 0 THEN Error(20) END;
  IF d.mode^ # 1 THEN RETURN END;
  name := "e2m1";
  FOR ep := 2 TO 3 DO
    name[1] := CHR(48+ep);
    FOR i := 1 TO 9 DO
      (* The original checks E3M3 twice and skips E3M2. *)
      IF (ep = 3) AND (i = 2) THEN name[3] := "3" ELSE name[3] := CHR(48+i) END;
      IF Find(name) < 0 THEN Error(21) END
    END
  END;
  IF (Find("dphoof") < 0) OR (Find("bfgga0") < 0) OR (Find("heada1") < 0)
    OR (Find("cybra1") < 0) OR (Find("spida1d1") < 0) THEN Error(21) END
END CheckModified;

PROCEDURE LoadFiles(cdrom: BOOLEAN);
VAR ok: BOOLEAN;
BEGIN
  d.iwad^ := D_FindIWAD(63,g.mission);
  IF d.iwad^ = NIL THEN Error(3) END;
  d.modified^ := 0; Log(9); ok := Add(d.iwad^);
  W_CheckCorrectIWAD(0); D_IdentifyVersion; Version;
  IF Find("dmenupic") >= 0 THEN Log(10); d.bfg^ := 1 END;
  d.modified^ := W_ParseCommandLine(); LoadDemo;
  I_AtExit(FinishDemo,1); W_GenerateHashTable; D_SetGameDescription;
  IF cdrom THEN d.saveDir^ := d.config^ ELSE d.saveDir^ := M_GetSaveGameDir(D_SaveGameIWADName(g.mission^)) END;
  IF d.modified^ # 0 THEN CheckModified END;
  IF Find("SS_START") >= 0 THEN I_PrintDivider; Log(1) END;
  I_PrintStartupBanner(d.description^);
  IF (Find("FREEDOOM") >= 0) AND (Find("FREEDM") < 0) THEN Log(2); I_PrintDivider END
END LoadFiles;

PROCEDURE Options;
VAR p,episodes: INTEGER;
BEGIN
  d.skill^ := 2; d.episode^ := 1; d.map^ := 1; d.auto^ := 0;
  p := M_CheckParm("-skill");
  IF p # 0 THEN d.skill^ := Number(p,1,1,5)-1; d.auto^ := 1 END;
  IF (d.mode^ = 0) OR (d.mode^ = 2) THEN episodes := 1
  ELSIF d.version^ < 6 THEN episodes := 3 ELSE episodes := 9 END;
  p := M_CheckParm("-episode");
  IF p # 0 THEN d.episode^ := Number(p,1,1,episodes); d.auto^ := 1 END;
  d.limit^ := 0;
  p := M_CheckParm("-timer");
  IF p # 0 THEN d.limit^ := Number(p,1,0,1000000) END;
  IF M_CheckParm("-avg") # 0 THEN d.limit^ := 20 END;
  p := M_CheckParm("-warp");
  IF p # 0 THEN
    IF d.mode^ = 2 THEN d.map^ := Number(p,1,1,32)
    ELSE d.episode^ := Number(p,1,1,episodes);
      IF HasValue(p+2) THEN d.map^ := Number(p,2,1,9) END
    END;
    d.auto^ := 1
  END;
  IF M_CheckParm("-testcontrols") > 0 THEN
    d.episode^ := 1; d.map^ := 1; d.auto^ := 1; g.test^ := 1
  END;
  d.load^ := -1; p := M_CheckParm("-loadgame");
  IF p # 0 THEN d.load^ := Number(p,1,0,5) END
END Options;

PROCEDURE SaveStats;
BEGIN StatDump END SaveStats;
PROCEDURE SaveDefaults;
BEGIN M_SaveDefaults END SaveDefaults;


PROCEDURE Launch;
VAR p: INTEGER;
BEGIN
  IF (d.mode^ = 2) AND (Find("map01") < 0) THEN d.store^ := 1 END;
  IF M_CheckParmWithArgs("-statdump",1) # 0 THEN I_AtExit(SaveStats,1); Log(19) END;
  p := M_CheckParmWithArgs("-record",1);
  IF p # 0 THEN G_RecordDemo(Argument(p+1)); d.auto^ := 1 END;
  IF M_CheckParmWithArgs("-playdemo",1) # 0 THEN
    g.single^ := 1; G_DeferedPlayDemo(ADR(demo))
  ELSIF M_CheckParmWithArgs("-timedemo",1) # 0 THEN G_TimeDemo(ADR(demo))
  ELSE
    IF d.load^ >= 0 THEN G_LoadGame(P_SaveGameFile(d.load^)) END;
    IF g.action^ # 3 THEN
      IF (d.auto^ # 0) OR (g.net^ # 0) THEN G_InitNew(d.skill^,d.episode^,d.map^)
      ELSE D_StartTitle END
    END
  END;
  D_DoomLoop
END Launch;

PROCEDURE ["C"] D_DoomMain;
VAR cdrom: BOOLEAN; dir: ARRAY [0..15] OF CHAR; fmt: ARRAY [0..3] OF CHAR;
BEGIN
  Bind; I_AtExit(Farewell,0); I_PrintBanner("Doom Generic 0.1");
  Log(4); Z_Init;
  g.noMonsters^ := M_CheckParm("-nomonsters"); g.respawnFlag^ := M_CheckParm("-respawn");
  g.fast^ := M_CheckParm("-fast"); d.dev^ := M_CheckParm("-devparm"); I_DisplayFPSDots(d.dev^);
  IF M_CheckParm("-deathmatch") # 0 THEN g.dm^ := 1 END;
  IF M_CheckParm("-altdeath") # 0 THEN g.dm^ := 2 END;
  IF d.dev^ # 0 THEN Log(5) END;
  cdrom := (DoomPathSeparator() = 92) AND (M_CheckParm("-cdrom") # 0);
  IF cdrom THEN
    Log(6); dir := "c: doomdata "; dir[2] := CHR(92); dir[11] := CHR(92); M_SetConfigDir(ADR(dir))
  ELSE M_SetConfigDir(NIL) END;
  Turbo; Log(7); V_Init;
  Log(8); M_SetConfigFilenames("default.cfg","doomgenericdoom.cfg");
  D_BindVariables; M_LoadDefaults; I_AtExit(SaveDefaults,0);
  LoadFiles(cdrom);
  Log(11); I_CheckIsScreensaver; I_InitTimer; I_InitJoystick; I_InitSound(1); I_InitMusic;
  D_ConnectNetGame; Options;
  Log(12); M_Init;
  fmt := "%s"; DoomPrintText(ADR(fmt),d.text^[13]); R_Init;
  Log(14); P_Init;
  Log(15); S_Init(d.sfx^*8,d.music^*8);
  Log(16); D_CheckNetGame; PrintGameVersion;
  Log(17); HU_Init; Log(18); ST_Init;
  Launch
END D_DoomMain;
END Main.
