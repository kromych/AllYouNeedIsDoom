// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later

def WIDTH: int = 320;
def HEIGHT: int = 200 - 32; // leave the status bar alone
def STATIC: int = 1;
def CACHE: int = 8;
def COMMERCIAL: int = 2;

@symbol("I_VideoBuffer") let video: *[*]u8;
@symbol("centery") let center_y: int;
@symbol("colormaps") let maps: *[*]u8;
@symbol("gamemode") let mode: int;
@symbol("Z_Malloc") fn zone(n: int, tag: int, user: nullable *opaque) *[*]u8;
@symbol("Z_Free") fn release(p: *opaque) void;
@symbol("W_CacheLumpName") fn cache(name: *[*]u8, tag: int) *[*]u8;
@symbol("R_CacheFlat") fn cache_flat(name: *[*]u8) *[*]u8;
@symbol("V_UseBuffer") fn use_buffer(buf: *[*]u8) void;
@symbol("V_RestoreBuffer") fn restore_buffer() void;
@symbol("V_DrawPatch") fn patch(x: int, y: int, p: *[*]u8) void;
@symbol("V_MarkRect") fn mark(x: int, y: int, w: int, h: int) void;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, count: size) *opaque;

export let viewwidth: int = 0;
export let viewheight: int = 0;
export let scaledviewwidth: int = 0;
export let viewwindowx: int = 0;
export let viewwindowy: int = 0;

let rows: [800]int = [0...];

export @symbol("R_InitBuffer") fn init_buffer(width: int, height: int) void = {
	viewwindowx = (render_pitch - width) >> 1;
	viewwindowy = if (width == render_pitch) 0 else (HEIGHT - height) >> 1;
	for (let y = 0; y < height; y += 1) {
		rows[y] = (viewwindowy + y) * render_pitch + viewwindowx;
	};
};

export let dc_x: int = 0;
export let dc_yl: int = 0;
export let dc_yh: int = 0;
export let dc_iscale: i32 = 0;
export let dc_texturemid: i32 = 0;
export let dc_source: nullable *[*]u8 = null;
export let dc_colormap: nullable *[*]u8 = null;
export let dc_translation: nullable *[*]u8 = null;
export let translationtables: nullable *[*]u8 = null;

fn column(scale: int, translated: bool) void = {
	if (dc_yh < dc_yl) return;
	const src = dc_source as *[*]u8;
	const light = dc_colormap as *[*]u8;
	let dst = rows[dc_yl] + dc_x * scale;
	let frac = dc_texturemid + ((dc_yl - center_y): i32) * dc_iscale;
	for (let y = dc_yl; y <= dc_yh; y += 1) {
		const row = frac >> 16;
		const color = if (translated) {
			const ramp = dc_translation as *[*]u8;
			yield ramp[src[row]];
		} else src[row & 127];
		video[dst] = light[color];
		if (scale == 2) video[dst + 1] = light[color];
		frac += dc_iscale;
		dst += render_pitch;
	};
};

export @symbol("R_DrawColumn") fn draw_column() void = column(1, false);
export @symbol("R_DrawColumnLow") fn draw_column_low() void = column(2, false);
export @symbol("R_DrawTranslatedColumn") fn draw_player() void = column(1, true);
export @symbol("R_DrawTranslatedColumnLow") fn draw_player_low() void = column(2, true);

export @symbol("R_InitTranslationTables") fn init_tables() void = {
	const ramps = zone(3 * 256, STATIC, null);
	translationtables = ramps;
	for (let i = 0; i < 256; i += 1) {
		const green = i >= 0x70 && i < 0x80;
		ramps[i] = (if (green) i - 0x10 else i): u8;
		ramps[i + 256] = (if (green) i - 0x30 else i): u8;
		ramps[i + 512] = (if (green) i - 0x50 else i): u8;
	};
};

// Sample above or below the current pixel. Both halves of a low detail
// pixel see the same offset, but usually different background colors.
const fuzz: [50]int = [
	1,-1,1,-1,1,1,-1, 1,1,-1,1,1,1,-1, 1,1,1,-1,-1,-1,-1,
	1,-1,-1,1,1,1,1,-1, 1,-1,1,1,-1,-1,1, 1,-1,-1,-1,-1,1,1,
	1,1,-1,1,1,-1,1,
];
export let fuzzpos: int = 0;

fn fuzz_column(scale: int) void = {
	if (dc_yl == 0) dc_yl = 1;
	if (dc_yh == viewheight - 1) dc_yh -= 1;
	if (dc_yh < dc_yl) return;
	let dst = rows[dc_yl] + scale * dc_x;
	for (let y = dc_yl; y <= dc_yh; y += 1) {
		const src = dst + fuzz[fuzzpos] * render_pitch;
		for (let i = 0; i < scale; i += 1) {
			video[dst + i] = maps[1536 + (video[src + i]: int)];
		};
		fuzzpos = (fuzzpos + 1) % 50;
		dst += render_pitch;
	};
};

export @symbol("R_DrawFuzzColumn") fn draw_fuzz() void = fuzz_column(1);
export @symbol("R_DrawFuzzColumnLow") fn draw_fuzz_low() void = fuzz_column(2);

export let ds_y: int = 0;
export let ds_x1: int = 0;
export let ds_x2: int = 0;
export let ds_xfrac: i32 = 0;
export let ds_yfrac: i32 = 0;
export let ds_xstep: i32 = 0;
export let ds_ystep: i32 = 0;
export let ds_source: nullable *[*]u8 = null;
export let ds_colormap: nullable *[*]u8 = null;

