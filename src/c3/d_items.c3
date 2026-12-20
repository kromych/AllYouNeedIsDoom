// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::items;

enum Ammo : int { CLIP, SHELL, CELL, ROCKET, COUNT, UNLIMITED }
struct Weapon { Ammo ammo; int up, down, ready, attack, flash; }

// Indexed by weapontype_t. State numbers follow info.h.
Weapon[9] weapons @export("weaponinfo") = {
    { UNLIMITED,  4,  3,  2,  5,  0 }, // fist
    { CLIP,      12, 11, 10, 13, 17 }, // pistol
    { SHELL,     20, 19, 18, 21, 30 }, // shotgun
    { CLIP,      51, 50, 49, 52, 55 }, // chaingun
    { ROCKET,    59, 58, 57, 60, 63 }, // launcher
    { CELL,      76, 75, 74, 77, 79 }, // plasma
    { CELL,      83, 82, 81, 84, 88 }, // BFG
    { UNLIMITED, 70, 69, 67, 71,  0 }, // chainsaw
    { SHELL,     34, 33, 32, 35, 47 }, // super shotgun
};
