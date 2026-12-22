// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def CEILING: int = 1;
def LEVEL_SPECIAL: int = 6;
def STOP: int = 19;
def STONE: int = 22;
def TWO_SIDED: i16 = 4;

export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, picture: i16, ceiling_pic: i16,
	light: i16, special: i16, tag: i16, traversed: int,
	target: nullable *opaque, blocks: [4]int, origin: origin,
	valid: int, things: nullable *opaque, action: nullable *opaque,
	count: int, lines: *[*]*line,
};
export type line = struct {
	vertices: [2]uintptr, dx: int, dy: int, flags: i16, special: i16,
	tag: i16, sides: [2]i16, bounds: [4]int, slope: int,
	front: *sector, back: nullable *sector,
};
type side = struct { offsets: [2]int, top: i16, bottom: i16, middle: i16, area: *sector };
export type result = enum int { MOVING, CRUSHED, PAST };
export type motion = enum int {
	LOWER, LOWEST, QUICK_DOWN, RAISE, NEAREST, TEXTURE, REPLACE,
	STEP, COPY, CRUSH, QUICK_UP, DONUT, LARGE,
};
export type floor = struct {
	prev: *opaque, next: *opaque, tick: uintptr, kind: motion, crush: int,
	area: *sector, direction: int, special: int, picture: i16, dest: int, speed: int,
};
let sectors: *[*]sector;
let leveltime: int;
let textureheight: *[*]int;
@symbol("P_AddThinker") fn add(f: *floor) void;
@symbol("P_RemoveThinker") fn remove(f: *floor) void;
@symbol("P_ChangeSector") fn adjust(s: *sector, crush: int) int;
@symbol("P_FindSectorFromLineTag") fn tagged(w: *line, after: int) int;
@symbol("P_FindLowestCeilingSurrounding") fn ceiling(s: *sector) int;
@symbol("P_FindHighestFloorSurrounding") fn highest(s: *sector) int;
@symbol("P_FindLowestFloorSurrounding") fn lowest(s: *sector) int;
@symbol("P_FindNextHighestFloor") fn nearest(s: *sector, start: int) int;
@symbol("getSide") fn face(area: int, wall: int, which: int) *side;
@symbol("twoSided") fn paired(area: int, wall: int) int;
@symbol("S_StartSound") fn sound(origin: *opaque, id: int) void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *floor;

export @symbol("T_MovePlane") fn move(s: *sector, speed: int, dest: int,
		crush: int, plane: int, direction: int) result = {
	const height = if (plane == CEILING) &s.ceiling else &s.floor;
	const old = *height;
	const next = old + direction * speed;
	const past = if (direction < 0) next < dest else next > dest;
	*height = if (past) dest else next;
	const blocked = adjust(s, crush) != 0;
	// Vanilla retries an overshoot, even when the retry cannot fit.
	if (blocked && (past || plane != CEILING || direction < 0)) {
		if (past || crush == 0 || (plane != CEILING && direction < 0)) {
			*height = old;
			adjust(s, crush);
		};
		if (!past) return result::CRUSHED;
	};
	return if (past) result::PAST else result::MOVING;
};

export @symbol("T_MoveFloor") fn tick(f: *floor) void = {
	const s = f.area;
	const state = move(s, f.speed, f.dest, f.crush, 0, f.direction);
	if ((leveltime & 7) == 0) sound(&s.origin, STONE);
	if (state != result::PAST) return;
	s.action = null;
	if ((f.direction == 1 && f.kind == motion::DONUT) ||
			(f.direction == -1 && f.kind == motion::REPLACE)) {
		s.special = f.special: i16;
		s.picture = f.picture;
	};
	remove(f);
	sound(&s.origin, STOP);
};

fn attach(s: *sector) *floor = {
	const f = zone(size(floor): int, LEVEL_SPECIAL, null);
	add(f);
	s.action = f;
	f.tick = &tick: uintptr;
	f.area = s;
	f.direction = 1;
	return f;
};

fn shortest(i: int, count: int) int = {
	let height = 0x7fffffff;
	for (let j = 0; j < count; j += 1) {
		if (paired(i, j) == 0) continue;
		for (let k = 0; k < 2; k += 1) {
			const texture = face(i, j, k).bottom;
			if (texture >= 0 && textureheight[texture] < height)
				height = textureheight[texture];
		};
	};
	return height;
};

fn replacement(i: int, f: *floor) void = {
	let s = f.area;
	f.picture = s.picture;
	// The original also uses the last neighbor's line count as the bound.
	for (let j = 0; j < s.count; j += 1) {
		if (paired(i, j) == 0) continue;
		const first = face(i, j, 0).area;
		s = if (first == f.area) face(i, j, 1).area else first;
		if (s.floor != f.dest) continue;
		f.picture = s.picture;
		f.special = s.special: int;
		return;
	};
};

export @symbol("EV_DoFloor") fn start(w: *line, kind: motion) int = {
	let added = 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		const s = &sectors[i];
		if (s.action != null) continue;
		const f = attach(s);
		f.kind = kind;
		f.crush = 0;
		f.speed = UNIT;
		switch (kind) {
		case motion::LOWER, motion::QUICK_DOWN =>
			f.direction = -1;
			f.dest = highest(s);
			if (kind == motion::QUICK_DOWN) {
				f.speed *= 4;
				if (f.dest != s.floor) f.dest += 8 * UNIT;
			};
		case motion::LOWEST, motion::REPLACE =>
			f.direction = -1;
			f.dest = lowest(s);
			if (kind == motion::REPLACE) replacement(i, f);
		case motion::RAISE, motion::CRUSH =>
			f.dest = ceiling(s);
			if (f.dest > s.ceiling) f.dest = s.ceiling;
			if (kind == motion::CRUSH) {
				f.crush = 1;
				f.dest -= 8 * UNIT;
			};
		case motion::QUICK_UP, motion::NEAREST =>
			f.dest = nearest(s, s.floor);
			if (kind == motion::QUICK_UP) f.speed *= 4;
		case motion::STEP, motion::COPY =>
			f.dest = s.floor + 24 * UNIT;
			if (kind == motion::COPY) {
				s.picture = w.front.picture;
				s.special = w.front.special;
			};
		case motion::LARGE => f.dest = s.floor + 512 * UNIT;
		case motion::TEXTURE => f.dest = s.floor + shortest(i, s.count);
		case motion::DONUT => void; // initialized separately by EV_DoDonut
		};
		added = 1;
	};
	return added;
};

export @symbol("EV_BuildStairs") fn stairs(w: *line, fast: int) int = {
	const speed = if (fast == 0) UNIT / 4 else UNIT * 4;
	const step = if (fast == 0) 8 * UNIT else 16 * UNIT;
	let added = 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		let s = &sectors[i];
		if (s.action != null) continue;
		added = 1;
		const texture = s.picture;
		let height = s.floor + step;
		for (true) {
			const f = attach(s);
			f.speed = speed;
			f.dest = height;
			let next: nullable *sector = null;
			for (let j = 0; j < s.count; j += 1) {
				const edge = s.lines[j];
				if ((edge.flags & TWO_SIDED) == 0 || edge.front != s) continue;
				const back = edge.back as *sector;
				if (back.picture != texture) continue;
				height += step;
				if (back.action == null) {
					next = back;
					break;
				};
			};
			if (next == null) break;
			s = next as *sector;
			i = (((s: uintptr) - (sectors: uintptr)) / (size(sector): uintptr)): int;
		};
	};
	return added;
};
