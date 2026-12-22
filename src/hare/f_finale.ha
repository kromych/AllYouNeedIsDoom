// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def STORY: int = 0;
def ART: int = 1;
def CAST: int = 2;
def CACHE: int = 8;
def LEVEL: int = 5;
def HERO_ATTACK: int = 154;
export type bytes = *[*]u8;
export type state = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, misc: [2]int,
};
type actor = struct {
	spawn: [3]int, see: int, greeting: int, behavior: [5]int,
	melee: int, missile: int, death: int, extreme: int, cry: int, traits: [8]int,
};
type spriteframe = struct { rotate: int, lumps: [8]i16, flip: [8]u8 };
type sprite = struct { count: int, frames: *[*]spriteframe };
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: uintptr, life: int, motion: [5]u8, buttons: u8, command: [10]u8,
	stats: [50]int, message: uintptr,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};

let DoomFinaleText: [22]bytes;
let DoomCastNames: [17]bytes;
let states: [967]state;
let mobjinfo: [137]actor;
let players: [4]player;
let sprites: *[*]sprite;
let firstspritelump: int;
let hu_font: [63]bytes;
let I_VideoBuffer: bytes;
let gamemode: int;
let gamemission: int;
let gameversion: int;
let gameepisode: int;
let gamemap: int;
let gameaction: int;
let gamestate: int;
let wipegamestate: int;
let viewactive: int;
let automapactive: int;

@symbol("S_ChangeMusic") fn music(id: int, loop_: int) void;
@symbol("S_StartMusic") fn play_once(id: int) void;
@symbol("S_StartSound") fn sound(from: nullable *opaque, id: int) void;
@symbol("W_CacheLumpName") fn load(name: bytes, tag: int) bytes;
@symbol("R_CacheFlat") fn cache_flat(name: bytes) bytes;
@symbol("W_CacheLumpNum") fn lump(n: int, tag: int) bytes;
@symbol("V_MarkRect") fn mark(x: int, y: int, w: int, h: int) void;
@symbol("V_DrawPatch") fn draw(x: int, y: int, p: bytes) void;
@symbol("V_DrawPatchFlipped") fn mirror(x: int, y: int, p: bytes) void;
@symbol("strlen") fn length(s: bytes) size;
@symbol("toupper") fn upper(c: int) int;
@symbol("memcpy") fn copy(dest: *opaque, src: *opaque, n: size) *opaque;
fn cstr(s: str) bytes = *(&s: *bytes);

export let finalestage: int = STORY;
export let finalecount: uint = 0;
export let finaletext: bytes = 0: uintptr: bytes;
export let finaleflat: bytes = 0: uintptr: bytes;
export let castnum: int = 0;
export let casttics: int = 0;
export let caststate: *state = 0: uintptr: *state;
export let castdeath: int = 0;
export let castframes: int = 0;
export let castonmelee: int = 0;
export let castattacking: int = 0;
let order: [17]int = [1, 2, 10, 11, 12, 18, 14, 17, 15, 20, 22, 5, 8, 3, 19, 21, 0];

export @symbol("F_StartFinale") fn start() void = {
	gameaction = 0;
	gamestate = 2;
	viewactive = 0;
	automapactive = 0;
	let mission = gamemission;
	if (mission == 4) mission = 0;
	if (mission == 5) mission = 1;
	if (mission == 0) {
		music(31, 1);
		const flats: [4]str = ["FLOOR4_8\0", "SFLR6_1\0", "MFLR8_4\0", "MFLR8_3\0"];
		const end = if (gameversion == 9) 5 else 8;
		if (gamemap == end && gameepisode >= 1 && gameepisode <= 4) {
			finaletext = DoomFinaleText[gameepisode-1];
			finaleflat = cstr(flats[gameepisode-1]);
		};
	} else {
		music(65, 1);
		const maps: [6]int = [6, 11, 20, 30, 15, 31];
		const flats: [6]str = ["SLIME16\0","RROCK14\0","RROCK07\0","RROCK17\0","RROCK13\0","RROCK19\0"];
		for (let i = 0; i < 6; i += 1) {
			if (mission < 1 || mission > 3 || gamemap != maps[i]) continue;
			finaletext = DoomFinaleText[4+(mission-1)*6+i];
			finaleflat = cstr(flats[i]);
		};
	};
	finalestage = STORY;
	finalecount = 0;
};

