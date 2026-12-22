// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def LIMIT: int = 128;
def BRIGHT: int = 0x8000;
def SHADOW: int = 0x40000;
def TRANSLATION: int = 0xc000000;
export type bytes = *[*]u8;
export type frame = struct { rotate: int, lumps: [8]i16, flips: [8]u8 };
export type sprite = struct { count: int, frames: *[*]frame };
type lump = struct {
	name: [8]u8, file: uintptr, position: uint, length: uint, cache: uintptr, next: uintptr,
};
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	heights: [2]int, flats: [2]i16, light: i16, tags: [2]i16,
	heard: int, target: uintptr, bounds: [4]int, origin: origin,
	valid: int, things: nullable *actor,
};
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, next: nullable *actor, prev: nullable *actor,
	angle: uint, sprite: int, frame: int, links: [2]uintptr, area: **sector,
	motion: [9]int, stats: uintptr, tics: int, state: uintptr, flags: int,
};
export type state = struct { sprite: int, frame: int };
export type overlay = struct { state: nullable *state, tics: int, x: int, y: int };
type player = struct {
	body: *actor, stats: [48]u8, powers: [6]int, inventory: [37]int, message: uintptr,
	counts: [2]int, attacker: uintptr, colors: [3]int, weapons: [2]overlay,
};
export type visible = struct {
	prev: nullable *visible, next: nullable *visible,
	first: int, last: int, x: int, y: int, bottom: int, top: int,
	start: int, scale: int, step: int, origin: int, patch: int,
	colors: nullable *[*]u8, flags: int,
};
type drawseg = struct {
	wall: *opaque, first: int, last: int, scale: int, end: int, step: int,
	mask: int, bottom: int, top: int, above: *[*]i16, below: *[*]i16, columns: nullable *[*]i16,
};

export let pspritescale: int = 0;
export let pspriteiscale: int = 0;
export let negonearray: [1280]i16 = [0...];
export let screenheightarray: [1280]i16 = [0...];
export let sprites: *[*]sprite = 0: uintptr: *[*]sprite;
export let numsprites: int = 0;
export let vissprites: [128]visible = [visible { ... }...];
export let vissprite_p: nullable *visible = null;
export let vsprsortedhead: visible = visible { ... };
export let overflowsprite: visible = visible { ... };
export let mfloorclip: *[*]i16 = 0: uintptr: *[*]i16;
export let mceilingclip: *[*]i16 = 0: uintptr: *[*]i16;
export let spryscale: int = 0;
export let sprtopscreen: int = 0;
let staged: [29]frame = [frame { ... }...];
let count: int = 0;
let used: int = 0;
let clip_top: [1280]i16 = [0...];
let clip_bottom: [1280]i16 = [0...];
let light: int = 0;

let firstspritelump: int;
let lastspritelump: int;
let lumpinfo: *[*]lump;
let modifiedgame: int;
let spritewidth: *[*]int;
let spriteoffset: *[*]int;
let spritetopoffset: *[*]int;
let drawsegs: [256]drawseg;
let ds_p: *drawseg;
let viewplayer: *player;
let viewangleoffset: int;
let viewwidth: int;
let viewheight: int;
let viewx: int;
let viewy: int;
let viewz: int;
let viewsin: int;
let viewcos: int;
let centeryfrac: int;
let centerxfrac: int;
let projection: int;
let detailshift: int;
let validcount: int;
let extralight: int;
let scalelight: [16][48]bytes;
let fixedcolormap: nullable *[*]u8;
let colormaps: bytes;
let translationtables: bytes;
let dc_source: bytes;
let dc_translation: bytes;
let dc_colormap: nullable *[*]u8;
let dc_x: int;
let dc_yl: int;
let dc_yh: int;
let dc_iscale: int;
let dc_texturemid: int;
let colfunc: *fn() void;
let basecolfunc: *fn() void;
let transcolfunc: *fn() void;
let fuzzcolfunc: *fn() void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *opaque;
@symbol("W_GetNumForName") fn require(name: bytes) int;
@symbol("W_CacheLumpNum") fn load(id: int, tag: int) bytes;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("FixedDiv") fn divide(a: int, b: int) int;
@symbol("R_PointToAngle") fn angle(x: int, y: int) uint;
@symbol("R_PointOnSegSide") fn side(x: int, y: int, s: *opaque) int;
@symbol("R_RenderMaskedSegRange") fn posts(d: *drawseg, first: int, last: int) void;
@symbol("I_Error") fn fail(msg: bytes, ...) never;
@symbol("strncasecmp") fn compare(a: bytes, b: bytes, n: size) int;

