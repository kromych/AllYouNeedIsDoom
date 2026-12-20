// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def QUARTER: uint = 0x40000000;
def HALF: uint = 0x80000000;
def LOW: int = -2147483647-1;
def HIGH: int = 2147483647;
def UPPER: int = 2;
def LOWER: int = 1;

export type vertex = struct { x: int, y: int };
export type sector = struct { floor: int, ceiling: int, flat: i16, sky: i16, light: i16 };
export type face = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16 };
export type line = struct { ends: [2]*vertex, dx: int, dy: int, flags: i16 };
export type segment = struct {
	a: *vertex, b: *vertex, delta: int, angle: uint, side: *face,
	wall: *line, front: *sector, back: nullable *sector,
};
export type drawseg = struct {
	wall: *segment, first: int, last: int, scale: int, end: int, step: int,
	mask: int, bottom: int, top: int,
	above: nullable *[*]i16, below: nullable *[*]i16, columns: nullable *[*]i16,
};
export type plane = struct { info: [5]int, top: [322]u8, bottom: [322]u8 };
type edge = struct { y: int, step: int };
type layer = struct { texture: int, origin: int };

let drawsegs: [256]drawseg;
let ds_p: *drawseg;
let curline: *segment;
let sidedef: *face;
let linedef: *line;
let frontsector: *sector;
let backsector: nullable *sector;
let floorplane: *plane;
let ceilingplane: *plane;
let lastopening: *[*]i16;
let openings: [81920]i16;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
let floorclip: [1280]i16;
let ceilingclip: [1280]i16;
let screenheightarray: [1280]i16;
let negonearray: [1280]i16;
let texturetranslation: *[*]int;
let textureheight: *[*]int;
let skyflatnum: int;
let viewangle: uint;
let viewz: int;
let viewheight: int;
let centeryfrac: int;
let xtoviewangle: [1281]uint;
const finesine: [10240]int;
const finetangent: [4096]int;
let scalelight: [16][48]*[*]u8;
let extralight: int;
let fixedcolormap: nullable *[*]u8;
let mfloorclip: *[*]i16;
let mceilingclip: *[*]i16;
let spryscale: int;
let sprtopscreen: int;
let dc_texturemid: int;
let dc_x: int;
let dc_yl: int;
let dc_yh: int;
let dc_iscale: int;
let dc_source: *[*]u8;
let dc_colormap: *[*]u8;
let colfunc: *fn() void;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("R_PointToDist") fn distance(x: int, y: int) int;
@symbol("R_ScaleFromGlobalAngle") fn project(angle: uint) int;
@symbol("R_CheckPlane") fn check(p: *plane, first: int, last: int) *plane;
@symbol("R_GetColumn") fn column(tex: int, x: int) *[*]u8;
@symbol("R_DrawMaskedColumn") fn draw_masked(data: *[*]u8) void;

export let rw_normalangle: uint = 0;
export let rw_angle1: uint = 0;
export let rw_distance: int = 0;
export let rw_x: int = 0;
export let rw_stopx: int = 0;
export let walllights: nullable *[*]*[*]u8 = null;
export let segtextured: int = 0;
export let markfloor: int = 0;
export let markceiling: int = 0;
let scale: int = 0;
let step: int = 0;
let delta: int = 0;
let center: uint = 0;
let top: edge = edge { ... };
let bottom: edge = edge { ... };
let high: edge = edge { ... };
let low: edge = edge { ... };
let upper: layer = layer { ... };
let lower: layer = layer { ... };
let middle: layer = layer { ... };
let masked: nullable *[*]i16 = null;

fn min(a: int, b: int) int = if (a < b) a else b;
fn max(a: int, b: int) int = if (a > b) a else b;

fn light(s: *segment) void = {
	let level = ((s.front.light: int) >> 4) + extralight;
	if (s.a.y == s.b.y) level -= 1
	else if (s.a.x == s.b.x) level += 1;
	walllights = &scalelight[max(0, min(15, level))][0]: *[*]*[*]u8;
};

fn shade(size_y: int) void = {
	const ramp = walllights as *[*]*[*]u8;
	const i = ((size_y: uint) / ((render_pitch/320): uint)) >> 12;
	dc_colormap = ramp[if (i >= 48) 47u else i];
};

fn inverse(n: int) int = (0xffffffffu / (n: uint)): int;

