// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def QUARTER: uint = 0x40000000;
def HALF: uint = 0x80000000;
def THREE_QUARTERS: uint = 0xc0000000;
def FINE: uint = 19;

export type vertex = struct { x: int, y: int };
export type segment = struct { a: *vertex, b: *vertex };
export type node = struct {
	x: int, y: int, dx: int, dy: int, boxes: [2][4]int, children: [2]u16,
};
export type leaf = struct { area: *opaque, count: i16, first: i16 };
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
};
export type player = struct {
	body: *actor, state: int, command: [16]u8, z: int,
	stats: [49]int, message: nullable *opaque, damage: int, bonus: int,
	attacker: nullable *actor, extra: int, light: int,
};
export type draw = nullable *fn() void;
export type map = nullable *[*]u8;

export let viewangleoffset: int = 0;
export let validcount: int = 1;
export let framecount: int = 0;
export let sscount: int = 0;
export let linecount: int = 0;
export let loopcount: int = 0;
export let viewx: int = 0;
export let viewy: int = 0;
export let viewz: int = 0;
export let viewangle: uint = 0;
export let viewcos: int = 0;
export let viewsin: int = 0;
export let viewplayer: nullable *player = null;
export let clipangle: uint = 0;
export let viewangletox: [4096]int = [0...];
export let xtoviewangle: [1281]uint = [0...];
export let centerx: int = 0;
export let centery: int = 0;
export let centerxfrac: int = 0;
export let centeryfrac: int = 0;
export let projection: int = 0;
export let detailshift: int = 0;
export let extralight: int = 0;
export let fixedcolormap: map = null;
export let scalelight: [16][48]map = [[null...]...];
export let scalelightfixed: [48]map = [null...];
export let zlight: [16][128]map = [[null...]...];
export let colfunc: draw = null;
export let basecolfunc: draw = null;
export let fuzzcolfunc: draw = null;
export let transcolfunc: draw = null;
export let spanfunc: draw = null;
export let setsizeneeded: int = 0;
export let setblocks: int = 0;
export let setdetail: int = 0;

let nodes: *[*]node;
let numnodes: int;
let subsectors: *[*]leaf;
let rw_normalangle: uint;
let rw_distance: int;
let walllights: *[*]map;
let viewwidth: int;
let viewheight: int;
let scaledviewwidth: int;
let screenblocks: int;
let detailLevel: int;
let pspritescale: int;
let pspriteiscale: int;
let screenheightarray: [1280]i16;
let distscale: [1280]int;
let yslope: [800]int;
let colormaps: *[*]u8;
const finetangent: [4096]int;
const finesine: [10240]int;
let finecosine: *[*]const int;
const tantoangle: [2049]uint;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("FixedDiv") fn divfixed(a: int, b: int) int;
@symbol("SlopeDiv") fn slope(a: uint, b: uint) int;
@symbol("R_DrawColumn") fn column() void;
@symbol("R_DrawColumnLow") fn column_low() void;
@symbol("R_DrawFuzzColumn") fn fuzz() void;
@symbol("R_DrawFuzzColumnLow") fn fuzz_low() void;
@symbol("R_DrawTranslatedColumn") fn translated() void;
@symbol("R_DrawTranslatedColumnLow") fn translated_low() void;
@symbol("R_DrawSpan") fn span() void;
@symbol("R_DrawSpanLow") fn span_low() void;
@symbol("R_InitBuffer") fn buffer(w: int, h: int) void;
@symbol("R_InitData") fn data() void;
@symbol("R_InitPlanes") fn planes() void;
@symbol("R_InitSkyMap") fn sky() void;
@symbol("R_InitTranslationTables") fn translations() void;
@symbol("R_ClearClipSegs") fn clear_clip() void;
@symbol("R_ClearDrawSegs") fn clear_segs() void;
@symbol("R_ClearPlanes") fn clear_planes() void;
@symbol("R_ClearSprites") fn clear_sprites() void;
@symbol("NetUpdate") fn update() void;
@symbol("R_RenderBSPNode") fn render_node(n: int) void;
@symbol("R_DrawPlanes") fn draw_planes() void;
@symbol("R_DrawMasked") fn masked() void;
fn putchar(c: int) int;

fn abs(v: int) int = if (v < 0) -v else v;
fn clamp(v: int, lo: int, hi: int) int =
	if (v < lo) lo else if (v > hi) hi else v;

