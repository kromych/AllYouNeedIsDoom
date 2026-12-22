// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type patch = struct { width: i16, height: i16, left: i16, top: i16 };
export type layer = struct { state: nullable *opaque, values: [3]int };
export type player = struct {
	body: *opaque, life: int, command: [16]u8, view: [4]int,
	health: int, armor: int, protection: int, powers: [6]int, keys: [6]int,
	backpack: int, frags: [4]int, ready: int, pending: int, owned: [9]int,
	ammo: [4]int, limits: [4]int, attack: int, using: int, cheats: int, refire: int,
	kills: int, items: int, secrets: int, message: nullable *[*]u8,
	damage: int, bonus: int, attacker: nullable *opaque, colors: [3]int,
	layers: [2]layer, secret: int,
};
let players: [4]player;
let gamemode: int;
let netgame: int;
@symbol("W_CacheLumpName") fn load(name: text, tag: int) *patch;
@symbol("V_DrawPatch") fn draw(x: int, y: int, p: nullable *patch) void;
type text = *[*]u8;
fn cstr(s: str) text = *(&s: *text);
@symbol("S_StartSound") fn sound(source: nullable *opaque, id: int) void;
let gameversion: int;
let consoleplayer: int;
let automapactive: int;
export type event = struct { kind: int, code: int, key: int, axes: [2]int };
let gamemission: int;
@symbol("I_SetPalette") fn set_palette(p: text) void;
@symbol("G_DeferedInitNew") fn warp(skill: int, ep: int, map: int) void;
let key_menu_activate: int;
let key_menu_up: int;
let key_menu_down: int;
let key_menu_left: int;
let key_menu_right: int;
let key_menu_back: int;
let key_menu_forward: int;
let key_menu_confirm: int;
let key_menu_abort: int;
let key_menu_help: int;
let key_menu_save: int;
let key_menu_load: int;
let key_menu_volume: int;
let key_menu_detail: int;
let key_menu_qsave: int;
let key_menu_endgame: int;
let key_menu_messages: int;
let key_menu_qload: int;
let key_menu_quit: int;
let key_menu_gamma: int;
let key_menu_incscreen: int;
let key_menu_decscreen: int;
let key_menu_screenshot: int;
@symbol("fopen") fn open(path: text, mode: text) nullable *opaque;
@symbol("fclose") fn close(f: *opaque) int;
@symbol("DoomCheckFile") fn valid_file(f: *opaque) int;
@symbol("DoomDesktop") fn desktop() int;
@symbol("G_CanSave") fn can_save() int;
@symbol("fread") fn read(p: text, size_: size, n: size, f: *opaque) size;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("toupper") fn upper(c: int) int;

let joybmenu: int;
let chat_on: int;
let message_dontfuckwithme: int;
let hu_font: [63]*patch;
let vanilla_keyboard_mapping: int;
let usegamma: int;
let sfxVolume: int;
let musicVolume: int;
let demoplayback: int;
let testcontrols: int;
let gametic: int;
let devparm: int;
let usergame: int;
let doom1_endmsg: [8]text;
let doom2_endmsg: [8]text;
let DoomMenuText: [22]text;

@symbol("M_StringCopy") fn copy(dst: text, src: text, n: size) int;
@symbol("strcmp") fn compare(a: text, b: text) int;
@symbol("DoomFormatText") fn format(dst: text, n: size, fmt: text, value: text) void;
@symbol("P_SaveGameFile") fn filename(i: int) text;
@symbol("G_LoadGame") fn restore(name: text) void;
@symbol("G_SaveGame") fn save(i: int, desc: text) void;
@symbol("G_ScreenShot") fn screenshot() void;
@symbol("D_StartTitle") fn start_title() void;
@symbol("R_SetViewSize") fn resize(blocks: int, detail: int) void;
@symbol("S_SetSfxVolume") fn effects(v: int) void;
@symbol("S_SetMusicVolume") fn music(v: int) void;
@symbol("I_WaitVBL") fn wait(tics: int) void;
@symbol("I_GetTime") fn time() int;
@symbol("I_Quit") fn quit() void;

