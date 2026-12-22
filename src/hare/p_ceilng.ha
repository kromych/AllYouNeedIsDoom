// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// Ceiling and platform thinkers use separate active lists. A stopped
// mover remains in its list and can be restarted by tag.
def UNIT: int = 65536;
def WAIT: int = 35 * 3;
def LEVEL_SPECIAL: int = 6;
def START: int = 18;
def STOP: int = 19;
def STONE: int = 22;
def CRUSHED: int = 1;
def PAST: int = 2;

export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, picture: i16, ceiling_pic: i16,
	light: i16, special: i16, tag: i16, traversed: int,
	target: nullable *opaque, blocks: [4]int, origin: origin,
	valid: int, things: nullable *opaque, action: nullable *opaque,
	count: int, lines: nullable *opaque,
};
export type line = struct {
	vertices: [2]uintptr, dx: int, dy: int, flags: i16, special: i16,
	tag: i16, sides: [2]i16,
};
type side = struct { offsets: [2]int, textures: [3]i16, area: *sector };
export type thinker = struct { prev: *opaque, next: *opaque, tick: uintptr };
export type motion = enum int { LOWER, RAISE, PRESS, CRUSH, FAST, SILENT };
export type ceiling = struct {
	node: thinker, kind: motion, area: *sector, low: int, high: int,
	speed: int, crush: int, direction: int, tag: int, saved: int,
};
export type lift = enum int { CYCLE, RETURN, CHANGE, NEAREST, FAST };
export type state = enum int { UP, DOWN, WAIT, STOP };
export type platform = struct {
	node: thinker, area: *sector, speed: int, low: int, high: int,
	wait: int, count: int, status: state, saved: state, crush: int,
	tag: int, kind: lift,
};

let leveltime: int;
let sectors: *[*]sector;
let sides: *[*]side;
export let activeceilings: [30]nullable *ceiling = [null...];
export let activeplats: [30]nullable *platform = [null...];
@symbol("P_AddThinker") fn add(n: *thinker) void;
@symbol("P_RemoveThinker") fn remove(n: *thinker) void;
@symbol("P_FindSectorFromLineTag") fn tagged(w: *line, after: int) int;
@symbol("P_FindHighestCeilingSurrounding") fn highest(s: *sector) int;
@symbol("P_FindLowestFloorSurrounding") fn lowest(s: *sector) int;
@symbol("P_FindHighestFloorSurrounding") fn highest_floor(s: *sector) int;
@symbol("P_FindNextHighestFloor") fn next_floor(s: *sector, start: int) int;
@symbol("P_Random") fn random() int;
@symbol("S_StartSound") fn sound(origin: nullable *opaque, id: int) void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *opaque;
@symbol("I_Error") fn fail(message: *[*]u8, ...) void;
@symbol("T_MovePlane") fn move(s: *sector, speed: int, dest: int,
	crush: int, plane: int, direction: int) int;

export @symbol("P_AddActiveCeiling") fn track(c: *ceiling) void = {
	for (let i = 0z; i < len(activeceilings); i += 1) {
		if (activeceilings[i] != null) continue;
		activeceilings[i] = c;
		return;
	};
};

export @symbol("P_RemoveActiveCeiling") fn untrack(c: *ceiling) void = {
	for (let i = 0z; i < len(activeceilings); i += 1) {
		if (activeceilings[i] != c) continue;
		c.area.action = null;
		remove(&c.node);
		activeceilings[i] = null;
		return;
	};
};

export @symbol("EV_CeilingCrushStop") fn stop(w: *line) int = {
	let changed = 0;
	for (let i = 0z; i < len(activeceilings); i += 1) {
		if (activeceilings[i] == null) continue;
		const c = activeceilings[i] as *ceiling;
		if (c.tag != (w.tag: int) || c.direction == 0) continue;
		c.saved = c.direction;
		c.direction = 0;
		c.node.tick = 0;
		changed = 1;
	};
	return changed;
};

export @symbol("P_ActivateInStasisCeiling") fn resume(w: *line) void = {
	for (let i = 0z; i < len(activeceilings); i += 1) {
		if (activeceilings[i] == null) continue;
		const c = activeceilings[i] as *ceiling;
		if (c.tag != (w.tag: int) || c.direction != 0) continue;
		c.direction = c.saved;
		c.node.tick = &tick_ceiling: uintptr;
	};
};

