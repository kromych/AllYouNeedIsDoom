// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def SHIFT: int = 23; // 128 map units per block
def NOSECTOR: int = 8;
def NOBLOCKMAP: int = 16;

export type vertex = struct { x: int, y: int };
export type ray = struct { x: int, y: int, dx: int, dy: int };
export type box = struct { top: int, bottom: int, left: int, right: int };
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, data: [5]i16, heard: int, target: uintptr,
	bounds: [4]int, origin: origin, valid: int, things: nullable *actor,
};
export type line = struct {
	a: *vertex, b: *vertex, dx: int, dy: int,
	flags: i16, special: i16, tag: i16, sides: [2]i16,
	bounds: box, slope: int, front: *sector, back: nullable *sector,
	valid: int, data: nullable *opaque,
};
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int,
	snext: nullable *actor, sprev: nullable *actor,
	angle: uint, sprite: int, frame: int,
	bnext: nullable *actor, bprev: nullable *actor, leaf: **sector,
	floor: int, ceiling: int, radius: int, height: int, motion: [5]int,
	stats: uintptr, tics: int, state: uintptr, flags: int,
};
export type hit = struct { frac: int, wall: int, obj: nullable *opaque };

@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("FixedDiv") fn divide(a: int, b: int) int;
@symbol("R_PointInSubsector") fn leaf(x: int, y: int) **sector;
let bmaporgx: int;
let bmaporgy: int;
let bmapwidth: int;
let bmapheight: int;
let blocklinks: *[*]nullable *actor;
let blockmap: *[*]i16;
let blockmaplump: *[*]i16;
let lines: *[*]line;
let validcount: int;
let bulletslope: int;
let playerstarts: [20]i16;

export let opentop: int = 0;
export let openbottom: int = 0;
export let openrange: int = 0;
export let lowfloor: int = 0;
export let trace: ray = ray { ... };
export let intercepts: [189]hit = [hit { ... }...];
export let intercept_p: nullable *hit = null;
export let earlyout: int = 0;
export let ptflags: int = 0;

fn abs(x: int) int = if (x < 0) -x else x;
fn bit(b: bool) int = if (b) 1 else 0;
export @symbol("P_AproxDistance") fn distance(dx: int, dy: int) int = {
	const x = abs(dx), y = abs(dy);
	const short = if (x < y) x else y;
	return x + y - (short >> 1);
};

export @symbol("P_MakeDivline") fn make(w: *line, d: *ray) void = {
	*d = ray { x = w.a.x, y = w.a.y, dx = w.dx, dy = w.dy };
};

fn classify(x: int, y: int, d: *ray, partition: bool) int = {
	if (d.dx == 0) return bit(if (x <= d.x) d.dy > 0 else d.dy < 0);
	if (d.dy == 0) return bit(if (y <= d.y) d.dx < 0 else d.dx > 0);
	const a = x - d.x, b = y - d.y;
	if (!partition) return bit(mul(b, d.dx >> 16) >= mul(d.dy >> 16, a));
	if ((d.dy ^ d.dx ^ a ^ b) < 0) return bit((d.dy ^ a) < 0);
	return bit(mul(b >> 8, d.dx >> 8) >= mul(d.dy >> 8, a >> 8));
};

export @symbol("P_PointOnLineSide") fn side(x: int, y: int, w: *line) int = {
	let d = ray { ... };
	make(w, &d);
	return classify(x, y, &d, false);
};
export @symbol("P_PointOnDivlineSide") fn partition_side(x: int, y: int, d: *ray) int =
	classify(x, y, d, true);

export @symbol("P_BoxOnLineSide") fn box_side(b: *box, w: *line) int = {
	let a = 0, z = 0;
	switch (w.slope) {
	case 0 =>
		a = bit(b.top > w.a.y) ^ bit(w.dx < 0);
		z = bit(b.bottom > w.a.y) ^ bit(w.dx < 0);
	case 1 =>
		a = bit(b.right < w.a.x) ^ bit(w.dy < 0);
		z = bit(b.left < w.a.x) ^ bit(w.dy < 0);
	case 2 =>
		a = side(b.left, b.top, w);
		z = side(b.right, b.bottom, w);
	case 3 =>
		a = side(b.right, b.top, w);
		z = side(b.left, b.bottom, w);
	case => void;
	};
	return if (a == z) a else -1;
};

