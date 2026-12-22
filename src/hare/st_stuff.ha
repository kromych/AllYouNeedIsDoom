// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type cheat = struct {
	sequence: [25]u8,
	original_len: size,
	nparams: int,
	matched: size,
	read: int,
	params: [5]u8,
};
export type patch = struct { width: i16, height: i16, left: i16, top: i16 };
export type number = struct {
	x: int, y: int, width: int, old: int, value: nullable *int, on: nullable *int,
	digits: nullable *[*]nullable *patch, data: int,
};
export type percent = struct { num: number, sign: nullable *patch };
export type icon = struct {
	x: int, y: int, old: int, value: nullable *int, on: nullable *int,
	images: nullable *[*]nullable *patch, data: int,
};
export type indicator = struct {
	x: int, y: int, old: int, value: nullable *int, on: nullable *int,
	image: nullable *patch, data: int,
};
export type sector = struct { heights: [2]int, flats: [2]i16, light: i16, special: i16 };
export type info = struct {
	id: int, spawn: int, health: int, see: int, sounds: [3]int, pain: int,
	chance: int, hurt: int, melee: int, missile: int, death: int, extreme: int,
	cry: int, speed: int, radius: int, height: int, mass: int,
};
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: **sector,
	floor: int, ceiling: int, radius: int, height: int, mx: int, my: int, mz: int,
	valid: int, kind: int, stats: *info, tics: int, state: *opaque,
	flags: int, health: int, direction: int, moves: int, target: nullable *actor,
	reaction: int, threshold: int, player: nullable *player,
};
export type layer = struct { state: nullable *opaque, values: [3]int };
export type player = struct {
	body: *actor, life: int, command: [16]u8, view: [4]int,
	health: int, armor: int, protection: int, powers: [6]int, keys: [6]int,
	backpack: int, frags: [4]int, ready: int, pending: int, owned: [9]int,
	ammo: [4]int, limits: [4]int, attack: int, using: int, cheats: int, refire: int,
	kills: int, items: int, secrets: int, message: nullable *[*]u8,
	damage: int, bonus: int, attacker: nullable *actor, colors: [3]int,
	layers: [2]layer, secret: int,
};
type weapon = struct { ammo: int, states: [5]int };
let players: [4]player;
let weaponinfo: [9]weapon;
let gameskill: int;
let gamemode: int;
let gameversion: int;
let netgame: int;
let deathmatch: int;
let consoleplayer: int;
let automapactive: int;

type text = *[*]u8;
type pictures = *[*]nullable *patch;
export type event = struct { kind: int, code: int, key: int, axes: [2]int };
let gamemission: int;
let DoomStatusText: [12]text;
export let st_backing_screen = 0: uintptr: *[*]u8;
export let cheat_mus = cheat { sequence = ['i','d','m','u','s',0...], original_len = 5, nparams = 2, ... };
export let cheat_god = cheat { sequence = ['i','d','d','q','d',0...], original_len = 5, ... };
export let cheat_ammo = cheat { sequence = ['i','d','k','f','a',0...], original_len = 5, ... };
export let cheat_ammonokey = cheat { sequence = ['i','d','f','a',0...], original_len = 4, ... };
export let cheat_noclip = cheat { sequence = ['i','d','s','p','i','s','p','o','p','d',0...], original_len = 10, ... };
export let cheat_commercial_noclip = cheat { sequence = ['i','d','c','l','i','p',0...], original_len = 6, ... };
export let cheat_powerup: [7]cheat = [
	cheat { sequence = ['i','d','b','e','h','o','l','d','v',0...], original_len = 9, ... },
	cheat { sequence = ['i','d','b','e','h','o','l','d','s',0...], original_len = 9, ... },
	cheat { sequence = ['i','d','b','e','h','o','l','d','i',0...], original_len = 9, ... },
	cheat { sequence = ['i','d','b','e','h','o','l','d','r',0...], original_len = 9, ... },
	cheat { sequence = ['i','d','b','e','h','o','l','d','a',0...], original_len = 9, ... },
	cheat { sequence = ['i','d','b','e','h','o','l','d','l',0...], original_len = 9, ... },
	cheat { sequence = ['i','d','b','e','h','o','l','d',0...], original_len = 8, ... },
];
export let cheat_choppers = cheat { sequence = ['i','d','c','h','o','p','p','e','r','s',0...], original_len = 10, ... };
export let cheat_clev = cheat { sequence = ['i','d','c','l','e','v',0...], original_len = 6, nparams = 2, ... };
export let cheat_mypos = cheat { sequence = ['i','d','m','y','p','o','s',0...], original_len = 7, ... };