export @symbol("R_RenderMaskedSegRange") fn posts(d: *drawseg, first: int, last: int) void = {
	const s = d.wall, f = s.front, b = s.back as *sector;
	curline = s;
	frontsector = f;
	backsector = b;
	const tex = texturetranslation[s.side.middle];
	light(s);
	const cols = d.columns as *[*]i16;
	step = d.step;
	spryscale = d.scale + (first-d.first)*step;
	mfloorclip = d.below as *[*]i16;
	mceilingclip = d.above as *[*]i16;
	const origin = if ((s.wall.flags & 16) != 0)
		max(f.floor, b.floor)+textureheight[tex] else min(f.ceiling, b.ceiling);
	dc_texturemid = origin-viewz+s.side.dy;
	if (fixedcolormap != null) dc_colormap = fixedcolormap as *[*]u8;
	const consumed: i16 = if (art_shift == 0) 32767 else -1;
	dc_x = first;
	for (dc_x <= last; dc_x += 1) {
		if (cols[dc_x] != consumed) {
			if (fixedcolormap == null) shade(spryscale);
			sprtopscreen = centeryfrac - mul(dc_texturemid, spryscale);
			dc_iscale = inverse(spryscale);
			if (art_shift == 0) {
				const src = column(tex, cols[dc_x]: int);
				draw_masked(((src: uintptr)-3): *[*]u8);
			} else {
				dc_yl = max(0, (mceilingclip[dc_x]: int)+1);
				dc_yh = min(viewheight-1, (mfloorclip[dc_x]: int)-1);
				grate(tex, cols[dc_x]: int);
			};
			cols[dc_x] = consumed;
		};
		spryscale += step;
	};
};

fn mark(p: *plane, x: int, first: int, last: int) void = {
	if (first <= last) {
		set_bounds(p, x, first, last);
	};
};

fn draw(part: *layer, col: int, first: int, last: int) void = {
	dc_yl = first;
	dc_yh = last;
	dc_texturemid = part.origin;
	dc_source = column(part.texture, col >> 16);
	if (art_shift != 0) textured(part.texture, col) else colfunc();
};

export @symbol("R_RenderSegLoop") fn render() void = {
	for (rw_x < rw_stopx; rw_x += 1) {
		const x = rw_x;
		const first = (ceilingclip[x]: int)+1, last = (floorclip[x]: int)-1;
		const y1 = max((top.y+4095) >> 12, first), y2 = min(bottom.y >> 12, last);
		if (markceiling != 0) mark(ceilingplane, x, first, min(y1-1, last));
		if (markfloor != 0) mark(floorplane, x, max(y2+1, first), last);

		let col = 0;
		if (segtextured != 0) {
			const a = (center+xtoviewangle[x]) >> 19;
			// Edge-on walls can cross the end of the tangent table.
			// The reference executable stores the sine table next.
			const t = if (a < 4096) finetangent[a] else finesine[a-4096];
			col = delta-mul(t, rw_distance);
			shade(scale);
			dc_x = x;
			dc_iscale = inverse(scale);
		};
		if (middle.texture != 0) {
			draw(&middle, col, y1, y2);
			ceilingclip[x] = viewheight: i16;
			floorclip[x] = -1;
		} else {
			if (upper.texture != 0) {
				const end = min(high.y >> 12, last);
				high.y += high.step;
				if (end >= y1) draw(&upper, col, y1, end);
				ceilingclip[x] = max(end, y1-1): i16;
			} else if (markceiling != 0) ceilingclip[x] = (y1-1): i16;
			if (lower.texture != 0) {
				const start = max((low.y+4095) >> 12, (ceilingclip[x]: int)+1);
				low.y += low.step;
				if (start <= y2) draw(&lower, col, start, y2);
				floorclip[x] = min(start, y2+1): i16;
			} else if (markfloor != 0) floorclip[x] = (y2+1): i16;
			if (masked != null) {
				// Scaled columns fit in 15 bits. Reserve -1 for consumed columns.
				const u = if (art_shift == 0) col >> 16 else (col >> (16-art_shift)) & 32767;
				(masked as *[*]i16)[x] = u: i16;
			};
		};
		scale += step;
		top.y += top.step;
		bottom.y += bottom.step;
	};
};

// Save just the visible interval. The sprite pass indexes the result by screen x.
fn reserve(first: int) *[*]i16 = {
	const n = rw_stopx-first;
	const used = (lastopening: uintptr)-(&openings[0]: uintptr);
	if (used + ((n*2): uintptr) > (size([81920]i16): uintptr)) {
		const msg = "R_StoreWallRange: no more openings\0";
		fail(*(&msg: **[*]u8));
	};
	const base = (lastopening: uintptr) - ((first*2): uintptr);
	lastopening = &lastopening[n]: *[*]i16;
	return base: *[*]i16;
};

fn save(dst: *[*]i16, src: *[1280]i16, first: int) void = {
	for (let x = first; x < rw_stopx; x += 1) dst[x] = src[x];
};

fn project_edge(height: int) edge = {
	const h = height >> 4;
	return edge { y = (centeryfrac >> 4)-mul(h, scale), step = -mul(step, h) };
};

fn silhouette(d: *drawseg, f: *sector, b: *sector) void = {
	d.mask = 0;
	d.above = null;
	d.below = null;
	if (f.floor > b.floor || b.floor > viewz) {
		d.mask |= LOWER;
		d.bottom = if (f.floor > b.floor) f.floor else HIGH;
	};
	if (f.ceiling < b.ceiling || b.ceiling < viewz) {
		d.mask |= UPPER;
		d.top = if (f.ceiling < b.ceiling) f.ceiling else LOW;
	};
	if (b.ceiling <= f.floor) {
		d.below = &negonearray[0]: *[*]i16;
		d.bottom = HIGH;
		d.mask |= LOWER;
	};
	if (b.floor >= f.ceiling) {
		d.above = &screenheightarray[0]: *[*]i16;
		d.top = LOW;
		d.mask |= UPPER;
	};
};

