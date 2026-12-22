// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def ENTER: u8 = 13;
def ESCAPE: u8 = 27;
def ALL: u8 = 5;
def TIMEOUT: int = 4 * 35;
type text = *[*]u8;
export type glyph = struct { width: i16, height: i16 };
type font = *[*]nullable *glyph;
type line = struct {
	x: int, y: int, face: nullable *opaque, first: int,
	text: [81]u8, count: int, dirty: int,
};
type history = struct {
	rows: [4]line, height: int, current: int, on: nullable *int, visible: int,
};
type prompt = struct { row: line, margin: int, on: nullable *int, visible: int };
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: uintptr, life: int, motion: [4]u8, chat: u8, command: [11]u8,
	stats: [50]int, message: nullable *[*]u8,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
export type event = struct { kind: int, code: int, key: int, axes: [2]int };

let chat_macros: [10]text;
let player_names: [4]text;
let mapnames: [45]text;
let mapnames_commercial: [96]text;
let players: [4]player;
let playeringame: [4]int;
let consoleplayer: int;
let gamemode: int;
let gamemission: int;
let gameversion: int;
let gameepisode: int;
let gamemap: int;
let automapactive: int;
let netgame: int;
let showMessages: int;
let key_message_refresh: int;
let key_multi_msg: int;
let key_multi_msgplayer: [8]int;
@symbol("W_CacheLumpName") fn lump(name: text, tag: int) *glyph;
@symbol("S_StartSound") fn sound(source: nullable *opaque, id: int) void;
@symbol("M_StringCopy") fn copy(out: text, s: text, n: size) int;
@symbol("HUlib_initTextLine") fn init_line(l: *line, x: int, y: int, face: font, first: int) void;
@symbol("HUlib_addCharToTextLine") fn push(l: *line, ch: u8) int;
@symbol("HUlib_initIText") fn init_input(p: *prompt, x: int, y: int, face: font, first: int, on: *int) void;
@symbol("HUlib_keyInIText") fn key(p: *prompt, ch: u8) int;
@symbol("HUlib_resetIText") fn reset(p: *prompt) void;
@symbol("HUlib_initSText") fn init_log(log: *history, x: int, y: int, height: int, face: font, first: int, on: *int) void;
@symbol("HUlib_addMessageToSText") fn post(log: *history, who: nullable *[*]u8, body: text) void;
@symbol("HUlib_drawTextLine") fn draw_line(l: *line, cursor: int) void;
@symbol("HUlib_drawSText") fn draw_log(log: *history) void;
@symbol("HUlib_drawIText") fn draw_input(p: *prompt) void;
@symbol("HUlib_eraseTextLine") fn erase_line(l: *line) void;
@symbol("HUlib_eraseSText") fn erase_log(log: *history) void;
@symbol("HUlib_eraseIText") fn erase_input(p: *prompt) void;
fn cstr(s: str) text = *(&s: *text);

export let chat_char: u8 = 0;
export let chat_on: int = 0;
export let hu_font: [63]nullable *glyph = [null...];
export @symbol("message_dontfuckwithme") let urgent: int = 0;
let active = false;
let local = 0;
let title = line { ... };
let messages = history { ... };
let chat = prompt { ... };
let incoming: [4]prompt = [prompt { ... }...];
let recipient: [4]u8 = [0...];
let hidden = 0;
let visible = 0;
let locked = false;
let remaining = 0;

export @symbol("HU_Init") fn init() void = {
	let name: [9]u8 = ['S','T','C','F','N','0','0','0',0];
	for (let i = 0; i < 63; i += 1) {
		name[6] = ('0' + (33+i)/10): u8;
		name[7] = ('0' + (33+i)%10): u8;
		hu_font[i] = lump(&name, 1);
	};
};

fn level_name() text = {
	const m = gamemap-1;
	if (m >= 0 && m < 45 && gameversion == 9) return mapnames[m];
	if (m >= 0 && m < 32) {
		switch (gamemission) {
		case 0, 4 =>
			const n = (gameepisode-1)*9 + m;
			if (n >= 0 && n < 45) return mapnames[n];
		case 1, 5 => return mapnames_commercial[m];
		case 2 => return mapnames_commercial[m+64];
		case 3 => return mapnames_commercial[m+32];
		case => void;
		};
	};
	return cstr("Unknown level\0");
};

export @symbol("HU_Stop") fn stop() void = { active = false; };
export @symbol("HU_Start") fn start() void = {
	if (active) stop();
	local = consoleplayer;
	visible = 0;
	urgent = 0;
	locked = false;
	chat_on = 0;
	const h = (hu_font[0] as *glyph).height: int;
	init_log(&messages, 0, 0, 1, &hu_font, 33, &visible);
	init_line(&title, 0, 167-h, &hu_font, 33);
	const s = level_name();
	for (let i = 0z; s[i] != 0; i += 1) push(&title, s[i]);
	init_input(&chat, 0, h+1, &hu_font, 33, &chat_on);
	for (let i = 0; i < 4; i += 1)
		init_input(&incoming[i], 0, 0, &hu_font, 0, &hidden);
	active = true;
};

