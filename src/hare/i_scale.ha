// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type pixels = *[*]u8;
export type mode = struct {
	width: int, height: int,
	init: nullable *fn(palette: pixels) void,
	draw: *fn(x: int, y: int, right: int, bottom: int) int,
	poor: int,
};
let source: pixels = 0: uintptr: pixels;
let target: pixels = 0: uintptr: pixels;
let pitch: int = 0;
let fifth: nullable *[*]u8 = null;
let two_fifths: nullable *[*]u8 = null;
let half: nullable *[*]u8 = null;
@symbol("Z_Malloc") fn alloc_table(n: int, tag: int, owner: nullable *opaque) pixels;
@symbol("Z_Free") fn release(p: *opaque) void;
@symbol("M_CheckParm") fn option(name: pixels) int;
@symbol("puts") fn puts(line: pixels) int;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, n: size) *opaque;

fn cstr(s: str) pixels = *(&s: *pixels);
export @symbol("I_InitScale") fn buffers(src: pixels, dst: pixels, stride: int) void = {
	source = src;
	target = dst;
	pitch = stride;
};

fn nearest(p: pixels, rgb: *[3]int) u8 = {
	let best = 0, distance = 200000;
	for (let i = 0; i < 256; i += 1) {
		const r = rgb[0] - p[i*3]: int;
		const g = rgb[1] - p[i*3+1]: int;
		const b = rgb[2] - p[i*3+2]: int;
		const d = r*r + g*g + b*b;
		if (d == 0) return i: u8;
		if (d < distance) {
			best = i;
			distance = d;
		};
	};
	return best: u8;
};

fn table(p: pixels, weight: int) pixels = {
	const lookup = alloc_table(65536, 1, null);
	for (let a = 0; a < 256; a += 1) {
		for (let b = 0; b < 256; b += 1) {
			let rgb: [3]int = [0...];
			for (let i = 0; i < 3; i += 1) {
				const x = p[a*3+i]: int, y = p[b*3+i]: int;
				rgb[i] = (x*weight + y*(100-weight))/100;
			};
			lookup[a*256+b] = nearest(p, &rgb);
		};
	};
	return lookup;
};

fn stretch_tables(p: pixels) void = {
	if (fifth != null) return;
	puts(cstr("I_InitStretchTables: Generating lookup tables....\0"));
	fifth = table(p, 20);
	two_fifths = table(p, 40);
};

fn squash_table(p: pixels) void = {
	if (half != null) return;
	puts(cstr("I_InitSquashTable: Generating lookup table..\0"));
	half = table(p, 50);
};

export @symbol("I_ResetScaleTables") fn reset(p: pixels) void = {
	if (fifth != null) {
		release(fifth as *[*]u8);
		release(two_fifths as *[*]u8);
		puts(cstr("I_ResetScaleTables: Regenerating lookup tables..\0"));
		fifth = table(p, 20);
		two_fifths = table(p, 40);
	};
	if (half != null) {
		release(half as *[*]u8);
		puts(cstr("I_ResetScaleTables: Regenerating lookup table..\0"));
		half = table(p, 50);
	};
};

// A destination pixel covers five subpixels (two in 800x600).
// When it straddles a boundary, blend according to the overlap.
fn sample(at: int, stride: int, remain: int, span: int) u8 = {
	const a = source[at]: int;
	if (remain >= span) return a: u8;
	const b = source[at+stride]: int;
	if (span == 2) return (half as *[*]u8)[256*a+b];
	switch (remain) {
	case 1 => return (fifth as *[*]u8)[256*a+b];
	case 2 => return (two_fifths as *[*]u8)[256*a+b];
	case 3 => return (two_fifths as *[*]u8)[256*b+a];
	case => return (fifth as *[*]u8)[256*b+a];
	};
};

fn scale(n: int, x: int, y: int, right: int, bottom: int) int = {
	for (let row = y; row < bottom; row += 1) {
		const base = row*n*pitch;
		for (let i = x*n; i < right*n; i += 1)
			target[base+i] = source[row*320+i/n];
		for (let j = 1; j < n; j += 1)
			copy(&target[base+j*pitch+x*n], &target[base+x*n], ((right-x)*n): size);
	};
	return 1;
};