export @symbol("P_InterceptVector") fn fraction(path: *ray, edge: *ray) int = {
	const den = mul(edge.dy >> 8, path.dx) - mul(edge.dx >> 8, path.dy);
	if (den == 0) return 0;
	const num = mul((edge.x - path.x) >> 8, edge.dy) + mul((path.y - edge.y) >> 8, edge.dx);
	return divide(num, den);
};

export @symbol("P_LineOpening") fn opening(w: *line) void = {
	if (w.sides[1] == -1) {
		openrange = 0;
		return;
	};
	const a = w.front, b = w.back as *sector;
	opentop = if (a.ceiling < b.ceiling) a.ceiling else b.ceiling;
	openbottom = if (a.floor > b.floor) a.floor else b.floor;
	lowfloor = if (a.floor < b.floor) a.floor else b.floor;
	openrange = opentop - openbottom;
};

fn block(x: int, y: int) int = {
	if (x < 0 || y < 0 || x >= bmapwidth || y >= bmapheight) return -1;
	return y*bmapwidth + x;
};
fn location(a: *actor) int =
	block((a.x - bmaporgx) >> SHIFT, (a.y - bmaporgy) >> SHIFT);

export @symbol("P_UnsetThingPosition") fn unlink(a: *actor) void = {
	if (a.flags & NOSECTOR == 0) {
		if (a.snext != null) (a.snext as *actor).sprev = a.sprev;
		if (a.sprev != null) (a.sprev as *actor).snext = a.snext
		else (*a.leaf).things = a.snext;
	};
	if (a.flags & NOBLOCKMAP == 0) {
		if (a.bnext != null) (a.bnext as *actor).bprev = a.bprev;
		if (a.bprev != null) (a.bprev as *actor).bnext = a.bnext
		else {
			const i = location(a);
			if (i >= 0) blocklinks[i] = a.bnext;
		};
	};
};

export @symbol("P_SetThingPosition") fn link(a: *actor) void = {
	a.leaf = leaf(a.x, a.y);
	if (a.flags & NOSECTOR == 0) {
		const s = *a.leaf;
		a.sprev = null;
		a.snext = s.things;
		if (a.snext != null) (a.snext as *actor).sprev = a;
		s.things = a;
	};
	if (a.flags & NOBLOCKMAP == 0) {
		const i = location(a);
		a.bprev = null;
		a.bnext = null;
		if (i < 0) return;
		a.bnext = blocklinks[i];
		if (a.bnext != null) (a.bnext as *actor).bprev = a;
		blocklinks[i] = a;
	};
};

export @symbol("P_BlockLinesIterator") fn walls(x: int, y: int, visit: *fn(w: *line) int) int = {
	const i = block(x, y);
	if (i < 0) return 1;
	for (let j = blockmap[i]: int; blockmaplump[j] != -1; j += 1) {
		const w = &lines[blockmaplump[j]];
		if (w.valid == validcount) continue;
		w.valid = validcount;
		if (visit(w) == 0) return 0;
	};
	return 1;
};

export @symbol("P_BlockThingsIterator") fn things(x: int, y: int, visit: *fn(a: *actor) int) int = {
	const i = block(x, y);
	if (i < 0) return 1;
	let next = blocklinks[i];
	for (next != null) {
		const a = next as *actor;
		if (visit(a) == 0) return 0;
		next = a.bnext;
	};
	return 1;
};

// A DOS intercept occupied three words. Reproduce the original effects on
// game variables explicitly, without writing past the extended hit array.
fn legacy_word(index: int, value: int) void = {
	switch (index) {
	case 3 => lowfloor = value;
	case 4 => openbottom = value;
	case 5 => opentop = value;
	case 6 => openrange = value;
	case 40 => bulletslope = value;
	case 55 => bmapwidth = value;
	case 57 => bmaporgx = value;
	case 58 => bmaporgy = value;
	case 60 => bmapheight = value;
	case =>
		if (index < 44 || index >= 54) return;
		const i = 2*(index-44);
		playerstarts[i] = value: i16;
		playerstarts[i+1] = (value >> 16): i16;
	};
};

fn count() int =
	(((intercept_p: uintptr) - (&intercepts[0]: uintptr)) / (size(hit): uintptr)): int;