let local = 0: uintptr: *player;
let first = false;
let stopped = true;
let playpal = 0;
let palette = 0;
let visible = 0;
let solo = 0;
let weapons_on = 0;
let frags_on = 0;
let bar: nullable *patch = null;
let tall: [10]nullable *patch = [null...];
let shortnums: [10]nullable *patch = [null...];
let sign: nullable *patch = null;
let keys: [6]nullable *patch = [null...];
let faces: [42]nullable *patch = [null...];
let backdrop: nullable *patch = null;
let panel: nullable *patch = null;
let arms: [6][2]nullable *patch = [[null,null]...];
let ready = number { ... };
let frags = number { ... };
let health = percent { ... };
let armor = percent { ... };
let background = indicator { ... };
let weapons: [6]icon = [icon { ... }...];
let face = icon { ... };
let boxes: [3]icon = [icon { ... }...];
let ammo: [4]number = [number { ... }...];
let limits: [4]number = [number { ... }...];
let score = 0;
let old_health = -1;
let owned: [9]int = [0...];
let duration = 0;
let expression = 0;
let key_slots: [3]int = [0...];
let roll = 0;
let priority = 0;
let attack = -1;
let empty = 1994;
let position: [52]u8 = [0...];

@symbol("STlib_init") fn init_lib() void;
@symbol("STlib_initNum") fn init_num(n: *number, x: int, y: int, digits: pictures,
		value: *int, on: *int, width: int) void;
@symbol("STlib_initPercent") fn init_percent(p: *percent, x: int, y: int, digits: pictures,
		value: *int, on: *int, image: nullable *patch) void;
@symbol("STlib_initMultIcon") fn init_icon(i: *icon, x: int, y: int, images: pictures,
		value: *int, on: *int) void;
@symbol("STlib_initBinIcon") fn init_indicator(i: *indicator, x: int, y: int, image: nullable *patch,
		value: *int, on: *int) void;
@symbol("STlib_updateNum") fn redraw(n: *number, refresh: int) void;
@symbol("STlib_updatePercent") fn update_percent(p: *percent, refresh: int) void;
@symbol("STlib_updateMultIcon") fn update_icon(i: *icon, refresh: int) void;
@symbol("STlib_updateBinIcon") fn update_indicator(i: *indicator, refresh: int) void;
@symbol("W_GetNumForName") fn find(name: text) int;
@symbol("W_CacheLumpName") fn load(name: text, tag: int) *patch;
@symbol("W_CacheLumpNum") fn lump(n: int, tag: int) text;
@symbol("W_ReleaseLumpName") fn release(name: text) void;
@symbol("I_SetPalette") fn set_palette(p: text) void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) text;
@symbol("V_UseBuffer") fn select_buffer(p: text) void;
@symbol("V_RestoreBuffer") fn restore() void;
@symbol("V_CopyRect") fn copy(x: int, y: int, p: text, w: int, h: int, dx: int, dy: int) void;
@symbol("V_DrawPatch") fn draw(x: int, y: int, p: nullable *patch) void;
@symbol("DoomFormatInt") fn format(p: text, n: size, fmt: text, i: int) void;
@symbol("DoomFormatHex3") fn show(p: text, n: size, fmt: text, a: uint, b: uint, c: uint) void;
@symbol("R_PointToAngle2") fn bearing(x: int, y: int, u: int, v: int) uint;
@symbol("M_Random") fn random() int;
@symbol("cht_CheckCheat") fn check(c: *cheat, key: u8) int;
@symbol("cht_GetParam") fn params(c: *cheat, out: text) void;
@symbol("S_ChangeMusic") fn music(track: int, loop: int) void;
@symbol("P_GivePower") fn power(p: *player, i: int) int;
@symbol("G_DeferedInitNew") fn warp(skill: int, ep: int, map: int) void;
fn cstr(s: str) text = *(&s: *text);

