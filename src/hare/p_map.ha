// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Movement, hitscan and area effects. The blockmap and path walkers call
// us synchronously. Their callbacks share the current query, just as the
// rest of the engine shares the resulting floor, ceiling and special lines.

def UNIT: int = 65536;
def STEP: int = 24 * UNIT;
def MAX_RADIUS: int = 32 * UNIT;
def BLOCK_SHIFT: int = 23;
def FINE_SHIFT: uint = 19;
def HALF_TURN: uint = 0x80000000;

def SPECIAL: int = 1;
def SOLID: int = 2;
def SHOOTABLE: int = 4;
def DROPOFF: int = 0x400;
def PICKUP: int = 0x800;
def NOCLIP: int = 0x1000;
def FLOAT: int = 0x4000;
def TELEPORT: int = 0x8000;
def MISSILE: int = 0x10000;
def DROPPED: int = 0x20000;
def NOBLOOD: int = 0x80000;
def SKULLFLY: int = 0x1000000;
def TWO_SIDED: i16 = 4;

def PLAYER: int = 0;
def BRUISER: int = 15;
def KNIGHT: int = 17;
def SPIDER: int = 19;
def CYBORG: int = 21;
def BLOOD: int = 38;
def GIBS: int = 895;
def NOWAY: int = 81;

export type box = struct { top: int, bottom: int, left: int, right: int };

// Pointer-only views end at the last field used here. Lines also need
// their trailing fields because we compute their index in the lines array.
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, floorpic: i16, ceilingpic: i16,
	light: i16, special: i16, tag: i16, traversed: int,
	sound_target: nullable *opaque, blocks: box,
	origin: origin, valid: int, things: nullable *opaque,
	action: nullable *opaque, count: int, lines: *[*]*line,
};
export type line = struct {
	vertices: [2]*opaque, dx: int, dy: int,
	flags: i16, special: i16, tag: i16, sides: [2]i16,
	bounds: box, slope: int, front: *sector, back: nullable *sector,
	valid: int, special_data: nullable *opaque,
};
export type info = struct {
	number: int, spawn: int, states_and_sounds: [17]int, damage: int,
};
export type thing = struct {
	thinker: [3]uintptr, x: int, y: int, z: int,
	sector_links: [2]uintptr, angle: uint, sprite: int, frame: int,
	block_links: [2]uintptr, subsector: **sector,
	floorz: int, ceilingz: int, radius: int, height: int,
	momx: int, momy: int, momz: int, valid: int,
	kind: int, stats: *info, tics: int, state: *opaque,
	flags: int, health: int, direction: int, move_count: int,
	target: nullable *thing, reaction: int, threshold: int,
	player: nullable *view,
};
type intercept = struct { frac: int, is_line: int, hit: *opaque };
type ray = struct { x: int, y: int, dx: int, dy: int };

@symbol("P_BlockThingsIterator") fn things(x: int, y: int, visit: *fn(m: *thing) int) int;
@symbol("P_BlockLinesIterator") fn walls(x: int, y: int, visit: *fn(w: *line) int) int;
@symbol("P_PathTraverse") fn traverse(x: int, y: int, x2: int, y2: int,
	flags: int, visit: *fn(hit: *intercept) int) int;
@symbol("R_PointInSubsector") fn subsector(x: int, y: int) **sector;
@symbol("P_PointOnLineSide") fn side(x: int, y: int, wall: *line) int;
@symbol("P_BoxOnLineSide") fn box_side(bounds: *box, wall: *line) int;
@symbol("P_LineOpening") fn opening(wall: *line) void;
@symbol("P_UnsetThingPosition") fn unlink(m: *thing) void;
@symbol("P_SetThingPosition") fn link(m: *thing) void;
@symbol("P_SetMobjState") fn set_state(m: *thing, state: int) int;
@symbol("P_DamageMobj") fn damage(m: *thing, inflictor: nullable *thing,
	source: nullable *thing, amount: int) void;
