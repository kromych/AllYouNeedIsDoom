// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def FRACBITS: i64 = 16;

export @symbol("FixedMul") fn mul(a: i32, b: i32) i32 = {
	const product = (a: i64) * (b: i64);
	return (product >> FRACBITS): i32;
};

fn magnitude(x: i64) i64 = if (x < 0) -x else x;

export @symbol("FixedDiv") fn div(a: i32, b: i32) i32 = {
	if ((magnitude(a: i64) >> 14) >= magnitude(b: i64)) {
		return if ((a ^ b) < 0) -2147483648 else 2147483647;
	};
	return (((a: i64) << FRACBITS) / (b: i64)): i32;
};
