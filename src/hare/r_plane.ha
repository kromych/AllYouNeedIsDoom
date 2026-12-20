// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def WIDTH: int = 320;
def HEIGHT: int = 800;
def UNUSED: u8 = 255;
def LIMIT: int = 512;

// Each row includes a guard column at either end. Screen x is stored at x+1.
export type plane = struct {
	height: int, picture: int, light: int, first: int, last: int,
	top: [322]u8, bottom: [322]u8,
};
export let visplanes: [LIMIT]plane = [plane { ... }...];
export let lastvisplane: nullable *plane = null;
export let floorplane: nullable *plane = null;
export let ceilingplane: nullable *plane = null;
export let openings: [81920]i16 = [0...];
export let lastopening: nullable *i16 = null;
export let floorclip: [1280]i16 = [0...];
export let ceilingclip: [1280]i16 = [0...];
export let yslope: [HEIGHT]int = [0...];
export let distscale: [1280]int = [0...];
export let planeheight: int = 0;
let used: int = 0;
let start: [HEIGHT]int = [0...];
let base_x: int = 0;
let base_y: int = 0;
type row = struct { height: int, distance: int, dx: int, dy: int };
let cache: [HEIGHT]row = [row { ... }...];
let light: int = 0;

let viewwidth: int;
let viewheight: int;
let viewx: int;
let viewy: int;
let viewz: int;
let viewangle: uint;
let xtoviewangle: [1281]uint;
let centerxfrac: int;
let detailshift: int;
let pspriteiscale: int;
let skyflatnum: int;
let skytexture: int;
let skytexturemid: int;
@symbol("R_FlatLump") fn flat_lump(pic: int) int;
let extralight: int;
let zlight: [16][128]*[*]u8;
let fixedcolormap: nullable *[*]u8;
let colormaps: *[*]u8;
const finesine: [10240]int;
let finecosine: *[*]int;

let ds_xfrac: int;
let ds_yfrac: int;
let ds_xstep: int;
let ds_ystep: int;
let ds_x1: int;
let ds_x2: int;
let ds_y: int;
let ds_colormap: *[*]u8;
let ds_source: *[*]u8;
let spanfunc: *fn() void;
let dc_yl: int;
let dc_yh: int;
let dc_x: int;
let dc_iscale: int;
let dc_texturemid: int;
let dc_colormap: *[*]u8;
let dc_source: *[*]u8;
let colfunc: *fn() void;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("FixedDiv") fn divide(a: int, b: int) int;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
@symbol("R_GetColumn") fn column(texture: int, x: int) *[*]u8;
@symbol("W_CacheLumpNum") fn load(lump: int, tag: int) *[*]u8;
@symbol("W_ReleaseLumpNum") fn release(lump: int) void;

fn min(a: int, b: int) int = if (a < b) a else b;
fn max(a: int, b: int) int = if (a > b) a else b;

export @symbol("R_InitPlanes") fn init() void = void;
export @symbol("R_ClearPlanes") fn clear() void = {
	for (let x = 0; x < viewwidth; x += 1) {
		floorclip[x] = viewheight: i16;
		ceilingclip[x] = -1;
	};
	used = 0;
	lastvisplane = &visplanes[0];
	lastopening = &openings[0];
	for (let y = 0; y < HEIGHT; y += 1) cache[y].height = 0;
	const a = (viewangle-0x40000000u) >> 19;
	base_x = divide(finecosine[a], centerxfrac);
	base_y = -divide(finesine[a], centerxfrac);
};

fn alloc_plane(height: int, pic: int, level: int, first: int, last: int) *plane = {
	if (used == LIMIT) {
		const msg = "R_FindPlane: no more visplanes\0";
		fail(*(&msg: **[*]u8));
	};
	const p = &visplanes[used];
	used += 1;
	lastvisplane = ((p: uintptr) + (size(plane): uintptr)): *plane;
	p.height = height;
	p.picture = pic;
	p.light = level;
	p.first = first;
	p.last = last;
	if (viewwidth > WIDTH) {
		for (let x = 1; x <= viewwidth; x += 1) edges[used-1].top[x] = 65535;
	} else for (let x = 1; x <= WIDTH; x += 1) p.top[x] = UNUSED;
	return p;
};

export @symbol("R_FindPlane") fn find(height: int, pic: int, level: int) *plane = {
	if (pic == skyflatnum) {
		height = 0;
		level = 0;
	};
	for (let i = 0; i < used; i += 1) {
		const p = &visplanes[i];
		if (p.height == height && p.picture == pic && p.light == level) return p;
	};
	return alloc_plane(height, pic, level, max(WIDTH, viewwidth), -1);
};