@symbol("P_TouchSpecialThing") fn touch(item: *thing, m: *thing) void;
@symbol("P_CrossSpecialLine") fn cross(index: int, from: int, m: *thing) void;
@symbol("P_ShootSpecialLine") fn shoot_special(m: *thing, wall: *line) void;
@symbol("P_UseSpecialLine") fn activate(m: *thing, wall: *line, from: int) int;
@symbol("P_SpawnPuff") fn puff(x: int, y: int, z: int) void;
@symbol("P_SpawnBlood") fn blood(x: int, y: int, z: int, amount: int) void;
@symbol("P_SpawnMobj") fn spawn(x: int, y: int, z: int, kind: int) *thing;
@symbol("P_RemoveMobj") fn remove(m: *thing) void;
@symbol("P_SubstNullMobj") fn substitute(m: nullable *thing) *thing;
@symbol("P_CheckSight") fn visible(a: *thing, b: *thing) int;
@symbol("S_StartSound") fn sound(m: *thing, id: int) void;
@symbol("P_Random") fn random() int;
@symbol("R_PointToAngle2") fn angle(x: int, y: int, x2: int, y2: int) uint;
@symbol("P_AproxDistance") fn distance(x: int, y: int) int;
@symbol("FixedMul") fn mul(x: int, y: int) int;
@symbol("FixedDiv") fn divide(x: int, y: int) int;
@symbol("M_CheckParmWithArgs") fn parameter(name: *[*]u8, n: int) int;
@symbol("M_StrToInt") fn parse(s: *[*]u8, result: *uint) int;
@symbol("myargv") let args: *[*]*[*]u8;

let gamemap: int;
let leveltime: int;
let bmaporgx: int;
let bmaporgy: int;
let validcount: int;
let lines: *[*]line;
let opentop: int;
let openbottom: int;
let openrange: int;
let lowfloor: int;
let finecosine: *[*]int;
const finesine: [10240]int;
let trace: ray;
let topslope: int;
let bottomslope: int;
let skyflatnum: int;

export let tmfloorz: int = 0;
export let tmceilingz: int = 0;
export let floatok: int = 0;
export let ceilingline: nullable *line = null;
export let spechit: [20]nullable *line = [null...];
export let numspechit: int = 0;

let mover: *thing = 0: uintptr: *thing;
let flags: int = 0;
let tx: int = 0;
let ty: int = 0;
let bounds: box = box { ... };
let drop: int = 0;
let crush: int = 0;
let nofit: int = 0;
let magic: uint = 0;

fn abs(n: int) int = if (n < 0) -n else n;
fn min(a: int, b: int) int = if (a < b) a else b;
fn max(a: int, b: int) int = if (a > b) a else b;
fn block_x(x: int) int = (x - bmaporgx) >> BLOCK_SHIFT;
fn block_y(y: int) int = (y - bmaporgy) >> BLOCK_SHIFT;
fn line_index(w: *line) int =
	(((w: uintptr) - (lines: uintptr)) / (size(line): uintptr)): int;

fn begin_move(m: *thing, x: int, y: int) void = {
	mover = m;
	flags = m.flags;
	tx = x;
	ty = y;
	bounds = box {
		left = x - m.radius, right = x + m.radius,
		top = y + m.radius, bottom = y - m.radius,
	};
	const area = *subsector(x, y);
	ceilingline = null;
	tmfloorz = area.floor;
	drop = area.floor;
	tmceilingz = area.ceiling;
	validcount += 1;
	numspechit = 0;
};

fn place(m: *thing, x: int, y: int) void = {
	unlink(m);
	m.floorz = tmfloorz;
	m.ceilingz = tmceilingz;
	m.x = x;
	m.y = y;
	link(m);
};

fn scan_things(visit: *fn(m: *thing) int) bool = {
	const right = block_x(bounds.right + MAX_RADIUS);
	const top = block_y(bounds.top + MAX_RADIUS);
	const bottom = block_y(bounds.bottom - MAX_RADIUS);
	for (let x = block_x(bounds.left - MAX_RADIUS); x <= right; x += 1) {
		for (let y = bottom; y <= top; y += 1) {
			if (things(x, y, visit) == 0) return false;
		};
	};
	return true;
};

