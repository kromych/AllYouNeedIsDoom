(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Thinkers;
FROM SYSTEM IMPORT CAST, size_t;
FROM Simulation IMPORT Node, Action, Player, Clock, ThinkerHead, LevelTime,
  PlayerAt, PlayerInGame, ConsolePlayer, IsPaused, IsNetGame, MenuActive,
  DemoPlayback, P_PlayerThink, P_UpdateSpecials, P_RespawnSpecials, Z_Free;

PROCEDURE ["C"] P_InitThinkers;
VAR head: Node;
BEGIN
  head := ThinkerHead();
  head^.prev := head;
  head^.next := head
END P_InitThinkers;

PROCEDURE ["C"] P_AddThinker(n: Node);
VAR head: Node;
BEGIN
  head := ThinkerHead();
  n^.prev := head^.prev;
  n^.next := head;
  head^.prev^.next := n;
  head^.prev := n
END P_AddThinker;

PROCEDURE ["C"] P_RemoveThinker(n: Node);
BEGIN n^.action := CAST(Action, MAX(size_t)) END P_RemoveThinker;

PROCEDURE ["C"] P_AllocateThinker(n: Node);
BEGIN END P_AllocateThinker;

PROCEDURE ["C"] P_RunThinkers;
VAR head, n, after: Node;
BEGIN
  head := ThinkerHead();
  n := head^.next;
  WHILE n # head DO
    IF CAST(size_t, n^.action) = MAX(size_t) THEN
      after := n^.next;
      after^.prev := n^.prev;
      n^.prev^.next := after;
      Z_Free(n);
      n := after
    ELSE
      IF n^.action # NIL THEN n^.action(n) END;
      (* Newly appended thinkers run in this same tic. *)
      n := n^.next
    END
  END
END P_RunThinkers;

PROCEDURE ["C"] P_Ticker;
VAR i: INTEGER; p: Player; time: Clock;
BEGIN
  IF IsPaused() # 0 THEN RETURN END;
  IF (IsNetGame() = 0) AND (MenuActive() # 0) AND (DemoPlayback() = 0) THEN
    p := PlayerAt(ConsolePlayer());
    IF p^.viewZ # 1 THEN RETURN END
  END;
  FOR i := 0 TO 3 DO
    IF PlayerInGame(i) # 0 THEN P_PlayerThink(PlayerAt(i)) END
  END;
  P_RunThinkers;
  P_UpdateSpecials;
  P_RespawnSpecials;
  time := LevelTime();
  INC(time^)
END P_Ticker;

END Thinkers.
