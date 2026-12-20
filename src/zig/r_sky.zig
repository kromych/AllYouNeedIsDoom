// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export var skyflatnum: i32 = 0;
export var skytexture: i32 = 0;
export var skytexturemid: i32 = 0;

export fn R_InitSkyMap() void {
    skytexturemid = 100 << 16;
}