fn overlaps(other: *thing) bool = {
	const reach = other.radius + mover.radius;
	return other != mover && abs(other.x - tx) < reach && abs(other.y - ty) < reach;
};

fn stomp(other: *thing) int = {
	if ((other.flags & SHOOTABLE) == 0 || !overlaps(other)) return 1;
	if (mover.player == null && gamemap != 30) return 0;
	damage(other, mover, mover, 10000);
	return 1;
};

export @symbol("P_TeleportMove") fn teleport(m: *thing, x: int, y: int) int = {
	begin_move(m, x, y);
	if (!scan_things(&stomp)) return 0;
	place(m, x, y);
	return 1;
};

// Reproduce the vanilla DOS spechit overflow without writing outside the array.
fn overrun(w: *line) void = {
	if (magic == 0) {
		const option = "-spechit\0";
		const i = parameter(*(&option: **[*]u8), 1);
		if (i > 0) parse(args[i + 1], &magic)
		else magic = 0x01c09c98;
	};
	const addr = (magic + (line_index(w): uint) * 0x3e): int;
	switch (numspechit) {
	case 9 => bounds.top = addr;
	case 10 => bounds.bottom = addr;
	case 11 => bounds.left = addr;
	case 12 => bounds.right = addr;
	case 13 => crush = addr;
	case 14 => nofit = addr;
	case => void;
	};
};

fn check_wall(w: *line) int = {
	if (bounds.right <= w.bounds.left || bounds.left >= w.bounds.right ||
			bounds.top <= w.bounds.bottom || bounds.bottom >= w.bounds.top ||
			box_side(&bounds, w) != -1) return 1;
	if (w.back == null) return 0;
	if ((mover.flags & MISSILE) == 0) {
		if ((w.flags & 1) != 0) return 0;
		if (mover.player == null && (w.flags & 2) != 0) return 0;
	};
	opening(w);
	if (opentop < tmceilingz) {
		tmceilingz = opentop;
		ceilingline = w;
	};
	tmfloorz = max(tmfloorz, openbottom);
	drop = min(drop, lowfloor);
	if (w.special != 0) {
		spechit[numspechit] = w;
		numspechit += 1;
		if (numspechit > 8) overrun(w);
	};
	return 1;
};

fn same_species(a: int, b: int) bool =
	a == b || (a == KNIGHT && b == BRUISER) || (a == BRUISER && b == KNIGHT);

fn check_thing(other: *thing) int = {
	if ((other.flags & (SOLID | SPECIAL | SHOOTABLE)) == 0 || !overlaps(other)) return 1;
	if ((mover.flags & SKULLFLY) != 0) {
		damage(other, mover, mover, (1 + random() % 8) * mover.stats.damage);
		mover.flags &= ~SKULLFLY;
		mover.momx = 0;
		mover.momy = 0;
		mover.momz = 0;
		set_state(mover, mover.stats.spawn);
		return 0;
	};
	const solid = (other.flags & SOLID) != 0;
	if ((mover.flags & MISSILE) != 0) {
		if (mover.z > other.z + other.height || mover.z + mover.height < other.z) return 1;
		if (mover.target != null) {
			const owner = mover.target as *thing;
			if (other == owner) return 1;
			if (other.kind != PLAYER && same_species(owner.kind, other.kind)) return 0;
		};
		if ((other.flags & SHOOTABLE) != 0) {
			damage(other, mover, mover.target, (1 + random() % 8) * mover.stats.damage);
			return 0;
		};
	} else if ((other.flags & SPECIAL) != 0 && (flags & PICKUP) != 0) {
		touch(other, mover);
	};
	return if (solid) 0 else 1;
};

export @symbol("P_CheckPosition") fn check(m: *thing, x: int, y: int) int = {
	begin_move(m, x, y);
	if ((flags & NOCLIP) != 0) return 1;
	if (!scan_things(&check_thing)) return 0;
	const right = block_x(bounds.right), top = block_y(bounds.top);
	const bottom = block_y(bounds.bottom);
	for (let bx = block_x(bounds.left); bx <= right; bx += 1) {
		for (let by = bottom; by <= top; by += 1) {
			if (walls(bx, by, &check_wall) == 0) return 0;
		};
	};
	return 1;
};

