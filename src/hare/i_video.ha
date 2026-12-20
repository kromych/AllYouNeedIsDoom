// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def WIDTH: int = 320;
def HEIGHT: int = 200;
def PITCH: int = 640;
type text = *[*]u8;
export @symbol("I_VideoBuffer") let video: nullable *[*]u8 = null;
export let usegamma: int = 0;
export let fb_scaling: int = 1;
export let screenvisible: int = 0;
export let screensaver_mode: int = 0;
export let usemouse: int = 0;
export let mouse_acceleration: f32 = 2.0f32;
export let mouse_threshold: int = 10;

@symbol("gammatable") let gamma: [5][256]u8;
@symbol("myargv") let args: *[*]text;
@symbol("DG_ScreenBuffer") let screen: *[*]u8;
@symbol("DG_DrawFrame") fn present() void;
@symbol("DG_SetWindowTitle") fn title(s: text) void;
@symbol("I_InitInput") fn init_input() void;
@symbol("I_GetEvent") fn poll() void;
@symbol("M_CheckParmWithArgs") fn option(key: text, count: int) int;
@symbol("DoomVideoLog") fn describe(bits: int, scale: int, manual: int) void;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *[*]u8;
@symbol("Z_Free") fn release(ptr: *opaque) void;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("strcmp") fn compare(a: text, b: text) int;
@symbol("atoi") fn number(s: text) int;
@symbol("puts") fn print(s: text) int;
fn cstr(s: str) text = *(&s: *text);

let bpp: int = 32;
let wide: [256]u32 = [0...];
let narrow: [256]u16 = [0...];

