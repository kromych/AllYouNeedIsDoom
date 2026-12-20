// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type box = struct {
	top: i32,
	bottom: i32,
	left: i32,
	right: i32,
};

export @symbol("M_ClearBox") fn clear(b: *box) void = {
	*b = box {
		top = -2147483648, bottom = 2147483647,
		left = 2147483647, right = -2147483648,
	};
};

export @symbol("M_AddToBox") fn add(b: *box, x: i32, y: i32) void = {
	if (x < b.left) {
		b.left = x;
	} else if (x > b.right) {
		b.right = x;
	};
	if (y < b.bottom) {
		b.bottom = y;
	} else if (y > b.top) {
		b.top = y;
	};
};