export @symbol("P_TryMove") fn try_move(m: *thing, x: int, y: int) int = {
	floatok = 0;
	if (check(m, x, y) == 0) return 0;
	if ((m.flags & NOCLIP) == 0) {
		if (tmceilingz - tmfloorz < m.height) return 0;
		floatok = 1;
		if ((m.flags & TELEPORT) == 0 &&
				(tmceilingz - m.z < m.height || tmfloorz - m.z > STEP)) return 0;
		if ((m.flags & (DROPOFF | FLOAT)) == 0 && tmfloorz - drop > STEP) return 0;
	};
	const old_x = m.x, old_y = m.y;
	place(m, x, y);
	if ((m.flags & (TELEPORT | NOCLIP)) == 0) {
		for (numspechit > 0) {
			numspechit -= 1;
			const w = spechit[numspechit] as *line;
			const before = side(old_x, old_y, w);
			if (before != side(m.x, m.y, w) && w.special != 0) cross(line_index(w), before, m);
		};
		numspechit = -1;
	};
	return 1;
};

export @symbol("P_ThingHeightClip") fn clip(m: *thing) int = {
	const on_floor = m.z == m.floorz;
	check(m, m.x, m.y);
	m.floorz = tmfloorz;
	m.ceilingz = tmceilingz;
	if (on_floor) m.z = m.floorz
	else if (m.z + m.height > m.ceilingz) m.z = m.ceilingz - m.height;
	return if (m.ceilingz - m.floorz >= m.height) 1 else 0;
};

// Sliding uses three rays from the leading corners of the moving box.
let slider: *thing = 0: uintptr: *thing;
let nearest: int = 0;
let obstruction: nullable *line = null;

fn slide_hit(hit: *intercept) int = {
	assert(hit.is_line != 0);
	const w = hit.hit: *line;
	if ((w.flags & TWO_SIDED) == 0) {
		if (side(slider.x, slider.y, w) != 0) return 1;
	} else {
		opening(w);
		if (openrange >= slider.height && opentop - slider.z >= slider.height &&
				openbottom - slider.z <= STEP) return 1;
	};
	if (hit.frac < nearest) {
		nearest = hit.frac;
		obstruction = w;
	};
	return 0;
};

fn probe(x: int, y: int) void = {
	traverse(x, y, x + slider.momx, y + slider.momy, 1, &slide_hit);
};

fn project(m: *thing, w: *line, dx: int, dy: int) void = {
	if (w.slope == 0) {
		m.momx = dx;
		m.momy = 0;
	} else if (w.slope == 1) {
		m.momx = 0;
		m.momy = dy;
	} else {
		let along = angle(0, 0, w.dx, w.dy);
		if (side(m.x, m.y, w) == 1) along += HALF_TURN;
		let delta = angle(0, 0, dx, dy) - along;
		if (delta > HALF_TURN) delta += HALF_TURN;
		const length = mul(distance(dx, dy), finecosine[delta >> FINE_SHIFT]);
		m.momx = mul(length, finecosine[along >> FINE_SHIFT]);
		m.momy = mul(length, finesine[along >> FINE_SHIFT]);
	};
};

export @symbol("P_SlideMove") fn slide(m: *thing) void = {
	slider = m;
	for (let attempt = 0; attempt < 2; attempt += 1) {
		const rx = if (m.momx > 0) m.radius else -m.radius;
		const ry = if (m.momy > 0) m.radius else -m.radius;
		nearest = UNIT + 1;
		probe(m.x + rx, m.y + ry);
		probe(m.x - rx, m.y + ry);
		probe(m.x + rx, m.y - ry);
		if (nearest == UNIT + 1) break;

		const advance = nearest - 0x800;
		if (advance > 0 && try_move(m, m.x + mul(m.momx, advance),
				m.y + mul(m.momy, advance)) == 0) break;
		const rest = min(UNIT, UNIT - nearest);
		if (rest <= 0) return;
		project(m, obstruction as *line, mul(m.momx, rest), mul(m.momy, rest));
		if (try_move(m, m.x + m.momx, m.y + m.momy) != 0) return;
	};
	// Last resort: stair-step along one axis.
	if (try_move(m, m.x, m.y + m.momy) == 0) try_move(m, m.x + m.momx, m.y);
};

