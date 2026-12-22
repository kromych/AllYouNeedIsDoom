(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Host;
FROM SYSTEM IMPORT ADDRESS, ADR, size_t;
FROM SystemIO IMPORT malloc, atoi, strlen, puts, putchar, strcasecmp,
  ArgumentCount, Argument, M_CheckParmWithArgs, M_StrToInt, I_Error, DoomZoneLog;
TYPE
  Hook = POINTER TO Entry;
  Entry = RECORD
    run: Callback;
    onError: BOOLEAN;
    next: Hook
  END;
  Dump = ARRAY [0..9] OF CARDINAL8;
  Text = POINTER TO ARRAY [0..65535] OF CHAR;
VAR hooks: Hook; quitting, initialized: BOOLEAN; memory: Dump;

PROCEDURE ["C"] I_AtExit(run: Callback; onError: INTEGER);
VAR entry: Hook;
BEGIN
  entry := malloc(SIZE(Entry));
  IF entry = NIL THEN I_Error("Cannot register exit callback") END;
  entry^.run := run;
  entry^.onError := onError # 0;
  entry^.next := hooks;
  hooks := entry
END I_AtExit;

PROCEDURE Finish(failed: BOOLEAN);
VAR entry: Hook;
BEGIN
  entry := hooks;
  WHILE entry # NIL DO
    IF NOT failed OR entry^.onError THEN entry^.run() END;
    entry := entry^.next
  END
END Finish;

PROCEDURE ["C"] I_Quit;
BEGIN Finish(FALSE) END I_Quit;
PROCEDURE ["C"] DoomQuitError;
BEGIN Finish(TRUE) END DoomQuitError;
PROCEDURE ["C"] DoomBeginError(): INTEGER;
BEGIN
  IF quitting THEN RETURN 1 END;
  quitting := TRUE;
  RETURN 0
END DoomBeginError;

PROCEDURE ["C"] I_Tactile(on, off, total: INTEGER);
BEGIN END I_Tactile;
PROCEDURE ["C"] I_ConsoleStdout(): INTEGER;
BEGIN RETURN 0 END I_ConsoleStdout;

PROCEDURE ["C"] I_ZoneBase(VAR n: INTEGER): ADDRESS;
VAR p, mb: INTEGER; base: ADDRESS;
BEGIN
  p := M_CheckParmWithArgs("-mb", 1);
  IF p > 0 THEN mb := atoi(Argument(p+1)) ELSE mb := 6 END;
  n := mb*1024*1024;
  base := malloc(VAL(size_t,n));
  IF base = NIL THEN I_Error("Unable to allocate %i MiB of RAM for zone",mb) END;
  DoomZoneLog(base,n);
  RETURN base
END I_ZoneBase;

PROCEDURE ["C"] I_PrintBanner(msg: ADDRESS);
VAR i, count, rc: INTEGER; s: Text;
BEGIN
  count := VAL(INTEGER,strlen(msg)); s := msg;
  FOR i := 1 TO 35 - count DIV 2 DO rc := putchar(32) END;
  FOR i := 0 TO count-1 DO rc := putchar(ORD(s^[i])) END;
  rc := putchar(10)
END I_PrintBanner;

PROCEDURE ["C"] I_PrintDivider;
VAR i, rc: INTEGER;
BEGIN
  FOR i := 1 TO 75 DO rc := putchar(ORD("=")) END;
  rc := putchar(10)
END I_PrintDivider;

PROCEDURE ["C"] I_PrintStartupBanner(msg: ADDRESS);
VAR rc: INTEGER;
BEGIN
  I_PrintDivider;
  I_PrintBanner(msg);
  I_PrintDivider;
  rc := puts(" Doom Generic is free software, covered by the GNU General Public");
  rc := puts(" License.  There is NO warranty; not even for MERCHANTABILITY or FITNESS");
  rc := puts(" FOR A PARTICULAR PURPOSE. You are welcome to change and distribute");
  rc := puts(" copies under certain conditions. See the source for more information.");
  I_PrintDivider
END I_PrintStartupBanner;

PROCEDURE SelectMemory;
VAR pos, i, v, rc: INTEGER; arg: POINTER TO CHAR;
BEGIN
  initialized := TRUE;
  pos := M_CheckParmWithArgs("-setmem",1);
  IF (pos = 0) OR (strcasecmp(Argument(pos+1),"dos622") = 0) THEN
    memory := Dump{57H,92H,19H,0,0F4H,6,70H,0,16H,0}
  ELSIF strcasecmp(Argument(pos+1),"dos71") = 0 THEN
    memory := Dump{9EH,0FH,0C9H,0,65H,4,70H,0,16H,0}
  ELSIF strcasecmp(Argument(pos+1),"dosbox") = 0 THEN
    memory := Dump{0,0,0,0F1H,0,0,0,0,7,0}
  ELSE
    (* Match the two increments per argument in the original. *)
    FOR i := 0 TO 8 BY 2 DO
      INC(pos);
      IF pos >= ArgumentCount() THEN RETURN END;
      arg := Argument(pos);
      IF arg^ = "-" THEN RETURN END;
      v := 0;
      rc := M_StrToInt(arg,v);
      memory[i] := VAL(CARDINAL8,v)
    END
  END
END SelectMemory;

PROCEDURE ["C"] I_GetMemoryValue(start: CARDINAL; dest: ADDRESS; n: INTEGER): INTEGER;
VAR dst: POINTER TO Dump; i: INTEGER;
BEGIN
  IF NOT initialized THEN SelectMemory END;
  IF (n # 1) AND (n # 2) AND (n # 4) THEN RETURN 0 END;
  IF start > VAL(CARDINAL,10-n) THEN RETURN 0 END;
  dst := dest;
  FOR i := 0 TO n-1 DO dst^[i] := memory[VAL(INTEGER,start)+i] END;
  RETURN 1
END I_GetMemoryValue;

END Host.
