// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def WIDTH: int = 320;
def HEIGHT: int = 200;
def NORMAL: int = 0;
def FLIPPED: int = 1;
def TINT: int = 2;
def XLA: int = 3;
def SHADOW: int = 4;
export type bytes = *[*]u8;
export type patch = struct { w: i16, h: i16, left: i16, top: i16, first: int };
export type clip = nullable *fn(p: *patch, x: int, y: int) int;
export let tinttable: nullable *[*]u8 = null;
export let xlatab: nullable *[*]u8 = null;
export let dirtybox: [4]int = [0...];
let dest: bytes = 0: uintptr: bytes;
let filter: clip = null;
let I_VideoBuffer: bytes;
let ui_coverage: [64000]u8;
let usemouse: int;
let mouse_acceleration: f32;
let mouse_threshold: int;
@symbol("M_AddToBox") fn include_point(box: *[4]int, x: int, y: int) void;
@symbol("I_Error") fn fail(msg: bytes, ...) never;
@symbol("I_GetPaletteIndex") fn color(r: int, g: int, b: int) int;
@symbol("W_CacheLumpName") fn load(name: bytes, tag: int) bytes;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) bytes;
@symbol("Z_Free") fn release(p: *opaque) void;
@symbol("M_WriteFile") fn write_file(path: bytes, data: bytes, length: int) int;
@symbol("M_FileExists") fn exists(path: bytes) int;
@symbol("DoomShotName") fn shot_name(out: bytes, format: bytes, index: int, extension: bytes) void;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, size_: size) *opaque;
@symbol("memset") fn fill(dst: *opaque, value: int, size_: size) *opaque;

fn cstr(s: str) bytes = *(&s: *bytes);
fn check(x: int, y: int, w: int, h: int) void = {
	if (x < 0 || y < 0 || w < 0 || h < 0 || x > WIDTH-w || y > HEIGHT-h)
		fail(cstr("V_Draw: rectangle outside screen\0"));
};

export @symbol("V_Init") fn init() void = void;
export @symbol("V_UseBuffer") fn use_buffer(b: bytes) void = { dest = b; };
export @symbol("V_RestoreBuffer") fn restore() void = { dest = I_VideoBuffer; };
export @symbol("V_SetPatchClipCallback") fn set_clip(f: clip) void = { filter = f; };

export @symbol("V_MarkRect") fn mark(x: int, y: int, w: int, h: int) void = {
	if (dest != I_VideoBuffer) return;
	include_point(&dirtybox, x, y);
	include_point(&dirtybox, x+w-1, y+h-1);
};

fn blit(x: int, y: int, w: int, h: int, src: bytes, stride: int) void = {
	check(x, y, w, h);
	mark(x, y, w, h);
	for (let row = 0; row < h; row += 1) {
		if (dest == I_VideoBuffer) fill(&ui_coverage[(y+row)*WIDTH+x], 1, w: size);
		copy(&dest[(y+row)*WIDTH+x], &src[row*stride], w: size);
	};
};

export @symbol("V_CopyRect") fn copy_rect(sx: int, sy: int, src: bytes, w: int, h: int, x: int, y: int) void = {
	check(sx, sy, w, h);
	blit(x, y, w, h, &src[sy*WIDTH+sx]: bytes, WIDTH);
};
export @symbol("V_DrawBlock") fn block(x: int, y: int, w: int, h: int, src: bytes) void =
	blit(x, y, w, h, src, w);
export @symbol("V_DrawRawScreen") fn raw(src: bytes) void = {
	if (dest == I_VideoBuffer) fill(&ui_coverage, 1, 64000);
	copy(dest, src, 64000);
};

fn paint(x: int, y: int, p: *patch, mode: int) void = {
	x -= p.left: int;
	y -= p.top: int;
	let w = p.w: int;
	const h = p.h: int;
	if (filter != null && (mode == NORMAL || mode == FLIPPED || mode == XLA)) {
		const accept = filter as *fn(p: *patch, x: int, y: int) int;
		if (accept(p, x, y) == 0) return;
	};
	// Widescreen pages and status bars extend the original artwork on both sides.
	let first = 0;
	if (mode == NORMAL && x == 0 && y == 0 && w > WIDTH && (h == HEIGHT || h == 32)) {
		first = (w-WIDTH)/2;
		w = WIDTH;
	};
	check(x, y, w, h);
	if (mode == NORMAL || mode == FLIPPED) mark(x, y, w, h);
	const data = p: bytes, starts = &p.first: *[*]int;
	for (let col = 0; col < w; col += 1) {
		const i = if (mode == FLIPPED) w-1-col else col;
		let post = &data[starts[first+i]]: bytes;
		for (post[0] != 255) {
			const row = y+(post[0]: int), n = post[1]: int;
			let pos = row*WIDTH+x+col;
			for (let j = 0; j < n && row+j < y+h; j += 1) {
				const pixel = post[3+j];
				if (dest == I_VideoBuffer) ui_coverage[pos] = 1;
				switch (mode) {
				case TINT =>
					const table = tinttable as *[*]u8;
					dest[pos] = table[(dest[pos]: int)*256+(pixel: int)];
				case XLA =>
					const table = xlatab as *[*]u8;
					dest[pos] = table[(pixel: int)*256+(dest[pos]: int)];
				case SHADOW =>
					if (x+col+2 < WIDTH && row+j+2 < HEIGHT) {
						const table = tinttable as *[*]u8;
						const shade = pos+2*WIDTH+2;
						if (dest == I_VideoBuffer) ui_coverage[shade] = 1;
						dest[shade] = table[(dest[shade]: int)*256];
					};
					dest[pos] = pixel;
				case => dest[pos] = pixel;
				};
				pos += WIDTH;
			};
			post = &post[n+4]: bytes;
		};
	};
};