export let linetarget: nullable *thing = null;
export let attackrange: int = 0;
let shooter: *thing = 0: uintptr: *thing;
let shootz: int = 0;
let slope: int = 0;
let power: int = 0;

fn floor_changes(w: *line) bool =
	w.back == null || w.front.floor != (w.back as *sector).floor;

fn ceiling_changes(w: *line) bool =
	w.back == null || w.front.ceiling != (w.back as *sector).ceiling;

fn aim_hit(hit: *intercept) int = {
	const dist = mul(attackrange, hit.frac);
	if (hit.is_line != 0) {
		const w = hit.hit: *line;
		if ((w.flags & TWO_SIDED) == 0) return 0;
		opening(w);
		if (openbottom >= opentop) return 0;
		if (floor_changes(w)) bottomslope = max(bottomslope, divide(openbottom - shootz, dist));
		if (ceiling_changes(w)) topslope = min(topslope, divide(opentop - shootz, dist));
		return if (topslope > bottomslope) 1 else 0;
	};

	const m = hit.hit: *thing;
	if (m == shooter || (m.flags & SHOOTABLE) == 0) return 1;
	const top = divide(m.z + m.height - shootz, dist);
	if (top < bottomslope) return 1;
	const bottom = divide(m.z - shootz, dist);
	if (bottom > topslope) return 1;
	slope = (min(top, topslope) + max(bottom, bottomslope)) / 2;
	linetarget = m;
	return 0;
};

fn passes(w: *line, dist: int) bool = {
	if ((w.flags & TWO_SIDED) == 0) return false;
	opening(w);
	if (floor_changes(w) && divide(openbottom - shootz, dist) > slope) return false;
	if (ceiling_changes(w) && divide(opentop - shootz, dist) < slope) return false;
	return true;
};

fn shoot_hit(hit: *intercept) int = {
	const dist = mul(attackrange, hit.frac);
	const wall = hit.is_line != 0;
	if (wall) {
		const w = hit.hit: *line;
		if (w.special != 0) shoot_special(shooter, w);
		if (passes(w, dist)) return 1;
	} else {
		const m = hit.hit: *thing;
		if (m == shooter || (m.flags & SHOOTABLE) == 0) return 1;
		if (divide(m.z + m.height - shootz, dist) < slope ||
				divide(m.z - shootz, dist) > slope) return 1;
	};

	// Pull impacts back toward the shooter so they remain visible.
	const setback: int = if (wall) 4 else 10;
	const frac = hit.frac - divide(setback * UNIT, attackrange);
	const x = trace.x + mul(trace.dx, frac), y = trace.y + mul(trace.dy, frac);
	const z = shootz + mul(slope, mul(frac, attackrange));
	if (wall) {
		const w = hit.hit: *line;
		if ((w.front.ceilingpic: int) == skyflatnum) {
			if (z > w.front.ceiling) return 0;
			if (w.back != null && ((w.back as *sector).ceilingpic: int) == skyflatnum) return 0;
		};
		puff(x, y, z);
	} else {
		const m = hit.hit: *thing;
		if ((m.flags & NOBLOOD) != 0) puff(x, y, z)
		else blood(x, y, z, power);
		if (power != 0) damage(m, shooter, shooter, power);
	};
	return 0;
};

fn fire_ray(m: *thing, direction: uint, reach: int, visit: *fn(hit: *intercept) int) void = {
	const a = direction >> FINE_SHIFT;
	shooter = m;
	shootz = m.z + (m.height >> 1) + 8 * UNIT;
	attackrange = reach;
	traverse(m.x, m.y, m.x + (reach >> 16) * finecosine[a],
		m.y + (reach >> 16) * finesine[a], 3, visit);
};