export @symbol("T_MoveCeiling") fn tick_ceiling(c: *ceiling) void = {
	if (c.direction == 0) return;
	const up = c.direction > 0;
	const dest = if (up) c.high else c.low;
	const result = move(c.area, c.speed, dest, if (up) 0 else c.crush, 1, c.direction);
	if ((leveltime & 7) == 0 && c.kind != motion::SILENT) sound(&c.area.origin, STONE);
	if (result == PAST) {
		if (c.kind < motion::CRUSH) return untrack(c);
		if (c.kind == motion::SILENT) sound(&c.area.origin, STOP);
		if (!up && c.kind != motion::FAST) c.speed = UNIT;
		c.direction = -c.direction;
	} else if (!up && result == CRUSHED && c.kind != motion::LOWER &&
			c.kind != motion::FAST) c.speed = UNIT / 8;
};

export @symbol("EV_DoCeiling") fn start_ceiling(w: *line, kind: motion) int = {
	const repeats = kind >= motion::CRUSH;
	if (repeats) resume(w);
	let added = 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		const s = &sectors[i];
		if (s.action != null) continue;
		const c = zone(size(ceiling): int, LEVEL_SPECIAL, null): *ceiling;
		add(&c.node);
		c.node.tick = &tick_ceiling: uintptr;
		s.action = c;
		c.area = s;
		c.kind = kind;
		c.tag = s.tag: int;
		c.crush = if (repeats) 1 else 0;
		c.speed = if (kind == motion::FAST) 2 * UNIT else UNIT;
		if (kind == motion::RAISE) {
			c.direction = 1;
			c.high = highest(s);
		} else {
			c.direction = -1;
			if (repeats) c.high = s.ceiling;
			c.low = s.floor;
			if (kind != motion::LOWER) c.low += 8 * UNIT;
		};
		track(c);
		added = 1;
	};
	return added;
};

export @symbol("P_AddActivePlat") fn track_lift(p: *platform) void = {
	for (let i = 0z; i < len(activeplats); i += 1) {
		if (activeplats[i] != null) continue;
		activeplats[i] = p;
		return;
	};
	const msg = "P_AddActivePlat: no more plats!\0";
	fail(*(&msg: **[*]u8));
};

export @symbol("P_RemoveActivePlat") fn untrack_lift(p: *platform) void = {
	for (let i = 0z; i < len(activeplats); i += 1) {
		if (activeplats[i] != p) continue;
		p.area.action = null;
		remove(&p.node);
		activeplats[i] = null;
		return;
	};
	const msg = "P_RemoveActivePlat: can't find plat!\0";
	fail(*(&msg: **[*]u8));
};

export @symbol("EV_StopPlat") fn stop_lift(w: *line) void = {
	for (let i = 0z; i < len(activeplats); i += 1) {
		if (activeplats[i] == null) continue;
		const p = activeplats[i] as *platform;
		if (p.tag != (w.tag: int) || p.status == state::STOP) continue;
		p.saved = p.status;
		p.status = state::STOP;
		p.node.tick = 0;
	};
};

export @symbol("P_ActivateInStasis") fn resume_lift(tag: int) void = {
	for (let i = 0z; i < len(activeplats); i += 1) {
		if (activeplats[i] == null) continue;
		const p = activeplats[i] as *platform;
		if (p.tag != tag || p.status != state::STOP) continue;
		p.status = p.saved;
		p.node.tick = &tick_lift: uintptr;
	};
};

export @symbol("T_PlatRaise") fn tick_lift(p: *platform) void = {
	const s = p.area;
	switch (p.status) {
	case state::STOP => return;
	case state::WAIT =>
		p.count -= 1;
		if (p.count == 0) {
			p.status = if (s.floor == p.low) state::UP else state::DOWN;
			sound(&s.origin, START);
		};
		return;
	case state::UP =>
		const result = move(s, p.speed, p.high, p.crush, 0, 1);
		if ((p.kind == lift::CHANGE || p.kind == lift::NEAREST) &&
				(leveltime & 7) == 0) sound(&s.origin, STONE);
		if (result == CRUSHED && p.crush == 0) {
			p.count = p.wait;
			p.status = state::DOWN;
			sound(&s.origin, START);
		};
		if (result != PAST) return;
	case state::DOWN =>
		if (move(s, p.speed, p.low, 0, 0, -1) != PAST) return;
	};
	const finished = p.status == state::UP && p.kind != lift::CYCLE;
	p.count = p.wait;
	p.status = state::WAIT;
	sound(&s.origin, STOP);
	if (finished) untrack_lift(p);
};

