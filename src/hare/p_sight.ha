// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// The REJECT matrix rules out disconnected sectors before the BSP walk.
def LEAF: int = 0x8000;
def TWO_SIDED: i16 = 4;
export type ray = struct { x: int, y: int, dx: int, dy: int };
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, data: [5]i16, heard: int, target: uintptr, bounds: [4]int,
	origin: origin, valid: int, things: uintptr, action: uintptr, count: int, lines: uintptr,
};
export type leaf = struct { area: *sector, count: i16, first: i16 };
export type thing = struct {
	thinker: [3]uintptr, x: int, y: int, z: int,
	links: [2]uintptr, angle: uint, sprite: int, frame: int, blocks: [2]uintptr, sub: *leaf,
	floor: int, ceiling: int, radius: int, height: int,
};
type vertex = struct { x: int, y: int };
type line = struct {
	a: *vertex, b: *vertex, dx: int, dy: int,
	flags: i16, special: i16, tag: i16, sides: [2]i16,
	bounds: [4]int, slope: int, front: *sector, back: nullable *sector, valid: int,
};
type segment = struct {
	vertices: [2]*vertex, distance: int, angle: uint,
	side: *opaque, wall: *line, front: *sector, back: nullable *sector,
};
type branch = struct { plane: ray, bounds: [8]int, children: [2]u16 };
let sectors: *[*]sector;
let subsectors: *[*]leaf;
let segs: *[*]segment;
let nodes: *[*]branch;
let numsectors: int;
let numnodes: int;
let validcount: int;
let rejectmatrix: *[*]u8;
@symbol("FixedMul") fn mul(x: int, y: int) int;
@symbol("FixedDiv") fn divide(x: int, y: int) int;

export let strace: ray = ray { ... };
export let sightzstart: int = 0;
export let topslope: int = 0;
export let bottomslope: int = 0;
export let t2x: int = 0;
export let t2y: int = 0;
export let sightcounts: [2]int = [0, 0];

fn flag(b: bool) int = if (b) 1 else 0;

export @symbol("P_DivlineSide") fn side(x: int, y: int, r: *ray) int = {
	if (r.dx == 0) {
		if (x == r.x) return 2;
		return if (x < r.x) flag(r.dy > 0) else flag(r.dy < 0);
	};
	if (r.dy == 0) {
		// The original compares x to y for a horizontal partition.
		if (x == r.y) return 2;
		return if (y <= r.y) flag(r.dx < 0) else flag(r.dx > 0);
	};
	const left = (r.dy >> 16) * ((x - r.x) >> 16);
	const right = ((y - r.y) >> 16) * (r.dx >> 16);
	if (left == right) return 2;
	return flag(right > left);
};

export @symbol("P_InterceptVector2") fn fraction(path: *ray, wall: *ray) int = {
	const den = mul(wall.dy >> 8, path.dx) - mul(wall.dx >> 8, path.dy);
	if (den == 0) return 0;
	return divide(mul((wall.x - path.x) >> 8, wall.dy)
		+ mul((path.y - wall.y) >> 8, wall.dx), den);
};

fn clear(seg: *segment) bool = {
	const w = seg.wall;
	if (w.valid == validcount) return true;
	w.valid = validcount;
	const a = w.a, b = w.b;
	if (side(a.x, a.y, &strace) == side(b.x, b.y, &strace)) return true;
	let wall = ray { x = a.x, y = a.y, dx = b.x - a.x, dy = b.y - a.y };
	if (side(strace.x, strace.y, &wall) == side(t2x, t2y, &wall)) return true;
	if (w.back == null || (w.flags & TWO_SIDED) == 0) return false;
	const front = seg.front, back = seg.back as *sector;
	if (front.floor == back.floor && front.ceiling == back.ceiling) return true;
	const top = if (front.ceiling < back.ceiling) front.ceiling else back.ceiling;
	const bottom = if (front.floor > back.floor) front.floor else back.floor;
	if (bottom >= top) return false;
	const frac = fraction(&strace, &wall);
	if (front.floor != back.floor) {
		const lower = divide(bottom - sightzstart, frac);
		if (lower > bottomslope) bottomslope = lower;
	};
	if (front.ceiling != back.ceiling) {
		const upper = divide(top - sightzstart, frac);
		if (upper < topslope) topslope = upper;
	};
	return topslope > bottomslope;
};

export @symbol("P_CrossSubsector") fn cross_leaf(i: int) int = {
	const sub = &subsectors[i];
	for (let j = 0; j < (sub.count: int); j += 1) {
		if (!clear(&segs[(sub.first: int) + j])) return 0;
	};
	return 1;
};

export @symbol("P_CrossBSPNode") fn cross(i: int) int = {
	if (i == -1) return cross_leaf(0);
	if ((i & LEAF) != 0) return cross_leaf(i & ~LEAF);
	const node = &nodes[i];
	const near = side(strace.x, strace.y, &node.plane) & 1;
	if (cross(node.children[near]: int) == 0) return 0;
	if (near == side(t2x, t2y, &node.plane)) return 1;
	return cross(node.children[near ^ 1]: int);
};

fn index(s: *sector) int =
	(((s: uintptr) - (sectors: uintptr)) / (size(sector): uintptr)): int;

export @symbol("P_CheckSight") fn visible(a: *thing, b: *thing) int = {
	const pair = index(a.sub.area) * numsectors + index(b.sub.area);
	if (((rejectmatrix[pair >> 3]: int) & (1 << (pair & 7))) != 0) {
		sightcounts[0] += 1;
		return 0;
	};
	sightcounts[1] += 1;
	validcount += 1;
	sightzstart = a.z + a.height - (a.height >> 2);
	topslope = b.z + b.height - sightzstart;
	bottomslope = b.z - sightzstart;
	t2x = b.x;
	t2y = b.y;
	strace = ray { x = a.x, y = a.y, dx = b.x - a.x, dy = b.y - a.y };
	return cross(numnodes - 1);
};