fn stretch(n: int, x: int, y: int, right: int, bottom: int) int = {
	if (x != 0 || y != 0 || right != 320 || bottom != 200) return 0;
	const scanlines = n == 5 && option(cstr("-scanline\0")) > 0;
	for (let j = 0; j < 240*n; j += 1) {
		const row = j*5/(6*n), remain = 6*n - j*5%(6*n);
		for (let i = 0; i < 320; i += 1) {
			let value = sample(row*320+i, 320, remain, 5);
			if (scanlines && j%3 == 2) value = 0;
			for (let k = 0; k < n; k += 1) target[j*pitch+i*n+k] = value;
		};
	};
	return 1;
};

fn squash(n: int, x: int, y: int, right: int, bottom: int) int = {
	if (x != 0 || y != 0 || right != 320 || bottom != 200) return 0;
	const width = if (n == 3) 800 else 256*n;
	const span = if (n == 3) 2 else 5;
	const period = if (n == 3) 5 else 4*n;
	for (let j = 0; j < 200; j += 1) {
		const base = j*n*pitch;
		for (let i = 0; i < width; i += 1) {
			const pos = i*span;
			target[base+i] = sample(j*320+pos/period, 1, period-pos%period, span);
		};
		for (let k = 1; k < n; k += 1)
			copy(&target[base+k*pitch], &target[base], width: size);
	};
	return 1;
};

fn s1(x: int, y: int, r: int, b: int) int = scale(1,x,y,r,b);
fn s2(x: int, y: int, r: int, b: int) int = scale(2,x,y,r,b);
fn s3(x: int, y: int, r: int, b: int) int = scale(3,x,y,r,b);
fn s4(x: int, y: int, r: int, b: int) int = scale(4,x,y,r,b);
fn s5(x: int, y: int, r: int, b: int) int = scale(5,x,y,r,b);
fn v1(x: int, y: int, r: int, b: int) int = stretch(1,x,y,r,b);
fn v2(x: int, y: int, r: int, b: int) int = stretch(2,x,y,r,b);
fn v3(x: int, y: int, r: int, b: int) int = stretch(3,x,y,r,b);
fn v4(x: int, y: int, r: int, b: int) int = stretch(4,x,y,r,b);
fn v5(x: int, y: int, r: int, b: int) int = stretch(5,x,y,r,b);
fn h1(x: int, y: int, r: int, b: int) int = squash(1,x,y,r,b);
fn h2(x: int, y: int, r: int, b: int) int = squash(2,x,y,r,b);
fn h3(x: int, y: int, r: int, b: int) int = squash(3,x,y,r,b);
fn h4(x: int, y: int, r: int, b: int) int = squash(4,x,y,r,b);
fn h5(x: int, y: int, r: int, b: int) int = squash(5,x,y,r,b);

export let mode_scale_1x = mode { width = 320, height = 200, init = null, draw = &s1, poor = 0 };
export let mode_scale_2x = mode { width = 640, height = 400, init = null, draw = &s2, poor = 0 };
export let mode_scale_3x = mode { width = 960, height = 600, init = null, draw = &s3, poor = 0 };
export let mode_scale_4x = mode { width = 1280, height = 800, init = null, draw = &s4, poor = 0 };
export let mode_scale_5x = mode { width = 1600, height = 1000, init = null, draw = &s5, poor = 0 };
export let mode_stretch_1x = mode { width = 320, height = 240, init = &stretch_tables, draw = &v1, poor = 1 };
export let mode_stretch_2x = mode { width = 640, height = 480, init = &stretch_tables, draw = &v2, poor = 0 };
export let mode_stretch_3x = mode { width = 960, height = 720, init = &stretch_tables, draw = &v3, poor = 0 };
export let mode_stretch_4x = mode { width = 1280, height = 960, init = &stretch_tables, draw = &v4, poor = 0 };
export let mode_stretch_5x = mode { width = 1600, height = 1200, init = &stretch_tables, draw = &v5, poor = 0 };
export let mode_squash_1x = mode { width = 256, height = 200, init = &stretch_tables, draw = &h1, poor = 1 };
export let mode_squash_2x = mode { width = 512, height = 400, init = &stretch_tables, draw = &h2, poor = 0 };
export let mode_squash_3x = mode { width = 800, height = 600, init = &squash_table, draw = &h3, poor = 0 };
export let mode_squash_4x = mode { width = 1024, height = 800, init = &stretch_tables, draw = &h4, poor = 0 };
export let mode_squash_5x = mode { width = 1280, height = 1000, init = &stretch_tables, draw = &h5, poor = 0 };