export @symbol("R_AddPointToBox") fn include_point(x: int, y: int, box: *[4]int) void = {
	if (x < box[2]) box[2] = x;
	if (x > box[3]) box[3] = x;
	if (y < box[1]) box[1] = y;
	if (y > box[0]) box[0] = y;
};

fn side(x: int, y: int, a: int, b: int, dx: int, dy: int) int = {
	if (dx == 0) return if ((x <= a && dy > 0) || (x > a && dy < 0)) 1 else 0;
	if (dy == 0) return if ((y <= b && dx < 0) || (y > b && dx > 0)) 1 else 0;
	x -= a;
	y -= b;
	if ((dy ^ dx ^ x ^ y) < 0) return if ((dy ^ x) < 0) 1 else 0;
	return if (mul(y, dx >> 16) >= mul(dy >> 16, x)) 1 else 0;
};

export @symbol("R_PointOnSide") fn partition(x: int, y: int, n: *node) int =
	side(x, y, n.x, n.y, n.dx, n.dy);

export @symbol("R_PointOnSegSide") fn seg_side(x: int, y: int, s: *segment) int =
	side(x, y, s.a.x, s.a.y, s.b.x-s.a.x, s.b.y-s.a.y);

export @symbol("R_PointInSubsector") fn locate(x: int, y: int) *leaf = {
	if (numnodes == 0) return &subsectors[0];
	let i = numnodes-1;
	for ((i & 0x8000) == 0) {
		const n = &nodes[i];
		i = n.children[partition(x, y, n)]: int;
	};
	return &subsectors[i & 0x7fff];
};

// Fold the vector into one octant, then restore the original boundary bias.
export @symbol("R_PointToAngle") fn angle(x: int, y: int) uint = {
	x -= viewx;
	y -= viewy;
	if (x == 0 && y == 0) return 0;
	const dx = abs(x), dy = abs(y);
	if (dx > dy) {
		const a = tantoangle[slope(dy: uint, dx: uint)];
		if (x < 0) return if (y < 0) HALF+a else HALF-1-a;
		return if (y < 0) 0u-a else a;
	};
	const a = tantoangle[slope(dx: uint, dy: uint)];
	if (y < 0) return if (x < 0) THREE_QUARTERS-1-a else THREE_QUARTERS+a;
	return if (x < 0) QUARTER+a else QUARTER-1-a;
};

export @symbol("R_PointToAngle2") fn bearing(x: int, y: int, tx: int, ty: int) uint = {
	viewx = x;
	viewy = y;
	return angle(tx, ty);
};

export @symbol("R_PointToDist") fn distance(x: int, y: int) int = {
	let dx = abs(x-viewx), dy = abs(y-viewy);
	if (dy > dx) {
		const t = dx;
		dx = dy;
		dy = t;
	};
	const ratio = if (dx == 0) 0 else divfixed(dy, dx);
	return divfixed(dx, finesine[(tantoangle[ratio >> 5]+QUARTER) >> FINE]);
};

export @symbol("R_ScaleFromGlobalAngle") fn scale(a: uint) int = {
	const num = mul(projection, finesine[(QUARTER+a-rw_normalangle) >> FINE]) << detailshift;
	const den = mul(rw_distance, finesine[(QUARTER+a-viewangle) >> FINE]);
	if (den <= (num >> 16)) return 64*UNIT;
	return clamp(divfixed(num, den), 256, 64*UNIT);
};

// The angle and trigonometry tables ship with the engine.
export @symbol("R_InitPointToAngle") fn init_angles() void = void;
export @symbol("R_InitTables") fn init_tables() void = void;

export @symbol("R_InitTextureMapping") fn mapping() void = {
	const focal = divfixed(centerxfrac, finetangent[3072]);
	for (let i = 0; i < 4096; i += 1) {
		const t = finetangent[i];
		viewangletox[i] = if (t > 2*UNIT) -1 else if (t < -2*UNIT) viewwidth+1
			else clamp((centerxfrac-mul(t, focal)+UNIT-1) >> 16, -1, viewwidth+1);
	};
	// Sweep right to left so the index only advances.
	let i = 0;
	for (let x = viewwidth; x >= 0; x -= 1) {
		for (viewangletox[i] > x) i += 1;
		xtoviewangle[x] = ((i: uint) << FINE) - QUARTER;
	};
	for (let k = 0; k < 4096; k += 1) viewangletox[k] = clamp(viewangletox[k], 0, viewwidth);
	clipangle = xtoviewangle[0];
};