fn surfaces(d: *drawseg) void = {
	const f = frontsector, s = sidedef;
	const unpeg = (linedef.flags & 16) != 0;
	let roof = f.ceiling-viewz;
	const base = f.floor-viewz;
	middle.texture = 0;
	upper.texture = 0;
	lower.texture = 0;
	masked = null;
	markfloor = 1;
	markceiling = 1;
	if (backsector == null) {
		middle.texture = texturetranslation[s.middle];
		middle.origin = s.dy + (if (unpeg) base+textureheight[s.middle] else roof);
		d.mask = UPPER | LOWER;
		d.above = &screenheightarray[0]: *[*]i16;
		d.below = &negonearray[0]: *[*]i16;
		d.bottom = HIGH;
		d.top = LOW;
	} else {
		const b = backsector as *sector;
		silhouette(d, f, b);
		const hi = b.ceiling-viewz, lo = b.floor-viewz;
		if ((f.sky: int) == skyflatnum && (b.sky: int) == skyflatnum) roof = hi;
		if (b.ceiling > f.floor && b.floor < f.ceiling && f.light == b.light) {
			if (lo == base && b.flat == f.flat) markfloor = 0;
			if (hi == roof && b.sky == f.sky) markceiling = 0;
		};
		if (hi < roof) {
			upper.texture = texturetranslation[s.top];
			upper.origin = s.dy + (if ((linedef.flags & 8) != 0) roof else hi+textureheight[s.top]);
			high = project_edge(hi);
		};
		if (lo > base) {
			lower.texture = texturetranslation[s.bottom];
			lower.origin = s.dy + (if (unpeg) roof else lo);
			low = project_edge(lo);
		};
		if (s.middle != 0) masked = reserve(rw_x);
	};
	d.columns = masked;
	top = project_edge(roof);
	bottom = project_edge(base);
	if (f.floor >= viewz) markfloor = 0;
	if (f.ceiling <= viewz && (f.sky: int) != skyflatnum) markceiling = 0;
	segtextured = middle.texture | upper.texture | lower.texture;
	if (masked != null) segtextured |= 1;
};

export @symbol("R_StoreWallRange") fn store(first: int, last: int) void = {
	const d = ds_p;
	if ((d: uintptr) == (&drawsegs[0]: uintptr) + (size([256]drawseg): uintptr)) return;
	const s = curline;
	sidedef = s.side;
	linedef = s.wall;
	linedef.flags |= 256;
	rw_normalangle = s.angle + QUARTER;
	const diff = rw_normalangle-rw_angle1;
	let a = if (diff > HALF) 0u-diff else diff;
	if (a > QUARTER) a = QUARTER;
	const hyp = distance(s.a.x, s.a.y);
	rw_distance = mul(hyp, finesine[(QUARTER-a) >> 19]);
	rw_x = first;
	rw_stopx = last+1;
	d.first = first;
	d.last = last;
	d.wall = s;
	scale = project(viewangle+xtoviewangle[first]);
	d.scale = scale;
	d.end = scale;
	if (last > first) {
		d.end = project(viewangle+xtoviewangle[last]);
		step = (d.end-scale)/(last-first);
		d.step = step;
	};

	surfaces(d);
	if (segtextured != 0) {
		delta = mul(hyp, finesine[a >> 19]);
		if (diff < HALF) delta = -delta;
		delta += sidedef.dx+s.delta;
		center = QUARTER+viewangle-rw_normalangle;
		if (fixedcolormap == null) light(s);
	};
	if (markceiling != 0) ceilingplane = check(ceilingplane, first, last);
	if (markfloor != 0) floorplane = check(floorplane, first, last);
	render();


	if (masked != null) {
		if ((d.mask & UPPER) == 0) d.top = LOW;
		if ((d.mask & LOWER) == 0) d.bottom = HIGH;
		d.mask = UPPER | LOWER;
	};
	if ((d.mask & UPPER) != 0 && d.above == null) {
		const clips = reserve(first);
		save(clips, &ceilingclip, first);
		d.above = clips;
	};
	if ((d.mask & LOWER) != 0 && d.below == null) {
		const clips = reserve(first);
		save(clips, &floorclip, first);
		d.below = clips;
	};
	ds_p = ((d: uintptr) + (size(drawseg): uintptr)): *drawseg;
};

let render_pitch: int;
let art_shift: int;
@symbol("R_MarkPlane") fn set_bounds(p: *plane, x: int, a: int, b: int) void;
@symbol("R_DrawTexture") fn textured(id: int, u: int) void;
@symbol("R_DrawGrate") fn grate(id: int, col: int) void;