export @symbol("P_AimLineAttack") fn aim(m: nullable *thing, direction: uint, reach: int) int = {
	topslope = 100 * UNIT / 160;
	bottomslope = -topslope;
	linetarget = null;
	fire_ray(substitute(m), direction, reach, &aim_hit);
	return if (linetarget == null) 0 else slope;
};

export @symbol("P_LineAttack") fn shoot(m: *thing, direction: uint, reach: int,
		aim_slope: int, amount: int) void = {
	slope = aim_slope;
	power = amount;
	fire_ray(m, direction, reach, &shoot_hit);
};

let user: *thing = 0: uintptr: *thing;

fn use_hit(hit: *intercept) int = {
	const w = hit.hit: *line;
	if (w.special == 0) {
		opening(w);
		if (openrange > 0) return 1;
		sound(user, NOWAY);
	} else {
		activate(user, w, side(user.x, user.y, w));
	};
	return 0;
};

// The first field of player_t is its map object.
export @symbol("P_UseLines") fn use_lines(player: **thing) void = {
	user = *player;
	const a = user.angle >> FINE_SHIFT;
	traverse(user.x, user.y, user.x + 64 * finecosine[a],
		user.y + 64 * finesine[a], 1, &use_hit);
};

let bomb: *thing = 0: uintptr: *thing;
let source: nullable *thing = null;
let blast: int = 0;

fn blast_hit(m: *thing) int = {
	if ((m.flags & SHOOTABLE) == 0 || m.kind == CYBORG || m.kind == SPIDER) return 1;
	const d = max(abs(m.x - bomb.x), abs(m.y - bomb.y));
	const dist = max(0, (d - m.radius) >> 16);
	if (dist < blast && visible(m, bomb) != 0) damage(m, bomb, source, blast - dist);
	return 1;
};

export @symbol("P_RadiusAttack") fn explode(spot: *thing, owner: nullable *thing,
		amount: int) void = {
	// MAX_RADIUS is already fixed point and shifts out of a 32-bit word.
	const reach = amount << 16;
	const right = block_x(spot.x + reach), top = block_y(spot.y + reach);
	const left = block_x(spot.x - reach);
	bomb = spot;
	source = owner;
	blast = amount;
	for (let y = block_y(spot.y - reach); y <= top; y += 1) {
		for (let x = left; x <= right; x += 1) things(x, y, &blast_hit);
	};
};

fn scatter() int = {
	const first = random();
	return (first - random()) << 12;
};

fn change_hit(m: *thing) int = {
	if (clip(m) != 0) return 1;
	if (m.health <= 0) {
		set_state(m, GIBS);
		m.flags &= ~SOLID;
		m.height = 0;
		m.radius = 0;
	} else if ((m.flags & DROPPED) != 0) {
		remove(m);
	} else if ((m.flags & SHOOTABLE) != 0) {
		nofit = 1;
		if (crush != 0 && (leveltime & 3) == 0) {
			damage(m, null, null, 10);
			const spray = spawn(m.x, m.y, m.z + m.height / 2, BLOOD);
			spray.momx = scatter();
			spray.momy = scatter();
		};
	};
	return 1;
};

export @symbol("P_ChangeSector") fn change(area: *sector, crunch: int) int = {
	nofit = 0;
	crush = crunch;
	for (let x = area.blocks.left; x <= area.blocks.right; x += 1) {
		for (let y = area.blocks.bottom; y <= area.blocks.top; y += 1) {
			things(x, y, &change_hit);
		};
	};
	return nofit;
};

// p_telept. A blocked first destination ends the search.
export type command = struct {
	forward: i8, side: i8, turn: i16, chat: u8, buttons: u8,
	check: u8, buttons2: u8, inventory: int, look: u8, item: u8,
};
export type view = struct {
	actor: *thing, state: int, cmd: command,
	z: int, height: int, delta: int, bob: int,
	health: int, armor: int, protection: int,
	powers: [6]int, keys: [6]int, backpack: int, frags: [4]int,
	ready: int, pending: int, owned: [9]int, ammo: [4]int, limits: [4]int,
	attack: int, using: int, cheats: int, refire: int,
	kills: int, items: int, secrets: int, message: nullable *[*]u8,
	damage: int, bonus: int, attacker: nullable *thing, extra: int, light: int,
};
type link_node = struct { prev: *link_node, next: *link_node, action: uintptr };
let thinkercap: link_node;
let sectors: *[*]sector;
let gameversion: int;
@symbol("P_MobjThinker") fn tick_actor(m: *thing) void;
@symbol("P_FindSectorFromLineTag") fn tagged(w: *line, after: int) int;
def FINAL: int = 7;
def DESTINATION: int = 41;
def FOG: int = 39;
def TELEPORT_SOUND: int = 35;

