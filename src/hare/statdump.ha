// Copyright (C) 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type player = struct {
	active: int, kills: int, items: int, secrets: int, time: int,
	frags: [4]int, score: int,
};
export type level = struct {
	episode: int, secret: int, last: int, next: int,
	kills: int, items: int, secrets: int, frags: int,
	par: int, local: int, players: [4]player,
};
let captures: [32]level = [level { ... }...];
let count = 0z;
@symbol("M_ParmExists") fn has_option(name: *[*]u8) int;

export @symbol("StatCopy") fn capture(stats: *level) void = {
	const key = "-statdump\0";
	if (has_option(*(&key: **[*]u8)) == 0 || count == len(captures)) return;
	captures[count] = *stats;
	count += 1;
};

export @symbol("DoomStatAt") fn at(index: uint) nullable *level = {
	if (index: size >= count) return null;
	return &captures[index];
};

// The pinned build captures levels in memory with text output disabled.
export @symbol("StatDump") fn dump() void = void;