fn record(frac: int, wall: int, obj: *opaque) int = {
	if (frac < 0) return 1;
	const i = count();
	if (i >= 189) return 0;
	intercepts[i] = hit { frac = frac, wall = wall, obj = obj };
	if (i > 128) {
		const base_word = 3*(i-129);
		legacy_word(base_word, frac);
		legacy_word(base_word+1, wall);
		legacy_word(base_word+2, obj: uintptr: int);
	};
	intercept_p = ((&intercepts[i]: uintptr) + (size(hit): uintptr)): *hit;
	return 1;
};

export @symbol("PIT_AddLineIntercepts") fn add_wall(w: *line) int = {
	let a = 0, b = 0;
	if (trace.dx > 16*UNIT || trace.dx < -16*UNIT ||
			trace.dy > 16*UNIT || trace.dy < -16*UNIT) {
		a = partition_side(w.a.x, w.a.y, &trace);
		b = partition_side(w.b.x, w.b.y, &trace);
	} else {
		a = side(trace.x, trace.y, w);
		b = side(trace.x + trace.dx, trace.y + trace.dy, w);
	};
	if (a == b) return 1;
	let edge = ray { ... };
	make(w, &edge);
	const frac = fraction(&trace, &edge);
	if (earlyout != 0 && frac >= 0 && frac < UNIT && w.back == null) return 0;
	return record(frac, 1, w);
};

export @symbol("PIT_AddThingIntercepts") fn add_actor(a: *actor) int = {
	const r = a.radius;
	const h = if ((trace.dx ^ trace.dy) > 0) r else -r;
	let edge = ray { x = a.x-r, y = a.y+h, dx = 2*r, dy = -2*h };
	if (partition_side(edge.x, edge.y, &trace) ==
			partition_side(a.x+r, a.y-h, &trace)) return 1;
	return record(fraction(&trace, &edge), 0, a);
};

export @symbol("P_TraverseIntercepts") fn walk(visit: *fn(h: *hit) int, limit: int) int = {
	const n = count();
	for (let left = n; left > 0; left -= 1) {
		let best = 2147483647, chosen = 0;
		for (let i = 0; i < n; i += 1) {
			if (intercepts[i].frac < best) {
				best = intercepts[i].frac;
				chosen = i;
			};
		};
		if (best > limit || best == 2147483647) return 1;
		if (visit(&intercepts[chosen]) == 0) return 0;
		intercepts[chosen].frac = 2147483647;
	};
	return 1;
};

type axis = struct { step: int, crossing: int, delta: int };
fn crossings(x: int, y: int, end: int, dy: int) axis = {
	const first = x >> SHIFT, last = end >> SHIFT;
	let partial = UNIT;
	let step = 0, delta = 256*UNIT;
	if (first != last) {
		partial = (x >> 7) & (UNIT-1);
		step = if (last > first) 1 else -1;
		if (step == 1) partial = UNIT-partial;
		delta = divide(dy, abs(end-x));
	};
	return axis { step = step, crossing = (y >> 7) + mul(partial, delta), delta = delta };
};

export @symbol("P_PathTraverse") fn traverse(x: int, y: int, x2: int, y2: int,
		flags: int, visit: *fn(h: *hit) int) int = {
	earlyout = flags & 4;
	validcount += 1;
	intercept_p = &intercepts[0];
	// Move an exact grid start one map unit into the first cell.
	if (((x - bmaporgx) & (128*UNIT-1)) == 0) x += UNIT;
	if (((y - bmaporgy) & (128*UNIT-1)) == 0) y += UNIT;
	trace = ray { x = x, y = y, dx = x2-x, dy = y2-y };
	x -= bmaporgx;
	y -= bmaporgy;
	x2 -= bmaporgx;
	y2 -= bmaporgy;
	let cx = x >> SHIFT, cy = y >> SHIFT;
	const endx = x2 >> SHIFT, endy = y2 >> SHIFT;
	let across = crossings(x, y, x2, trace.dy);
	let down = crossings(y, x, y2, trace.dx);
	for (let i = 0; i < 64; i += 1) {
		if ((flags & 1) != 0 && walls(cx, cy, &add_wall) == 0) return 0;
		if ((flags & 2) != 0 && things(cx, cy, &add_actor) == 0) return 0;
		if (cx == endx && cy == endy) break;
		if ((across.crossing >> 16) == cy) {
			across.crossing += across.delta;
			cx += across.step;
		} else if ((down.crossing >> 16) == cx) {
			down.crossing += down.delta;
			cy += down.step;
		};
	};
	return walk(visit, UNIT);
};
