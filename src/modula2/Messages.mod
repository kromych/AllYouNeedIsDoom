(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Messages;
FROM SYSTEM IMPORT ADR;
FROM MessageTable IMPORT SetQuitMessage;

TYPE Text = ARRAY [0..79] OF CHAR;
VAR first, second: ARRAY [0..7] OF Text;
    i: INTEGER;

(* A vertical bar marks a line break in the menu. *)
PROCEDURE Install(game, index: INTEGER; VAR text: Text);
VAR j: INTEGER;
BEGIN
  j := 0;
  WHILE text[j] # 0C DO
    IF text[j] = "|" THEN text[j] := CHR(10) END;
    INC(j)
  END;
  SetQuitMessage(game, index, ADR(text))
END Install;

BEGIN
  first[0] := "are you sure you want to|quit this great game?";
  first[1] := "please don't leave, there's more|demons to toast!";
  first[2] := "let's beat it -- this is turning|into a bloodbath!";
  first[3] := "i wouldn't leave if i were you.|dos is much worse.";
  first[4] := "you're trying to say you like dos|better than me, right?";
  first[5] := "don't leave yet -- there's a|demon around that corner!";
  first[6] := "ya know, next time you come in here|i'm gonna toast ya.";
  first[7] := "go ahead and leave. see if i care.";
  second[0] := first[0];
  second[1] := "you want to quit?|then, thou hast lost an eighth!";
  second[2] := "don't go now, there's a |dimensional shambler waiting|at the dos prompt!";
  second[3] := "get outta here and go back|to your boring programs.";
  second[4] := "if i were your boss, i'd | deathmatch ya in a minute!";
  second[5] := "look, bud. you leave now|and you forfeit your body count!";
  second[6] := "just leave. when you come|back, i'll be waiting with a bat.";
  second[7] := "you're lucky i don't smack|you for thinking about leaving.";
  FOR i := 0 TO 7 DO
    Install(1, i, first[i]);
    Install(2, i, second[i])
  END
END Messages.