fn member() *actor = &mobjinfo[order[castnum]];
fn effect(id: int) void = {
	if (id != 0) sound(null, id);
};

export @symbol("F_StartCast") fn start_cast() void = {
	wipegamestate = -1;
	castnum = 0;
	caststate = &states[member().see];
	casttics = caststate.tics;
	castdeath = 0;
	finalestage = CAST;
	castframes = 0;
	castonmelee = 0;
	castattacking = 0;
	music(63, 1);
};

fn attack_sound(n: int) int = {
	switch (n) {
	case HERO_ATTACK => return 4;
	case 185 => return 1;
	case 218, 417, 418, 419, 616, 617 => return 2;
	case 256 => return 54;
	case 336 => return 56;
	case 338 => return 53;
	case 340 => return 107;
	case 377, 380, 383, 505, 538, 567 => return 16;
	case 454 => return 55;
	case 486 => return 52;
	case 590, 710 => return 51;
	case 648 => return 8;
	case 685, 687, 689 => return 14;
	case => return 0;
	};
};

fn end_attack() void = {
	castattacking = 0;
	castframes = 0;
	caststate = &states[member().see];
};

export @symbol("F_CastTicker") fn cast_tick() void = {
	casttics -= 1;
	if (casttics > 0) return;
	if (caststate.tics == -1 || caststate.next == 0) {
		castnum = (castnum+1) % 17;
		castdeath = 0;
		effect(member().greeting);
		caststate = &states[member().see];
		castframes = 0;
	} else if (caststate == &states[HERO_ATTACK]) {
		end_attack();
	} else {
		const n = caststate.next;
		caststate = &states[n];
		castframes += 1;
		effect(attack_sound(n));
	};
	const a = member();
	if (castframes == 12) {
		castattacking = 1;
		let n = if (castonmelee != 0) a.melee else a.missile;
		castonmelee ^= 1;
		if (n == 0) n = if (castonmelee != 0) a.melee else a.missile;
		caststate = &states[n];
	};
	if (castattacking != 0 && (castframes == 24 || caststate == &states[a.see]))
		end_attack();
	casttics = if (caststate.tics == -1) 15 else caststate.tics;
};

export @symbol("F_CastResponder") fn cast_key(kind: *int) int = {
	if (*kind != 0) return 0;
	if (castdeath != 0) return 1;
	castdeath = 1;
	const a = member();
	caststate = &states[a.death];
	casttics = caststate.tics;
	castframes = 0;
	castattacking = 0;
	effect(a.cry);
	return 1;
};

export @symbol("F_Responder") fn respond(kind: *int) int =
	if (finalestage == CAST) cast_key(kind) else 0;

export @symbol("F_Ticker") fn tick() void = {
	if (gamemode == 2 && finalecount > 50) {
		for (let i = 0; i < 4; i += 1) {
			if (players[i].buttons == 0) continue;
			if (gamemap == 30) start_cast() else gameaction = 8;
			break;
		};
	};
	finalecount += 1;
	if (finalestage == CAST) {
		cast_tick();
		return;
	};
	if (gamemode != 2 && finalestage == STORY &&
			finalecount: size > length(finaletext)*3+250) {
		finalecount = 0;
		finalestage = ART;
		wipegamestate = -1;
		if (gameepisode == 3) play_once(30);
	};
};

fn width(p: bytes) int = (p[0]: int) | ((p[1]: int) << 8);

