// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type vertex = struct { x: int, y: int };
export type sector = struct { floor: int, ceiling: int, flat: i16, sky: i16, light: i16 };
export type side = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16 };
export type segment = struct {
	a: *vertex, b: *vertex, distance: int, angle: uint, face: *side,
	wall: *opaque, front: *sector, back: nullable *sector,
};
type leaf = struct { area: *sector, count: i16, first: i16 };
type node = struct { partition: [4]int, boxes: [2][4]int, children: [2]u16 };
export type span = struct { first: int, last: int };
export type drawseg = struct {
	wall: nullable *segment, start: int, end: int, scales: [3]int,
	mask: int, bottom: int, top: int, clips: [3]nullable *opaque,
};

let viewwidth: int;
let viewx: int;
let viewy: int;
let viewz: int;
let viewangle: uint;
let clipangle: uint;
let viewangletox: [4096]int;
let rw_angle1: uint;
let sscount: int;
let skyflatnum: int;
let floorplane: nullable *opaque;
let ceilingplane: nullable *opaque;
let subsectors: *[*]leaf;
let nodes: *[*]node;
let segs: *[*]segment;
@symbol("R_PointToAngle") fn angle(x: int, y: int) uint;
@symbol("R_PointOnSide") fn near(x: int, y: int, n: *node) int;
@symbol("R_FindPlane") fn plane(height: int, pic: int, light: int) *opaque;
@symbol("R_AddSprites") fn sprites(s: *sector) void;
@symbol("R_StoreWallRange") fn draw(first: int, last: int) void;

export let curline: nullable *segment = null;
export let sidedef: nullable *side = null;
export let linedef: nullable *opaque = null;
export let frontsector: nullable *sector = null;
export let backsector: nullable *sector = null;
export let drawsegs: [256]drawseg = [drawseg { ... }...];
export let ds_p: nullable *drawseg = null;
// At most every other screen column can be an isolated post.
export let solidsegs: [642]span = [span { ... }...];
export let newend: nullable *span = null;
let count: int = 0;

export @symbol("R_ClearDrawSegs") fn reset_walls() void = {
	ds_p = &drawsegs[0];
};
export @symbol("R_ClearClipSegs") fn reset() void = {
	solidsegs[0] = span { first = -2147483647, last = -1 };
	solidsegs[1] = span { first = viewwidth, last = 2147483647 };
	count = 2;
	newend = &solidsegs[2];
};

// Draw the gaps in left-to-right order. Only opaque walls replace the
// touching posts with their union, so windows leave visibility intact.
fn clip(first: int, last: int, solid: bool) void = {
	let i = 0;
	for (solidsegs[i].last < first-1) i += 1;
	let j = i, cursor = first, right = last;
	for (j < count && solidsegs[j].first <= last+1) {
		const p = solidsegs[j];
		if (cursor < p.first) draw(cursor, p.first-1);
		j += 1;
		if (p.last >= last) {
			right = p.last;
			cursor = last+1;
			break;
		};
		cursor = p.last+1;
	};
	if (cursor <= last) draw(cursor, last);
	if (!solid) return;
	if (j == i) {
		for (let k = count; k > i; k -= 1) solidsegs[k] = solidsegs[k-1];
	} else {
		if (solidsegs[i].first < first) first = solidsegs[i].first;
		for (let k = j; k < count; k += 1) solidsegs[i+1+k-j] = solidsegs[k];
	};
	solidsegs[i] = span { first = first, last = right };
	count += 1 - (j-i);
	newend = &solidsegs[count];
};

export @symbol("R_ClipSolidWallSegment") fn solid(first: int, last: int) void =
	clip(first, last, true);
export @symbol("R_ClipPassWallSegment") fn window(first: int, last: int) void =
	clip(first, last, false);

fn project(a: uint, b: uint, result: *span) bool = {
	const arc = a-b, width = clipangle*2;
	a -= viewangle;
	b -= viewangle;
	if (a+clipangle > width) {
		if (a+clipangle-width >= arc) return false;
		a = clipangle;
	};
	if (clipangle-b > width) {
		if (clipangle-b-width >= arc) return false;
		b = 0u-clipangle;
	};
	result.first = viewangletox[(a+0x40000000u) >> 19];
	result.last = viewangletox[(b+0x40000000u) >> 19]-1;
	return result.first <= result.last;
};

export @symbol("R_AddLine") fn add(s: *segment) void = {
	curline = s;
	const a = angle(s.a.x, s.a.y), b = angle(s.b.x, s.b.y);
	if (a-b >= 0x80000000u) return;
	rw_angle1 = a;
	let visible = span { ... };
	if (!project(a, b, &visible)) return;
	backsector = s.back;
	const f = frontsector as *sector;
	if (s.back != null) {
		const z = s.back as *sector;
		if (z.ceiling > f.floor && z.floor < f.ceiling) {
			if (z.ceiling == f.ceiling && z.floor == f.floor && z.sky == f.sky &&
					z.flat == f.flat && z.light == f.light && s.face.middle == 0) return;
			window(visible.first, visible.last);
			return;
		};
	};
	solid(visible.first, visible.last);
};

export @symbol("R_CheckBBox") fn check(bounds: *[4]int) int = {
	const corners: [12][4]int = [
		[3,0,2,1], [3,0,2,0], [3,1,2,0], [0...],
		[2,0,2,1], [0...], [3,1,3,0], [0...],
		[2,0,3,1], [2,1,3,1], [2,1,3,0], [0...],
	];
	const col = if (viewx <= bounds[2]) 0 else if (viewx < bounds[3]) 1 else 2;
	const row = if (viewy >= bounds[0]) 0 else if (viewy > bounds[1]) 1 else 2;
	if (col == 1 && row == 1) return 1;
	const c = corners[4*row+col];
	const a = angle(bounds[c[0]], bounds[c[1]]);
	const b = angle(bounds[c[2]], bounds[c[3]]);
	if (a-b >= 0x80000000u) return 1;
	let visible = span { ... };
	if (!project(a, b, &visible)) return 0;
	let i = 0;
	for (solidsegs[i].last < visible.last) i += 1;
	return if (visible.first < solidsegs[i].first) 1 else 0;
};

export @symbol("R_Subsector") fn render_leaf(index: int) void = {
	sscount += 1;
	const sub = &subsectors[index];
	const s = sub.area;
	frontsector = s;
	floorplane = null;
	ceilingplane = null;
	if (s.floor < viewz) floorplane = plane(s.floor, s.flat: int, s.light: int);
	if (s.ceiling > viewz || (s.sky: int) == skyflatnum)
		ceilingplane = plane(s.ceiling, s.sky: int, s.light: int);
	sprites(s);
	for (let i = 0; i < (sub.count: int); i += 1) add(&segs[(sub.first: int)+i]);
};

export @symbol("R_RenderBSPNode") fn render(index: int) void = {
	if ((index & 0x8000) != 0) {
		render_leaf(if (index == -1) 0 else index & 0x7fff);
		return;
	};
	const n = &nodes[index];
	const side = near(viewx, viewy, n);
	render(n.children[side]: int);
	if (check(&n.boxes[side ^ 1]) != 0) render(n.children[side ^ 1]: int);
};
