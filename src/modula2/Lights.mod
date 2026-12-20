(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Lights;
FROM SYSTEM IMPORT ADDRESS, CAST, BITSET32;
FROM MapAPI IMPORT Area, Wall, SectorAt, P_FindSectorFromLineTag,
  P_FindMinSurroundingLight, getNextSector, Z_Malloc, P_AddThinker, P_Random;

CONST LevelSpecial = 6; SlowDark = 35; BrightTime = 5; GlowStep = 8;
TYPE
  Action = PROCEDURE (ADDRESS);
  Header = RECORD prev, next: ADDRESS; tick: Action; sector: Area END;
  Fire = RECORD base: Header; count, max, min: INTEGER END;
  Flash = RECORD base: Header; count, max, min, bright, dark: INTEGER END;
  Strobe = RECORD base: Header; count, min, max, dark, bright: INTEGER END;
  Glow = RECORD base: Header; min, max, direction: INTEGER END;

PROCEDURE Attach(s: Area; n: CARDINAL; tick: Action): ADDRESS;
VAR h: POINTER TO Header;
BEGIN
  h := Z_Malloc(VAL(INTEGER, n), LevelSpecial, NIL);
  P_AddThinker(h);
  h^.sector := s;
  h^.tick := tick;
  s^.special := 0;
  RETURN h
END Attach;

PROCEDURE Delay(mask: INTEGER): INTEGER;
BEGIN
  RETURN CAST(INTEGER, CAST(BITSET32, P_Random()) * CAST(BITSET32, mask)) + 1
END Delay;

PROCEDURE ["C"] T_FireFlicker(p: ADDRESS);
VAR f: POINTER TO Fire; amount: INTEGER; s: Area;
BEGIN
  f := p;
  DEC(f^.count);
  IF f^.count # 0 THEN RETURN END;
  s := f^.base.sector;
  amount := (P_Random() MOD 4) * 16;
  IF VAL(INTEGER, s^.light) - amount < f^.min THEN
    s^.light := VAL(INTEGER16, f^.min)
  ELSE
    s^.light := VAL(INTEGER16, f^.max - amount)
  END;
  f^.count := 4
END T_FireFlicker;

PROCEDURE ["C"] P_SpawnFireFlicker(s: Area);
VAR f: POINTER TO Fire;
BEGIN
  f := Attach(s, SIZE(Fire), T_FireFlicker);
  f^.max := s^.light;
  f^.min := P_FindMinSurroundingLight(s, f^.max) + 16;
  f^.count := 4
END P_SpawnFireFlicker;

PROCEDURE ["C"] T_LightFlash(p: ADDRESS);
VAR f: POINTER TO Flash; s: Area;
BEGIN
  f := p;
  DEC(f^.count);
  IF f^.count # 0 THEN RETURN END;
  s := f^.base.sector;
  IF VAL(INTEGER, s^.light) = f^.max THEN
    s^.light := VAL(INTEGER16, f^.min);
    f^.count := Delay(f^.dark)
  ELSE
    s^.light := VAL(INTEGER16, f^.max);
    f^.count := Delay(f^.bright)
  END
END T_LightFlash;

PROCEDURE ["C"] P_SpawnLightFlash(s: Area);
VAR f: POINTER TO Flash;
BEGIN
  f := Attach(s, SIZE(Flash), T_LightFlash);
  f^.max := s^.light;
  f^.min := P_FindMinSurroundingLight(s, f^.max);
  f^.bright := 64; f^.dark := 7;
  f^.count := Delay(f^.bright)
END P_SpawnLightFlash;

PROCEDURE ["C"] T_StrobeFlash(p: ADDRESS);
VAR f: POINTER TO Strobe; s: Area;
BEGIN
  f := p;
  DEC(f^.count);
  IF f^.count # 0 THEN RETURN END;
  s := f^.base.sector;
  IF VAL(INTEGER, s^.light) = f^.min THEN
    s^.light := VAL(INTEGER16, f^.max);
    f^.count := f^.bright
  ELSE
    s^.light := VAL(INTEGER16, f^.min);
    f^.count := f^.dark
  END
END T_StrobeFlash;

PROCEDURE ["C"] P_SpawnStrobeFlash(s: Area; dark, sync: INTEGER);
VAR f: POINTER TO Strobe;
BEGIN
  f := Attach(s, SIZE(Strobe), T_StrobeFlash);
  f^.dark := dark; f^.bright := BrightTime;
  f^.max := s^.light;
  f^.min := P_FindMinSurroundingLight(s, f^.max);
  IF f^.min = f^.max THEN f^.min := 0 END;
  IF sync = 0 THEN f^.count := Delay(7) ELSE f^.count := 1 END
END P_SpawnStrobeFlash;

PROCEDURE ["C"] T_Glow(p: ADDRESS);
VAR g: POINTER TO Glow; s: Area; next: INTEGER;
BEGIN
  g := p;
  s := g^.base.sector;
  next := VAL(INTEGER, s^.light) + GlowStep * g^.direction;
  IF ((g^.direction < 0) AND (next <= g^.min)) OR
     ((g^.direction > 0) AND (next >= g^.max)) THEN
    g^.direction := -g^.direction
  ELSE
    s^.light := VAL(INTEGER16, next)
  END
END T_Glow;

PROCEDURE ["C"] P_SpawnGlowingLight(s: Area);
VAR g: POINTER TO Glow;
BEGIN
  g := Attach(s, SIZE(Glow), T_Glow);
  g^.max := s^.light;
  g^.min := P_FindMinSurroundingLight(s, g^.max);
  g^.direction := -1
END P_SpawnGlowingLight;

PROCEDURE ["C"] EV_StartLightStrobing(w: Wall);
VAR i: INTEGER; s: Area;
BEGIN
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    IF s^.action = NIL THEN P_SpawnStrobeFlash(s, SlowDark, 0) END;
    i := P_FindSectorFromLineTag(w, i)
  END
END EV_StartLightStrobing;

PROCEDURE ["C"] EV_TurnTagLightsOff(w: Wall);
VAR i: INTEGER; s: Area;
BEGIN
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    s^.light := VAL(INTEGER16, P_FindMinSurroundingLight(s, s^.light));
    i := P_FindSectorFromLineTag(w, i)
  END
END EV_TurnTagLightsOff;

PROCEDURE ["C"] EV_LightTurnOn(w: Wall; bright: INTEGER);
VAR i, j: INTEGER; s, other: Area;
BEGIN
  i := P_FindSectorFromLineTag(w, -1);
  WHILE i >= 0 DO
    s := SectorAt(i);
    (* A nonzero maximum also applies to later tagged sectors. *)
    IF bright = 0 THEN
      FOR j := 0 TO s^.count - 1 DO
        other := getNextSector(s^.lines^[j], s);
        IF (other # NIL) AND (VAL(INTEGER, other^.light) > bright) THEN bright := other^.light END
      END
    END;
    s^.light := VAL(INTEGER16, bright);
    i := P_FindSectorFromLineTag(w, i)
  END
END EV_LightTurnOn;

END Lights.
