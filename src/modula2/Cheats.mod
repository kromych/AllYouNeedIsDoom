(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Cheats;
FROM SYSTEM IMPORT size_t;

PROCEDURE ["C"] cht_CheckCheat(VAR c: Cheat; key: CHAR): INTEGER;
VAR n: size_t;
BEGIN
  WITH c DO
    n := 0;
    WHILE (n < 25) AND (sequence[n] # 0C) DO INC(n) END;
    IF (parameters > 0) AND (n < originalLength) THEN RETURN 0 END;
    IF matched < n THEN
      IF sequence[matched] = key THEN INC(matched) ELSE matched := 0 END;
      read := 0
    ELSIF read < parameters THEN
      buffer[read] := key;
      INC(read)
    END;
    IF (matched < n) OR (read < parameters) THEN RETURN 0 END;
    matched := 0;
    read := 0
  END;
  RETURN 1
END cht_CheckCheat;

PROCEDURE ["C"] cht_GetParam(VAR c: Cheat; VAR dest: Params);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO c.parameters - 1 DO dest[i] := c.buffer[i] END
END cht_GetParam;

END Cheats.
