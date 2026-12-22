// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
type node = struct { prev: *node, next: *node, action: uintptr };
type state = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, misc: [2]int,
};
type layer = struct { image: nullable *state, tics: int, x: int, y: int };
type player = struct {
	body: nullable *actor, life: int, move: [4]u8, chat: u8, buttons: u8,
	check: u8, extra: [9]u8, stats: [50]int, message: uintptr,
	damage: int, bonus: int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
type actor = struct {
	link: node, x: int, y: int, z: int, neighbors: [2]uintptr,
	angle: uint, sprite: int, frame: int, blocks: [2]uintptr, area: **sector,
	floor: int, ceiling: int, radius: int, height: int, speed: [3]int, valid: int, kind: int,
	info: uintptr, tics: int, image: nullable *state, flags: int, health: int, direction: int,
	moves: int, target: uintptr, reaction: int, threshold: int, player: nullable *player,
	lastlook: int, start: [5]i16, tracer: uintptr,
};
type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
type sector = struct {
	floor: int, ceiling: int, flat: i16, sky: i16, light: i16, special: i16, tag: i16,
	heard: int, target: uintptr, bounds: [4]int, origin: origin, valid: int, things: uintptr,
	action: nullable *node, count: int, walls: uintptr,
};
type side = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16, area: *sector };
type line = struct {
	vertices: [2]uintptr, dx: int, dy: int,
	flags: i16, special: i16, tag: i16, faces: [2]i16,
	bounds: [4]int, slope: int, areas: [2]uintptr, valid: int, data: uintptr,
};
type mover = struct { link: node, kind: int, area: *sector, fields: [7]int };
type vertical = struct { link: node, kind: int, area: *sector, fields: [5]int };
type flicker = struct { link: node, area: *sector, fields: [5]int };
type pulse = struct { link: node, area: *sector, fields: [3]int };
type effect = struct { link: node, area: *sector, fields: [10]int };
type floor_move = struct {
	link: node, kind: int, crush: int, area: *sector,
	direction: int, special: int, texture: i16, dest: int, speed: int,
};

export let save_stream = 0: uintptr: *opaque;
export let savegame_error = 0;
let savegamedir: text;
let temporary: nullable *[*]u8 = null;
let filename: nullable *[*]u8 = null;
let capacity: size = 0;
let gameskill: int;
let gameepisode: int;
let gamemap: int;
let leveltime: int;
let playeringame: [4]int;
let players: [4]player;
let states: [967]state;
let mobjinfo: [137][23]int;
let numsectors: int;
let sectors: *[*]sector;
let numlines: int;
let lines: *[*]line;
let sides: *[*]side;
let thinkercap: node;
let activeceilings: [30]nullable *node;

@symbol("malloc") fn alloc_bytes(n: size) text;
@symbol("strlen") fn length(s: text) size;
@symbol("strncmp") fn compare(a: text, b: text, n: size) int;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("memset") fn fill(dst: *opaque, c: int, n: size) *opaque;
@symbol("ftell") fn tell(f: *opaque) size;
@symbol("fread") fn get(p: *opaque, width: size, n: size, f: *opaque) size;
@symbol("fwrite") fn put(p: *opaque, width: size, n: size, f: *opaque) size;
@symbol("DoomWarnInt") fn warn(s: text, n: int) void;
@symbol("DoomFormatInt") fn format(p: text, n: size, s: text, i: int) void;
@symbol("DoomJoin") fn join(parts: *[*]text, count: size) text;
@symbol("G_VanillaVersionCode") fn version() int;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *node;
@symbol("Z_Free") fn release(p: *node) void;
@symbol("P_SetThingPosition") fn position(m: *actor) void;
@symbol("P_RemoveMobj") fn remove(m: *actor) void;
@symbol("P_InitThinkers") fn init() void;
@symbol("P_AddThinker") fn add(t: *node) void;
@symbol("P_AddActiveCeiling") fn ceiling(t: *node) void;
@symbol("P_AddActivePlat") fn platform(t: *node) void;
@symbol("P_MobjThinker") fn tick(m: *actor) void;
@symbol("T_MoveCeiling") fn roof(t: *node) void;
@symbol("T_VerticalDoor") fn door(t: *node) void;
@symbol("T_MoveFloor") fn floor(t: *node) void;
@symbol("T_PlatRaise") fn lift(t: *node) void;
@symbol("T_LightFlash") fn flash(t: *node) void;
@symbol("T_StrobeFlash") fn strobe(t: *node) void;
@symbol("T_Glow") fn glow(t: *node) void;
fn cstr(s: str) text = *(&s: *text);