export let mouseSensitivity = 5;
export let showMessages = 1;
export let detailLevel = 0;
export let screenblocks = 10;
export let quickSaveSlot = -1;
export let inhelpscreens = 0;
export let menuactive = 0;

def MAIN = 0;
def EPISODE = 1;
def SKILL = 2;
def OPTIONS = 3;
def SOUND = 4;
def LOAD = 5;
def SAVE = 6;
def HELP = 7;
def MORE = 8;

let page = MAIN;
let item = 0;
let episode = 0;
let x: [9]int = [97,48,48,60,80,80,80,280,330];
let y: [9]int = [64,63,63,37,64,54,54,185,175];
let rows: [9]int = [6,4,5,8,4,6,6,1,1];
let parent: [9]int = [-1,MAIN,EPISODE,MAIN,OPTIONS,MAIN,MAIN,MAIN,HELP];
let last: [9]int = [0,0,2,0...];
export let whichSkull: i16 = 0;
export let skullAnimCounter: i16 = 10;
let editing = false;
let choosing_quickload = false;
let slot = 0;
let cursor = 0;
let names: [6][24]u8 = [[0...]...];
let present: [6]bool = [false...];
let old: [24]u8 = [0...];
let question = -1;
let message = 0: uintptr: text;
let prompt: [160]u8 = [0...];
let joy_wait = 0;
let mouse_wait = 0;
let dx = 0;
let dy = 0;

fn select_page(p: int) void = {
	choosing_quickload = false;
	page = p;
	item = last[p];
};

export @symbol("M_Init") fn init() void = {
	rows[MAIN] = if (gamemode == 2) 5 else 6;
	y[MAIN] = if (gamemode == 2) 72 else 64;
	parent[SKILL] = if (gamemode == 2) MAIN else EPISODE;
	rows[EPISODE] = if (gameversion < 6) 3 else 4;
	select_page(MAIN);
	menuactive = 0;
	whichSkull = 0;
	skullAnimCounter = 10;
	question = -1;
	quickSaveSlot = -1;
};

export @symbol("M_Ticker") fn tick() void = {
	skullAnimCounter -= 1;
	if (skullAnimCounter <= 0) {
		whichSkull ^= 1;
		skullAnimCounter = 8;
	};
};

export @symbol("M_StartControlPanel") fn panel() void = {
	if (menuactive != 0) return;
	menuactive = 1;
	select_page(MAIN);
};

export @symbol("M_ClearMenus") fn clear() void = { menuactive = 0; };

fn status() int = {
	if (page == LOAD && !present[item]) return 0;
	if (page == OPTIONS) {
		if (item == 4 || item == 6) return -1;
		if (item == 3 || item == 5) return 2;
	};
	if (page == SOUND) return if ((item & 1) == 0) 2 else -1;
	return 1;
};

fn shortcut(i: int) int = {
	switch (page) {
	case MAIN => return cstr(if (gamemode == 2) "nolsq\0" else "nolsrq\0")[i]: int;
	case EPISODE => return cstr("ktit\0")[i]: int;
	case SKILL => return cstr("ihhun\0")[i]: int;
	case OPTIONS => return cstr("emgs\0m\0s\0")[i]: int;
	case SOUND => return cstr("s\0m\0")[i]: int;
	case LOAD, SAVE => return 49+i;
	case => return 0;
	};
};

fn ask(n: int) void = {
	question = n;
	menuactive = 1;
	message = DoomMenuText[n];
	if (n == 3 || n == 6) {
		format(&prompt,80,message,&names[quickSaveSlot]);
		message = &prompt;
	} else if (n == 14) {
		const i = gametic%8;
		const line = if (gamemission == 0 || gamemission == 4) doom1_endmsg[i] else doom2_endmsg[i];
		format(&prompt,160,message,line);
		message = &prompt;
	};
};

fn slots() void = {
	for (let i = 0; i < 6; i += 1) {
		const handle = open(filename(i),cstr("rb\0"));
		match (handle) {
		case null => present[i] = false;
		case let f: *opaque =>
			present[i] = valid_file(f) != 0 && read(&names[i],1,24,f) == 24;
			close(f);
			names[i][23] = 0;
		};
		if (!present[i]) copy(&names[i],DoomMenuText[0],24);
	};
};