export @symbol("V_DrawPatch") fn draw(x: int, y: int, p: *patch) void = paint(x, y, p, NORMAL);
export @symbol("V_DrawPatchDirect") fn direct(x: int, y: int, p: *patch) void = draw(x, y, p);
export @symbol("V_DrawPatchFlipped") fn flipped(x: int, y: int, p: *patch) void = paint(x, y, p, FLIPPED);
export @symbol("V_DrawTLPatch") fn tinted(x: int, y: int, p: *patch) void = paint(x, y, p, TINT);
export @symbol("V_DrawAltTLPatch") fn alt(x: int, y: int, p: *patch) void = tinted(x, y, p);
export @symbol("V_DrawXlaPatch") fn xla(x: int, y: int, p: *patch) void = paint(x, y, p, XLA);
export @symbol("V_DrawShadowedPatch") fn shadow(x: int, y: int, p: *patch) void = paint(x, y, p, SHADOW);
export @symbol("V_LoadTintTable") fn load_tint() void = { tinttable = load(cstr("TINTTAB\0"), 1); };
export @symbol("V_LoadXlaTable") fn load_xla() void = { xlatab = load(cstr("XLATAB\0"), 1); };

export @symbol("V_DrawHorizLine") fn horizontal(x: int, y: int, w: int, c: int) void = {
	if (w > 0) {
		fill(&ui_coverage[y*WIDTH+x], 1, w: size);
		fill(&I_VideoBuffer[y*WIDTH+x], c, w: size);
	};
};
export @symbol("V_DrawVertLine") fn vertical(x: int, y: int, h: int, c: int) void = {
	for (let i = 0; i < h; i += 1) {
		ui_coverage[(y+i)*WIDTH+x] = 1;
		I_VideoBuffer[(y+i)*WIDTH+x] = c: u8;
	};
};
export @symbol("V_DrawFilledBox") fn filled(x: int, y: int, w: int, h: int, c: int) void = {
	for (let i = 0; i < h; i += 1) horizontal(x, y+i, w, c);
};
export @symbol("V_DrawBox") fn box(x: int, y: int, w: int, h: int, c: int) void = {
	horizontal(x, y, w, c);
	horizontal(x, y+h-1, w, c);
	vertical(x, y, h, c);
	vertical(x+w-1, y, h, c);
};

fn word(buf: bytes, pos: int, value: int) void = {
	buf[pos] = value: u8;
	buf[pos+1] = (value >> 8): u8;
};

export @symbol("WritePCXfile") fn pcx(path: bytes, data: bytes, w: int, h: int, palette: bytes) void = {
	const buf = zone(w*h*2+1000, 1, null);
	defer release(buf);
	fill(buf, 0, 128);
	buf[0] = 10;
	buf[1] = 5;
	buf[2] = 1;
	buf[3] = 8;
	word(buf, 8, w-1);
	word(buf, 10, h-1);
	word(buf, 12, w);
	word(buf, 14, h);
	buf[65] = 1;
	word(buf, 66, w);
	word(buf, 68, 2);
	let n = 128;
	for (let i = 0; i < w*h; i += 1) {
		if (data[i] >= 192) {
			buf[n] = 193;
			n += 1;
		};
		buf[n] = data[i];
		n += 1;
	};
	buf[n] = 12;
	copy(&buf[n+1], palette, 768);
	write_file(path, buf, n+769);
};

export @symbol("V_ScreenShot") fn screenshot(format: bytes) void = {
	let name: [16]u8 = [0...];
	const path = &name[0]: bytes;
	for (let i = 0; i < 100; i += 1) {
		shot_name(path, format, i, cstr("pcx\0"));
		if (exists(path) == 0) {
			pcx(path, I_VideoBuffer, WIDTH, HEIGHT, load(cstr("PLAYPAL\0"), 8));
			return;
		};
	};
	fail(cstr("V_ScreenShot: no available filename\0"));
};

export @symbol("V_DrawMouseSpeedBox") fn speed_box(speed: int) void = {
	const bg = color(119, 119, 119);
	const border = color(85, 85, 85);
	const red = color(255, 0, 0);
	const black = color(0, 0, 0);
	const yellow = color(255, 255, 0);
	const white = color(255, 255, 255);
	const a = mouse_acceleration, limit = mouse_threshold;
	if (usemouse == 0 || limit <= 0 || a <= 0.0f32 || (a > 0.99f32 && a < 1.01f32)) return;
	filled(190, 15, 120, 9, bg);
	box(190, 15, 120, 9, border);
	if (speed >= limit) speed = limit+(((speed-limit): f32)/a): int;
	let n = speed*40/limit;
	if (n > 119) n = 119;
	horizontal(191, 19, 118, black);
	horizontal(191, 19, if (n < 40) n else 40, white);
	if (n >= 40) horizontal(230, 19, n-40, yellow);
	vertical(230, 16, 7, red);
};