fn cstr(s: str) bytes = *(&s: *bytes);
fn min(a: int, b: int) int = if (a < b) a else b;
fn max(a: int, b: int) int = if (a > b) a else b;
fn abs(n: int) int = if (n < 0) -n else n;

export @symbol("R_InstallSpriteLump") fn install(id: int, index: uint, rot: uint, flip: int) void = {
	if (index >= 29 || rot > 8) fail(cstr("R_InstallSpriteLump: invalid frame or rotation\0"));
	count = max(count, (index: int)+1);
	const f = &staged[index];
	if (f.rotate == 0 || (rot == 0 && f.rotate == 1))
		fail(cstr("R_InitSprites: conflicting rotations\0"));
	const image = (id-firstspritelump): i16;
	if (rot == 0) {
		f.rotate = 0;
		for (let j = 0; j < 8; j += 1) {
			f.lumps[j] = image;
			f.flips[j] = flip: u8;
		};
	} else {
		f.rotate = 1;
		if (f.lumps[rot-1] != -1) fail(cstr("R_InitSprites: duplicate rotation\0"));
		f.lumps[rot-1] = image;
		f.flips[rot-1] = flip: u8;
	};
};

export @symbol("R_InitSpriteDefs") fn definitions(names: *[*]nullable *[*]u8) void = {
	numsprites = 0;
	for (names[numsprites] != null) numsprites += 1;
	if (numsprites == 0) return;
	sprites = zone(numsprites*(size(sprite): int), 1, null): *[*]sprite;
	for (let i = 0; i < numsprites; i += 1) {
		count = 0;
		for (let j = 0; j < 29; j += 1)
			staged[j] = frame { rotate = -1, lumps = [-1...], flips = [255...] };
		for (let j = firstspritelump; j <= lastspritelump; j += 1) {
			const name = &lumpinfo[j].name[0]: bytes;
			if (compare(name, names[i] as *[*]u8, 4) != 0) continue;
			const id = if (modifiedgame != 0) require(name) else j;
			install(id, (name[4]: uint)-65, (name[5]: uint)-48, 0);
			if (name[6] != 0) install(j, (name[6]: uint)-65, (name[7]: uint)-48, 1);
		};
		sprites[i].count = count;
		if (count == 0) continue;
		const list = zone(count*(size(frame): int), 1, null): *[*]frame;
		for (let j = 0; j < count; j += 1) {
			for (let k = 0; k < 8; k += 1) {
				if (staged[j].lumps[k] == -1) fail(cstr("R_InitSprites: missing frame or rotation\0"));
			};
			list[j] = staged[j];
		};
		sprites[i].frames = list;
	};
};

export @symbol("R_InitSprites") fn init(names: *[*]nullable *[*]u8) void = {
	for (let i = 0; i < 1280; i += 1) negonearray[i] = -1;
	definitions(names);
};

export @symbol("R_ClearSprites") fn clear() void = {
	used = 0;
	vissprite_p = &vissprites[0];
};

export @symbol("R_NewVisSprite") fn new_sprite() *visible = {
	if (used == LIMIT) return &overflowsprite;
	const v = &vissprites[used];
	used += 1;
	vissprite_p = ((v: uintptr) + (size(visible): uintptr)): *visible;
	return v;
};

export @symbol("R_DrawMaskedColumn") fn masked(p: bytes) void = {
	const base = dc_texturemid;
	for (p[0] != 255) {
		const y = sprtopscreen + spryscale*(p[0]: int);
		const end = y + spryscale*(p[1]: int);
		dc_yl = max((y+UNIT-1) >> 16, (mceilingclip[dc_x]: int)+1);
		dc_yh = min((end-1) >> 16, (mfloorclip[dc_x]: int)-1);
		if (dc_yl <= dc_yh) {
			dc_source = &p[3]: bytes;
			dc_texturemid = base - (p[0]: int)*UNIT;
			colfunc();
		};
		p = &p[(p[1]: int)+4]: bytes;
	};
	dc_texturemid = base;
};