fn save_slot(i: int) void = {
	save(i,&names[i]);
	clear();
	if (quickSaveSlot == -2) quickSaveSlot = i;
};

fn load_slot(i: int) void = {
	restore(filename(i));
	clear();
};

fn quick_save() void = {
	if (usergame == 0 || can_save() == 0) return sound(null,34);
	if (quickSaveSlot >= 0) return ask(3);
	panel();
	slots();
	select_page(SAVE);
	quickSaveSlot = -2;
};

fn quick_load() void = {
	if (netgame != 0) return ask(4);
	if (quickSaveSlot >= 0) return ask(6);
	if (desktop() == 0) return ask(5);
	panel();
	load_menu();
	choosing_quickload = true;
};

export @symbol("M_LoadResult") fn load_result(success: int) void = {
	if (choosing_quickload && success != 0) quickSaveSlot = last[LOAD];
	choosing_quickload = false;
};

fn positive(n: int) bool = n == 3 || n == 6 || n == 8 || n == 13 || n == 14;

fn answer(key: int) int = {
	if (positive(question) && key != 32 && key != 27 &&
			key != key_menu_confirm && key != key_menu_abort) return 0;
	const n = question;
	question = -1;
	if (key == key_menu_confirm) {
		switch (n) {
		case 3 => save_slot(quickSaveSlot); sound(null,24);
		case 6 => load_slot(quickSaveSlot); sound(null,24);
		case 8 => warp(4,episode+1,1);
		case 13 => last[page] = item; clear(); start_title();
		case 14 =>
			if (netgame == 0) {
				const first: [8]int = [57,26,27,31,35,36,38,52];
				const second: [8]int = [80,93,95,31,56,72,78,52];
				const index = (gametic >> 2) & 7;
				sound(null,if (gamemode == 2) second[index] else first[index]);
				wait(105);
			};
			quit();
		case => void;
		};
	};
	clear();
	sound(null,24);
	return 1;
};

fn width(s: text) int = {
	let w = 0;
	for (let i = 0; s[i] != 0; i += 1) {
		const c = upper(s[i]: int)-33;
		w += if (c < 0 || c >= 63) 4 else hu_font[c].width: int;
	};
	return w;
};

fn edit(key: int, ch: int) void = {
	const s: text = &names[slot];
	switch (key) {
	case 127 =>
		if (cursor > 0) {
			cursor -= 1;
			s[cursor] = 0;
		};
	case 27 =>
		editing = false;
		names[slot] = old;
	case 13 =>
		editing = false;
		if (s[0] != 0) save_slot(slot);
	case =>
		const c = upper(if (vanilla_keyboard_mapping != 0) key else ch);
		if (c >= 32 && c <= 95 && cursor < 23 && width(s) < 176) {
			s[cursor] = c: u8;
			cursor += 1;
			s[cursor] = 0;
		};
	};
};

fn load_menu() void = {
	if (netgame != 0) return ask(1);
	select_page(LOAD);
	slots();
};

fn save_menu() void = {
	if (usergame == 0 || can_save() == 0) return ask(2);
	select_page(SAVE);
	slots();
};

fn end_game() void = {
	if (usergame == 0) return sound(null,34);
	ask(if (netgame != 0) 12 else 13);
};

fn toggle_messages() void = {
	showMessages = 1-showMessages;
	players[consoleplayer].message = DoomMenuText[10+showMessages];
	message_dontfuckwithme = 1;
};

fn detail() void = {
	detailLevel = 1-detailLevel;
	resize(screenblocks,detailLevel);
	players[consoleplayer].message = DoomMenuText[15+detailLevel];
};

fn slide(value: *int, delta: int, min: int, max: int) void = {
	if ((delta < 0 && *value > min) || (delta > 0 && *value < max)) *value += delta;
};

fn size_view(delta: int) void = {
	slide(&screenblocks,delta,3,11);
	resize(screenblocks,detailLevel);
};

