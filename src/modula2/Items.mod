(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Items;
FROM ItemTable IMPORT Weapon, Weapons, Table, WeaponTable;
CONST Clip = 0; Shell = 1; Cell = 2; Rocket = 3; Unlimited = 5;
VAR items: Table;
BEGIN
  (* State numbers follow info.h. The chainsaw has two idle frames. *)
  items := WeaponTable();
  items^ := Weapons{
    Weapon{Unlimited,  4,  3,  2,  5,  0},  (* fist *)
    Weapon{Clip,      12, 11, 10, 13, 17},  (* pistol *)
    Weapon{Shell,     20, 19, 18, 21, 30},  (* shotgun *)
    Weapon{Clip,      51, 50, 49, 52, 55},  (* chaingun *)
    Weapon{Rocket,    59, 58, 57, 60, 63},  (* launcher *)
    Weapon{Cell,      76, 75, 74, 77, 79},  (* plasma *)
    Weapon{Cell,      83, 82, 81, 84, 88},  (* BFG *)
    Weapon{Unlimited, 70, 69, 67, 71,  0},  (* chainsaw *)
    Weapon{Shell,     34, 33, 32, 35, 47}   (* super shotgun *)
  }
END Items.
