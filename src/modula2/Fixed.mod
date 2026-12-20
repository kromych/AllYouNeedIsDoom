(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Fixed;

CONST Unit = 65536;

PROCEDURE ["C"] FixedMul(a, b: INTEGER): INTEGER;
VAR product: LONGINT;
BEGIN
  product := VAL(LONGINT, a) * VAL(LONGINT, b);
  (* DIV rounds down, like an arithmetic right shift. *)
  RETURN VAL(INTEGER, product DIV Unit)
END FixedMul;

PROCEDURE ["C"] FixedDiv(a, b: INTEGER): INTEGER;
VAR numerator, divisor: LONGINT;
BEGIN
  numerator := VAL(LONGINT, a);
  divisor := VAL(LONGINT, b);
  IF ABS(numerator) DIV 16384 >= ABS(divisor) THEN
    IF (a < 0) # (b < 0) THEN RETURN MIN(INTEGER) END;
    RETURN MAX(INTEGER)
  END;
  (* ISO whole-number / truncates toward zero. *)
  RETURN VAL(INTEGER, (numerator * Unit) / divisor)
END FixedDiv;

END Fixed.
