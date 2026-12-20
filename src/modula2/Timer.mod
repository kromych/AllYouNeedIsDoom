(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Timer;
FROM Clock IMPORT DG_GetTicksMs, DG_SleepMs;

CONST TicRate = 35;
VAR base: CARDINAL;

PROCEDURE Elapsed(): CARDINAL;
VAR now: CARDINAL;
BEGIN
  now := DG_GetTicksMs();
  IF base = 0 THEN base := now END;
  RETURN now - base
END Elapsed;

PROCEDURE ["C"] I_GetTicks(): INTEGER;
BEGIN RETURN VAL(INTEGER, DG_GetTicksMs()) END I_GetTicks;

PROCEDURE ["C"] I_GetTime(): INTEGER;
BEGIN RETURN VAL(INTEGER, (Elapsed() * TicRate) DIV 1000) END I_GetTime;

PROCEDURE ["C"] I_GetTimeMS(): INTEGER;
BEGIN RETURN VAL(INTEGER, Elapsed()) END I_GetTimeMS;

PROCEDURE ["C"] I_Sleep(ms: INTEGER);
BEGIN DG_SleepMs(VAL(CARDINAL, ms)) END I_Sleep;

PROCEDURE ["C"] I_WaitVBL(count: INTEGER);
BEGIN END I_WaitVBL;

PROCEDURE ["C"] I_InitTimer;
BEGIN END I_InitTimer;

END Timer.