fn adjust(delta: int) void = {
	if (page == SOUND) {
		if (item == 0) {
			slide(&sfxVolume,delta,0,15);
			effects(8*sfxVolume);
		} else {
			slide(&musicVolume,delta,0,15);
			music(8*musicVolume);
		};
	} else if (item == 3) size_view(delta)
	else slide(&mouseSensitivity,delta,0,9);
};

fn choose() void = {
	switch (page) {
	case MAIN =>
		switch (item) {
		case 0 =>
			if (netgame != 0 && demoplayback == 0) return ask(7);
			select_page(if (gamemode == 2 || gameversion == 9) SKILL else EPISODE);
		case 1 => select_page(OPTIONS);
		case 2 => load_menu();
		case 3 => save_menu();
		case 4 => if (gamemode == 2) ask(14) else select_page(HELP);
		case => ask(14);
		};
	case EPISODE =>
		if (gamemode == 0 && item != 0) {
			ask(9);
			return select_page(HELP);
		};
		episode = if (gamemode == 1 && item > 2) 0 else item;
		select_page(SKILL);
	case SKILL =>
		if (item == 4) return ask(8);
		warp(item,episode+1,1);
		clear();
	case OPTIONS =>
		switch (item) {
		case 0 => end_game();
		case 1 => toggle_messages();
		case 2 => detail();
		case 7 => select_page(SOUND);
		case => void;
		};
	case LOAD => load_slot(item);
	case SAVE =>
		slot = item;
		editing = true;
		old = names[slot];
		if (compare(&names[slot],DoomMenuText[0]) == 0) names[slot][0] = 0;
		cursor = 0;
		for (names[slot][cursor] != 0) cursor += 1;
	case HELP => select_page(if (gameversion <= 4 && gamemode != 2) MORE else MAIN);
	case MORE => select_page(MAIN);
	case => void;
	};
};

fn hotkey(key: int) int = {
	if (key == key_menu_decscreen || key == key_menu_incscreen) {
		if (automapactive != 0 || chat_on != 0) return 0;
		size_view(if (key == key_menu_decscreen) -1 else 1);
		sound(null,22);
		return 1;
	};
	if (key == key_menu_gamma) {
		usegamma = (usegamma+1)%5;
		players[consoleplayer].message = DoomMenuText[17+usegamma];
		set_palette(load(cstr("PLAYPAL\0"),8): text);
		return 1;
	};
	if (key == key_menu_help) {
		panel();
		select_page(if (gamemode == 3) MORE else HELP);
		item = 0;
	} else if (key == key_menu_save || key == key_menu_load) {
		panel();
		sound(null,23);
		if (key == key_menu_save) save_menu() else load_menu();
		return 1;
	} else if (key == key_menu_volume) {
		panel();
		select_page(SOUND);
		item = 0;
	} else if (key == key_menu_detail) detail()
	else if (key == key_menu_messages) toggle_messages()
	else if (key == key_menu_activate) panel()
	else {
		if (key != key_menu_qsave && key != key_menu_qload &&
				key != key_menu_quit && key != key_menu_endgame) return 0;
		sound(null,23);
		if (key == key_menu_qsave) quick_save()
		else if (key == key_menu_qload) quick_load()
		else if (key == key_menu_endgame) end_game()
		else ask(14);
		return 1;
	};
	sound(null,23);
	return 1;
};

fn translate(ev: *event) int = {
	if (ev.kind == 0) return ev.code;
	let key = -1;
	const now = time();
	if (ev.kind == 3 && joy_wait < now) {
		if (ev.axes[0] != 0) {
			key = if (ev.axes[0] < 0) key_menu_up else key_menu_down;
			joy_wait = now+5;
		};
		if (ev.key != 0) {
			key = if (ev.key < 0) key_menu_left else key_menu_right;
			joy_wait = now+2;
		};
		if ((ev.code & 3) != 0) {
			key = if ((ev.code & 2) != 0) key_menu_back else key_menu_forward;
			joy_wait = now+5;
		};
		if (joybmenu >= 0 && joybmenu < 32 && (ev.code & (1 << joybmenu)) != 0) {
			key = key_menu_activate;
			joy_wait = now+5;
		};
	} else if (ev.kind == 2 && mouse_wait < now) {
		dx += ev.key;
		dy += ev.axes[0];
		if (dy < -30 || dy > 30) {
			key = if (dy < 0) key_menu_down else key_menu_up;
			dy = 0;
			mouse_wait = now+5;
		};
		if (dx < -30 || dx > 30) {
			key = if (dx < 0) key_menu_left else key_menu_right;
			dx = 0;
			mouse_wait = now+5;
		};
		if ((ev.code & 3) != 0) {
			key = if ((ev.code & 2) != 0) key_menu_back else key_menu_forward;
			mouse_wait = now+15;
		};
	};
	return key;
};