export @symbol("P_TempSaveGameFile") fn temp() text = {
	if (temporary == null) {
		const parts = [savegamedir, cstr("temp.dsg\0")];
		temporary = join(&parts: *[*]text, 2);
	};
	return temporary as *[*]u8;
};

export @symbol("P_SaveGameFile") fn slot(n: int) text = {
	const prefix = length(savegamedir);
	if (capacity < prefix+32) {
		capacity = prefix+32;
		filename = alloc_bytes(capacity);
	};
	const path = filename as *[*]u8;
	copy(path, savegamedir, prefix);
	format(&path[prefix]: text, 32, cstr("doomsav%d.dsg\0"), n);
	return path;
};

// The file is little-endian. Transfer consecutive fields only where the
// runtime layout agrees with the 32-bit file layout, excluding padding.
fn transfer(load: bool, p: *opaque, n: size) void = {
	if (savegame_error != 0) return;
	const result = if (load) get(p, 1, n, save_stream) else put(p, 1, n, save_stream);
	if (result == n) return;
	savegame_error = 1;
	if (load) warn(cstr("saveg_read8: Unexpected end of file while reading save game\n\0"), 0)
	else warn(cstr("saveg_write8: Error while writing save game\n\0"), 0);
};

fn byte(load: bool, value: int) int = {
	let b = value: u8;
	transfer(load, &b, 1);
	return b: int;
};

fn word(load: bool, value: int) int = {
	transfer(load, &value, 4);
	return value;
};

fn pad(load: bool) void = {
	let zeros = 0;
	transfer(load, &zeros, ((-tell(save_stream))&3): size);
};

fn header(load: bool, desc: text) int = {
	let name: [16]u8 = [0...];
	format(&name: text, 16, cstr("version %i\0"), version());
	let title: [24]u8 = [0...];
	if (!load) {
		const n = length(desc);
		copy(&title, desc, if (n < 24) n else 24z);
	};
	transfer(load, &title, 24);
	let tag = name;
	transfer(load, &tag, 16);
	if (compare(&tag: text, &name: text, 16) != 0 || savegame_error != 0) return 0;
	if (load) {
		gameskill = byte(true, 0);
		gameepisode = byte(true, 0);
		gamemap = byte(true, 0);
		for (let i = 0; i < 4; i += 1) playeringame[i] = byte(true, 0);
	} else {
		byte(false, gameskill);
		byte(false, gameepisode);
		byte(false, gamemap);
		for (let i = 0; i < 4; i += 1) byte(false, playeringame[i]);
	};
	const a = byte(load, leveltime>>16);
	const b = byte(load, leveltime>>8);
	const c = byte(load, leveltime);
	if (load) leveltime = (a<<16) | (b<<8) | c;
	return if (savegame_error == 0) 1 else 0;
};

export @symbol("P_WriteSaveGameHeader") fn write_header(desc: text) void = { header(false, desc); };
export @symbol("P_ReadSaveGameHeader") fn read_header() int = header(true, cstr("\0"));
export @symbol("P_WriteSaveGameEOF") fn write_end() void = { byte(false, 29); };
export @symbol("P_ReadSaveGameEOF") fn read_end() int = if (byte(true, 0) == 29) 1 else 0;