export @symbol("EV_DoPlat") fn start_lift(w: *line, kind: lift, amount: int) int = {
	if (kind == lift::CYCLE) resume_lift(w.tag: int);
	let added = 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		const s = &sectors[i];
		if (s.action != null) continue;
		const p = zone(size(platform): int, LEVEL_SPECIAL, null): *platform;
		add(&p.node);
		p.node.tick = &tick_lift: uintptr;
		s.action = p;
		p.area = s;
		p.kind = kind;
		p.tag = w.tag: int;
		p.crush = 0;
		if (kind == lift::CHANGE || kind == lift::NEAREST) {
			s.picture = sides[w.sides[0]].area.picture;
			p.speed = UNIT / 2;
			p.wait = 0;
			p.status = state::UP;
			if (kind == lift::NEAREST) {
				p.high = next_floor(s, s.floor);
				s.special = 0;
			} else p.high = s.floor + amount * UNIT;
			sound(&s.origin, STONE);
		} else {
			p.low = lowest(s);
			if (p.low > s.floor) p.low = s.floor;
			p.wait = WAIT;
			if (kind == lift::CYCLE) {
				p.speed = UNIT;
				p.high = highest_floor(s);
				if (p.high < s.floor) p.high = s.floor;
				p.status = (random() & 1): state;
			} else {
				p.speed = if (kind == lift::FAST) 8 * UNIT else 4 * UNIT;
				p.high = s.floor;
				p.status = state::DOWN;
			};
			sound(&s.origin, START);
		};
		track_lift(p);
		added = 1;
	};
	return added;
};

// Vertical doors share sector ownership with ceilings and lifts.
export type door_kind = enum int {
	NORMAL, REOPEN, CLOSE, OPEN, DELAY, FAST_RAISE, FAST_OPEN, FAST_CLOSE,
};
export type door = struct {
	node: thinker, kind: door_kind, area: *sector,
	top: int, speed: int, direction: int, wait: int, count: int,
};
export type inventory = struct { body: uintptr, before_keys: [18]int, keys: [6]int,
	before_message: [31]int, message: nullable *[*]u8 };
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: uintptr, motion: [9]int,
	stats: uintptr, tics: int, state: uintptr, status: [4]int, target: uintptr,
	reaction: [2]int, player: nullable *inventory,
};
@symbol("P_FindLowestCeilingSurrounding") fn low_ceiling(s: *sector) int;
@symbol("write") fn write(fd: int, msg: *[*]u8, n: size) size;

def OPEN_SOUND: int = 20;
def CLOSE_SOUND: int = 21;
def FAST_OPEN_SOUND: int = 88;
def FAST_CLOSE_SOUND: int = 89;
def OOF: int = 34;

fn make_door(s: *sector, kind: door_kind, dir: int) *door = {
	const d = zone(size(door): int, LEVEL_SPECIAL, null): *door;
	add(&d.node);
	s.action = d;
	d.node.tick = &tick_door: uintptr;
	d.kind = kind;
	d.area = s;
	d.speed = if (kind >= door_kind::FAST_RAISE) 8 * UNIT else 2 * UNIT;
	d.wait = 150;
	d.direction = dir;
	return d;
};

fn finish_door(d: *door) void = {
	d.area.action = null;
	remove(&d.node);
};

export @symbol("T_VerticalDoor") fn tick_door(d: *door) void = {
	const s = d.area;
	switch (d.direction) {
	case 0, 2 =>
		d.count -= 1;
		if (d.count != 0) return;
		if (d.direction == 2) {
			if (d.kind != door_kind::DELAY) return;
			d.kind = door_kind::NORMAL;
		} else if (d.kind == door_kind::NORMAL || d.kind == door_kind::FAST_RAISE) {
			d.direction = -1;
			sound(&s.origin, if (d.kind == door_kind::NORMAL) CLOSE_SOUND else FAST_CLOSE_SOUND);
			return;
		} else if (d.kind != door_kind::REOPEN) return;
		d.direction = 1;
		sound(&s.origin, OPEN_SOUND);
	case -1 =>
		const result = move(s, d.speed, s.floor, 0, 1, -1);
		if (result == PAST) {
			switch (d.kind) {
			case door_kind::FAST_RAISE, door_kind::FAST_CLOSE =>
				finish_door(d);
				sound(&s.origin, FAST_CLOSE_SOUND);
			case door_kind::NORMAL, door_kind::CLOSE => finish_door(d);
			case door_kind::REOPEN =>
				d.direction = 0;
				d.count = 30 * 35;
			case => void;
			};
		} else if (result == CRUSHED && d.kind != door_kind::CLOSE &&
				d.kind != door_kind::FAST_CLOSE) {
			d.direction = 1;
			sound(&s.origin, OPEN_SOUND);
		};
	case 1 =>
		if (move(s, d.speed, d.top, 0, 1, 1) != PAST) return;
		switch (d.kind) {
		case door_kind::FAST_RAISE, door_kind::NORMAL =>
			d.direction = 0;
			d.count = d.wait;
		case door_kind::REOPEN, door_kind::FAST_OPEN, door_kind::OPEN => finish_door(d);
		case => void;
		};
	case => void;
	};
};

