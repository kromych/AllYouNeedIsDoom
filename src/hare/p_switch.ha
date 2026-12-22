// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type line = struct {
	vertices: [2]*opaque, dx: int, dy: int, flags: i16, special: i16,
	tag: i16, side: [2]i16, bounds: [4]int, slope: int, front: *sector,
};
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	heights: [2]int, data: [5]i16, heard: int, target: uintptr, bounds: [4]int, origin: origin,
};
type side = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16, area: *sector };
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: uintptr, motion: [9]int,
	stats: uintptr, tics: int, state: uintptr, status: [4]int, target: uintptr,
	reaction: [2]int, player: nullable *opaque,
};
export type button = struct {
	wall: nullable *line, where: int, texture: int, time: int, origin: nullable *opaque,
};
export let buttonlist: [16]button = [button { ... }...];
export let switchlist: [100]int = [0...];
export let numswitches: int = 0;
let sides: *[*]side;
let gamemode: int;
@symbol("R_TextureNumForName") fn texture(s: *[*]u8) int;
@symbol("S_StartSound") fn sound(origin: nullable *opaque, id: int) void;
@symbol("I_Error") fn fail(s: *[*]u8, ...) never;
@symbol("EV_VerticalDoor") fn manual(w: *line, actor: *actor) void;
@symbol("EV_DoDoor") fn door(w: *line, kind: int) int;
@symbol("EV_DoLockedDoor") fn locked(w: *line, kind: int, actor: *actor) int;
@symbol("EV_DoFloor") fn floor(w: *line, kind: int) int;
@symbol("EV_DoCeiling") fn ceiling(w: *line, kind: int) int;
@symbol("EV_DoPlat") fn lift(w: *line, kind: int, amount: int) int;
@symbol("EV_BuildStairs") fn stairs(w: *line, kind: int) int;
@symbol("EV_DoDonut") fn donut(w: *line) int;
@symbol("EV_LightTurnOn") fn light(w: *line, level: int) void;
@symbol("G_ExitLevel") fn leave() void;
@symbol("G_SecretExitLevel") fn secret_exit() void;

export @symbol("P_InitSwitchList") fn init() void = {
	const names: [40]str = [
		"BRCOM", "BRN1", "BRN2", "BRNGN", "BROWN", "COMM", "COMP", "DIRT",
		"EXIT", "GRAY", "GRAY1", "METAL", "PIPE", "SLAD", "STARG", "STON1",
		"STON2", "STONE", "STRTN",
		"BLUE", "CMT", "GARG", "GSTON", "HOT", "LION", "SATYR", "SKIN", "VINE", "WOOD",
		"PANEL", "ROCK", "MET2", "WDMET", "BRIK", "MOD1", "ZIM", "STON6", "TEK", "MARB", "SKULL",
	];
	numswitches = switch (gamemode) {
	case 2 => yield 40;
	case 1, 3 => yield 29;
	case => yield 19;
	};
	for (let i = 0; i < numswitches; i += 1) {
		let name: [9]u8 = [83, 87, 49, 0...];
		const suffix = names[i];
		const src = *(&suffix: **[*]u8);
		for (let j = 0z; j < len(suffix); j += 1) name[j+3] = src[j];
		switchlist[2*i] = texture(&name);
		name[2] = 50;
		switchlist[2*i+1] = texture(&name);
	};
	switchlist[2*numswitches] = -1;
};

export @symbol("P_StartButton") fn start(w: *line, where: int, image: int, time: int) void = {
	let available: nullable *button = null;
	for (let i = 0z; i < len(buttonlist); i += 1) {
		const b = &buttonlist[i];
		if (b.time != 0 && b.wall == w) return;
		if (b.time == 0 && available == null) available = b;
	};
	if (available == null) {
		const msg = "P_StartButton: no button slots left!\0";
		fail(*(&msg: **[*]u8));
	};
	const b = available as *button;
	*b = button { wall = w, where = where, texture = image, time = time, origin = &w.front.origin };
};

export @symbol("P_ChangeSwitchTexture") fn change(w: *line, again: int) void = {
	if (again == 0) w.special = 0;
	const s = &sides[w.side[0]];
	const parts: [3]*i16 = [&s.top, &s.middle, &s.bottom];
	for (let i = 0; i < 2*numswitches; i += 1) {
		for (let j = 0; j < 3; j += 1) {
			if ((*parts[j]: int) != switchlist[i]) continue;
			sound(buttonlist[0].origin, if (w.special == 11) 24 else 23);
			*parts[j] = switchlist[i ^ 1]: i16;
			if (again != 0) start(w, j, switchlist[i], 35);
			return;
		};
	};
};

fn reusable(code: int) int = {
	switch (code) {
	case 42, 43, 45, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 99,
			114, 115, 116, 123, 132, 134, 136, 138, 139 => return 1;
	case => return 0;
	};
};

export @symbol("P_UseSpecialLine") fn use_line(a: *actor, w: *line, from: int) int = {
	const code = w.special: int;
	if (from != 0 && code != 124) return 0;
	if (a.player == null) {
		if (w.flags & 32 != 0) return 0;
		if (code != 1 && (code < 32 || code > 34)) return 0;
	};

	// Paired codes trigger the same action from a switch or a timed button.
	let ok = 0;
	switch (code) {
	case 1, 26, 27, 28, 31, 32, 33, 34, 117, 118 => manual(w, a);
	case 7 => ok = stairs(w, 0);
	case 127 => ok = stairs(w, 1);
	case 9 => ok = donut(w);
	case 11, 51 =>
		change(w, 0);
		if (code == 11) leave() else secret_exit();
	case 14, 67 => ok = lift(w, 2, 32);
	case 15, 66 => ok = lift(w, 2, 24);
	case 20, 68 => ok = lift(w, 3, 0);
	case 21, 62 => ok = lift(w, 1, reusable(code));
	case 122, 123 => ok = lift(w, 4, 0);
	case 18, 69 => ok = floor(w, 4);
	case 23, 60 => ok = floor(w, 1);
	case 71, 70 => ok = floor(w, 2);
	case 55, 65 => ok = floor(w, 9);
	case 101, 64 => ok = floor(w, 3);
	case 102, 45 => ok = floor(w, 0);
	case 131, 132 => ok = floor(w, 10);
	case 140 => ok = floor(w, 12);
	case 41, 43 => ok = ceiling(w, 0);
	case 49 => ok = ceiling(w, 3);
	case 29, 63 => ok = door(w, 0);
	case 50, 42 => ok = door(w, 2);
	case 103, 61 => ok = door(w, 3);
	case 111, 114 => ok = door(w, 5);
	case 112, 115 => ok = door(w, 6);
	case 113, 116 => ok = door(w, 7);
	case 99, 133, 134, 135, 136, 137 => ok = locked(w, 6, a);
	case 138, 139 =>
		light(w, if (code == 138) 255 else 35);
		ok = 1;
	case => void;
	};
	if (ok != 0) change(w, reusable(code));
	return 1;
};