fn fog(x: int, y: int, z: int) void =
	sound(spawn(x, y, z, FOG), TELEPORT_SOUND);

fn arrive(m: *thing, dest: *thing) int = {
	const x = m.x, y = m.y, z = m.z;
	if (teleport(m, dest.x, dest.y) == 0) return 0;
	if (gameversion != FINAL) m.z = m.floorz;
	if (m.player != null) {
		const p = m.player as *view;
		p.z = m.z + p.height;
	};
	fog(x, y, z);
	const a = dest.angle >> FINE_SHIFT;
	fog(dest.x + 20 * finecosine[a], dest.y + 20 * finesine[a], m.z);
	if (m.player != null) m.reaction = 18;
	m.angle = dest.angle;
	m.momx = 0;
	m.momy = 0;
	m.momz = 0;
	return 1;
};

export @symbol("EV_Teleport") fn cross_teleporter(w: *line, from: int, m: *thing) int = {
	if ((m.flags & MISSILE) != 0 || from == 1) return 0;
	for (let i = tagged(w, -1); i >= 0; i = tagged(w, i)) {
		for (let t = thinkercap.next; t != &thinkercap; t = t.next) {
			if (t.action != (&tick_actor: uintptr)) continue;
			const dest = t: *thing;
			if (dest.kind == DESTINATION && *dest.subsector == &sectors[i]) {
				return arrive(m, dest);
			};
		};
	};
	return 0;
};

// Player movement and view. The last ground check is retained while
// teleport recovery prevents movement.
export let onground: int = 0;
let gamemode: int;
type animation = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, args: [2]int,
};
let states: [967]animation;
@symbol("P_MovePsprites") fn animate(p: *view) void;
@symbol("P_PlayerInSpecialSector") fn special_floor(p: *view) void;

def EYE: int = 41 * UNIT;
def QUARTER_TURN: uint = 0x40000000;
def FIVE_DEGREES: uint = QUARTER_TURN / 18;
def IDLE: int = 149;
def RUN: int = 150;
def JUST_ATTACKED: int = 128;
def SHADOW: int = 0x40000;
def USE: u8 = 2;
def CHANGE: u8 = 4;

export @symbol("P_Thrust") fn thrust(p: *view, dir: uint, amount: int) void = {
	const a = dir >> FINE_SHIFT;
	p.actor.momx += mul(amount, finecosine[a]);
	p.actor.momy += mul(amount, finesine[a]);
};

export @symbol("P_CalcHeight") fn calc_height(p: *view) void = {
	const m = p.actor;
	const speed = mul(m.momx, m.momx) + mul(m.momy, m.momy);
	p.bob = min(speed >> 2, 16 * UNIT);
	if (p.cheats & 4 != 0 || onground == 0) {
		p.z = m.z + p.height;
		return;
	};
	const swing = mul(p.bob / 2, finesine[(409 * leveltime) & 8191]);
	if (p.state == 0) {
		p.height += p.delta;
		if (p.height > EYE) {
			p.height = EYE;
			p.delta = 0;
		};
		if (p.height < EYE / 2) {
			p.height = EYE / 2;
			if (p.delta <= 0) p.delta = 1;
		};
		if (p.delta != 0) {
			p.delta += UNIT / 4;
			if (p.delta == 0) p.delta = 1;
		};
	};
	p.z = min(m.z + p.height + swing, m.ceilingz - 4 * UNIT);
};