export @symbol("R_DrawVisSprite") fn paint(v: *visible, first: int, last: int) void = {
	const data = load(firstspritelump+v.patch, 8);
	const columns = &data[8]: *[*]int;
	dc_colormap = v.colors;
	if (dc_colormap == null) colfunc = fuzzcolfunc
	else if ((v.flags & TRANSLATION) != 0) {
		colfunc = transcolfunc;
		dc_translation = &translationtables[((v.flags & TRANSLATION) >> 18)-256]: bytes;
	};
	dc_iscale = abs(v.step) >> detailshift;
	dc_texturemid = v.origin;
	spryscale = v.scale;
	sprtopscreen = centeryfrac - mul(v.origin, v.scale);
	if (art_shift != 0 && dc_colormap != null) {
		draw_art(v, sprite_art(firstspritelump+v.patch, data));
		colfunc = basecolfunc;
		return;
	};
	let frac = v.start;
	dc_x = v.first;
	for (dc_x <= v.last; dc_x += 1) {
		masked(&data[columns[frac >> 16]]: bytes);
		frac += v.step;
	};
	colfunc = basecolfunc;
};

fn select_light(s: *sector) void = {
	light = max(0, min(15, ((s.light: int) >> 4)+extralight));
};

fn palette(invisible: bool, frame_id: int, level: int) nullable *[*]u8 = {
	if (invisible) return null;
	if (fixedcolormap != null) return fixedcolormap;
	if ((frame_id & BRIGHT) != 0) return colormaps;
	return scalelight[light][min(47, level)];
};

fn place(v: *visible, first: int, last: int, id: int, flip: bool, scale: int, inverse: int) void = {
	v.first = max(0, first);
	v.last = min(viewwidth-1, last);
	v.patch = id;
	v.scale = scale << detailshift;
	v.step = if (flip) -inverse else inverse;
	v.start = if (flip) spritewidth[id]-1 else 0;
	v.start += v.step*(v.first-first);
};

export @symbol("R_ProjectSprite") fn project(m: *actor) void = {
	const x = m.x-viewx, y = m.y-viewy;
	const depth = mul(x, viewcos)+mul(y, viewsin);
	if (depth < 4*UNIT) return;
	const lateral = mul(x, viewsin)-mul(y, viewcos);
	if (abs(lateral) > (depth << 2)) return;
	const scale = divide(projection, depth);
	const f = &sprites[m.sprite].frames[m.frame & 0x7fff];
	let rot = 0u;
	if (f.rotate != 0) rot = (angle(m.x, m.y)-m.angle+0x90000000u) >> 29;
	const id = f.lumps[rot]: int;
	const left = lateral-spriteoffset[id];
	const first = (centerxfrac + mul(left, scale)) >> 16;
	const last = ((centerxfrac + mul(left+spritewidth[id], scale)) >> 16)-1;
	if (first > viewwidth || last < 0) return;
	const v = new_sprite();
	place(v, first, last, id, f.flips[rot] != 0, scale, divide(UNIT, scale));
	v.flags = m.flags;
	v.x = m.x;
	v.y = m.y;
	v.bottom = m.z;
	v.top = m.z+spritetopoffset[id];
	v.origin = v.top-viewz;
	v.colors = palette((m.flags & SHADOW) != 0, m.frame, (scale/(render_pitch/320)) >> (12-detailshift));
};

export @symbol("R_AddSprites") fn add(s: *sector) void = {
	if (s.valid == validcount) return;
	s.valid = validcount;
	select_light(s);
	let item = s.things;
	for (item != null) {
		const m = item as *actor;
		project(m);
		item = m.next;
	};
};

export @symbol("R_DrawPSprite") fn weapon(p: *overlay) void = {
	const st = p.state as *state;
	const f = &sprites[st.sprite].frames[st.frame & 0x7fff];
	const id = f.lumps[0]: int;
	const left = p.x-160*UNIT-spriteoffset[id];
	const first = (centerxfrac + mul(left, pspritescale)) >> 16;
	const last = ((centerxfrac + mul(left+spritewidth[id], pspritescale)) >> 16)-1;
	if (first > viewwidth || last < 0) return;
	let v = visible { ... };
	place(&v, first, last, id, f.flips[0] != 0, pspritescale, pspriteiscale);
	v.origin = 100*UNIT+UNIT/2-p.y+spritetopoffset[id];
	const cloak = viewplayer.powers[2];
	v.colors = palette(cloak > 128 || (cloak & 8) != 0, st.frame, 47);
	paint(&v, v.first, v.last);
};