fn shade(i: int, falloff: int) *u8 =
	&colormaps[256 * clamp((15-i)*4 - falloff/2, 0, 31)];

export @symbol("R_InitLightTables") fn lights() void = {
	for (let i = 0; i < 16; i += 1) {
		for (let j = 0; j < 128; j += 1) {
			const factor = divfixed(160*UNIT, (j+1) << 20);
			zlight[i][j] = shade(i, factor >> 12): *[*]u8;
		};
	};
};

export @symbol("R_SetViewSize") fn resize(blocks: int, detail: int) void = {
	setsizeneeded = 1;
	setblocks = blocks;
	setdetail = detail;
};

export @symbol("R_ExecuteSetViewSize") fn apply_size() void = {
	setsizeneeded = 0;
	scaledviewwidth = if (setblocks == 11) 320 else setblocks*32;
	viewheight = if (setblocks == 11) 200 else (setblocks*168/10) & ~7;
	scaledviewwidth *= render_pitch/320;
	viewheight *= render_pitch/320;
	detailshift = setdetail;
	viewwidth = scaledviewwidth >> detailshift;
	centery = viewheight/2;
	centerx = viewwidth/2;
	centerxfrac = centerx*UNIT;
	centeryfrac = centery*UNIT;
	projection = centerxfrac;
	if (detailshift == 0) {
		colfunc = &column;
		fuzzcolfunc = &fuzz;
		transcolfunc = &translated;
		spanfunc = &span;
	} else {
		colfunc = &column_low;
		fuzzcolfunc = &fuzz_low;
		transcolfunc = &translated_low;
		spanfunc = &span_low;
	};
	basecolfunc = colfunc;
	buffer(scaledviewwidth, viewheight);
	mapping();
	pspritescale = UNIT*viewwidth/320;
	pspriteiscale = UNIT*320/viewwidth;
	for (let i = 0; i < viewwidth; i += 1) {
		screenheightarray[i] = viewheight: i16;
		distscale[i] = divfixed(UNIT, abs(finecosine[xtoviewangle[i] >> FINE]));
	};
	for (let y = 0; y < viewheight; y += 1) {
		const dy = abs((y-centery)*UNIT + UNIT/2);
		yslope[y] = divfixed(scaledviewwidth/2*UNIT, dy);
	};
	for (let i = 0; i < 16; i += 1) {
		for (let j = 0; j < 48; j += 1) {
			scalelight[i][j] = shade(i, j*render_pitch/scaledviewwidth): *[*]u8;
		};
	};
};

export @symbol("R_Init") fn init() void = {
	data();
	putchar(46);
	init_angles();
	putchar(46);
	init_tables();
	putchar(46);
	resize(screenblocks, detailLevel);
	planes();
	putchar(46);
	lights();
	putchar(46);
	sky();
	translations();
	putchar(46);
	framecount = 0;
};

export @symbol("R_SetupFrame") fn setup(p: *player) void = {
	viewplayer = p;
	viewx = p.body.x;
	viewy = p.body.y;
	viewz = p.z;
	viewangle = p.body.angle + (viewangleoffset: uint);
	extralight = p.extra;
	viewsin = finesine[viewangle >> FINE];
	viewcos = finecosine[viewangle >> FINE];
	sscount = 0;
	fixedcolormap = null;
	if (p.light != 0) {
		fixedcolormap = &colormaps[p.light*256]: *[*]u8;
		walllights = &scalelightfixed[0]: *[*]map;
		for (let i = 0; i < 48; i += 1) scalelightfixed[i] = fixedcolormap;
	};
	framecount += 1;
	validcount += 1;
};

export @symbol("R_RenderPlayerView") fn render(p: *player) void = {
	const enhanced = setblocks >= 10 && setdetail == 0 && begin_view() != 0;
	if (enhanced) apply_size();
	setup(p);
	clear_clip();
	clear_segs();
	clear_planes();
	clear_sprites();
	update();
	render_node(numnodes-1);
	update();
	draw_planes();
	update();
	masked();
	if (enhanced) {
		end_view(viewheight);
		apply_size();
	};
	update();
};

let render_pitch: int;
@symbol("R_BeginView") fn begin_view() int;
@symbol("R_EndView") fn end_view(height: int) void;