export @symbol("M_Responder") fn respond(ev: *event) int = {
	if (testcontrols != 0) {
		if (ev.kind == 4 || (ev.kind == 0 &&
				(ev.code == key_menu_activate || ev.code == key_menu_quit))) {
			quit();
			return 1;
		};
		return 0;
	};
	if (ev.kind == 4) {
		if (menuactive != 0 && question == 14) return answer(key_menu_confirm);
		sound(null,23);
		ask(14);
		return 1;
	};
	const key = translate(ev), ch = if (ev.kind == 0) ev.key else 0;
	if (key == -1) return 0;
	if (editing) {
		edit(key,ch);
		return 1;
	};
	if (question >= 0) return answer(key);
	if ((devparm != 0 && key == key_menu_help) || (key != 0 && key == key_menu_screenshot)) {
		screenshot();
		return 1;
	};
	if (menuactive == 0) return hotkey(key);
	const n = rows[page];
	if (key == key_menu_down || key == key_menu_up) {
		const step = if (key == key_menu_down) 1 else n-1;
		for (true) {
			item = (item+step)%n;
			sound(null,19);
			if (status() != -1) break;
		};
	} else if (key == key_menu_left || key == key_menu_right) {
		if (status() == 2) {
			sound(null,22);
			adjust(if (key == key_menu_left) -1 else 1);
		};
	} else if (key == key_menu_forward) {
		const kind = status();
		if (kind > 0) {
			last[page] = item;
			if (kind == 2) adjust(1) else choose();
			sound(null,if (kind == 2) 22 else 1);
		};
	} else if (key == key_menu_activate) {
		last[page] = item;
		clear();
		sound(null,24);
	} else if (key == key_menu_back) {
		last[page] = item;
		if (parent[page] >= 0) {
			select_page(parent[page]);
			sound(null,23);
		};
	} else {
		if (ch == 0 && key != 255 && key != 186 && key != 197 && key != 198) return 0;
		for (let i = 1; i <= n; i += 1) {
			const j = (item+i)%n;
			if (shortcut(j) == ch) {
				item = j;
				sound(null,19);
				return 1;
			};
		};
		return 0;
	};
	return 1;
};

fn write(left: int, top: int, s: text) void = {
	let cx = left, cy = top;
	for (let i = 0; s[i] != 0; i += 1) {
		if (s[i] == 10) {
			cx = left;
			cy += 12;
			continue;
		};
		const c = upper(s[i]: int)-33;
		if (c < 0 || c >= 63) {
			cx += 4;
			continue;
		};
		const w = hu_font[c].width: int;
		if (cx+w > 320) break;
		draw(cx,cy,hu_font[c]);
		cx += w;
	};
};

fn dialog() void = {
	let lines = 1;
	for (let i = 0; message[i] != 0; i += 1) {
		if (message[i] == 10) lines += 1;
	};
	const h = hu_font[0].height: int;
	let top = 100-lines*h/2, at = 0;
	let line: [80]u8 = [0...];
	for (message[at] != 0) {
		let n = 0;
		for (message[at] != 0 && message[at] != 10 && n < 79) {
			line[n] = message[at];
			n += 1;
			at += 1;
		};
		if (message[at] == 10) at += 1;
		line[n] = 0;
		write(160-width(&line)/2,top,&line);
		top += h;
	};
};

fn pic(cx: int, cy: int, name: str) void = draw(cx,cy,load(cstr(name),8));

