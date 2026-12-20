// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Ammo = enum(c_int) { clip, shell, cell, rocket, unlimited = 5 };
const Weapon = extern struct {
    ammo: Ammo,
    up: i32,
    down: i32,
    ready: i32,
    attack: i32,
    flash: i32,
};

// Indexed by weapontype_t. State numbers follow info.h.
export var weaponinfo = [9]Weapon{
    .{ .ammo = .unlimited, .up = 4, .down = 3, .ready = 2, .attack = 5, .flash = 0 },
    .{ .ammo = .clip, .up = 12, .down = 11, .ready = 10, .attack = 13, .flash = 17 },
    .{ .ammo = .shell, .up = 20, .down = 19, .ready = 18, .attack = 21, .flash = 30 },
    .{ .ammo = .clip, .up = 51, .down = 50, .ready = 49, .attack = 52, .flash = 55 },
    .{ .ammo = .rocket, .up = 59, .down = 58, .ready = 57, .attack = 60, .flash = 63 },
    .{ .ammo = .cell, .up = 76, .down = 75, .ready = 74, .attack = 77, .flash = 79 },
    .{ .ammo = .cell, .up = 83, .down = 82, .ready = 81, .attack = 84, .flash = 88 },
    .{ .ammo = .unlimited, .up = 70, .down = 69, .ready = 67, .attack = 71, .flash = 0 },
    .{ .ammo = .shell, .up = 34, .down = 33, .ready = 32, .attack = 35, .flash = 47 },
};