// Archive the low words of pointers for compatibility. Never reuse them
// as addresses on load. State and player indices have their own encoding.
fn address(load: bool, p: *opaque) void = {
	transfer(load, p, 4);
	if (load) fill(p, 0, size(uintptr));
};

fn image(load: bool, s: *nullable *state, weapon: bool) void = {
	let n = 0;
	if (!load && *s != null) n = (((*s: uintptr)-(&states: uintptr))/size(state)): int;
	n = word(load, n);
	if (load) {
		if (n < 0 || n >= 967) fail(cstr("Invalid savegame state %i\0"), n);
		*s = if (weapon && n == 0) null else &states[n];
	};
};

fn heroes(load: bool) void = {
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0) continue;
		const p = &players[i];
		pad(load);
		address(load, &p.body);
		transfer(load, &p.life, 8);
		let check = p.check: u16;
		transfer(load, &check, 2);
		p.check = check: u8;
		transfer(load, &p.chat, 2);
		transfer(load, &p.stats, size([50]int));
		address(load, &p.message);
		transfer(load, &p.damage, 8);
		address(load, &p.attacker);
		transfer(load, &p.colors, 12);
		for (let j = 0; j < 2; j += 1) {
			image(load, &p.layers[j].image, true);
			transfer(load, &p.layers[j].tics, 12);
		};
		transfer(load, &p.secret, 4);
	};
};

export @symbol("P_ArchivePlayers") fn save_players() void = heroes(false);
export @symbol("P_UnArchivePlayers") fn load_players() void = heroes(true);

fn height(load: bool, p: *int) void = {
	let h = (*p>>16): i16;
	transfer(load, &h, 2);
	if (load) *p = (h: int)<<16;
};

fn world(load: bool) void = {
	for (let i = 0; i < numsectors; i += 1) {
		const s = &sectors[i];
		height(load, &s.floor);
		height(load, &s.ceiling);
		transfer(load, &s.flat, 10);
		if (load) {
			s.action = null;
			s.target = 0;
		};
	};
	for (let i = 0; i < numlines; i += 1) {
		const w = &lines[i];
		transfer(load, &w.flags, 6);
		for (let j = 0; j < 2; j += 1) {
			if (w.faces[j] < 0) continue;
			const face = &sides[w.faces[j]];
			height(load, &face.dx);
			height(load, &face.dy);
			transfer(load, &face.top, 6);
		};
	};
};

export @symbol("P_ArchiveWorld") fn save_world() void = world(false);
export @symbol("P_UnArchiveWorld") fn load_world() void = world(true);

fn thinker(load: bool, t: *node) bool = {
	address(load, &t.prev);
	address(load, &t.next);
	return word(load, t.action: int) != 0;
};

fn entity(load: bool, m: *actor) void = {
	thinker(load, &m.link);
	transfer(load, &m.x, 12);
	address(load, &m.neighbors[0]);
	address(load, &m.neighbors[1]);
	transfer(load, &m.angle, 12);
	address(load, &m.blocks[0]);
	address(load, &m.blocks[1]);
	address(load, &m.area);
	transfer(load, &m.floor, 36);
	address(load, &m.info);
	transfer(load, &m.tics, 4);
	image(load, &m.image, false);
	transfer(load, &m.flags, 16);
	address(load, &m.target);
	transfer(load, &m.reaction, 8);
	let id = 0;
	if (!load && m.player != null) {
		id = 1+(((m.player: uintptr)-(&players: uintptr))/size(player)): int;
	};
	id = word(load, id);
	if (load && id > 0) {
		if (id > 4) fail(cstr("Invalid savegame player %i\0"), id);
		m.player = &players[id-1];
		players[id-1].body = m;
	};
	transfer(load, &m.lastlook, 14);
	address(load, &m.tracer);
};

fn fresh(n: size) *node = fill(zone(n: int, 5, null), 0, n): *node;

export @symbol("P_ArchiveThinkers") fn save_thinkers() void = {
	for (let t = thinkercap.next; t != &thinkercap; t = t.next) {
		if (t.action != &tick: uintptr) continue;
		byte(false, 1);
		pad(false);
		entity(false, t: *actor);
	};
	byte(false, 0);
};

