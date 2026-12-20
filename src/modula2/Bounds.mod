(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Bounds;


PROCEDURE ["C"] M_ClearBox(VAR box: Box);
BEGIN
  box.top := MIN(INTEGER);
  box.right := MIN(INTEGER);
  box.bottom := MAX(INTEGER);
  box.left := MAX(INTEGER)
END M_ClearBox;

PROCEDURE ["C"] M_AddToBox(VAR box: Box; x, y: INTEGER);
BEGIN
  WITH box DO
    IF x < left THEN left := x
    ELSIF x > right THEN right := x
    END;
    IF y < bottom THEN bottom := y
    ELSIF y > top THEN top := y
    END
  END
END M_AddToBox;

END Bounds.