export @symbol("P_MovePlayer") fn move_player(p: *view) void = {
	const m = p.actor;
	m.angle += (p.cmd.turn: uint) << 16;
	onground = if (m.z <= m.floorz) 1 else 0;
	if (onground != 0) {
		if (p.cmd.forward != 0) thrust(p, m.angle, (p.cmd.forward: int) * 2048);
		if (p.cmd.side != 0) thrust(p, m.angle - QUARTER_TURN, (p.cmd.side: int) * 2048);
	};
	if ((p.cmd.forward != 0 || p.cmd.side != 0) && m.state == &states[IDLE]: *opaque)
		set_state(m, RUN);
};

export @symbol("P_DeathThink") fn death(p: *view) void = {
	animate(p);
	const m = p.actor;
	p.height = max(6 * UNIT, p.height - UNIT);
	p.delta = 0;
	onground = if (m.z <= m.floorz) 1 else 0;
	calc_height(p);
	let fade = true;
	if (p.attacker != null && p.attacker != m) {
		const enemy = p.attacker as *thing;
		const facing = angle(m.x, m.y, enemy.x, enemy.y);
		const delta = facing - m.angle;
		if (delta < FIVE_DEGREES || delta > 0u - FIVE_DEGREES) {
			m.angle = facing;
		} else {
			fade = false;
			if (delta < HALF_TURN) m.angle += FIVE_DEGREES
			else m.angle -= FIVE_DEGREES;
		};
	};
	if (fade && p.damage != 0) p.damage -= 1;
	if (p.cmd.buttons & USE != 0) p.state = 2;
};

def FIST: int = 0;
def SHOTGUN: int = 2;
def PLASMA: int = 5;
def BFG: int = 6;
def CHAINSAW: int = 7;
def DOUBLE: int = 8;

fn select_weapon(p: *view) void = {
	let w = (p.cmd.buttons: int) >> 3 & 7;
	if (w == FIST && p.owned[CHAINSAW] != 0 &&
			!(p.ready == CHAINSAW && p.powers[1] != 0)) w = CHAINSAW;
	if (gamemode == 2 && w == SHOTGUN && p.owned[DOUBLE] != 0 &&
			p.ready != DOUBLE) w = DOUBLE;
	if (gamemode == 0 && (w == PLASMA || w == BFG)) return;
	if (p.owned[w] != 0 && p.ready != w) p.pending = w;
};

fn fade_powers(p: *view) void = {
	if (p.powers[1] != 0) p.powers[1] += 1; // berserk counts up
	if (p.powers[0] != 0) p.powers[0] -= 1;
	if (p.powers[2] != 0) {
		p.powers[2] -= 1;
		if (p.powers[2] == 0) p.actor.flags &= ~SHADOW;
	};
	if (p.powers[5] != 0) p.powers[5] -= 1;
	if (p.powers[3] != 0) p.powers[3] -= 1;
	if (p.damage != 0) p.damage -= 1;
	if (p.bonus != 0) p.bonus -= 1;

	const invulnerable = p.powers[0] != 0;
	const remaining = if (invulnerable) p.powers[0] else p.powers[5];
	p.light = 0;
	if (remaining > 128 || remaining & 8 != 0)
		p.light = if (invulnerable) 32 else 1;
};

export @symbol("P_PlayerThink") fn think_player(p: *view) void = {
	const m = p.actor;
	if (p.cheats & 1 != 0) m.flags |= NOCLIP else m.flags &= ~NOCLIP;
	if (m.flags & JUST_ATTACKED != 0) {
		p.cmd.turn = 0;
		p.cmd.forward = 100;
		p.cmd.side = 0;
		m.flags &= ~JUST_ATTACKED;
	};
	if (p.state == 1) return death(p);
	if (m.reaction != 0) m.reaction -= 1 else move_player(p);
	calc_height(p);
	if ((*m.subsector).special != 0) special_floor(p);
	if (p.cmd.buttons & 128 != 0) p.cmd.buttons = 0;
	if (p.cmd.buttons & CHANGE != 0) select_weapon(p);
	if (p.cmd.buttons & USE != 0) {
		if (p.using == 0) {
			use_lines(&p.actor);
			p.using = 1;
		};
	} else p.using = 0;
	animate(p);
	fade_powers(p);
};
