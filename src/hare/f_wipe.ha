// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
@symbol("I_VideoBuffer") let video: *[*]u8;
@symbol("I_ReadScreen") fn snapshot(dest: *[*]u8) void;
@symbol("V_DrawBlock") fn block(x: int, y: int, w: int, h: int, src: *[*]u8) void;
@symbol("V_MarkRect") fn mark(x: int, y: int, w: int, h: int) void;
@symbol("M_Random") fn random() int;
@symbol("Z_Malloc") fn zone(n: int, tag: int, user: nullable *opaque) *opaque;
@symbol("Z_Free") fn release(ptr: *opaque) void;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, n: size) *opaque;

let active = false;
let before: nullable *[*]u8 = null;
let after: nullable *[*]u8 = null;
let heights: nullable *[*]int = null;

fn capture() *[*]u8 = {
	const buf = zone(320 * 200, 1, null): *[*]u8;
	snapshot(buf);
	return buf;
};

export @symbol("wipe_StartScreen") fn start(x: int, y: int, w: int, h: int) int = {
	_ = x; _ = y; _ = w; _ = h;
	before = capture();
	return 0;
};

export @symbol("wipe_EndScreen") fn finish(x: int, y: int, w: int, h: int) int = {
	after = capture();
	block(x, y, w, h, before as *[*]u8);
	return 0;
};

// Each melt column is a pair of palette indices.
fn transpose(buf: *[*]u16, cols: int, h: int) void = {
	const bytes = cols * h * 2;
	const tmp = zone(bytes, 1, null): *[*]u16;
	for (let y = 0; y < h; y += 1) {
		for (let x = 0; x < cols; x += 1) tmp[x * h + y] = buf[y * cols + x];
	};
	copy(buf, tmp, bytes: size);
	release(tmp);
};

fn init_melt(w: int, h: int) void = {
	transpose((before as *[*]u8): *[*]u16, w / 2, h);
	transpose((after as *[*]u8): *[*]u16, w / 2, h);
	const pos = zone(w * (size(int): int), 1, null): *[*]int;
	heights = pos;
	// Use the full width of the random stream, even in paired columns.
	pos[0] = -(random() % 16);
	for (let i = 1; i < w; i += 1) {
		const p = pos[i - 1] + random() % 3 - 1;
		pos[i] = if (p > 0) 0 else if (p < -15) -15 else p;
	};
};

fn melt(cols: int, h: int, ticks: int) bool = {
	const pos = heights as *[*]int;
	const src = (before as *[*]u8): *[*]u16;
	const end = (after as *[*]u8): *[*]u16;
	const dst = video: *[*]u16;
	let finished = true;
	for (let t = 0; t < ticks; t += 1) {
		for (let x = 0; x < cols; x += 1) {
			const p = pos[x];
			if (p >= h) continue;
			finished = false;
			if (p < 0) {
				pos[x] += 1;
				continue;
			};
			const dy = if (p < 16) p + 1 else 8;
			const split = if (p + dy > h) h else p + dy;
			for (let y = p; y < split; y += 1) dst[y * cols + x] = end[x * h + y];
			for (let y = split; y < h; y += 1) dst[y * cols + x] = src[x * h + y - split];
			pos[x] = split;
		};
	};
	return finished;
};

fn fade(n: int, ticks: int) bool = {
	const end = after as *[*]u8;
	let finished = true;
	for (let i = 0; i < n; i += 1) {
		const from = video[i]: int, to = end[i]: int;
		if (from == to) continue;
		finished = false;
		if (from < to - ticks) video[i] = (from + ticks): u8
		else if (from > to + ticks) video[i] = (from - ticks): u8
		else video[i] = end[i];
	};
	return finished;
};

export @symbol("wipe_ScreenWipe") fn wipe(kind: int, x: int, y: int,
		w: int, h: int, ticks: int) int = {
	_ = x; _ = y;
	if (!active) {
		active = true;
		copy(video, before as *[*]u8, (w * h): size);
		if (kind == 1) init_melt(w, h);
	};
	mark(0, 0, w, h);
	const finished = if (kind == 1) melt(w / 2, h, ticks) else fade(w * h, ticks);
	if (!finished) return 0;
	active = false;
	if (kind == 1) {
		release(heights as *[*]int);
		release(before as *[*]u8);
		release(after as *[*]u8);
	};
	return 1;
};