// These are two 6.10 coordinates. Carry from y into x is intentional.
fn pack(x: i32, y: i32) u32 =
	(((x: u32) << 10) & 0xffff0000) | (((y: u32) >> 6) & 0xffff);

fn span(scale: int) void = {
	const src = ds_source as *[*]u8;
	const light = ds_colormap as *[*]u8;
	let pos = pack(ds_xfrac, ds_yfrac);
	const step = pack(ds_xstep, ds_ystep);
	const count = ds_x2 - ds_x1 + 1;
	ds_x1 *= scale;
	ds_x2 *= scale;
	let dst = rows[ds_y] + ds_x1;
	for (let i = 0; i < count; i += 1) {
		const spot = (pos >> 26) | ((pos >> 4) & 0xfc0);
		const color = if (art_shift == 0) light[src[spot]] else {
			const width = 64u32 << (art_shift: u32);
			const x = (pos >> ((26-art_shift): u32)) & (width-1);
			const y = (pos >> ((10-art_shift): u32)) & (width-1);
			yield light[flat_pixels[y*width+x]];
		};
		video[dst] = color;
		if (scale == 2) video[dst + 1] = color;
		dst += scale;
		pos += step;
	};
};

export @symbol("R_DrawSpan") fn draw_span() void = span(1);
export @symbol("R_DrawSpanLow") fn draw_span_low() void = span(2);

let background: nullable *[*]u8 = null;

fn lump(name: str) *[*]u8 = cache(*(&name: **[*]u8), CACHE);

export @symbol("R_FillBackScreen") fn fill_background() void = {
	if (scaledviewwidth == WIDTH) {
		if (background != null) release(background as *[*]u8);
		background = null;
		return;
	};
	if (background == null) background = zone(WIDTH * HEIGHT, STATIC, null);
	const buf = background as *[*]u8;
	const name = if (mode == COMMERCIAL) "GRNROCK\0" else "FLOOR7_2\0";
	const tile = cache_flat(*(&name: **[*]u8));
	for (let y = 0; y < HEIGHT; y += 1) {
		for (let x = 0; x < WIDTH; x += 64) {
			copy(&buf[y * WIDTH + x], &tile[(y % 64) * 64], 64);
		};
	};

	use_buffer(buf);
	defer restore_buffer();
	const left = viewwindowx - 8, right = viewwindowx + scaledviewwidth;
	const top = viewwindowy - 8, bottom = viewwindowy + viewheight;
	const t = lump("brdr_t\0"), b = lump("brdr_b\0");
	const l = lump("brdr_l\0"), r = lump("brdr_r\0");
	for (let x = viewwindowx; x < right; x += 8) {
		patch(x, top, t);
		patch(x, bottom, b);
	};
	for (let y = viewwindowy; y < bottom; y += 8) {
		patch(left, y, l);
		patch(right, y, r);
	};
	patch(left, top, lump("brdr_tl\0"));
	patch(right, top, lump("brdr_tr\0"));
	patch(left, bottom, lump("brdr_bl\0"));
	patch(right, bottom, lump("brdr_br\0"));
};

export @symbol("R_VideoErase") fn erase(start: uint, n: int) void = {
	if (background == null) return;
	const buf = background as *[*]u8;
	copy(&video[start], &buf[start], n: size);
};

export @symbol("R_DrawViewBorder") fn draw_border() void = {
	if (scaledviewwidth == WIDTH) return;
	const top = (HEIGHT - viewheight) / 2;
	const side = (WIDTH - scaledviewwidth) / 2;
	erase(0, top * WIDTH + side);
	erase(((top + viewheight) * WIDTH - side): uint, top * WIDTH + side);
	for (let y = 1; y < viewheight; y += 1) {
		erase(((top + y) * WIDTH - side): uint, 2 * side);
	};
	mark(0, 0, WIDTH, HEIGHT);
};

export type image = struct { pixels: *[*]u16, w: int, h: int, id: int, shift: int };
let art_shift: int;

let render_pitch: int;
let flat_pixels: *[*]u16;
@symbol("R_WallArt") fn wall(id: int) *image;

export @symbol("R_DrawTexture") fn textured(id: int, u: int) void = {
	if (dc_yh < dc_yl) return;
	const img = wall(id), shift = art_shift;
	const x = (u >> (16-shift)) & (img.w-1);
	const light = dc_colormap as *[*]u8, src = dc_source as *[*]u8;
	let dst = rows[dc_yl]+dc_x;
	let frac = dc_texturemid + ((dc_yl-center_y): i32)*dc_iscale;
	for (let y = dc_yl; y <= dc_yh; y += 1) {
		const v = (frac: int >> (16-shift)) & ((128 << shift)-1);
		const c = img.pixels[(v % img.h)*img.w+x];
		video[dst] = if (c == 65535) light[src[v >> shift]] else light[c];
		dst += render_pitch;
		frac += dc_iscale;
	};
};

// A two-sided midtexture does not repeat vertically. Leave gaps untouched.
export @symbol("R_DrawGrate") fn grate(id: int, col: int) void = {
	if (dc_yl > dc_yh) return;
	const img = wall(id), shift = art_shift;
	const x = col & (img.w-1);
	const light = dc_colormap as *[*]u8;
	let dst = rows[dc_yl]+dc_x;
	let frac = dc_texturemid + ((dc_yl-center_y): i32)*dc_iscale;
	for (let y = dc_yl; y <= dc_yh; y += 1) {
		const v = frac: int >> (16-shift);
		if (v >= 0 && v < img.h) {
			const c = img.pixels[v*img.w+x];
			if (c != 65535) video[dst] = light[c];
		};
		dst += render_pitch;
		frac += dc_iscale;
	};
};
