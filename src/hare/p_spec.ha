// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
type text = *[*]u8;
type cycle = struct { wall: bool, base: int, count: int };
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, flat: i16, sky: i16, light: i16, special: i16, tag: i16,
	heard: int, target: uintptr, bounds: [4]int, origin: origin,
	valid: int, things: uintptr, action: nullable *opaque, count: int, walls: *[*]*line,
};
export type line = struct {
	vertices: [2]uintptr, dx: int, dy: int, flags: i16, special: i16, tag: i16, faces: [2]i16,
	bounds: [4]int, slope: int, front: *sector, back: nullable *sector,
	valid: int, data: nullable *opaque,
};
export type side = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16, area: *sector };
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: **sector, motion: [8]int,
	kind: int, stats: uintptr, tics: int, state: uintptr, status: [4]int,
	target: uintptr, reaction: [2]int, player: nullable *player,
};
export type player = struct {
	body: *actor, view: [36]u8, health: int, armor: [2]int,
	powers: [6]int, inventory: [128]u8, cheats: int, stats: [3]int, secrets: int,
	message: nullable *[*]u8,
};
type button = struct { wall: nullable *line, where: int, texture: int, time: int, origin: nullable *opaque };
type floor_move = struct {
	link: [2]uintptr, tick: uintptr, kind: int, crush: int, area: *sector,
	direction: int, special: int, texture: i16, dest: int, speed: int,
};
let anims: [22]cycle = [cycle { ... }...];
let count = 0;
let leveltime: int;
let timelimit: int;
let deathmatch: int;
let totalsecret: int;
let lines: *[*]line;
let numlines: int;
let sectors: *[*]sector;
let numsectors: int;
let sides: *[*]side;
let texturetranslation: *[*]int;
let flattranslation: *[*]int;
let buttonlist: [16]button;
let activeceilings: [30]nullable *opaque;
let activeplats: [30]nullable *opaque;
let numflats: int;
let myargv: *[*]text;
export let levelTimer = 0;
export let levelTimeCount = 0;
export let numlinespecials: i16 = 0;
export let linespeciallist: [64]nullable *line = [null...];

@symbol("R_CheckTextureNumForName") fn has_texture(s: text) int;
@symbol("R_CheckFlatNumForName") fn has_flat(s: text) int;
@symbol("R_TextureNumForName") fn texture(s: text) int;
@symbol("R_FlatNumForName") fn flat(s: text) int;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("DoomWarnInt") fn warn(msg: text, n: int) void;
@symbol("EV_DoDoor") fn door(w: *line, kind: int) int;
@symbol("EV_DoFloor") fn floor(w: *line, kind: int) int;
@symbol("EV_DoCeiling") fn ceiling(w: *line, kind: int) int;
@symbol("EV_DoPlat") fn lift(w: *line, kind: int, amount: int) int;
@symbol("EV_BuildStairs") fn stairs(w: *line, kind: int) int;
@symbol("EV_LightTurnOn") fn light(w: *line, level: int) void;
@symbol("EV_StartLightStrobing") fn pulse(w: *line) void;
@symbol("EV_TurnTagLightsOff") fn dark(w: *line) void;
@symbol("EV_StopPlat") fn stop_lift(w: *line) void;
@symbol("EV_CeilingCrushStop") fn stop_roof(w: *line) int;
@symbol("EV_Teleport") fn teleport(w: *line, from: int, m: *actor) int;
@symbol("G_ExitLevel") fn leave() void;
@symbol("G_SecretExitLevel") fn secret() void;
@symbol("P_ChangeSwitchTexture") fn change(w: *line, repeat: int) void;
@symbol("P_DamageMobj") fn hurt(m: *actor, cause: nullable *actor, source: nullable *actor, amount: int) void;
@symbol("P_Random") fn random() int;
@symbol("S_StartSound") fn sound(p: *opaque, id: int) void;
@symbol("P_SpawnLightFlash") fn flash(s: *sector) void;
@symbol("P_SpawnStrobeFlash") fn strobe(s: *sector, dark: int, sync: int) void;
@symbol("P_SpawnGlowingLight") fn glow(s: *sector) void;
@symbol("P_SpawnFireFlicker") fn flicker(s: *sector) void;
@symbol("P_SpawnDoorCloseIn30") fn close_later(s: *sector) void;
@symbol("P_SpawnDoorRaiseIn5Mins") fn raise_later(s: *sector, i: int) void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *floor_move;
@symbol("T_MoveFloor") fn tick(f: *floor_move) void;
@symbol("P_AddThinker") fn add(f: *floor_move) void;
@symbol("M_CheckParmWithArgs") fn option(s: text, n: int) int;
@symbol("M_StrToInt") fn number(s: text, n: *int) int;
fn cstr(s: str) text = *(&s: *text);

