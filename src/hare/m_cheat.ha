// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type cheat = struct {
	sequence: [25]u8,
	original_len: size,
	nparams: int,
	matched: size,
	read: int,
	params: [5]u8,
};

export @symbol("cht_CheckCheat") fn check(c: *cheat, key: u8) int = {
	let n = 0z;
	for (n < len(c.sequence) && c.sequence[n] != 0) n += 1;

	// Vanilla ignores shortened codes that take parameters.
	if (c.nparams > 0 && n < c.original_len) return 0;
	if (c.matched < n) {
		c.matched = if (key == c.sequence[c.matched]) c.matched + 1 else 0z;
		c.read = 0;
	} else if (c.read < c.nparams) {
		c.params[c.read] = key;
		c.read += 1;
	};
	if (c.matched < n || c.read < c.nparams) return 0;
	c.matched = 0;
	c.read = 0;
	return 1;
};

export @symbol("cht_GetParam") fn get_param(c: *cheat, dst: *[*]u8) void = {
	for (let i = 0; i < c.nparams; i += 1) dst[i] = c.params[i];
};