export @symbol("R_CheckPlane") fn extend(p: *plane, first: int, last: int) *plane = {
	const end = min(p.last, last);
	for (let x = max(p.first, first); x <= end; x += 1) {
		if (upper(p, x+1) != empty())
			return alloc_plane(p.height, p.picture, p.light, first, last);
	};
	p.first = min(p.first, first);
	p.last = max(p.last, last);
	return p;
};

export @symbol("R_MapPlane") fn map_row(y: int, first: int, last: int) void = {
	const r = &cache[y];
	if (r.height != planeheight) {
		r.height = planeheight;
		r.distance = mul(planeheight, yslope[y]);
		r.dx = mul(r.distance, base_x);
		r.dy = mul(r.distance, base_y);
	};
	ds_xstep = r.dx;
	ds_ystep = r.dy;
	const length = mul(r.distance, distscale[first]);
	const a = (viewangle+xtoviewangle[first]) >> 19;
	ds_xfrac = viewx + mul(finecosine[a], length);
	ds_yfrac = -viewy - mul(finesine[a], length);
	if (fixedcolormap != null) ds_colormap = fixedcolormap as *[*]u8
	else {
		let i = r.distance >> 20;
		if (i < 0 || i > 127) i = 127;
		ds_colormap = zlight[light][i];
	};
	ds_y = y;
	ds_x1 = first;
	ds_x2 = last;
	spanfunc();
};

export @symbol("R_MakeSpans") fn spans(x: int, a: int, b: int, c: int, d: int) void = {
	for (a < c && a <= b; a += 1) map_row(a, start[a], x-1);
	for (b > d && b >= a; b -= 1) map_row(b, start[b], x-1);
	for (c < a && c <= d; c += 1) start[c] = x;
	for (d > b && d >= c; d -= 1) start[d] = x;
};

fn draw_sky(p: *plane) void = {
	dc_iscale = pspriteiscale >> detailshift;
	dc_colormap = colormaps;
	dc_texturemid = skytexturemid;
	for (let x = p.first; x <= p.last; x += 1) {
		dc_yl = upper(p, x+1);
		dc_yh = lower(p, x+1);
		if (dc_yl > dc_yh) continue;
		dc_x = x;
		const angle = viewangle + xtoviewangle[x];
		dc_source = column(skytexture, (angle >> 22): int);
		// One turn covers 1024 columns. Keep 16 fractional bits for scaled art.
		if (art_shift != 0) textured(skytexture, (angle >> 6): int) else colfunc();
	};
};

export @symbol("R_DrawPlanes") fn draw() void = {
	for (let i = 0; i < used; i += 1) {
		const p = &visplanes[i];
		if (p.first > p.last) continue;
		if (p.picture == skyflatnum) {
			draw_sky(p);
			continue;
		};
		const lump = flat_lump(p.picture);
		ds_source = load(lump, 1);
		if (art_shift != 0) select_flat(lump, ds_source);
		planeheight = p.height-viewz;
		if (planeheight < 0) planeheight = -planeheight;
		light = max(0, min(15, (p.light >> 4) + extralight));
		if (viewwidth > WIDTH) {
			edges[i].top[p.first] = 65535;
			edges[i].top[p.last+2] = 65535;
		} else {
			p.top[p.first] = UNUSED;
			p.top[p.last+2] = UNUSED;
		};
		for (let x = p.first; x <= p.last+1; x += 1) {
			spans(x, upper(p, x), lower(p, x), upper(p, x+1), lower(p, x+1));
		};
		release(lump);
	};
};

// Keep the classic visplane layout for engine interop. Tall views need
// 16-bit rows, including the empty column sentinel and the two guards.
type bounds = struct { top: [1282]u16, bottom: [1282]u16 };
let edges: [LIMIT]bounds = [bounds { ... }...];
fn index(p: *plane) size = ((p: uintptr) - (&visplanes[0]: uintptr)): size / size(plane);
fn empty() int = if (viewwidth > WIDTH) 65535 else 255;
fn upper(p: *plane, x: int) int =
	if (viewwidth > WIDTH) edges[index(p)].top[x]: int else p.top[x]: int;
fn lower(p: *plane, x: int) int =
	if (viewwidth > WIDTH) edges[index(p)].bottom[x]: int else p.bottom[x]: int;
export @symbol("R_MarkPlane") fn mark(p: *plane, x: int, a: int, b: int) void = {
	if (viewwidth > WIDTH) {
		const e = &edges[index(p)];
		e.top[x+1] = a: u16;
		e.bottom[x+1] = b: u16;
	} else {
		p.top[x+1] = a: u8;
		p.bottom[x+1] = b: u8;
	};
};
let art_shift: int;
@symbol("R_DrawTexture") fn textured(id: int, u: int) void;
@symbol("R_SelectFlat") fn select_flat(id: int, data: *[*]u8) void;