fn animate(wall: bool, first: str, last: str) void = {
	const a = cstr(first), b = cstr(last);
	const base = if (wall) has_texture(a) else has_flat(a);
	if (base == -1) return;
	const n = (if (wall) texture(b) else flat(b))-base+1;
	if (n < 2) fail(cstr("P_InitPicAnims: bad cycle from %s to %s\0"), a, b);
	anims[count] = cycle { wall = wall, base = base, count = n };
	count += 1;
};

export @symbol("P_InitPicAnims") fn init() void = {
	count = 0;
	animate(false, "NUKAGE1\0", "NUKAGE3\0");
	animate(false, "FWATER1\0", "FWATER4\0");
	animate(false, "SWATER1\0", "SWATER4\0");
	animate(false, "LAVA1\0", "LAVA4\0");
	animate(false, "BLOOD1\0", "BLOOD3\0");
	animate(false, "RROCK05\0", "RROCK08\0");
	animate(false, "SLIME01\0", "SLIME04\0");
	animate(false, "SLIME05\0", "SLIME08\0");
	animate(false, "SLIME09\0", "SLIME12\0");
	animate(true, "BLODGR1\0", "BLODGR4\0");
	animate(true, "SLADRIP1\0", "SLADRIP3\0");
	animate(true, "BLODRIP1\0", "BLODRIP4\0");
	animate(true, "FIREWALA\0", "FIREWALL\0");
	animate(true, "GSTFONT1\0", "GSTFONT3\0");
	animate(true, "FIRELAV3\0", "FIRELAVA\0");
	animate(true, "FIREMAG1\0", "FIREMAG3\0");
	animate(true, "FIREBLU1\0", "FIREBLU2\0");
	animate(true, "ROCKRED1\0", "ROCKRED3\0");
	animate(true, "BFALL1\0", "BFALL4\0");
	animate(true, "SFALL1\0", "SFALL4\0");
	animate(true, "WFALL1\0", "WFALL4\0");
	animate(true, "DBRAIN1\0", "DBRAIN4\0");
};

export @symbol("getSide") fn face(s: int, i: int, n: int) *side = &sides[sectors[s].walls[i].faces[n]];
export @symbol("getSector") fn room(s: int, i: int, n: int) *sector = face(s, i, n).area;
export @symbol("twoSided") fn two_sided(s: int, i: int) int = (sectors[s].walls[i].flags: int)&4;
export @symbol("getNextSector") fn neighbor(w: *line, s: *sector) nullable *sector = {
	if ((w.flags & 4) == 0) return null;
	return if (w.front == s) w.back else w.front;
};

export @symbol("P_FindSectorFromLineTag") fn tagged(w: *line, after: int) int = {
	for (let i = after+1; i < numsectors; i += 1) {
		if (sectors[i].tag == w.tag) return i;
	};
	return -1;
};

type field = enum { FLOOR, CEILING, LIGHT };
fn extreme(s: *sector, what: field, high: bool, value: int) int = {
	for (let i = 0; i < s.count; i += 1) {
		const next = neighbor(s.walls[i], s);
		if (next == null) continue;
		const other = next as *sector;
		const n = switch (what) {
		case field::FLOOR => yield other.floor;
		case field::CEILING => yield other.ceiling;
		case field::LIGHT => yield other.light: int;
		};
		if (if (high) n > value else n < value) value = n;
	};
	return value;
};

export @symbol("P_FindLowestFloorSurrounding") fn low_floor(s: *sector) int =
	extreme(s, field::FLOOR, false, s.floor);
export @symbol("P_FindHighestFloorSurrounding") fn high_floor(s: *sector) int =
	extreme(s, field::FLOOR, true, -500*UNIT);
export @symbol("P_FindLowestCeilingSurrounding") fn low_roof(s: *sector) int =
	extreme(s, field::CEILING, false, 2147483647);
export @symbol("P_FindHighestCeilingSurrounding") fn high_roof(s: *sector) int =
	extreme(s, field::CEILING, true, 0);
export @symbol("P_FindMinSurroundingLight") fn dimmest(s: *sector, max: int) int =
	extreme(s, field::LIGHT, false, max);

