// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export let skyflatnum: int = 0;
export let skytexture: int = 0;
export let skytexturemid: i32 = 0;

export @symbol("R_InitSkyMap") fn init_sky_map() void = {
	skytexturemid = 100 << 16;
};
