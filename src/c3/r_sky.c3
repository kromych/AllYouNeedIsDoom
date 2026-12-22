// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::sky;

int skyflatnum @export("skyflatnum");
int skytexture @export("skytexture");
int skytexturemid @export("skytexturemid");

fn void init_sky_map() @export("R_InitSkyMap")
{
    skytexturemid = 100 << 16;
}
