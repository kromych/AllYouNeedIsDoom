(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE HudText;
FROM TextIO IMPORT Glyph, View, GetTextView, toupper, V_DrawPatchDirect, R_VideoErase;
CONST Width = 320; Cursor = 95; MaxChars = 80;

PROCEDURE ["C"] HUlib_init;
BEGIN END HUlib_init;

PROCEDURE ["C"] HUlib_clearTextLine(VAR l: Line);
BEGIN
  l.count := 0; l.text[0] := 0C; l.dirty := 1
END HUlib_clearTextLine;

PROCEDURE ["C"] HUlib_initTextLine(VAR l: Line; x, y: INTEGER; face: Font; first: INTEGER);
BEGIN
  l.x := x; l.y := y; l.face := face; l.first := first;
  HUlib_clearTextLine(l)
END HUlib_initTextLine;

PROCEDURE ["C"] HUlib_addCharToTextLine(VAR l: Line; ch: CHAR): INTEGER;
BEGIN
  WITH l DO
    IF count = MaxChars THEN RETURN 0 END;
    text[count] := ch;
    INC(count); text[count] := 0C; dirty := 4
  END;
  RETURN 1
END HUlib_addCharToTextLine;

PROCEDURE ["C"] HUlib_delCharFromTextLine(VAR l: Line): INTEGER;
BEGIN
  IF l.count = 0 THEN RETURN 0 END;
  DEC(l.count); l.text[l.count] := 0C; l.dirty := 4;
  RETURN 1
END HUlib_delCharFromTextLine;

PROCEDURE Append(VAR l: Line; text: StringPtr);
VAR i: INTEGER;
BEGIN
  IF text = NIL THEN RETURN END;
  i := 0;
  WHILE text^[i] # 0C DO
    IF HUlib_addCharToTextLine(l, text^[i]) = 0 THEN RETURN END;
    INC(i)
  END
END Append;

PROCEDURE ["C"] HUlib_drawTextLine(VAR l: Line; cursor: INTEGER);
VAR i, x, ch: INTEGER; image: Glyph;
BEGIN
  x := l.x;
  i := 0;
  LOOP
    IF i >= l.count THEN EXIT END;
    ch := toupper(ORD(l.text[i]));
    IF (ch # 32) AND (ch >= l.first) AND (ch <= Cursor) THEN
      image := l.face^[ch-l.first];
      IF x + VAL(INTEGER, image^.width) > Width THEN EXIT END;
      V_DrawPatchDirect(x, l.y, image);
      INC(x, VAL(INTEGER, image^.width))
    ELSE
      INC(x, 4);
      IF x >= Width THEN EXIT END
    END;
    INC(i)
  END;
  IF cursor # 0 THEN
    image := l.face^[Cursor-l.first];
    IF x + VAL(INTEGER, image^.width) <= Width THEN V_DrawPatchDirect(x, l.y, image) END
  END
END HUlib_drawTextLine;

PROCEDURE ["C"] HUlib_eraseTextLine(VAR l: Line);
VAR v: View; y: INTEGER;
BEGIN
  IF l.dirty = 0 THEN RETURN END;
  DEC(l.dirty);
  GetTextView(v);
  IF (v.automap # 0) OR (v.x = 0) THEN RETURN END;
  FOR y := l.y TO l.y + VAL(INTEGER, l.face^[0]^.height) DO
    IF (y < v.y) OR (y >= v.y + v.height) THEN
      R_VideoErase(y*Width, Width)
    ELSE
      R_VideoErase(y*Width, v.x);
      R_VideoErase(y*Width + v.x + v.width, v.x)
    END
  END
END HUlib_eraseTextLine;

PROCEDURE ["C"] HUlib_initSText(VAR s: History; x, y, h: INTEGER; face: Font; first: INTEGER; on: Flag);
VAR i, spacing: INTEGER;
BEGIN
  s.height := h; s.current := 0; s.on := on; s.visible := 1;
  spacing := face^[0]^.height + 1;
  FOR i := 0 TO h-1 DO HUlib_initTextLine(s.rows[i], x, y-i*spacing, face, first) END
END HUlib_initSText;

PROCEDURE ["C"] HUlib_addLineToSText(VAR s: History);
VAR i: INTEGER;
BEGIN
  s.current := (s.current + 1) MOD s.height;
  HUlib_clearTextLine(s.rows[s.current]);
  FOR i := 0 TO s.height-1 DO s.rows[i].dirty := 4 END
END HUlib_addLineToSText;

PROCEDURE ["C"] HUlib_addMessageToSText(VAR s: History; prefix, body: StringPtr);
BEGIN
  HUlib_addLineToSText(s);
  Append(s.rows[s.current], prefix);
  Append(s.rows[s.current], body)
END HUlib_addMessageToSText;

PROCEDURE ["C"] HUlib_drawSText(VAR s: History);
VAR i: INTEGER;
BEGIN
  IF s.on^ = 0 THEN RETURN END;
  FOR i := 0 TO s.height-1 DO
    HUlib_drawTextLine(s.rows[(s.current+s.height-i) MOD s.height], 0)
  END
END HUlib_drawSText;

PROCEDURE ["C"] HUlib_eraseSText(VAR s: History);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO s.height-1 DO
    IF (s.visible # 0) AND (s.on^ = 0) THEN s.rows[i].dirty := 4 END;
    HUlib_eraseTextLine(s.rows[i])
  END;
  s.visible := s.on^
END HUlib_eraseSText;

PROCEDURE ["C"] HUlib_initIText(VAR p: Prompt; x, y: INTEGER; face: Font; first: INTEGER; on: Flag);
BEGIN
  p.margin := 0; p.on := on; p.visible := 1;
  HUlib_initTextLine(p.row, x, y, face, first)
END HUlib_initIText;

PROCEDURE ["C"] HUlib_delCharFromIText(VAR p: Prompt);
VAR removed: INTEGER;
BEGIN
  IF p.row.count > p.margin THEN removed := HUlib_delCharFromTextLine(p.row) END
END HUlib_delCharFromIText;

PROCEDURE ["C"] HUlib_eraseLineFromIText(VAR p: Prompt);
BEGIN
  WHILE p.row.count > p.margin DO HUlib_delCharFromIText(p) END
END HUlib_eraseLineFromIText;

PROCEDURE ["C"] HUlib_resetIText(VAR p: Prompt);
BEGIN
  p.margin := 0;
  HUlib_clearTextLine(p.row)
END HUlib_resetIText;

PROCEDURE ["C"] HUlib_addPrefixToIText(VAR p: Prompt; text: StringPtr);
BEGIN
  Append(p.row, text);
  p.margin := p.row.count
END HUlib_addPrefixToIText;

PROCEDURE ["C"] HUlib_keyInIText(VAR p: Prompt; key: CHAR): INTEGER;
VAR ch, added: INTEGER;
BEGIN
  ch := toupper(ORD(key));
  CASE ch OF
    32..95: added := HUlib_addCharToTextLine(p.row, CHR(ch))
  | 127: HUlib_delCharFromIText(p)
  | 13: RETURN 1
  ELSE RETURN 0
  END;
  RETURN 1
END HUlib_keyInIText;

PROCEDURE ["C"] HUlib_drawIText(VAR p: Prompt);
BEGIN
  IF p.on^ # 0 THEN HUlib_drawTextLine(p.row, 1) END
END HUlib_drawIText;

PROCEDURE ["C"] HUlib_eraseIText(VAR p: Prompt);
BEGIN
  IF (p.visible # 0) AND (p.on^ = 0) THEN p.row.dirty := 4 END;
  HUlib_eraseTextLine(p.row);
  p.visible := p.on^
END HUlib_eraseIText;

END HudText.
