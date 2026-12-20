// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type ammo = enum int { CLIP, SHELL, CELL, ROCKET, NONE = 5 };
export type weapon = struct {
	fuel: ammo, up: int, down: int, ready: int, attack: int, flash: int,
};

// Order follows weapontype_t. The numbers index the state table in info.c.
export let weaponinfo: [9]weapon = [
	weapon { fuel = ammo::NONE, up = 4, down = 3, ready = 2, attack = 5, flash = 0 },
	weapon { fuel = ammo::CLIP, up = 12, down = 11, ready = 10, attack = 13, flash = 17 },
	weapon { fuel = ammo::SHELL, up = 20, down = 19, ready = 18, attack = 21, flash = 30 },
	weapon { fuel = ammo::CLIP, up = 51, down = 50, ready = 49, attack = 52, flash = 55 },
	weapon { fuel = ammo::ROCKET, up = 59, down = 58, ready = 57, attack = 60, flash = 63 },
	weapon { fuel = ammo::CELL, up = 76, down = 75, ready = 74, attack = 77, flash = 79 },
	weapon { fuel = ammo::CELL, up = 83, down = 82, ready = 81, attack = 84, flash = 88 },
	weapon { fuel = ammo::NONE, up = 70, down = 69, ready = 67, attack = 71, flash = 0 },
	weapon { fuel = ammo::SHELL, up = 34, down = 33, ready = 32, attack = 35, flash = 47 },
];