export @symbol("ST_refreshBackground") fn refresh_bar() void = {
	if (visible == 0) return;
	select_buffer(st_backing_screen);
	draw(0,0,bar);
	if (netgame != 0) draw(143,0,backdrop);
	restore();
	copy(0,0,st_backing_screen,320,32,0,168);
};

fn give(all: bool) void = {
	local.armor = 200;
	local.protection = 2;
	for (let i = 0; i < 9; i += 1) local.owned[i] = 1;
	local.ammo = local.limits;
	if (all) {
		for (let i = 0; i < 6; i += 1) local.keys[i] = 1;
	};
	local.message = DoomStatusText[if (all) 3 else 2];
};

fn track() void = {
	let buf: [3]u8 = [0...];
	params(&cheat_mus,&buf);
	const a = (buf[0]: int)-48, b = (buf[1]: int)-48;
	local.message = DoomStatusText[4];
	if (gamemode == 2 || gameversion < 6) {
		const n = a*10+b;
		if (n > 35) local.message = DoomStatusText[5] else music(32+n,1);
	} else {
		const n = (a-1)*9+b-1;
		if (n > 31) local.message = DoomStatusText[5] else music(1+n,1);
	};
};

fn change_level() void = {
	let buf: [3]u8 = [0...];
	params(&cheat_clev,&buf);
	let ep = (buf[0]: int)-48, map = (buf[1]: int)-48;
	if (gamemode == 2) {
		map += ep*10;
		ep = 1;
	};
	if (gameversion == 9) ep = 1;
	if (ep < 1 || map < 1) return;
	switch (gamemode) {
	case 0 => if (ep > 1 || map > 9) return;
	case 1 => if (ep > 3 || map > 9) return;
	case 2 => if (ep > 1 || map > 40) return;
	case 3 => if (ep > 4 || map > 9) return;
	case => void;
	};
	local.message = DoomStatusText[11];
	warp(gameskill,ep,map);
};

export @symbol("ST_GodMode") fn god_mode() int = (players[consoleplayer].cheats >> 1) & 1;

fn cheats(ch: u8) void = {
	const clip = if (gamemission == 0 || gamemission == 4) &cheat_noclip else &cheat_commercial_noclip;
	if (check(&cheat_god,ch) != 0) {
		local.cheats ^= 2;
		if ((local.cheats & 2) != 0) {
			if ((local.body: uintptr) != 0) local.body.health = 100;
			local.health = 100;
			local.message = DoomStatusText[0];
		} else local.message = DoomStatusText[1];
	} else if (check(&cheat_ammonokey,ch) != 0) give(false)
	else if (check(&cheat_ammo,ch) != 0) give(true)
	else if (check(&cheat_mus,ch) != 0) track()
	else if (check(clip,ch) != 0) {
		local.cheats ^= 1;
		local.message = DoomStatusText[if ((local.cheats & 1) != 0) 6 else 7];
	};
	for (let i = 0; i < 6; i += 1) {
		if (check(&cheat_powerup[i],ch) == 0) continue;
		if (local.powers[i] == 0) power(local,i)
		else local.powers[i] = if (i == 1) 0 else 1;
		local.message = DoomStatusText[8];
	};
	if (check(&cheat_powerup[6],ch) != 0) local.message = DoomStatusText[9]
	else if (check(&cheat_choppers,ch) != 0) {
		local.owned[7] = 1;
		local.powers[0] = 1;
		local.message = DoomStatusText[10];
	} else if (check(&cheat_mypos,ch) != 0) {
		const m = players[consoleplayer].body;
		show(&position,52,cstr("ang=0x%x;x,y=(0x%x,0x%x)\0"),m.angle,m.x: uint,m.y: uint);
		local.message = &position;
	};
};

export @symbol("ST_Responder") fn respond(e: *event) int = {
	if (e.kind == 1 && e.code == 0x616d6500) first = true;
	if (e.kind == 0 && netgame == 0) {
		const ch = e.key: u8;
		if (gameskill != 4) cheats(ch);
		if (check(&cheat_clev,ch) != 0) change_level();
	};
	return 0;
};

export @symbol("ST_calcPainOffset") fn pain() int = {
	const hp = if (local.health > 100) 100 else local.health;
	return 8*((100-hp)*5/101);
};

fn show_face(rank: int, index: int, time: int) void = {
	priority = rank;
	expression = index;
	duration = time;
};