export @symbol("P_FindNextHighestFloor") fn next_floor(s: *sector, current: int) int = {
	let threshold = current, best = current, found = 0;
	for (let i = 0; i < s.count; i += 1) {
		const other = neighbor(s.walls[i], s);
		if (other == null) continue;
		const h = (other as *sector).floor;
		if (h <= threshold) continue;
		// Vanilla overwrote its threshold on the 22nd match.
		if (found == 21) threshold = h;
		if (found == 22) fail(cstr("Sector with more than 22 adjoining sectors. Vanilla will crash here\0"));
		if (found == 0 || h < best) best = h;
		found += 1;
	};
	return best;
};

fn monster_can_cross(kind: int, code: int) bool = {
	if (kind == 16 || (kind >= 31 && kind <= 35)) return false;
	return switch (code) {
	case 4, 10, 39, 88, 97, 125, 126 => yield true;
	case => yield false;
	};
};

export @symbol("P_CrossSpecialLine") fn cross(i: int, from: int, m: *actor) void = {
	const w = &lines[i], code = w.special: int;
	if (m.player == null && !monster_can_cross(m.kind, code)) return;
	switch (code) {
	case 2, 86 => door(w, 3);
	case 3, 75 => door(w, 2);
	case 4, 90 => door(w, 0);
	case 5, 91 => floor(w, 3);
	case 6, 77 => ceiling(w, 4);
	case 8 => stairs(w, 0);
	case 10, 88 => lift(w, 1, 0);
	case 12, 80 => light(w, 0);
	case 13, 81 => light(w, 255);
	case 16, 76 => door(w, 1);
	case 17 => pulse(w);
	case 19, 83 => floor(w, 0);
	case 22, 95 => lift(w, 3, 0);
	case 25, 73 => ceiling(w, 3);
	case 30, 96 => floor(w, 5);
	case 35, 79 => light(w, 35);
	case 36, 98 => floor(w, 2);
	case 37, 84 => floor(w, 6);
	case 38, 82 => floor(w, 1);
	case 39, 97 => teleport(w, from, m);
	case 40 =>
		ceiling(w, 1);
		floor(w, 1);
	case 44, 72 => ceiling(w, 2);
	case 52 => return leave();
	case 53, 87 => lift(w, 0, 0);
	case 54, 89 => stop_lift(w);
	case 56, 94 => floor(w, 9);
	case 57, 74 => stop_roof(w);
	case 58, 92 => floor(w, 7);
	case 59, 93 => floor(w, 8);
	case 100 => stairs(w, 1);
	case 104 => dark(w);
	case 108, 105 => door(w, 5);
	case 109, 106 => door(w, 6);
	case 110, 107 => door(w, 7);
	case 119, 128 => floor(w, 4);
	case 121, 120 => lift(w, 4, 0);
	case 124 => return secret();
	case 125, 126 =>
		if (m.player != null) return;
		teleport(w, from, m);
	case 130, 129 => floor(w, 10);
	case 141 => ceiling(w, 5);
	case => return;
	};
	if (code < 72 || (code >= 100 && code != 105 && code != 106 && code != 107 &&
			code != 120 && code != 126 && code != 128 && code != 129)) w.special = 0;
};

export @symbol("P_ShootSpecialLine") fn shoot(m: *actor, w: *line) void = {
	if (m.player == null && w.special != 46) return;
	switch (w.special) {
	case 24 =>
		floor(w, 3);
		change(w, 0);
	case 46 =>
		door(w, 3);
		change(w, 1);
	case 47 =>
		lift(w, 3, 0);
		change(w, 0);
	case => void;
	};
};

@symbol("DoomDesktop") fn desktop() int;
let showMessages: int;
export @symbol("P_PlayerInSpecialSector") fn hazard(p: *player) void = {
	const m = p.body, s = *m.area;
	if (m.z != s.floor) return;
	const suit = p.powers[3] != 0, due = (leveltime&31) == 0;
	switch (s.special) {
	case 5, 7 =>
		if (!suit && due) hurt(m, null, null, if (s.special == 5) 10 else 5);
	case 4, 16 =>
		if ((!suit || random() < 5) && due) hurt(m, null, null, 20);
	case 9 =>
		p.secrets += 1;
		if (desktop() != 0 && showMessages != 0 && p.message == null)
			p.message = cstr("A secret is revealed!\0");
		s.special = 0;
	case 11 =>
		p.cheats &= ~2;
		if (due) hurt(m, null, null, 20);
		if (p.health <= 10) leave();
	case => fail(cstr("P_PlayerInSpecialSector: unknown special %i\0"), s.special: int);
	};
};

