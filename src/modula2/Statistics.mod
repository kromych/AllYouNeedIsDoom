(* Copyright (C) 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Statistics;
FROM SYSTEM IMPORT ADR;
FROM StatIO IMPORT M_ParmExists;
CONST Limit = 32;
VAR captures: ARRAY [0..Limit-1] OF Level; count: CARDINAL;

PROCEDURE ["C"] StatCopy(stats: Snapshot);
BEGIN
  IF (M_ParmExists("-statdump") # 0) AND (count < Limit) THEN
    captures[count] := stats^;
    INC(count)
  END
END StatCopy;

PROCEDURE ["C"] DoomStatAt(index: CARDINAL): Snapshot;
BEGIN
  IF index >= count THEN RETURN NIL END;
  RETURN ADR(captures[index])
END DoomStatAt;

(* The pinned build captures levels in memory with text output disabled. *)
PROCEDURE ["C"] StatDump;
BEGIN END StatDump;
END Statistics.