fn direction(t: *actor) int = {
	const m = local.body;
	const angle = bearing(m.x,m.y,t.x,t.y);
	const diff = if (angle > m.angle) angle-m.angle else m.angle-angle;
	if (diff < 0x20000000u) return 7;
	const right = if (angle > m.angle) diff > 0x80000000u else diff <= 0x80000000u;
	return if (right) 3 else 4;
};

export @symbol("ST_updateFaceWidget") fn update_face() void = {
	if (local.health == 0) show_face(9,41,1);
	if (priority < 9 && local.bonus != 0) {
		let grin = false;
		for (let i = 0; i < 9; i += 1) {
			if (owned[i] != local.owned[i]) grin = true;
		};
		owned = local.owned;
		if (grin) show_face(8,pain()+6,70);
	};
	if (priority < 8 && local.damage != 0) {
		const hit = local.attacker;
		// Vanilla tests the signed health increase here.
		if (hit != null && hit != local.body) {
			const frame = if (local.health-old_health > 20) 5 else direction(hit as *actor);
			show_face(7,pain()+frame,35);
		} else if (priority < 7) {
			if (local.health-old_health > 20) show_face(7,pain()+5,35)
			else show_face(6,pain()+7,35);
		};
	};
	if (priority < 6) {
		if (local.attack == 0) attack = -1
		else if (attack == -1) attack = 70
		else {
			attack -= 1;
			if (attack == 0) {
				show_face(5,pain()+7,1);
				attack = 1;
			};
		};
	};
	if (priority < 5 && ((local.cheats & 2) != 0 || local.powers[0] != 0)) show_face(4,40,1);
	if (duration == 0) show_face(0,pain()+roll%3,17);
	duration -= 1;
};

fn ammunition() *int = {
	const kind = weaponinfo[local.ready].ammo;
	return if (kind == 5) &empty else &local.ammo[kind];
};

fn visibility() void = {
	weapons_on = if (deathmatch == 0) visible else 0;
	frags_on = if (deathmatch != 0) visible else 0;
};

export @symbol("ST_updateWidgets") fn update() void = {
	ready.value = ammunition();
	ready.data = local.ready;
	for (let i = 0; i < 3; i += 1) {
		key_slots[i] = if (local.keys[i+3] != 0) i+3 else if (local.keys[i] != 0) i else -1;
	};
	update_face();
	solo = if (deathmatch == 0) 1 else 0;
	visibility();
	score = 0;
	for (let i = 0; i < 4; i += 1) {
		score += if (i == consoleplayer) -local.frags[i] else local.frags[i];
	};
};
export @symbol("ST_Ticker") fn tick() void = {
	roll = random();
	update();
	old_health = local.health;
};

export @symbol("ST_doPaletteStuff") fn tint() void = {
	let count = local.damage;
	if (local.powers[1] != 0) {
		const red = 12-(local.powers[1]>>6);
		if (red > count) count = red;
	};
	let n = 0;
	if (count != 0) {
		n = 1+((count+7)>>3);
		if (n > 8) n = 8;
		if (gameversion == 9) n = 13;
	} else if (local.bonus != 0) {
		n = 9+((local.bonus+7)>>3);
		if (n > 12) n = 12;
	} else if (local.powers[3] > 128 || (local.powers[3] & 8) != 0) n = 13;
	if (palette == n) return;
	palette = n;
	const colors = lump(playpal,8);
	set_palette(&colors[768*n]: text);
};

export @symbol("ST_drawWidgets") fn widgets(refresh: int) void = {
	visibility();
	redraw(&ready,refresh);
	for (let i = 0; i < 4; i += 1) {
		redraw(&ammo[i],refresh);
		redraw(&limits[i],refresh);
	};
	update_percent(&health,refresh);
	update_percent(&armor,refresh);
	update_indicator(&background,refresh);
	for (let i = 0; i < 6; i += 1) update_icon(&weapons[i],refresh);
	update_icon(&face,refresh);
	for (let i = 0; i < 3; i += 1) update_icon(&boxes[i],refresh);
	redraw(&frags,refresh);
};
export @symbol("ST_doRefresh") fn repaint() void = {
	first = false;
	refresh_bar();
	widgets(1);
};
export @symbol("ST_diffDraw") fn changes() void = widgets(0);
export @symbol("ST_Drawer") fn render(full: int, refresh: int) void = {
	visible = if (full == 0 || automapactive != 0) 1 else 0;
	tint();
	if (first || refresh != 0) repaint() else changes();
};

