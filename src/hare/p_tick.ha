// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type thinker = struct {
	prev: nullable *thinker,
	next: nullable *thinker,
	action: uintptr,
};

// Only view_z is read here. The C driver checks the player array stride.
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	actor: nullable *opaque, state: int, command: [16]u8,
	view_z: i32, stats: [49]int, message: uintptr,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};

let players: [4]player;
let playeringame: [4]int;
let consoleplayer: int;
let paused: int;
let netgame: int;
let menuactive: int;
let demoplayback: int;
@symbol("P_PlayerThink") fn player_think(p: *player) void;
@symbol("P_UpdateSpecials") fn update_specials() void;
@symbol("P_RespawnSpecials") fn respawn_specials() void;
@symbol("Z_Free") fn release(p: *opaque) void;

export let leveltime: int = 0;
export let thinkercap: thinker = thinker { ... };
def REMOVED: uintptr = ~(0: uintptr);

export @symbol("P_InitThinkers") fn init() void = {
	thinkercap.prev = &thinkercap;
	thinkercap.next = &thinkercap;
};

export @symbol("P_AddThinker") fn add(t: *thinker) void = {
	const tail = thinkercap.prev as *thinker;
	tail.next = t;
	t.prev = tail;
	t.next = &thinkercap;
	thinkercap.prev = t;
};

export @symbol("P_RemoveThinker") fn remove(t: *thinker) void = {
	t.action = REMOVED;
};

export @symbol("P_AllocateThinker") fn allocate(t: *thinker) void = { _ = t; };

export @symbol("P_RunThinkers") fn run() void = {
	let t = thinkercap.next as *thinker;
	for (t != &thinkercap) {
		if (t.action == REMOVED) {
			const next = t.next as *thinker;
			const prev = t.prev as *thinker;
			prev.next = next;
			next.prev = prev;
			release(t);
			t = next;
		} else {
			if (t.action != 0) {
				const think = t.action: *fn(t: *thinker) void;
				think(t);
			};
			// A callback can append a thinker to the current tail.
			t = t.next as *thinker;
		};
	};
};

export @symbol("P_Ticker") fn tick() void = {
	if (paused != 0) return;
	if (netgame == 0 && menuactive != 0 && demoplayback == 0 &&
			players[consoleplayer].view_z != 1) return;
	for (let i = 0z; i < len(players); i += 1) {
		if (playeringame[i] != 0) player_think(&players[i]);
	};
	run();
	update_specials();
	respawn_specials();
	leveltime += 1;
};
