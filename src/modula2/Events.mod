(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Events;
FROM SYSTEM IMPORT ADR;
FROM Keyboard IMPORT Flag, KeyboardMapping, DG_GetKey, DesktopInputText;

CONST Capacity = 64;
VAR
  queue: ARRAY [0..Capacity-1] OF Event;
  head, tail: CARDINAL;
  shifts: INTEGER;
  mapping: Flag;

PROCEDURE ["C"] D_PostEvent(VAR ev: Event);
BEGIN
  queue[head] := ev;
  head := (head + 1) MOD Capacity
END D_PostEvent;

PROCEDURE ["C"] D_PopEvent(): EventPtr;
VAR ev: EventPtr;
BEGIN
  IF head = tail THEN RETURN NIL END;
  ev := ADR(queue[tail]);
  tail := (tail + 1) MOD Capacity;
  RETURN ev
END D_PopEvent;

PROCEDURE Shifted(key: INTEGER): INTEGER;
CONST UpperRow = ")!@#$%^&*(";
BEGIN
  CASE key OF
    39, 94: RETURN 34
  | 44: RETURN ORD("<")
  | 45: RETURN ORD("_")
  | 46: RETURN ORD(">")
  | 47: RETURN ORD("?")
  | 48..57: RETURN ORD(UpperRow[key-48])
  | 59: RETURN ORD(":")
  | 61: RETURN ORD("+")
  | 92: RETURN ORD("!")
  | 96: RETURN 39
  | 97..122: RETURN key - 32
  ELSE
    IF key > 127 THEN RETURN 0 END;
    RETURN key
  END
END Shifted;

PROCEDURE ["C"] I_InitInput;
BEGIN END I_InitInput;

PROCEDURE ["C"] I_GetEvent;
CONST RightShift = 0B6H;
VAR pressed: INTEGER; key: CARDINAL8; ev: Event;
BEGIN
  ev.data[3] := 0; ev.data[4] := 0;
  WHILE DG_GetKey(pressed, key) # 0 DO
    IF key = RightShift THEN
      IF pressed # 0 THEN INC(shifts) ELSE DEC(shifts) END
    END;
    IF key # 0 THEN
      ev.data[1] := VAL(INTEGER, key);
      IF pressed = 0 THEN
        ev.kind := 1; ev.data[2] := 0
      ELSE
        (* Bindings change the action code, leaving typed letters intact. *)
        ev.kind := 0; ev.data[2] := DesktopInputText();
        IF ev.data[2] < 0 THEN ev.data[2] := ev.data[1] END;
        IF shifts > 0 THEN ev.data[2] := Shifted(ev.data[2]) END
      END;
      D_PostEvent(ev)
    END;
    IF pressed = 0 THEN RETURN END
  END
END I_GetEvent;

BEGIN
  mapping := KeyboardMapping(); mapping^ := 1
END Events.