export @symbol("HU_Drawer") fn draw() void = {
	draw_log(&messages);
	draw_input(&chat);
	if (automapactive != 0) draw_line(&title, 0);
};
export @symbol("HU_Erase") fn erase() void = {
	erase_log(&messages);
	erase_input(&chat);
	erase_line(&title);
};

fn refresh() void = {
	visible = 1;
	remaining = TIMEOUT;
};

fn receive(i: int, ch: u8) void = {
	if (ch <= ALL) {
		recipient[i] = ch;
		return;
	};
	const p = &incoming[i];
	if (key(p, ch) == 0 || ch != ENTER) return;
	if (p.row.count > 0 && (recipient[i] == ALL || recipient[i]: int == consoleplayer+1)) {
		post(&messages, player_names[i], &p.row.text);
		locked = true;
		refresh();
		sound(null, if (gamemode == 2) 108 else 87);
	};
	reset(p);
};

export @symbol("HU_Ticker") fn tick() void = {
	if (remaining > 0) {
		remaining -= 1;
		if (remaining == 0) {
			visible = 0;
			locked = false;
		};
	};
	const p = &players[local];
	if (p.message != null && (urgent != 0 || (showMessages != 0 && !locked))) {
		post(&messages, null, p.message as *[*]u8);
		p.message = null;
		refresh();
		locked = urgent != 0;
		urgent = 0;
	};
	if (netgame == 0) return;
	for (let i = 0; i < 4; i += 1) {
		if (i == consoleplayer || playeringame[i] == 0 || players[i].chat == 0) continue;
		receive(i, players[i].chat);
		players[i].chat = 0;
	};
};

let queue: [128]u8 = [0...];
let head = 0z;
let tail = 0z;
export @symbol("HU_queueChatChar") fn enqueue(ch: u8) void = {
	const next = (head+1) % len(queue);
	if (next == tail) {
		players[local].message = cstr("[Message unsent]\0");
		return;
	};
	queue[head] = ch;
	head = next;
};
export @symbol("HU_dequeueChatChar") fn dequeue() u8 = {
	if (tail == head) return 0;
	const ch = queue[tail];
	tail = (tail+1) % len(queue);
	return ch;
};

let alt = false;
let attempts = 0;
let last: [81]u8 = [0...];

fn talk_to_self() text = {
	attempts += 1;
	if (attempts < 3) return cstr("You mumble to yourself\0");
	if (attempts < 6) return cstr("Who's there?\0");
	if (attempts < 9) return cstr("You scare yourself\0");
	if (attempts < 32) return cstr("You start to rave\0");
	return cstr("You've lost it...\0");
};

fn begin(dest: u8) int = {
	chat_on = 1;
	reset(&chat);
	enqueue(dest);
	return 1;
};

fn finish(s: text) void = {
	chat_on = 0;
	copy(&last, s, len(last));
	players[local].message = &last;
};

export @symbol("HU_Responder") fn respond(ev: *event) int = {
	if (ev.code == 0xb6) return 0;
	if (ev.code == 0xb8) {
		alt = ev.kind == 0;
		return 0;
	};
	if (ev.kind != 0) return 0;
	if (chat_on == 0) {
		if (ev.code == key_message_refresh) {
			refresh();
			return 1;
		};
		if (netgame == 0) return 0;
		if (ev.key == key_multi_msg) return begin(ALL);
		let count = 0;
		for (let i = 0; i < 4; i += 1) count += playeringame[i];
		if (count <= 2) return 0;
		for (let i = 0; i < 4; i += 1) {
			if (ev.key != key_multi_msgplayer[i]) continue;
			if (i == consoleplayer) players[local].message = talk_to_self()
			else if (playeringame[i] != 0) return begin((i+1): u8);
		};
		return 0;
	};
	if (alt) {
		const n = (ev.code-48): u8;
		if (n > 9) return 0;
		const s = chat_macros[n];
		enqueue(ENTER);
		for (let i = 0z; s[i] != 0; i += 1) enqueue(s[i]);
		enqueue(ENTER);
		finish(s);
		return 1;
	};
	const ch = ev.key: u8;
	const used = key(&chat, ch);
	if (used != 0) enqueue(ch);
	if (ch == ENTER && chat.row.count > 0) finish(&chat.row.text)
	else if (ch == ESCAPE || ch == ENTER) chat_on = 0;
	return used;
};
