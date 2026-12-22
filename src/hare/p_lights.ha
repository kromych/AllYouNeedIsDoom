// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// Sector lights share a thinker header. The save format distinguishes
// the field order of the flash and strobe records.
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	heights: [2]int, pictures: [2]i16, light: i16, special: i16,
	tag: i16, traversed: int, sound_target: nullable *opaque,
	blocks: [4]int, origin: origin, valid: int,
	things: nullable *opaque, action: nullable *opaque,
	count: int, lines: *[*]*opaque,
};
export type light = struct {
	prev: *opaque, next: *opaque, tick: uintptr, area: *sector,
};
export type fire = struct { base: light, count: int, max: int, min: int };
// Keep all five fields contiguous for the save archive. Embedding fire
// here would insert alignment padding after min on 64-bit targets.
export type flash = struct {
	base: light, count: int, max: int, min: int, bright: int, dark: int,
};
export type strobe = struct {
	base: light, count: int, min: int, max: int, dark: int, bright: int,
};
export type glow = struct { base: light, min: int, max: int, direction: int };

let sectors: *[*]sector;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *light;
@symbol("P_AddThinker") fn add(node: *light) void;
@symbol("P_Random") fn random() int;
@symbol("P_FindSectorFromLineTag") fn tagged(line: *opaque, after: int) int;
@symbol("P_FindMinSurroundingLight") fn darkest(s: *sector, value: int) int;
@symbol("getNextSector") fn neighbor(line: *opaque, s: *sector) nullable *sector;
def LEVEL_SPECIAL: int = 6;
def SLOW_DARK: int = 35;
def BRIGHT: int = 5;
def GLOW_STEP: int = 8;

fn attach(s: *sector, bytes: size, tick: uintptr) *light = {
	const l = zone(bytes: int, LEVEL_SPECIAL, null);
	add(l);
	l.area = s;
	l.tick = tick;
	s.special = 0;
	return l;
};

export @symbol("T_FireFlicker") fn flicker(f: *fire) void = {
	f.count -= 1;
	if (f.count != 0) return;
	const s = f.base.area;
	const amount = (random() & 3) * 16;
	const level = if ((s.light: int) - amount < f.min) f.min else f.max - amount;
	s.light = level: i16;
	f.count = 4;
};

export @symbol("P_SpawnFireFlicker") fn new_fire(s: *sector) void = {
	const f = attach(s, size(fire), &flicker: uintptr): *fire;
	f.max = s.light: int;
	f.min = darkest(s, f.max) + 16;
	f.count = 4;
};

export @symbol("T_LightFlash") fn blink(f: *flash) void = {
	f.count -= 1;
	if (f.count != 0) return;
	const s = f.base.area;
	const bright = (s.light: int) == f.max;
	s.light = (if (bright) f.min else f.max): i16;
	f.count = (random() & (if (bright) f.dark else f.bright)) + 1;
};

export @symbol("P_SpawnLightFlash") fn new_flash(s: *sector) void = {
	const f = attach(s, size(flash), &blink: uintptr): *flash;
	f.max = s.light: int;
	f.min = darkest(s, f.max);
	f.bright = 64;
	f.dark = 7;
	f.count = (random() & f.bright) + 1;
};

export @symbol("T_StrobeFlash") fn pulse(f: *strobe) void = {
	f.count -= 1;
	if (f.count != 0) return;
	const s = f.base.area;
	if ((s.light: int) == f.min) {
		s.light = f.max: i16;
		f.count = f.bright;
	} else {
		s.light = f.min: i16;
		f.count = f.dark;
	};
};

export @symbol("P_SpawnStrobeFlash") fn new_strobe(s: *sector, dark: int, sync: int) void = {
	const f = attach(s, size(strobe), &pulse: uintptr): *strobe;
	f.dark = dark;
	f.bright = BRIGHT;
	f.max = s.light: int;
	f.min = darkest(s, f.max);
	if (f.min == f.max) f.min = 0;
	f.count = if (sync != 0) 1 else (random() & 7) + 1;
};

export @symbol("T_Glow") fn breathe(g: *glow) void = {
	const s = g.base.area;
	const next = (s.light: int) + GLOW_STEP * g.direction;
	if ((g.direction < 0 && next <= g.min) || (g.direction > 0 && next >= g.max)) {
		g.direction = -g.direction;
	} else s.light = next: i16;
};

export @symbol("P_SpawnGlowingLight") fn new_glow(s: *sector) void = {
	const g = attach(s, size(glow), &breathe: uintptr): *glow;
	g.max = s.light: int;
	g.min = darkest(s, g.max);
	g.direction = -1;
};

export @symbol("EV_StartLightStrobing") fn start(line: *opaque) void = {
	for (let i = tagged(line, -1); i >= 0; i = tagged(line, i)) {
		const s = &sectors[i];
		if (s.action == null) new_strobe(s, SLOW_DARK, 0);
	};
};

export @symbol("EV_TurnTagLightsOff") fn lights_off(line: *opaque) void = {
	for (let i = tagged(line, -1); i >= 0; i = tagged(line, i)) {
		const s = &sectors[i];
		s.light = darkest(s, s.light: int): i16;
	};
};

export @symbol("EV_LightTurnOn") fn lights_on(line: *opaque, level: int) void = {
	for (let i = tagged(line, -1); i >= 0; i = tagged(line, i)) {
		const s = &sectors[i];
		// The first nonzero maximum carries over to subsequent sectors.
		if (level == 0) {
			for (let j = 0; j < s.count; j += 1) {
				const other = neighbor(s.lines[j], s);
				if (other == null) continue;
				const n = other as *sector;
				if ((n.light: int) > level) level = n.light: int;
			};
		};
		s.light = level: i16;
	};
};