export @symbol("EV_DoDoor") fn trigger_door(w: *line, kind: door_kind) int = {
	let started = 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		const s = &sectors[i];
		if (s.action != null) continue;
		const closing = kind == door_kind::CLOSE || kind == door_kind::FAST_CLOSE ||
			kind == door_kind::REOPEN;
		const d = make_door(s, kind, if (closing) -1 else 1);
		d.top = if (kind == door_kind::REOPEN) s.ceiling else low_ceiling(s) - 4 * UNIT;
		if (closing) {
			sound(&s.origin, if (kind == door_kind::FAST_CLOSE) FAST_CLOSE_SOUND else CLOSE_SOUND);
		} else if (s.ceiling != d.top) {
			sound(&s.origin, if (d.speed == 8 * UNIT) FAST_OPEN_SOUND else OPEN_SOUND);
		};
		started = 1;
	};
	return started;
};

fn key_ok(player: nullable *inventory, key: size, message: str) bool = {
	if (player == null) return false;
	const p = player as *inventory;
	if (p.keys[key] != 0 || p.keys[key+3] != 0) return true;
	p.message = *(&message: **[*]u8);
	sound(null, OOF);
	return false;
};

export @symbol("EV_DoLockedDoor") fn locked(w: *line, kind: door_kind, m: *actor) int = {
	const p = m.player;
	if (p == null) return 0;
	switch (w.special) {
	case 99, 133 => if (!key_ok(p, 0, "You need a blue key to activate this object\0")) return 0;
	case 134, 135 => if (!key_ok(p, 2, "You need a red key to activate this object\0")) return 0;
	case 136, 137 => if (!key_ok(p, 1, "You need a yellow key to activate this object\0")) return 0;
	case => void;
	};
	return trigger_door(w, kind);
};

export @symbol("EV_VerticalDoor") fn manual(w: *line, m: *actor) void = {
	const p = m.player;
	switch (w.special) {
	case 26, 32 => if (!key_ok(p, 0, "You need a blue key to open this door\0")) return;
	case 27, 34 => if (!key_ok(p, 1, "You need a yellow key to open this door\0")) return;
	case 28, 33 => if (!key_ok(p, 2, "You need a red key to open this door\0")) return;
	case => void;
	};
	const s = sides[w.sides[1]].area;
	const kind = switch (w.special) {
	case 31, 32, 33, 34 => yield door_kind::OPEN;
	case 117 => yield door_kind::FAST_RAISE;
	case 118 => yield door_kind::FAST_OPEN;
	case => yield door_kind::NORMAL;
	};
	const once = kind == door_kind::OPEN || kind == door_kind::FAST_OPEN;
	if (s.action != null && !once) {
		const d = (s.action as *opaque): *door;
		if (d.direction == -1) {
			d.direction = 1;
		} else if (p != null) {
			if (d.node.tick == &tick_lift: uintptr) {
				(d: *platform).wait = -1;
			} else {
				if (d.node.tick != &tick_door: uintptr) {
					const msg = "EV_VerticalDoor: Tried to close something that wasn't a door.\n";
					write(2, *(&msg: **[*]u8), len(msg));
				};
				d.direction = -1;
			};
		};
		return;
	};
	sound(&s.origin, if (w.special >= 117) FAST_OPEN_SOUND else OPEN_SOUND);
	const d = make_door(s, kind, 1);
	if (once) w.special = 0;
	d.top = low_ceiling(s) - 4 * UNIT;
};

export @symbol("P_SpawnDoorCloseIn30") fn close_later(s: *sector) void = {
	const d = make_door(s, door_kind::NORMAL, 0);
	s.special = 0;
	d.count = 30 * 35;
};

export @symbol("P_SpawnDoorRaiseIn5Mins") fn open_later(s: *sector, index: int) void = {
	_ = index;
	const d = make_door(s, door_kind::DELAY, 2);
	s.special = 0;
	d.top = low_ceiling(s) - 4 * UNIT;
	d.count = 5 * 60 * 35;
};
