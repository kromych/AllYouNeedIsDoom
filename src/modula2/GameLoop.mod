(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE GameLoop;
FROM SYSTEM IMPORT ADDRESS, ADR;
FROM LoopIO IMPORT State, LoopState, I_StartTic, I_GetTimeMS, I_GetTime,
                   I_Sleep, I_Error, I_AtExit, puts, Slot, Game, GameState, PlayerMessage,
                   M_CheckParm, W_Checksum, W_CheckNumForName, D_ProcessEvents,
                   G_BuildTiccmd, G_CheckDemoStatus, D_DoAdvanceDemo, G_Ticker, M_Ticker,
                   DoomPlayerLog, DoomTimeLimitLog;
CONST Backup = 128;
TYPE Batch = RECORD cmds: Commands; active: Mask END;
VAR
  g: State;
  game: Game;
  actions: Interface;
  notice: ARRAY [0..79] OF CHAR;
  callbacks: Hooks;
  ring: ARRAY [0..Backup-1] OF Batch;
  made, received, singleClass, previous, skip: INTEGER;
  playing: Mask;
  newSync: BOOLEAN;
  frame, oldCount: INTEGER;
  ahead: ARRAY [0..3] OF BOOLEAN;

PROCEDURE ["C"] D_RegisterLoopCallbacks(h: Hooks);
BEGIN callbacks := h END D_RegisterLoopCallbacks;

PROCEDURE ["C"] D_QuitNetGame;
BEGIN END D_QuitNetGame;

PROCEDURE ["C"] D_InitNetGame(VAR info: Connect): INTEGER;
BEGIN
  I_AtExit(D_QuitNetGame, 1);
  singleClass := info.playerClass;
  RETURN 0
END D_InitNetGame;

PROCEDURE ["C"] D_StartNetGame(VAR s: Settings; ready: ADDRESS);
BEGIN
  s.local := 0; s.count := 1; s.classes[0] := singleClass;
  s.sync := 0; s.extra := 1; s.dup := 1;
  g.dup^ := s.dup; newSync := FALSE
END D_StartNetGame;

PROCEDURE Now(): INTEGER;
VAR ms: INTEGER;
BEGIN
  ms := I_GetTimeMS();
  IF newSync THEN INC(ms, g.shift^ / 65536) END;
  RETURN ms * 35 / 1000 / g.dup^
END Now;

PROCEDURE ["C"] D_StartGameLoop;
BEGIN g.last^ := Now() END D_StartGameLoop;

PROCEDURE Build(): BOOLEAN;
VAR cmd: Command; current, limit, slot: INTEGER;
BEGIN
  current := g.tic^ DIV g.dup^;
  I_StartTic;
  callbacks^.events();
  callbacks^.menu();
  IF g.drone^ # 0 THEN RETURN FALSE END;
  IF NOT newSync THEN limit := 5
  ELSIF g.connected^ = 0 THEN limit := 3
  ELSE limit := 9
  END;
  IF made - current >= limit THEN RETURN FALSE END;
  cmd := Command{0, 0, 0, 0, 0, 0, 0};
  callbacks^.build(cmd, made);
  slot := made MOD Backup;
  ring[slot].cmds[0] := cmd;
  ring[slot].active[0] := 1;
  INC(made);
  RETURN TRUE
END Build;

PROCEDURE ["C"] NetUpdate;
VAR time, count: INTEGER;
BEGIN
  IF g.single^ # 0 THEN RETURN END;
  time := Now();
  count := time - g.last^ - skip;
  g.last^ := time;
  IF count < 0 THEN skip := -count ELSE skip := 0 END;
  WHILE count > 0 DO
    IF NOT Build() THEN RETURN END;
    DEC(count)
  END
END NetUpdate;

PROCEDURE ["C"] D_ReceiveTic(cmds: List; mask: Flags);
VAR i, slot, rc: INTEGER;
BEGIN
  IF (cmds = NIL) AND (mask = NIL) THEN
    IF g.drone^ # 0 THEN I_Error("Disconnected from server in drone mode.") END;
    rc := puts("Disconnected from server.");
    RETURN
  END;
  slot := received MOD Backup;
  FOR i := 0 TO 7 DO
    IF (i # 0) OR (g.drone^ # 0) THEN
      ring[slot].cmds[i] := cmds^[i];
      ring[slot].active[i] := mask^[i]
    END
  END;
  INC(received)
END D_ReceiveTic;

PROCEDURE Synchronize;
VAR i: INTEGER;
BEGIN
  INC(frame);
  IF playing[0] # 0 THEN RETURN END;
  FOR i := 1 TO 7 DO
    IF playing[i] # 0 THEN
      IF made <= received THEN DEC(g.last^) END;
      ahead[frame MOD 4] := oldCount > received;
      oldCount := made;
      IF ahead[0] AND ahead[1] AND ahead[2] AND ahead[3] THEN skip := 1 END;
      RETURN
    END
  END
END Synchronize;

PROCEDURE Active(): BOOLEAN;
VAR i: INTEGER;
BEGIN
  IF g.drone^ = 0 THEN RETURN TRUE END;
  IF g.connected^ = 0 THEN RETURN FALSE END;
  FOR i := 0 TO 7 DO IF playing[i] # 0 THEN RETURN TRUE END END;
  RETURN FALSE
END Active;

PROCEDURE Squash(VAR cmds: Commands);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO 7 DO
    cmds[i].chat := 0;
    IF cmds[i].buttons >= 128 THEN cmds[i].buttons := 0 END
  END
END Squash;

PROCEDURE ["C"] TryRunTics;
VAR entered, elapsed, low, count, i, j, slot: INTEGER; built: BOOLEAN;
BEGIN
  entered := I_GetTime() DIV g.dup^;
  elapsed := entered - previous;
  previous := entered;
  IF g.single^ # 0 THEN built := Build() ELSE NetUpdate END;
  low := made;
  count := low - g.tic^ DIV g.dup^;
  IF NOT newSync THEN
    IF elapsed < count-1 THEN count := elapsed+1
    ELSIF elapsed < count THEN count := elapsed
    END;
    IF g.connected^ # 0 THEN Synchronize END
  END;
  IF count < 1 THEN count := 1 END;
  WHILE (NOT Active()) OR (low < g.tic^ DIV g.dup^ + count) DO
    NetUpdate;
    low := made;
    IF low < g.tic^ DIV g.dup^ THEN I_Error("TryRunTics: lowtic < gametic") END;
    IF I_GetTime() DIV g.dup^ > entered THEN RETURN END;
    I_Sleep(1)
  END;
  WHILE count > 0 DO
    IF NOT Active() THEN RETURN END;
    slot := (g.tic^ DIV g.dup^) MOD Backup;
    WITH ring[slot] DO
      IF g.connected^ = 0 THEN
        FOR j := 1 TO 7 DO active[j] := 0 END
      END;
      FOR i := 1 TO g.dup^ DO
        IF g.tic^ DIV g.dup^ > low THEN I_Error("gametic>lowtic") END;
        playing := active;
        callbacks^.run(ADR(cmds), ADR(active));
        INC(g.tic^);
        Squash(cmds)
      END
    END;
    NetUpdate;
    DEC(count)
  END
END TryRunTics;

PROCEDURE Pump;
BEGIN D_ProcessEvents END Pump;

PROCEDURE Menu;
BEGIN M_Ticker END Menu;

PROCEDURE Sample(VAR cmd: Command; tic: INTEGER);
BEGIN G_BuildTiccmd(ADR(cmd), tic) END Sample;

PROCEDURE Play(cmds: List; mask: Flags);
VAR i, rc: INTEGER; dest: Slot;
BEGIN
  FOR i := 0 TO 3 DO
    IF (game.playback^ = 0) AND (game.inGame^[i] # 0) AND (mask^[i] = 0) THEN
      notice := "Player 1 left the game";
      notice[7] := CHR(49 + i);
      game.inGame^[i] := 0;
      dest := PlayerMessage(game.console^); dest^ := ADR(notice);
      IF game.recording^ # 0 THEN rc := G_CheckDemoStatus() END
    END
  END;
  game.commands^ := cmds;
  IF game.advance^ # 0 THEN D_DoAdvanceDemo END;
  G_Ticker
END Play;

PROCEDURE Reduced(): INTEGER;
BEGIN
  IF (M_CheckParm("-record") > 0) AND (M_CheckParm("-longtics") = 0) THEN RETURN 1 END;
  RETURN 0
END Reduced;

PROCEDURE ["C"] D_ConnectNetGame;
VAR info: Connect;
BEGIN
  info.capacity := 4; info.observer := 0; info.playerClass := 0;
  IF M_CheckParm("-left") > 0 THEN game.angle^ := 1073741824; info.observer := 1 END;
  IF M_CheckParm("-right") > 0 THEN game.angle^ := -1073741824; info.observer := 1 END;
  info.mode := game.mode^;
  info.mission := game.mission^;
  info.lowres := Reduced();
  W_Checksum(ADR(info.wad));
  IF W_CheckNumForName("FREEDOOM") >= 0 THEN info.freedoom := 1 ELSE info.freedoom := 0 END;
  game.network^ := D_InitNetGame(info);
  IF M_CheckParm("-solo-net") > 0 THEN game.network^ := 1 END
END D_ConnectNetGame;

PROCEDURE ["C"] D_CheckNetGame;
VAR s: Settings; i, rc: INTEGER;
BEGIN
  IF game.network^ # 0 THEN game.automatic^ := 1 END;
  D_RegisterLoopCallbacks(ADR(actions));
  s.deathmatch := game.deathmatch^; s.episode := game.episode^; s.map := game.map^;
  s.skill := game.skill^; s.save := game.loadgame^; s.version := game.version^;
  s.noMonsters := game.noMonsters^; s.fast := game.fast^; s.respawn := game.respawn^;
  s.limit := game.limit^; s.lowres := Reduced();
  D_StartNetGame(s, NIL);
  game.deathmatch^ := s.deathmatch; game.episode^ := s.episode; game.map^ := s.map;
  game.skill^ := s.skill; game.loadgame^ := s.save; game.lowres^ := s.lowres;
  game.noMonsters^ := s.noMonsters; game.fast^ := s.fast; game.respawn^ := s.respawn;
  game.limit^ := s.limit; game.console^ := s.local;
  IF s.lowres # 0 THEN
    rc := puts("NOTE: Turning resolution is reduced; this is probably because there is a client recording a Vanilla demo.")
  END;
  FOR i := 0 TO 3 DO
    IF i < s.count THEN game.inGame^[i] := 1 ELSE game.inGame^[i] := 0 END
  END;
  DoomPlayerLog(s.skill, s.deathmatch, s.map, s.episode, s.local+1, s.count);
  IF (s.limit > 0) AND (s.deathmatch # 0) THEN
    IF (s.limit = 20) AND (M_CheckParm("-avg") # 0) THEN
      rc := puts("Austin Virtual Gaming: Levels will end after 20 minutes")
    ELSE DoomTimeLimitLog(s.limit)
    END
  END
END D_CheckNetGame;

BEGIN
  LoopState(g);
  GameState(game);
  actions.events := Pump; actions.build := Sample;
  actions.run := Play; actions.menu := Menu;
  newSync := TRUE
END GameLoop.