fn slider(cx: int, cy: int, n: int, value: int) void = {
	pic(cx,cy,"M_THERML\0");
	for (let i = 1; i <= n; i += 1) pic(cx+8*i,cy,"M_THERMM\0");
	pic(cx+8*(n+1),cy,"M_THERMR\0");
	pic(cx+8*(value+1),cy,"M_THERMO\0");
};

fn draw_slots() void = {
	pic(72,28,if (page == LOAD) "M_LOADG\0" else "M_SAVEG\0");
	for (let i = 0; i < 6; i += 1) {
		const top = 54+16*i;
		pic(72,top+7,"M_LSLEFT\0");
		for (let j = 0; j < 24; j += 1) pic(80+8*j,top+7,"M_LSCNTR\0");
		pic(272,top+7,"M_LSRGHT\0");
		write(80,top,&names[i]);
	};
	if (page == SAVE && editing) write(80+width(&names[slot]),54+16*slot,cstr("_\0"));
};

fn help() void = {
	inhelpscreens = 1;
	if (page == MORE) return pic(0,0,"HELP1\0");
	x[HELP] = 330;
	y[HELP] = 175;
	switch (gameversion) {
	case 1,2,3,4,5 =>
		if (gamemode == 2) {
			y[HELP] = 165;
			pic(0,0,"HELP\0");
		} else {
			x[HELP] = 280;
			y[HELP] = 185;
			pic(0,0,"HELP2\0");
		};
	case 6,9 => pic(0,0,"HELP1\0");
	case 7,8 => pic(0,0,"HELP\0");
	case => fail(cstr("Unhandled game version\0"));
	};
};

fn labels() void = {
	const menu: [6]str = ["M_NGAME\0","M_OPTION\0","M_LOADG\0","M_SAVEG\0","M_RDTHIS\0","M_QUITG\0"];
	const episodes: [4]str = ["M_EPI1\0","M_EPI2\0","M_EPI3\0","M_EPI4\0"];
	const skills: [5]str = ["M_JKILL\0","M_ROUGH\0","M_HURT\0","M_ULTRA\0","M_NMARE\0"];
	const options: [8]str = ["M_ENDGAM\0","M_MESSG\0","M_DETAIL\0","M_SCRNSZ\0","","M_MSENS\0","","M_SVOL\0"];
	for (let i = 0; i < rows[page]; i += 1) {
		const top = y[page]+16*i;
		switch (page) {
		case MAIN => pic(97,top,menu[if (i == 4 && gamemode == 2) (5: int) else i]);
		case EPISODE => pic(48,top,episodes[i]);
		case SKILL => pic(48,top,skills[i]);
		case OPTIONS => if (i != 4 && i != 6) pic(60,top,options[i]);
		case SOUND =>
			if (i == 0) pic(80,top,"M_SFXVOL\0");
			if (i == 2) pic(80,top,"M_MUSVOL\0");
		case => return;
		};
	};
};

export @symbol("M_Drawer") fn render() void = {
	inhelpscreens = 0;
	if (question >= 0) return dialog();
	if (menuactive == 0) return;
	switch (page) {
	case MAIN => pic(94,2,"M_DOOM\0");
	case EPISODE => pic(54,38,"M_EPISOD\0");
	case SKILL => pic(96,14,"M_NEWG\0"); pic(54,38,"M_SKILL\0");
	case OPTIONS =>
		pic(108,15,"M_OPTTTL\0");
		pic(235,69,if (detailLevel == 0) "M_GDHIGH\0" else "M_GDLOW\0");
		pic(180,53,if (showMessages == 0) "M_MSGOFF\0" else "M_MSGON\0");
		slider(60,133,10,mouseSensitivity);
		slider(60,101,9,screenblocks-3);
	case SOUND =>
		pic(60,38,"M_SVOL\0");
		slider(80,80,16,sfxVolume);
		slider(80,112,16,musicVolume);
	case LOAD, SAVE => draw_slots();
	case HELP, MORE => help();
	case => return;
	};
	labels();
	pic(x[page]-32,y[page]-5+item*16,if (whichSkull == 0) "M_SKULL1\0" else "M_SKULL2\0");
};
