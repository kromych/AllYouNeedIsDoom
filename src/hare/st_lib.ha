// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def TOP: int = 200 - 32;
export type patch = struct { width: i16, height: i16, left: i16, top: i16 };
export type number = struct {
	x: int, y: int, width: int, old: int, value: *int, on: *int,
	digits: *[*]*patch, data: int,
};
export type percent = struct { num: number, sign: *patch };
export type icon = struct {
	x: int, y: int, old: int, value: *int, on: *int,
	images: *[*]*patch, data: int,
};
export type indicator = struct {
	x: int, y: int, old: int, value: *int, on: *int,
	image: *patch, data: int,
};

@symbol("st_backing_screen") let backing: *[*]u8;
@symbol("V_CopyRect") fn copy(sx: int, sy: int, src: *[*]u8,
		w: int, h: int, x: int, y: int) void;
@symbol("V_DrawPatch") fn draw(x: int, y: int, image: *patch) void;
@symbol("W_CacheLumpName") fn cache(name: *[*]u8, tag: int) *patch;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);
export let sttminus: *patch = 0: uintptr: *patch;

export @symbol("STlib_init") fn init() void = {
	sttminus = cache(cstr("STTMINUS\0"), 1);
};

export @symbol("STlib_initNum") fn init_num(n: *number, x: int, y: int,
		digits: *[*]*patch, value: *int, on: *int, width: int) void = {
	n.x = x;
	n.y = y;
	n.width = width;
	n.old = 0;
	n.value = value;
	n.on = on;
	n.digits = digits;
};

export @symbol("STlib_drawNum") fn draw_num(n: *number, refresh: int) void = {
	_ = refresh;
	const w = n.digits[0].width: int;
	const h = n.digits[0].height: int;
	n.old = *n.value;
	let value = n.old;
	const negative = value < 0;
	if (negative) {
		if (n.width == 2 && value < -9) value = -9;
		if (n.width == 3 && value < -99) value = -99;
		value = -value;
	};

	const left = n.x - n.width * w;
	if (n.y < TOP) fail(cstr("drawNum: n->y - ST_Y < 0\0"));
	copy(left, n.y - TOP, backing, w * n.width, h, left, n.y);
	if (value == 1994) return; // no ammo counter for this weapon

	let x = n.x;
	if (value == 0) draw(x - w, n.y, n.digits[0]);
	for (let places = n.width; value != 0 && places != 0; places -= 1) {
		x -= w;
		draw(x, n.y, n.digits[value % 10]);
		value /= 10;
	};
	if (negative) draw(x - 8, n.y, sttminus);
};

export @symbol("STlib_updateNum") fn update_num(n: *number, refresh: int) void = {
	if (*n.on != 0) draw_num(n, refresh);
};

export @symbol("STlib_initPercent") fn init_percent(p: *percent, x: int, y: int,
		digits: *[*]*patch, value: *int, on: *int, sign: *patch) void = {
	init_num(&p.num, x, y, digits, value, on, 3);
	p.sign = sign;
};

export @symbol("STlib_updatePercent") fn update_percent(p: *percent, refresh: int) void = {
	if (refresh != 0 && *p.num.on != 0) draw(p.num.x, p.num.y, p.sign);
	update_num(&p.num, refresh);
};

export @symbol("STlib_initMultIcon") fn init_icon(i: *icon, x: int, y: int,
		images: *[*]*patch, value: *int, on: *int) void = {
	i.x = x;
	i.y = y;
	i.old = -1;
	i.value = value;
	i.on = on;
	i.images = images;
};

export @symbol("STlib_updateMultIcon") fn update_icon(i: *icon, refresh: int) void = {
	if (*i.on == 0 || *i.value == -1) return;
	if (refresh == 0 && i.old == *i.value) return;
	if (i.old != -1) {
		const prev = i.images[i.old];
		const x = i.x - prev.left: int;
		const y = i.y - prev.top: int;
		if (y < TOP) fail(cstr("updateMultIcon: y - ST_Y < 0\0"));
		copy(x, y - TOP, backing, prev.width: int, prev.height: int, x, y);
	};
	draw(i.x, i.y, i.images[*i.value]);
	i.old = *i.value;
};

export @symbol("STlib_initBinIcon") fn init_indicator(i: *indicator, x: int, y: int,
		image: *patch, value: *int, on: *int) void = {
	i.x = x;
	i.y = y;
	i.old = 0;
	i.value = value;
	i.on = on;
	i.image = image;
};

export @symbol("STlib_updateBinIcon") fn update_indicator(i: *indicator, refresh: int) void = {
	if (*i.on == 0 || (refresh == 0 && i.old == *i.value)) return;
	const x = i.x - i.image.left: int;
	const y = i.y - i.image.top: int;
	if (y < TOP) fail(cstr("updateBinIcon: y - ST_Y < 0\0"));
	if (*i.value != 0) {
		draw(i.x, i.y, i.image);
	} else {
		copy(x, y - TOP, backing, i.image.width: int, i.image.height: int, x, y);
	};
	i.old = *i.value;
};