export @symbol("I_SetPalette") fn palette(src: *[*]u8) void = {
	const ramp = &gamma[usegamma];
	for (let i = 0; i < 256; i += 1) {
		const r = ramp[src[3*i]]: u32;
		const g = ramp[src[3*i+1]]: u32;
		const b = ramp[src[3*i+2]]: u32;
		wide[i] = (r << 16) | (g << 8) | b;
		narrow[i] = (((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)): u16;
	};
};

// The standalone converter leaves gaps for the caller to fill.
export @symbol("cmap_to_rgb565") fn sample(dst: *[*]u16, src: *[*]u8, count: int) void = {
	for (let i = 0; i < count; i += 1) dst[i * fb_scaling] = narrow[src[i]];
};

export @symbol("cmap_to_fb") fn expand(dst: *[*]u8, src: *[*]u8, count: int) void = {
	let at = 0;
	if (bpp == 16) {
		const out = dst: *[*]u16;
		for (let i = 0; i < count; i += 1) {
			const color = narrow[src[i]];
			for (let j = 0; j < fb_scaling; j += 1) {
				out[at] = color;
				at += 1;
			};
		};
	} else {
		const out = dst: *[*]u32;
		for (let i = 0; i < count; i += 1) {
			const color = wide[src[i]];
			for (let j = 0; j < fb_scaling; j += 1) {
				out[at] = color;
				at += 1;
			};
		};
	};
};

export @symbol("I_InitGraphics") fn init() void = {
	const mode = option(cstr("-gfxmode\0"), 1);
	bpp = 32;
	if (mode > 0) {
		const value = args[mode + 1];
		if (compare(value, cstr("rgb565\0")) == 0) {
			bpp = 16;
		} else if (compare(value, cstr("rgba8888\0")) != 0) {
			fail(cstr("Unknown gfxmode value: %s\n\0"), value);
		};
	};
	const scale = option(cstr("-scaling\0"), 1);
	fb_scaling = if (scale > 0) number(args[scale + 1]) else 2;
	if (fb_scaling < 1 || fb_scaling > 2) fail(cstr("Invalid framebuffer scale\0"));
	describe(bpp, fb_scaling, scale);
	video = zone(WIDTH * HEIGHT, 1, null);
	screenvisible = 1;
	init_input();
};

export @symbol("I_ShutdownGraphics") fn shutdown() void = release(video as *[*]u8);

export @symbol("I_FinishUpdate") fn finish() void = {
	const pixels = video as *[*]u8;
	const bytes = bpp / 8;
	const left = (PITCH - WIDTH * fb_scaling) / 2;
	for (let y = 0; y < HEIGHT; y += 1) {
		const start = (y * fb_scaling * PITCH + left) * bytes;
		expand(&screen[start]: *[*]u8, &pixels[y * WIDTH]: *[*]u8, WIDTH);
		if (fb_scaling == 2)
			copy(&screen[start + PITCH * bytes], &screen[start], (PITCH * bytes): size);
	};
	present();
};

export @symbol("I_ReadScreen") fn read(dst: *[*]u8) void = {
	copy(dst, video as *[*]u8, (WIDTH * HEIGHT): size);
};

// The original nearest-color lookup reads an unpopulated 565 table.
export @symbol("I_GetPaletteIndex") fn nearest(r: int, g: int, b: int) int = {
	_ = r; _ = g; _ = b;
	print(cstr("I_GetPaletteIndex\0"));
	return 0;
};

export @symbol("I_SetWindowTitle") fn set_title(s: *[*]u8) void = title(s);
export @symbol("I_StartTic") fn start_tic() void = poll();
export @symbol("I_StartFrame") fn start_frame() void = void;
export @symbol("I_UpdateNoBlit") fn no_blit() void = void;
export @symbol("I_BeginRead") fn begin_read() void = void;
export @symbol("I_EndRead") fn end_read() void = void;
export @symbol("I_GraphicsCheckCommandLine") fn check_args() void = void;
export @symbol("I_SetGrabMouseCallback") fn grab(f: nullable *opaque) void = { _ = f; };
export @symbol("I_EnableLoadingDisk") fn disk() void = void;
export @symbol("I_BindVideoVariables") fn bind() void = void;
export @symbol("I_DisplayFPSDots") fn dots(on: int) void = { _ = on; };
export @symbol("I_CheckIsScreensaver") fn check_saver() void = void;

// The world uses a separate indexed buffer. The UI, wipes and save thumbnails
// keep their 320x200 coordinates and the engine's original palette.
export let render_pitch: int = 320;
export let art_shift: int = 0;
export let world_rows: int = 0;
// Input can arrive between drawing walls and sprites. Latch it once per view.
let requested: int = 0;
let scale: int = 1;
let artwork: int = 3;
let mmpx: bool = false;
export @symbol("R_GetFilterPreference") fn filter_preference() int = if (mmpx) 1 else 0;
let cached_shift: int = 0;
@symbol("R_ClearArt") fn clear_art() void;
let view: [1024000]u8 = [0...];
// UI coverage cannot be inferred from the palette index. An opaque
// menu pixel can match the world sample but cover different subpixels.
export let ui_coverage: [64000]u8 = [0...];
let saved: nullable *[*]u8 = null;

@symbol("DesktopPreference") fn preference(index: int, fallback: int) int;
export @symbol("R_GetRenderPreference") fn render_preference() int = requested;
export @symbol("R_GetArtPreference") fn art_preference() int = 1 << artwork;

fn factor(name: text, index: int, maximum: int) int = {
	const i = option(name, 0);
	if (i == 0) {
		const n = preference(index, maximum);
		return if (n > 0 && n <= maximum && (n & (n-1)) == 0) n else maximum;
	};
	if (option(name, 1) != 0) {
		const v = args[i+1];
		if (v[0] != 0 && v[1] == 0 && (v[0] == 49 || v[0] == 50 || v[0] == 52 ||
			(maximum == 8 && v[0] == 56)))
			return (v[0]: int) - 48;
	};
	fail(cstr("Use 1, 2 or 4 for -render-scale and 1, 2, 4 or 8 for -art-scale.\0"));
};

export @symbol("R_ConfigureView") fn configure() int = {
	if (option(cstr("-classic\0"), 0) != 0) return 0;
	requested = factor(cstr("-render-scale\0"), 0, 4);
	const detail = factor(cstr("-art-scale\0"), 1, 8);
	artwork = if (detail == 8) 3 else detail / 2;
	mmpx = option(cstr("-mmpx\0"), 0) != 0 ||
		(option(cstr("-scale2x\0"), 0) == 0 && preference(2, 0) == 1);
	return 1;
};

export @symbol("R_CycleScale") fn cycle(key: int) void = {
	if (key == 300) requested = if (requested == 4) 1 else 2*requested
	else artwork = (artwork+1) % 4;
};

export @symbol("R_BeginView") fn begin() int = {
	if (requested == 0) return 0;
	if (cached_shift != artwork) {
		clear_art();
		cached_shift = artwork;
	};
	scale = requested;
	saved = video;
	video = &view[0]: *[*]u8;
	render_pitch = 320*scale;
	art_shift = artwork;
	return 1;
};

export @symbol("R_EndView") fn finish_view(height: int) void = {
	const dest = saved as *[*]u8;
	world_rows = height/scale;
	for (let y = 0; y < world_rows; y += 1) {
		for (let x = 0; x < 320; x += 1) {
			const c = view[(y*render_pitch+x)*scale];
			ui_coverage[320*y+x] = 0;
			dest[320*y+x] = c;
		};
	};
	video = saved;
	render_pitch = 320;
	art_shift = 0;
};

export @symbol("R_PresentView") fn present_view(dst: *[*]u32) void = {
	const ui = video as *[*]u8;
	const ratio = 4/scale;
	let colors: [256]u32 = [0...];
	for (let i = 0; i < 256; i += 1) {
		const p = wide[i];
		colors[i] = 0xff000000u32 | ((p & 255) << 16) | (p & 0xff00) | (p >> 16);
	};
	for (let y = 0; y < 800; y += 1) {
		const row = y*1280;
		if (y % ratio != 0) {
			copy(&dst[row], &dst[row-1280], 5120);
			continue;
		};
		for (let x = 0; x < 320; x += 1) {
			const i = (y/4)*320+x, c = ui[i];
			const out = row+4*x;
			if (y/4 < world_rows && ui_coverage[i] == 0) {
				const src = ((y/ratio)*320+x)*scale;
				for (let j = 0; j < 4; j += 1) dst[out+j] = colors[view[src+j/ratio]];
			} else {
				for (let j = 0; j < 4; j += 1) dst[out+j] = colors[c];
			};
		};
	};
};
