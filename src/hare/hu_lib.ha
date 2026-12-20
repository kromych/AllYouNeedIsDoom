// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def CAPACITY: int = 80;
def WIDTH: int = 320;
def CURSOR: int = 95;

export type glyph = struct { width: i16, height: i16 };
export type font = *[*]*glyph;
export type line = struct {
	x: int, y: int, face: font, first: int,
	text: [81]u8, count: int, dirty: int,
};
export type history = struct {
	rows: [4]line, height: int, current: int, on: *int, visible: int,
};
export type prompt = struct {
	row: line, margin: int, on: *int, visible: int,
};

@symbol("automapactive") let automap: int;
@symbol("viewwindowx") let left: int;
@symbol("viewwindowy") let top: int;
@symbol("viewwidth") let width: int;
@symbol("viewheight") let height: int;
@symbol("toupper") fn upper(ch: int) int;
@symbol("V_DrawPatchDirect") fn paint(x: int, y: int, image: *glyph) void;
@symbol("R_VideoErase") fn restore(start: int, bytes: int) void;

export @symbol("HUlib_init") fn init() void = void;

export @symbol("HUlib_clearTextLine") fn clear(l: *line) void = {
	l.count = 0;
	l.text[0] = 0;
	l.dirty = 1;
};

export @symbol("HUlib_initTextLine") fn init_line(l: *line, x: int, y: int,
		face: font, first: int) void = {
	l.x = x;
	l.y = y;
	l.face = face;
	l.first = first;
	clear(l);
};

export @symbol("HUlib_addCharToTextLine") fn push(l: *line, ch: u8) int = {
	if (l.count == CAPACITY) return 0;
	l.text[l.count] = ch;
	l.count += 1;
	l.text[l.count] = 0;
	l.dirty = 4;
	return 1;
};

export @symbol("HUlib_delCharFromTextLine") fn pop(l: *line) int = {
	if (l.count == 0) return 0;
	l.count -= 1;
	l.text[l.count] = 0;
	l.dirty = 4;
	return 1;
};

fn extend(l: *line, text: *[*]u8) void = {
	for (let i = 0z; text[i] != 0; i += 1) {
		if (push(l, text[i]) == 0) break;
	};
};

export @symbol("HUlib_drawTextLine") fn draw(l: *line, cursor: int) void = {
	let x = l.x;
	for (let i = 0; i < l.count; i += 1) {
		const ch = upper(l.text[i]: int);
		if (ch == 32 || ch < l.first || ch > CURSOR) {
			x += 4;
			if (x >= WIDTH) break;
			continue;
		};
		const g = l.face[ch - l.first];
		if (x + (g.width: int) > WIDTH) break;
		paint(x, l.y, g);
		x += g.width: int;
	};
	if (cursor != 0) {
		const g = l.face[CURSOR - l.first];
		if (x + (g.width: int) <= WIDTH) paint(x, l.y, g);
	};
};

export @symbol("HUlib_eraseTextLine") fn erase(l: *line) void = {
	if (l.dirty == 0) return;
	l.dirty -= 1;
	if (automap != 0 || left == 0) return;
	// The 3-D view redraws itself. Restore only the exposed border.
	const end = l.y + (l.face[0].height: int) + 1;
	for (let y = l.y; y < end; y += 1) {
		const start = WIDTH * y;
		if (y < top || y >= top + height) {
			restore(start, WIDTH);
		} else {
			restore(start, left);
			restore(start + left + width, left);
		};
	};
};

export @symbol("HUlib_initSText") fn init_history(s: *history, x: int, y: int,
		h: int, face: font, first: int, on: *int) void = {
	s.height = h;
	s.current = 0;
	s.on = on;
	s.visible = 1;
	const step = (face[0].height: int) + 1;
	for (let i = 0; i < h; i += 1)
		init_line(&s.rows[i], x, y - i * step, face, first);
};

export @symbol("HUlib_addLineToSText") fn advance(s: *history) void = {
	s.current = (s.current + 1) % s.height;
	clear(&s.rows[s.current]);
	for (let i = 0; i < s.height; i += 1) s.rows[i].dirty = 4;
};

export @symbol("HUlib_addMessageToSText") fn message(s: *history,
		prefix: nullable *[*]u8, body: *[*]u8) void = {
	advance(s);
	const l = &s.rows[s.current];
	if (prefix != null) extend(l, prefix: *[*]u8);
	extend(l, body);
};

export @symbol("HUlib_drawSText") fn draw_history(s: *history) void = {
	if (*s.on == 0) return;
	let row = s.current;
	for (let i = 0; i < s.height; i += 1) {
		draw(&s.rows[row], 0);
		if (row == 0) row = s.height;
		row -= 1;
	};
};

export @symbol("HUlib_eraseSText") fn erase_history(s: *history) void = {
	for (let i = 0; i < s.height; i += 1) {
		if (s.visible != 0 && *s.on == 0) s.rows[i].dirty = 4;
		erase(&s.rows[i]);
	};
	s.visible = *s.on;
};

export @symbol("HUlib_initIText") fn init_prompt(p: *prompt, x: int, y: int,
		face: font, first: int, on: *int) void = {
	p.margin = 0;
	p.on = on;
	p.visible = 1;
	init_line(&p.row, x, y, face, first);
};

export @symbol("HUlib_delCharFromIText") fn backspace(p: *prompt) void = {
	if (p.row.count > p.margin) pop(&p.row);
};

export @symbol("HUlib_eraseLineFromIText") fn clear_input(p: *prompt) void = {
	for (p.row.count > p.margin) pop(&p.row);
};

export @symbol("HUlib_resetIText") fn reset(p: *prompt) void = {
	p.margin = 0;
	clear(&p.row);
};

export @symbol("HUlib_addPrefixToIText") fn set_prefix(p: *prompt, text: *[*]u8) void = {
	extend(&p.row, text);
	p.margin = p.row.count;
};

export @symbol("HUlib_keyInIText") fn key(p: *prompt, input: u8) int = {
	const ch = upper(input: int);
	if (ch >= 32 && ch <= CURSOR) {
		push(&p.row, ch: u8);
	} else if (ch == 127) {
		backspace(p);
	} else if (ch != 13) return 0;
	return 1;
};

export @symbol("HUlib_drawIText") fn draw_prompt(p: *prompt) void = {
	if (*p.on != 0) draw(&p.row, 1);
};

export @symbol("HUlib_eraseIText") fn erase_prompt(p: *prompt) void = {
	if (p.visible != 0 && *p.on == 0) p.row.dirty = 4;
	erase(&p.row);
	p.visible = *p.on;
};