export @symbol("P_UpdateSpecials") fn update() void = {
	if (levelTimer == 1) {
		levelTimeCount -= 1;
		if (levelTimeCount == 0) leave();
	};
	for (let i = 0; i < count; i += 1) {
		const a = &anims[i];
		const dest = if (a.wall) texturetranslation else flattranslation;
		for (let j = a.base; j < a.base+a.count; j += 1) {
			dest[j] = a.base+(leveltime/8+j)%a.count;
		};
	};
	for (let i = 0; i < numlinespecials: int; i += 1) {
		const w = linespeciallist[i] as *line;
		if (w.special == 48) sides[w.faces[0]].dx += UNIT;
	};
	for (let i = 0; i < 16; i += 1) {
		const b = &buttonlist[i];
		if (b.time == 0) continue;
		b.time -= 1;
		if (b.time != 0) continue;
		const s = &sides[(b.wall as *line).faces[0]];
		switch (b.where) {
		case 0 => s.top = b.texture: i16;
		case 1 => s.middle = b.texture: i16;
		case 2 => s.bottom = b.texture: i16;
		case => void;
		};
		sound(&b.origin, 23);
		*b = button { ... };
	};
};

let configured = false;
let fallback_height = 0;
let fallback_flat = 22;

fn donut_defaults() void = {
	if (configured) return;
	configured = true;
	const p = option(cstr("-donut\0"), 2);
	if (p <= 0) return;
	number(myargv[p+1], &fallback_height);
	number(myargv[p+2], &fallback_flat);
	if (fallback_flat >= numflats) {
		warn(cstr("DonutOverrun: The second parameter for \"-donut\" switch should be greater than 0 and less than number of flats (%d). Using default value (22) instead. \n\0"), numflats);
		fallback_flat = 22;
	};
};

fn attach(s: *sector, direction: int, dest: int, pic: i16) void = {
	const f = zone(size(floor_move): int, 6, null);
	add(f);
	s.action = f;
	f.tick = &tick: uintptr;
	f.kind = if (direction == 1) 11 else 0;
	f.crush = 0;
	f.direction = direction;
	f.area = s;
	f.speed = UNIT/2;
	if (direction == 1) {
		f.texture = pic;
		f.special = 0;
	};
	f.dest = dest;
};

export @symbol("EV_DoDonut") fn donut(w: *line) int = {
	let result = 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		const pillar = &sectors[i];
		if (pillar.action != null) continue;
		result = 1;
		const next = neighbor(pillar.walls[0], pillar);
		if (next == null) {
			warn(cstr("EV_DoDonut: linedef had no second sidedef! Unexpected behavior may occur in Vanilla Doom. \n\0"), 0);
			break;
		};
		const ring = next as *sector;
		for (let j = 0; j < ring.count; j += 1) {
			const other = ring.walls[j].back;
			if (other == pillar) continue;
			let h = 0, flat: i16 = 0;
			if (other == null) {
				warn(cstr("EV_DoDonut: WARNING: emulating buffer overrun due to NULL back sector. Unexpected behavior may occur in Vanilla Doom.\n\0"), 0);
				donut_defaults();
				h = fallback_height;
				flat = fallback_flat: i16;
			} else {
				h = (other as *sector).floor;
				flat = (other as *sector).flat;
			};
			attach(ring, 1, h, flat);
			attach(pillar, -1, h, 0);
			break;
		};
	};
	return result;
};

export @symbol("P_SpawnSpecials") fn spawn() void = {
	levelTimer = if (timelimit > 0 && deathmatch != 0) 1 else 0;
	if (levelTimer != 0) levelTimeCount = timelimit*60*35;
	for (let i = 0; i < numsectors; i += 1) {
		const s = &sectors[i];
		switch (s.special) {
		case 1 => flash(s);
		case 2 => strobe(s, 15, 0);
		case 3 => strobe(s, 35, 0);
		case 4 =>
			strobe(s, 15, 0);
			s.special = 4;
		case 8 => glow(s);
		case 9 => totalsecret += 1;
		case 10 => close_later(s);
		case 12 => strobe(s, 35, 1);
		case 13 => strobe(s, 15, 1);
		case 14 => raise_later(s, i);
		case 17 => flicker(s);
		case => void;
		};
	};
	numlinespecials = 0;
	for (let i = 0; i < numlines; i += 1) {
		if (lines[i].special != 48) continue;
		if (numlinespecials >= 64) fail(cstr("Too many scrolling wall linedefs! (Vanilla limit is 64)\0"));
		linespeciallist[numlinespecials] = &lines[i];
		numlinespecials += 1;
	};
	for (let i = 0; i < 30; i += 1) {
		activeceilings[i] = null;
		activeplats[i] = null;
	};
	for (let i = 0; i < 16; i += 1) buttonlist[i] = button { ... };
};