export @symbol("P_UnArchiveThinkers") fn load_thinkers() void = {
	let t = thinkercap.next;
	for (t != &thinkercap) {
		const next = t.next;
		if (t.action == &tick: uintptr) remove(t: *actor) else release(t);
		t = next;
	};
	init();
	for (savegame_error == 0) {
		const tag = byte(true, 0);
		if (tag == 0) return;
		if (tag != 1) fail(cstr("Unknown tclass %i in savegame\0"), tag);
		pad(true);
		const m = fresh(size(actor)): *actor;
		entity(true, m);
		if (savegame_error != 0) return;
		if (m.kind < 0 || m.kind >= 137) fail(cstr("Invalid savegame actor %i\0"), m.kind);
		position(m);
		m.info = &mobjinfo[m.kind]: uintptr;
		m.floor = (*m.area).floor;
		m.ceiling = (*m.area).ceiling;
		m.link.action = &tick: uintptr;
		add(&m.link);
	};
};

fn action(tag: int) uintptr = switch (tag) {
case 0 => yield &roof: uintptr;
case 1 => yield &door: uintptr;
case 2 => yield &floor: uintptr;
case 3 => yield &lift: uintptr;
case 4 => yield &flash: uintptr;
case 5 => yield &strobe: uintptr;
case => yield &glow: uintptr;
};

fn classify(t: *node) int = {
	if (t.action == 0) {
		for (let i = 0; i < 30; i += 1) {
			if (activeceilings[i] == t) return 0;
		};
	} else {
		for (let i = 0; i < 7; i += 1) {
			if (action(i) == t.action) return i;
		};
	};
	return -1;
};

fn area(load: bool, p: **sector) void = {
	if (load) {
		const n = word(true, 0);
		if (n < 0 || n >= numsectors) fail(cstr("Invalid savegame sector %i\0"), n);
		*p = &sectors[n];
	} else {
		word(false, (((*p: uintptr)-(sectors: uintptr))/size(sector)): int);
	};
};

fn special(load: bool, t: *node, tag: int) void = {
	const running = thinker(load, t);
	if (tag == 2) {
		const f = t: *floor_move;
		transfer(load, &f.kind, 8);
		area(load, &f.area);
		transfer(load, &f.direction, 10);
		transfer(load, &f.dest, 8);
		if (load) f.area.action = t;
	} else if (tag < 2) {
		const m = t: *mover;
		transfer(load, &m.kind, 4);
		area(load, &m.area);
		transfer(load, &m.fields, if (tag == 0) 28z else 20z);
		if (load) m.area.action = t;
	} else {
		const e = t: *effect;
		area(load, &e.area);
		transfer(load, &e.fields, if (tag == 3) 40z else if (tag == 6) 12z else 20z);
		if (load && tag == 3) e.area.action = t;
	};
	if (load && savegame_error == 0) {
		if (running || (tag != 0 && tag != 3)) t.action = action(tag);
		add(t);
		if (tag == 0) ceiling(t);
		if (tag == 3) platform(t);
	};
};

export @symbol("P_ArchiveSpecials") fn save_specials() void = {
	for (let t = thinkercap.next; t != &thinkercap; t = t.next) {
		const tag = classify(t);
		if (tag < 0) continue;
		byte(false, tag);
		pad(false);
		special(false, t, tag);
	};
	byte(false, 7);
};

export @symbol("P_UnArchiveSpecials") fn load_specials() void = {
	const sizes = [size(mover), size(vertical), size(floor_move), size(effect),
		size(flicker), size(flicker), size(pulse)];
	for (savegame_error == 0) {
		const tag = byte(true, 7);
		if (tag == 7) return;
		if (tag > 7) fail(cstr("P_UnarchiveSpecials:Unknown tclass %i in savegame\0"), tag);
		pad(true);
		special(true, fresh(sizes[tag]), tag);
	};
};
