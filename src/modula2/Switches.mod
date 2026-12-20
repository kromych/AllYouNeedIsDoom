(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Switches;
FROM SYSTEM IMPORT ADR, CAST;
FROM MapAPI IMPORT Wall, Thing, Side, SwitchData, SwitchState, SwitchSide, S_StartSound,
  I_Error, GameMode, R_TextureNumForName, EV_VerticalDoor, EV_DoDoor, EV_DoLockedDoor,
  EV_DoFloor, EV_DoCeiling, EV_DoPlat, EV_BuildStairs, EV_DoDonut, EV_LightTurnOn,
  G_ExitLevel, G_SecretExitLevel;
VAR data: SwitchData;

PROCEDURE Pair(suffix: ARRAY OF CHAR);
VAR name: ARRAY [0..8] OF CHAR; i, index: INTEGER;
BEGIN
  name := "SW1";
  i := 0;
  WHILE (i <= VAL(INTEGER, HIGH(suffix))) AND (i < 5) AND (suffix[i] # 0C) DO
    name[i+3] := suffix[i];
    INC(i)
  END;
  name[i+3] := 0C;
  index := 2*data.count^;
  data.textures^[index] := R_TextureNumForName(ADR(name));
  name[2] := "2";
  data.textures^[index+1] := R_TextureNumForName(ADR(name));
  INC(data.count^)
END Pair;

PROCEDURE ["C"] P_InitSwitchList;
VAR mode: INTEGER;
BEGIN
  mode := GameMode();
  data.count^ := 0;
  Pair("BRCOM"); Pair("BRN1"); Pair("BRN2"); Pair("BRNGN"); Pair("BROWN");
  Pair("COMM"); Pair("COMP"); Pair("DIRT"); Pair("EXIT"); Pair("GRAY");
  Pair("GRAY1"); Pair("METAL"); Pair("PIPE"); Pair("SLAD"); Pair("STARG");
  Pair("STON1"); Pair("STON2"); Pair("STONE"); Pair("STRTN");
  IF (mode >= 1) AND (mode <= 3) THEN
    Pair("BLUE"); Pair("CMT"); Pair("GARG"); Pair("GSTON"); Pair("HOT");
    Pair("LION"); Pair("SATYR"); Pair("SKIN"); Pair("VINE"); Pair("WOOD")
  END;
  IF mode = 2 THEN
    Pair("PANEL"); Pair("ROCK"); Pair("MET2"); Pair("WDMET"); Pair("BRIK");
    Pair("MOD1"); Pair("ZIM"); Pair("STON6"); Pair("TEK"); Pair("MARB"); Pair("SKULL")
  END;
  data.textures^[2*data.count^] := -1
END P_InitSwitchList;

PROCEDURE ["C"] P_StartButton(w: Wall; where, texture, time: INTEGER);
VAR i, free: INTEGER;
BEGIN
  free := -1;
  FOR i := 0 TO 15 DO
    IF data.buttons^[i].time = 0 THEN
      IF free < 0 THEN free := i END
    ELSIF data.buttons^[i].wall = w THEN RETURN
    END
  END;
  IF free < 0 THEN I_Error("P_StartButton: no button slots left!"); RETURN END;
  data.buttons^[free].wall := w;
  data.buttons^[free].where := where;
  data.buttons^[free].texture := texture;
  data.buttons^[free].time := time;
  data.buttons^[free].origin := ADR(w^.front^.origin)
END P_StartButton;

PROCEDURE ["C"] P_ChangeSwitchTexture(w: Wall; again: INTEGER);
VAR s: Side; i, where, texture, sound: INTEGER; replacement: INTEGER16;
BEGIN
  IF again = 0 THEN w^.special := 0 END;
  s := SwitchSide(VAL(INTEGER, w^.side1));
  IF w^.special = 11 THEN sound := 24 ELSE sound := 23 END;
  FOR i := 0 TO 2*data.count^-1 DO
    texture := data.textures^[i];
    IF VAL(INTEGER, s^.top) = texture THEN where := 0
    ELSIF VAL(INTEGER, s^.middle) = texture THEN where := 1
    ELSIF VAL(INTEGER, s^.bottom) = texture THEN where := 2
    ELSE where := -1
    END;
    IF where >= 0 THEN
      S_StartSound(CAST(Thing, data.buttons^[0].origin), sound);
      replacement := VAL(INTEGER16, data.textures^[i + 1 - 2*(i MOD 2)]);
      CASE where OF
        0: s^.top := replacement
      | 1: s^.middle := replacement
      | 2: s^.bottom := replacement
      END;
      IF again # 0 THEN P_StartButton(w, where, texture, 35) END;
      RETURN
    END
  END
END P_ChangeSwitchTexture;

PROCEDURE ["C"] P_UseSpecialLine(a: Thing; w: Wall; from: INTEGER): INTEGER;
VAR code, again, ok: INTEGER;
BEGIN
  code := w^.special;
  IF (from # 0) AND (code # 124) THEN RETURN 0 END;
  IF a^.player = NIL THEN
    IF 5 IN w^.flags THEN RETURN 0 END;
    CASE code OF 1, 32..34: ELSE RETURN 0 END
  END;
  CASE code OF
    42, 43, 45, 60..70, 99, 114..116, 123, 132, 134, 136, 138, 139: again := 1
  ELSE again := 0
  END;
  ok := 0;
  CASE code OF
    1, 26..28, 31..34, 117, 118: EV_VerticalDoor(w, a)
  | 7: ok := EV_BuildStairs(w, 0)
  | 127: ok := EV_BuildStairs(w, 1)
  | 9: ok := EV_DoDonut(w)
  | 11, 51:
      P_ChangeSwitchTexture(w, 0);
      IF code = 11 THEN G_ExitLevel ELSE G_SecretExitLevel END
  | 14, 67: ok := EV_DoPlat(w, 2, 32)
  | 15, 66: ok := EV_DoPlat(w, 2, 24)
  | 20, 68: ok := EV_DoPlat(w, 3, 0)
  | 21, 62: ok := EV_DoPlat(w, 1, again)
  | 122, 123: ok := EV_DoPlat(w, 4, 0)
  | 18, 69: ok := EV_DoFloor(w, 4)
  | 23, 60: ok := EV_DoFloor(w, 1)
  | 70, 71: ok := EV_DoFloor(w, 2)
  | 55, 65: ok := EV_DoFloor(w, 9)
  | 101, 64: ok := EV_DoFloor(w, 3)
  | 102, 45: ok := EV_DoFloor(w, 0)
  | 131, 132: ok := EV_DoFloor(w, 10)
  | 140: ok := EV_DoFloor(w, 12)
  | 41, 43: ok := EV_DoCeiling(w, 0)
  | 49: ok := EV_DoCeiling(w, 3)
  | 29, 63: ok := EV_DoDoor(w, 0)
  | 50, 42: ok := EV_DoDoor(w, 2)
  | 103, 61: ok := EV_DoDoor(w, 3)
  | 111, 114: ok := EV_DoDoor(w, 5)
  | 112, 115: ok := EV_DoDoor(w, 6)
  | 113, 116: ok := EV_DoDoor(w, 7)
  | 99, 133..137: ok := EV_DoLockedDoor(w, 6, a)
  | 138: EV_LightTurnOn(w, 255); ok := 1
  | 139: EV_LightTurnOn(w, 35); ok := 1
  ELSE
  END;
  IF ok # 0 THEN P_ChangeSwitchTexture(w, again) END;
  RETURN 1
END P_UseSpecialLine;

BEGIN SwitchState(data)
END Switches.