export @symbol("R_DrawPlayerSprites") fn weapons() void = {
	select_light(*viewplayer.body.area);
	mfloorclip = &screenheightarray[0]: *[*]i16;
	mceilingclip = &negonearray[0]: *[*]i16;
	for (let i = 0; i < 2; i += 1) {
		const p = &viewplayer.weapons[i];
		if (p.state != null) weapon(p);
	};
};

// Stable insertion into a circular list, from the smallest scale to the largest.
export @symbol("R_SortVisSprites") fn sort() void = {
	const head = &vsprsortedhead;
	head.next = head;
	head.prev = head;
	for (let i = 0; i < used; i += 1) {
		const v = &vissprites[i];
		let prev = head.prev as *visible;
		for (prev != head && prev.scale > v.scale) prev = prev.prev as *visible;
		const next = prev.next as *visible;
		v.prev = prev;
		v.next = next;
		prev.next = v;
		next.prev = v;
	};
};

fn walls() int = (((ds_p: uintptr)-(&drawsegs[0]: uintptr))/(size(drawseg): uintptr)): int;

export @symbol("R_DrawSprite") fn draw(v: *visible) void = {
	for (let x = v.first; x <= v.last; x += 1) {
		clip_bottom[x] = -2;
		clip_top[x] = -2;
	};
	for (let i = walls()-1; i >= 0; i -= 1) {
		const d = &drawsegs[i];
		const first = max(d.first, v.first), last = min(d.last, v.last);
		if (first > last || (d.mask == 0 && d.columns == null)) continue;
		if (max(d.scale, d.end) < v.scale ||
			(min(d.scale, d.end) < v.scale && side(v.x, v.y, d.wall) == 0)) {
			if (d.columns != null) posts(d, first, last);
			continue;
		};
		const below = (d.mask & 1) != 0 && v.bottom < d.bottom;
		const above = (d.mask & 2) != 0 && v.top > d.top;
		for (let x = first; x <= last; x += 1) {
			if (below && clip_bottom[x] == -2) clip_bottom[x] = d.below[x];
			if (above && clip_top[x] == -2) clip_top[x] = d.above[x];
		};
	};
	for (let x = v.first; x <= v.last; x += 1) {
		if (clip_bottom[x] == -2) clip_bottom[x] = viewheight: i16;
		if (clip_top[x] == -2) clip_top[x] = -1;
	};
	mfloorclip = &clip_bottom[0]: *[*]i16;
	mceilingclip = &clip_top[0]: *[*]i16;
	paint(v, v.first, v.last);
};

export @symbol("R_DrawMasked") fn draw_all() void = {
	sort();
	const head = &vsprsortedhead;
	let v = head.next as *visible;
	for (v != head) {
		draw(v);
		v = v.next as *visible;
	};
	for (let i = walls()-1; i >= 0; i -= 1) {
		const d = &drawsegs[i];
		if (d.columns != null) posts(d, d.first, d.last);
	};
	if (viewangleoffset == 0) weapons();
};

export type image = struct { pixels: *[*]u16, w: int, h: int, id: int, shift: int };
let art_shift: int;

let render_pitch: int;
@symbol("I_VideoBuffer") let video: bytes;
@symbol("R_SpriteArt") fn sprite_art(id: int, data: bytes) *image;

fn draw_art(v: *visible, img: *image) void = {
	const shift = art_shift, light = dc_colormap as *[*]u8;
	const upper = max(0, (sprtopscreen+UNIT-1) >> 16);
	const lower = min(viewheight-1, (sprtopscreen+spryscale*(img.h >> shift)-1) >> 16);
	let frac = v.start;
	for (let x = v.first; x <= v.last; x += 1) {
		const u = frac >> (16-shift);
		frac += v.step;
		if (u < 0 || u >= img.w) continue;
		const a = max(upper, (mceilingclip[x]: int)+1);
		const b = min(lower, (mfloorclip[x]: int)-1);
		for (let y = a; y <= b; y += 1) {
			const row = (v.origin+(y-(centeryfrac >> 16))*dc_iscale) >> (16-shift);
			if (row < 0 || row >= img.h) continue;
			const c = img.pixels[row*img.w+u];
			if (c == 65535) continue;
			const k = if ((v.flags & TRANSLATION) != 0) dc_translation[c] else c: u8;
			video[y*render_pitch+x] = light[k];
		};
	};
};