fn graphic(name: text, cache: bool) nullable *patch = {
	if (cache) return load(name,1);
	release(name);
	return null;
};
fn numbered(pattern: str, i: int, cache: bool) nullable *patch = {
	let buf: [9]u8 = [0...];
	format(&buf,9,cstr(pattern),i);
	return graphic(&buf,cache);
};
fn graphics(cache: bool) void = {
	for (let i = 0; i < 10; i += 1) {
		tall[i] = numbered("STTNUM%d\0",i,cache);
		shortnums[i] = numbered("STYSNUM%d\0",i,cache);
	};
	sign = graphic(cstr("STTPRCNT\0"),cache);
	for (let i = 0; i < 6; i += 1) keys[i] = numbered("STKEYS%d\0",i,cache);
	panel = graphic(cstr("STARMS\0"),cache);
	for (let i = 0; i < 6; i += 1) {
		arms[i][0] = numbered("STGNUM%d\0",i+2,cache);
		arms[i][1] = shortnums[i+2];
	};
	backdrop = numbered("STFB%d\0",consoleplayer,cache);
	bar = graphic(cstr("STBAR\0"),cache);
	for (let i = 0; i < 5; i += 1) {
		const base = i*8;
		for (let j = 0; j < 3; j += 1) faces[base+j] = numbered("STFST%02d\0",10*i+j,cache);
		faces[base+3] = numbered("STFTR%d0\0",i,cache);
		faces[base+4] = numbered("STFTL%d0\0",i,cache);
		faces[base+5] = numbered("STFOUCH%d\0",i,cache);
		faces[base+6] = numbered("STFEVL%d\0",i,cache);
		faces[base+7] = numbered("STFKILL%d\0",i,cache);
	};
	faces[40] = graphic(cstr("STFGOD0\0"),cache);
	faces[41] = graphic(cstr("STFDEAD0\0"),cache);
};

export @symbol("ST_loadGraphics") fn load_graphics() void = graphics(true);
export @symbol("ST_unloadGraphics") fn unload_graphics() void = graphics(false);
export @symbol("ST_loadData") fn load_data() void = {
	playpal = find(cstr("PLAYPAL\0"));
	load_graphics();
};
export @symbol("ST_unloadData") fn unload_data() void = unload_graphics();

export @symbol("ST_initData") fn init_data() void = {
	first = true;
	local = &players[consoleplayer];
	visible = 1;
	expression = 0;
	palette = -1;
	old_health = -1;
	owned = local.owned;
	key_slots = [-1,-1,-1];
	init_lib();
};
export @symbol("ST_createWidgets") fn create() void = {
	init_num(&ready,44,171,&tall,ammunition(),&visible,3);
	ready.data = local.ready;
	init_percent(&health,90,171,&tall,&local.health,&visible,sign);
	init_indicator(&background,104,168,panel,&solo,&visible);
	for (let i = 0; i < 6; i += 1) {
		init_icon(&weapons[i],111+i%3*12,172+i/3*10,&arms[i],&local.owned[i+1],&weapons_on);
	};
	init_num(&frags,138,171,&tall,&score,&frags_on,2);
	init_icon(&face,143,168,&faces,&expression,&visible);
	init_percent(&armor,221,171,&tall,&local.armor,&visible,sign);
	for (let i = 0; i < 3; i += 1)
		init_icon(&boxes[i],239,171+i*10,&keys,&key_slots[i],&visible);
	const rows: [4]int = [173,179,191,185];
	for (let i = 0; i < 4; i += 1) {
		init_num(&ammo[i],288,rows[i],&shortnums,&local.ammo[i],&visible,3);
		init_num(&limits[i],314,rows[i],&shortnums,&local.limits[i],&visible,3);
	};
};

export @symbol("ST_Start") fn start() void = {
	if (!stopped) stop();
	init_data();
	create();
	stopped = false;
};
export @symbol("ST_Stop") fn stop() void = {
	if (stopped) return;
	set_palette(lump(playpal,8));
	stopped = true;
};
export @symbol("ST_Init") fn init() void = {
	load_data();
	st_backing_screen = zone(320*32,1,null);
};
