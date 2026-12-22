(* Copyright (C) 1998-2001 Free Software Foundation, Inc.
   SPDX-License-Identifier: GPL-3.0-or-later *)
IMPLEMENTATION MODULE Sha1;
FROM SYSTEM IMPORT CAST, BITSET32, size_t;

PROCEDURE ["C"] SHA1_Init(VAR ctx: Context);
BEGIN
  WITH ctx DO
    state[0] := 67452301H; state[1] := 0EFCDAB89H; state[2] := 98BADCFEH;
    state[3] := 10325476H; state[4] := 0C3D2E1F0H;
    count := 0; blocks := 0
  END
END SHA1_Init;

PROCEDURE Transform(VAR ctx: Context);
VAR
  words: ARRAY [0..79] OF CARDINAL;
  a, b, c, d, e, t: CARDINAL;
  x, y, z: BITSET32;
  i, j: INTEGER;
BEGIN
  FOR i := 0 TO 15 DO
    t := 0;
    FOR j := 0 TO 3 DO
      t := t*256 + VAL(CARDINAL, ctx.buf[4*i+j])
    END;
    words[i] := t
  END;
  FOR i := 16 TO 79 DO
    t := CAST(CARDINAL, CAST(BITSET32, words[i-3]) / CAST(BITSET32, words[i-8]) /
                        CAST(BITSET32, words[i-14]) / CAST(BITSET32, words[i-16]));
    words[i] := 2*t + t DIV 2147483648
  END;

  a := ctx.state[0]; b := ctx.state[1]; c := ctx.state[2];
  d := ctx.state[3]; e := ctx.state[4];
  FOR i := 0 TO 79 DO
    x := CAST(BITSET32, b); y := CAST(BITSET32, c); z := CAST(BITSET32, d);
    CASE i OF
       0..19: t := CAST(CARDINAL, z / (x * (y / z))) + 5A827999H
    | 20..39: t := CAST(CARDINAL, x / y / z) + 6ED9EBA1H
    | 40..59: t := CAST(CARDINAL, (x * y) + (z * (x + y))) + 8F1BBCDCH
    | 60..79: t := CAST(CARDINAL, x / y / z) + 0CA62C1D6H
    END;
    (* Rotate a left by 5 bits and b right by 2 bits. *)
    t := t + e + words[i] + a*32 + a DIV 134217728;
    e := d; d := c; c := b*1073741824 + b DIV 4; b := a; a := t
  END;
  WITH ctx DO
    INC(state[0], a); INC(state[1], b); INC(state[2], c);
    INC(state[3], d); INC(state[4], e)
  END
END Transform;

PROCEDURE Flush(VAR ctx: Context);
BEGIN
  IF ctx.count = 64 THEN
    Transform(ctx);
    INC(ctx.blocks); ctx.count := 0
  END
END Flush;

PROCEDURE Put(VAR ctx: Context; byte: CARDINAL8);
BEGIN
  ctx.buf[ctx.count] := byte;
  INC(ctx.count);
  Flush(ctx)
END Put;

PROCEDURE ["C"] SHA1_Update(VAR ctx: Context; data: Source; len: size_t);
VAR i: size_t;
BEGIN
  Flush(ctx);
  IF data = NIL THEN RETURN END;
  i := 0;
  WHILE i < len DO Put(ctx, data^[i]); INC(i) END
END SHA1_Update;

PROCEDURE ["C"] SHA1_UpdateInt32(VAR ctx: Context; value: CARDINAL);
BEGIN
  Put(ctx, VAL(CARDINAL8, value DIV 16777216));
  Put(ctx, VAL(CARDINAL8, value DIV 65536 MOD 256));
  Put(ctx, VAL(CARDINAL8, value DIV 256 MOD 256));
  Put(ctx, VAL(CARDINAL8, value MOD 256))
END SHA1_UpdateInt32;

PROCEDURE ["C"] SHA1_UpdateString(VAR ctx: Context; name: Source);
VAR i: INTEGER;
BEGIN
  i := 0;
  REPEAT Put(ctx, name^[i]); INC(i) UNTIL name^[i-1] = 0
END SHA1_UpdateString;

PROCEDURE ["C"] SHA1_Final(VAR digest: Digest; VAR ctx: Context);
VAR bits: LONGCARD; extra: BOOLEAN; i, j: INTEGER; word: CARDINAL;
BEGIN
  Flush(ctx);
  bits := (VAL(LONGCARD, ctx.blocks)*64 + VAL(LONGCARD, ctx.count))*8;
  extra := ctx.count >= 56;
  Put(ctx, 128);
  WHILE ctx.count # 56 DO Put(ctx, 0) END;
  FOR i := 63 TO 56 BY -1 DO
    ctx.buf[i] := VAL(CARDINAL8, bits MOD 256);
    bits := bits DIV 256
  END;
  IF extra THEN ctx.count := 0 END;
  Transform(ctx);
  FOR i := 0 TO 4 DO
    word := ctx.state[i];
    FOR j := 3 TO 0 BY -1 DO
      ctx.buf[4*i+j] := VAL(CARDINAL8, word MOD 256);
      word := word DIV 256
    END
  END;
  FOR i := 0 TO 19 DO digest[i] := ctx.buf[i] END
END SHA1_Final;

END Sha1.