export @symbol("F_TextWrite") fn story() void = {
	const flat = cache_flat(finaleflat);
	for (let y = 0; y < 200; y += 1) {
		const row = &flat[(y%64)*64];
		for (let x = 0; x < 320; x += 64) copy(&I_VideoBuffer[y*320+x], row, 64);
	};
	mark(0, 0, 320, 200);
	let x = 10, y = 10;
	const count = ((finalecount: int)-10)/3;
	for (let i = 0; i < count && finaletext[i] != 0; i += 1) {
		const c = finaletext[i];
		if (c == 10) {
			x = 10;
			y += 11;
			continue;
		};
		const index = upper(c: int)-33;
		if (index < 0 || index >= 63) {
			x += 4;
			continue;
		};
		const p = hu_font[index];
		const w = width(p);
		if (x+w > 320) break;
		draw(x, y, p);
		x += w;
	};
};

export @symbol("F_CastPrint") fn caption(s: bytes) void = {
	let x = 0;
	for (let pass = 0; pass < 2; pass += 1) {
		if (pass == 1) x = 160-x/2;
		for (let i = 0z; s[i] != 0; i += 1) {
			const index = upper(s[i]: int)-33;
			if (index < 0 || index >= 63) {
				x += 4;
				continue;
			};
			const p = hu_font[index];
			if (pass == 1) draw(x, 180, p);
			x += width(p);
		};
	};
};

export @symbol("F_CastDrawer") fn cast_draw() void = {
	draw(0, 0, load(cstr("BOSSBACK\0"), CACHE));
	caption(DoomCastNames[castnum]);
	const sprite = &sprites[caststate.sprite];
	const index = caststate.frame & 0x7fff;
	if (index >= sprite.count) return;
	const frame = &sprite.frames[index];
	const p = lump(firstspritelump + (frame.lumps[0]: int), CACHE);
	if (frame.flip[0] != 0) mirror(160, 170, p) else draw(160, 170, p);
};

// Each column is a chain of pixel runs terminated by a 255 row.
export @symbol("F_DrawPatchCol") fn column(x: int, p: bytes, col: int) void = {
	const at = 8+4*col;
	let pos = (p[at]: int) | ((p[at+1]: int)<<8) |
		((p[at+2]: int)<<16) | ((p[at+3]: int)<<24);
	for (p[pos] != 255) {
		const top = p[pos]: int;
		const count = p[pos+1]: int;
		for (let i = 0; i < count && top+i < 200; i += 1)
			I_VideoBuffer[x+320*(top+i)] = p[pos+3+i];
		pos += count+4;
	};
};

// The two halves of the scroll can have different amounts of extra artwork.
fn page_start(p: bytes) int = {
	const w = width(p);
	return if (w > 320) (w-320)/2 else 0;
};

let last_stage = 0;
export @symbol("F_BunnyScroll") fn panorama() void = {
	const left = load(cstr("PFUB2\0"), LEVEL);
	const right = load(cstr("PFUB1\0"), LEVEL);
	const left_start = page_start(left), right_start = page_start(right);
	mark(0, 0, 320, 200);
	let shift = 320-((finalecount: int)-230)/2;
	if (shift > 320) shift = 320;
	if (shift < 0) shift = 0;
	for (let x = 0; x < 320; x += 1) {
		const col = x+shift;
		if (col < 320) column(x, left, left_start+col)
		else column(x, right, right_start+col-320);
	};
	if (finalecount < 1130) return;
	let stage = 0;
	if (finalecount < 1180) {
		last_stage = 0;
	} else {
		stage = ((finalecount-1180)/5): int;
		if (stage > 6) stage = 6;
		if (stage > last_stage) {
			effect(1);
			last_stage = stage;
		};
	};
	const name: [5]u8 = ['E','N','D',(48+stage): u8,0];
	draw(108, 68, load(&name, CACHE));
};

fn artwork() void = {
	let name: str = "";
	switch (gameepisode) {
	case 1 => name = if (gamemode == 3) "CREDIT\0" else "HELP2\0";
	case 2 => name = "VICTORY2\0";
	case 3 => panorama(); return;
	case 4 => name = "ENDPIC\0";
	case => return;
	};
	draw(0, 0, load(cstr(name), CACHE));
};

export @symbol("F_Drawer") fn render() void = {
	switch (finalestage) {
	case STORY => story();
	case ART => artwork();
	case CAST => cast_draw();
	case => void;
	};
};
