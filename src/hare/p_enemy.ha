// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def FLOAT: int = 0x4000;
def SHADOW: int = 0x40000;
def CORPSE: int = 0x100000;
def IN_FLOAT: int = 0x200000;
def SKULL_FLY: int = 0x1000000;
export type point = struct { x: i16, y: i16, angle: i16, kind: i16, options: i16 };
export type info = struct {
	id: int, spawn: int, health: int, see: int, greeting: int, wait: int,
	attack: int, pain: int, chance: int, hurt: int, melee: int, missile: int,
	death: int, extreme: int, cry: int, speed: int, radius: int, height: int,
	mass: int, damage: int, active_sound: int, flags: int, raise: int,
};
export type state = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, misc: [2]int,
};
export type layer = struct { state: nullable *opaque, values: [3]int };
export type player = struct {
	body: nullable *actor, life: int, forward: i8, side: i8, command: [14]u8,
	z: int, height: int, delta: int, bob: int, health: int, armor: [2]int,
	powers: [6]int, keys: [6]int, inventory: [26]int, cheats: int, refire: int,
	stats: [3]int, message: nullable *opaque, damage: int, bonus: int,
	attacker: nullable *actor, extra: int, color: int, map: int,
	layers: [2]layer, secret: int,
};
export type actor = struct {
	prev: nullable *actor, next: nullable *actor, action: uintptr,
	x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: **sector,
	floor: int, ceiling: int, radius: int, height: int, mx: int, my: int, mz: int,
	valid: int, kind: int, stats: *info, tics: int, state: nullable *state,
	flags: int, health: int, direction: int, moves: int, target: nullable *actor,
	reaction: int, threshold: int, player: nullable *player,
	lastlook: int, start: point, tracer: nullable *actor,
};
type node = struct { prev: *node, next: *node, action: uintptr };
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	heights: [2]int, data: [5]i16, heard: int, target: nullable *actor,
	bounds: [4]int, origin: origin,
	valid: int, things: uintptr, action: uintptr, count: int, walls: *[*]*line,
};
export type line = struct {
	vertices: [2]uintptr, dx: int, dy: int, flags: i16, special: i16, tag: i16, faces: [2]i16,
	bounds: [4]int, slope: int, front: nullable *sector, back: nullable *sector,
	valid: int, data: nullable *opaque,
};
export type side = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16, area: *sector };
def NONE: int = 8;
def REACH: int = 2048*UNIT;
def VILE: int = 3;
def REVENANT: int = 5;
def BARON: int = 15;
def SKULL: int = 18;
def SPIDER: int = 19;
def CYBER: int = 21;
def QUARTER: uint = 0x40000000;
def HALF: uint = 0x80000000;
let xs: [8]int = [UNIT,47000,0,-47000,-UNIT,-47000,0,47000];
let ys: [8]int = [0,47000,UNIT,47000,0,-47000,-UNIT,-47000];
let thinkercap: node;
let mobjinfo: [137]info;
let players: [4]player;
let playeringame: [4]int;
let gameskill: int;
let gameversion: int;
let gamemode: int;
let gamemap: int;
let gameepisode: int;
let gametic: int;
let fastparm: int;
let netgame: int;
let validcount: int;
let sides: *[*]side;
let openrange: int;
let floatok: int;
let tmfloorz: int;
let numspechit: int;
let spechit: [20]*line;
let bmaporgx: int;
let bmaporgy: int;
let finesine: [10240]int;

@symbol("P_LineOpening") fn opening(w: *line) void;
@symbol("P_CheckSight") fn sees(a: *actor, b: *actor) int;
@symbol("P_UseSpecialLine") fn activate(a: *actor, w: *line, side: int) int;
@symbol("P_BlockThingsIterator") fn visit(x: int, y: int, check: *fn(m: *actor) int) int;
@symbol("P_MobjThinker") fn tick(m: *actor) void;
@symbol("P_SetMobjState") fn set(m: *actor, n: int) int;
@symbol("P_LineAttack") fn shoot(m: *actor, angle: uint, range: int, slope: int, damage: int) void;
@symbol("P_SpawnMissile") fn missile(m: *actor, t: *actor, kind: int) *actor;
@symbol("P_SpawnMobj") fn spawn(x: int, y: int, z: int, kind: int) *actor;
@symbol("P_RemoveMobj") fn remove(m: *actor) void;
@symbol("P_SpawnPuff") fn puff(x: int, y: int, z: int) void;
@symbol("P_RadiusAttack") fn blast(m: *actor, owner: nullable *actor, r: int) void;
@symbol("P_SubstNullMobj") fn subst(m: nullable *actor) *actor;
@symbol("P_TeleportMove") fn teleport(m: *actor, x: int, y: int) int;
@symbol("A_ReFire") fn refire(p: *player, layer: *opaque) void;
@symbol("S_StartSound") fn sound(m: nullable *actor, id: int) void;
@symbol("abs") fn abs(n: int) int;
@symbol("P_SetThingPosition") fn link(m: *actor) void;
@symbol("P_UnsetThingPosition") fn unlink(m: *actor) void;
@symbol("P_TryMove") fn try_move(m: *actor, x: int, y: int) int;
@symbol("P_CheckPosition") fn check(m: *actor, x: int, y: int) int;
@symbol("P_AproxDistance") fn distance(dx: int, dy: int) int;
@symbol("R_PointToAngle2") fn bearing(x: int, y: int, x2: int, y2: int) uint;
@symbol("FixedMul") fn mul(x: int, y: int) int;
@symbol("P_Random") fn random() int;
@symbol("P_AimLineAttack") fn aim(m: *actor, angle: uint, range: int) int;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);
@symbol("EV_DoDoor") fn door(w: *line, kind: int) int;
@symbol("EV_DoFloor") fn floor(w: *line, kind: int) int;
@symbol("G_ExitLevel") fn leave() void;
@symbol("P_DamageMobj") fn hurt(m: *actor, cause: nullable *actor, source: nullable *actor, amount: int) void;

let source: nullable *actor = null;

// A shorter route may reach the same sector without crossing a sound barrier.
export @symbol("P_RecursiveSound") fn spread(s: *sector, blocks: int) void = {
	if (s.valid == validcount && s.heard <= blocks+1) return;
	s.valid = validcount;
	s.heard = blocks+1;
	s.target = source;
	for (let i = 0; i < s.count; i += 1) {
		const w = s.walls[i];
		if ((w.flags & 4) == 0) continue;
		opening(w);
		if (openrange <= 0) continue;
		const a = sides[w.faces[0]].area;
		const other = if (a == s) sides[w.faces[1]].area else a;
		if ((w.flags & 64) == 0) spread(other, blocks)
		else if (blocks == 0) spread(other, 1);
	};
};

export @symbol("P_NoiseAlert") fn alert(t: *actor, emitter: *actor) void = {
	source = t;
	validcount += 1;
	spread(*emitter.area, 0);
};

export @symbol("P_CheckMeleeRange") fn close(m: *actor) int = {
	if (m.target == null) return 0;
	const t = m.target as *actor;
	if (distance(t.x-m.x, t.y-m.y) >= 44*UNIT+t.stats.radius) return 0;
	return sees(m, t);
};

export @symbol("P_CheckMissileRange") fn can_fire(m: *actor) int = {
	const t = m.target as *actor;
	if (sees(m, t) == 0) return 0;
	if ((m.flags & 64) != 0) {
		m.flags &= ~64;
		return 1;
	};
	if (m.reaction != 0) return 0;
	let d = distance(m.x-t.x, m.y-t.y)-64*UNIT;
	if (m.stats.melee == 0) d -= 128*UNIT;
	d >>= 16;
	switch (m.kind) {
	case VILE => if (d > 896) return 0;
	case REVENANT =>
		if (d < 196) return 0;
		d >>= 1;
	case CYBER, SPIDER, SKULL => d >>= 1;
	case => void;
	};
	const limit = if (m.kind == CYBER) 160 else 200;
	if (d > limit) d = limit;
	return if (random() >= d) 1 else 0;
};

export @symbol("P_Move") fn advance(m: *actor) int = {
	const dir = m.direction;
	if (dir == NONE) return 0;
	if (dir < 0 || dir > 7) fail(cstr("Weird actor->movedir!\0"));
	const x = m.x + xs[dir]*m.stats.speed;
	const y = m.y + ys[dir]*m.stats.speed;
	if (try_move(m, x, y) != 0) {
		m.flags &= ~IN_FLOAT;
		if ((m.flags & FLOAT) == 0) m.z = m.floor;
		return 1;
	};
	if ((m.flags & FLOAT) != 0 && floatok != 0) {
		m.z += if (m.z < tmfloorz) 4*UNIT else -4*UNIT;
		m.flags |= IN_FLOAT;
		return 1;
	};
	if (numspechit <= 0) return 0;
	m.direction = NONE;
	let good = 0;
	for (numspechit > 0) {
		numspechit -= 1;
		if (activate(m, spechit[numspechit], 0) != 0) good = 1;
	};
	numspechit = -1;
	return good;
};

export @symbol("P_TryWalk") fn walk(m: *actor) int = {
	if (advance(m) == 0) return 0;
	m.moves = random() & 15;
	return 1;
};

fn attempt(m: *actor, dir: int, avoid: int) bool = {
	if (dir == NONE || dir == avoid) return false;
	m.direction = dir;
	return walk(m) != 0;
};

export @symbol("P_NewChaseDir") fn steer(m: *actor) void = {
	if (m.target == null) fail(cstr("P_NewChaseDir: called with no target\0"));
	const t = m.target as *actor, old = m.direction;
	const back = if (old == NONE) NONE else old ^ 4;
	const dx = t.x-m.x, dy = t.y-m.y;
	let x = if (dx > 10*UNIT) 0 else if (dx < -10*UNIT) 4 else NONE;
	let y = if (dy > 10*UNIT) 2 else if (dy < -10*UNIT) 6 else NONE;
	if (x != NONE && y != NONE) {
		const diagonal = if (dy < 0) (if (dx > 0) 7 else 5) else (if (dx > 0) 1 else 3);
		if (attempt(m, diagonal, back)) return;
	};
	if (random() > 200 || abs(dy) > abs(dx)) {
		const tmp = x;
		x = y;
		y = tmp;
	};
	if (attempt(m, x, back) || attempt(m, y, back) || attempt(m, old, NONE)) return;
	const mask = if ((random() & 1) != 0) 0 else 7;
	for (let i = 0; i < 8; i += 1) {
		if (attempt(m, i ^ mask, back)) return;
	};
	if (!attempt(m, back, NONE)) m.direction = NONE;
};

fn visible(m: *actor, t: *actor, around: int) bool = {
	if (sees(m, t) == 0) return false;
	if (around != 0) return true;
	const angle = bearing(m.x, m.y, t.x, t.y)-m.angle;
	return angle <= QUARTER || angle >= 3u*QUARTER || distance(t.x-m.x, t.y-m.y) <= 64*UNIT;
};

export @symbol("P_LookForPlayers") fn scan(m: *actor, around: int) int = {
	const stop = (m.lastlook-1) & 3;
	let seen = 0;
	for (let n = 0; n < 12; n += 1) {
		const i = m.lastlook;
		if (playeringame[i] != 0) {
			if (seen == 2 || i == stop) return 0;
			seen += 1;
			const p = &players[i];
			if (p.health > 0 && visible(m, p.body as *actor, around)) {
				m.target = p.body;
				return 1;
			};
		};
		m.lastlook = (i+1) & 3;
	};
	return 0;
};

fn voice(m: *actor, id: int, base: int) void = {
	if (id == 0) return;
	let s = id;
	if (id >= base && id < base+3) s = base+random()%3
	else if (id >= base+3 && id < base+5) s = base+3+random()%2;
	if (m.kind == SPIDER || m.kind == CYBER) sound(null, s)
	else sound(m, s);
};

export @symbol("A_Look") fn look(m: *actor) void = {
	m.threshold = 0;
	const t = (*m.area).target;
	let heard = false;
	if (t != null && ((t as *actor).flags & 4) != 0) {
		m.target = t;
		heard = (m.flags & 32) == 0 || sees(m, t as *actor) != 0;
	};
	if (!heard && scan(m, 0) == 0) return;
	voice(m, m.stats.greeting, 36);
	set(m, m.stats.see);
};

export @symbol("A_Chase") fn chase(m: *actor) void = {
	if (m.reaction != 0) m.reaction -= 1;
	if (m.threshold != 0) {
		if (m.target == null || (m.target as *actor).health <= 0) m.threshold = 0
		else m.threshold -= 1;
	};
	if (m.direction < 8) {
		m.angle &= 0xe0000000u;
		const turn = (m.angle-((m.direction: uint)<<29)): int;
		if (turn > 0) m.angle -= QUARTER/2u
		else if (turn < 0) m.angle += QUARTER/2u;
	};
	if (m.target == null || ((m.target as *actor).flags & 4) == 0) {
		if (scan(m, 1) == 0) set(m, m.stats.spawn);
		return;
	};
	if ((m.flags & 128) != 0) {
		m.flags &= ~128;
		if (gameskill != 4 && fastparm == 0) steer(m);
		return;
	};
	if (m.stats.melee != 0 && close(m) != 0) {
		if (m.stats.attack != 0) sound(m, m.stats.attack);
		set(m, m.stats.melee);
		return;
	};
	if (m.stats.missile != 0 && (gameskill >= 4 || fastparm != 0 || m.moves == 0)
			&& can_fire(m) != 0) {
		set(m, m.stats.missile);
		m.flags |= 128;
		return;
	};
	if (netgame != 0 && m.threshold == 0 && sees(m, m.target as *actor) == 0 && scan(m, 1) != 0) return;
	m.moves -= 1;
	if (m.moves < 0 || advance(m) == 0) steer(m);
	if (m.stats.active_sound != 0 && random() < 3) sound(m, m.stats.active_sound);
};

fn jitter() int = {
	const first = random();
	return first-random();
};

export @symbol("A_FaceTarget") fn face(m: *actor) void = {
	if (m.target == null) return;
	const t = m.target as *actor;
	m.flags &= ~32;
	m.angle = bearing(m.x, m.y, t.x, t.y);
	if ((t.flags & SHADOW) != 0) m.angle += (jitter(): uint)<<21;
};

fn fire_gun(m: *actor, shots: int, pistol: bool) void = {
	if (m.target == null) return;
	if (!pistol) sound(m, 2);
	face(m);
	const base = m.angle, slope = aim(m, base, REACH);
	if (pistol) sound(m, 1);
	for (let i = 0; i < shots; i += 1) {
		const a = base+((jitter(): uint)<<20);
		shoot(m, a, REACH, slope, (random()%5+1)*3);
	};
};

export @symbol("A_PosAttack") fn pistol(m: *actor) void = fire_gun(m, 1, true);
export @symbol("A_SPosAttack") fn shotgun(m: *actor) void = fire_gun(m, 3, false);
export @symbol("A_CPosAttack") fn chaingun(m: *actor) void = fire_gun(m, 1, false);

fn repeat(m: *actor, limit: int) void = {
	face(m);
	if (random() < limit) return;
	if (m.target == null || (m.target as *actor).health <= 0 || sees(m, m.target as *actor) == 0)
		set(m, m.stats.see);
};

export @symbol("A_CPosRefire") fn again(m: *actor) void = repeat(m, 40);
export @symbol("A_SpidRefire") fn spider_again(m: *actor) void = repeat(m, 10);

fn strike(m: *actor, projectile: int, die: int, scale: int, cue: int) void = {
	if (m.target == null) return;
	const t = m.target as *actor;
	if (projectile != 16) face(m);
	if (die != 0 && close(m) != 0) {
		if (cue != 0) sound(m, cue);
		hurt(t, m, m, (random()%die+1)*scale);
	} else if (projectile != 0) missile(m, t, projectile);
};

export @symbol("A_BspiAttack") fn plasma(m: *actor) void = strike(m, 36, 0, 0, 0);
export @symbol("A_TroopAttack") fn imp(m: *actor) void = strike(m, 31, 8, 3, 55);
export @symbol("A_SargAttack") fn bite(m: *actor) void = strike(m, 0, 10, 4, 0);
export @symbol("A_HeadAttack") fn head(m: *actor) void = strike(m, 32, 6, 10, 0);
export @symbol("A_CyberAttack") fn rocket(m: *actor) void = strike(m, 33, 0, 0, 0);
export @symbol("A_BruisAttack") fn baron(m: *actor) void = strike(m, 16, 8, 10, 55);
export @symbol("A_SkelFist") fn punch(m: *actor) void = strike(m, 0, 10, 6, 53);
export @symbol("A_SkelWhoosh") fn swing(m: *actor) void = {
	if (m.target == null) return;
	face(m);
	sound(m, 56);
};

export @symbol("A_SkelMissile") fn launch(m: *actor) void = {
	if (m.target == null) return;
	face(m);
	m.z += 16*UNIT;
	const shot = missile(m, m.target as *actor, 6);
	m.z -= 16*UNIT;
	shot.x += shot.mx;
	shot.y += shot.my;
	shot.tracer = m.target;
};

fn fly(m: *actor, speed: int) void = {
	const i = m.angle>>19;
	m.mx = mul(speed, finesine[i+2048]);
	m.my = mul(speed, finesine[i]);
};

fn flight(m: *actor, t: *actor, speed: int) int = {
	const n = distance(t.x-m.x, t.y-m.y)/speed;
	return if (n < 1) 1 else n;
};

fn shorten(m: *actor, mask: int) void = {
	m.tics -= random() & mask;
	if (m.tics < 1) m.tics = 1;
};

export @symbol("A_Tracer") fn track(m: *actor) void = {
	if ((gametic & 3) != 0) return;
	puff(m.x, m.y, m.z);
	const smoke = spawn(m.x-m.mx, m.y-m.my, m.z, 7);
	smoke.mz = UNIT;
	shorten(smoke, 3);
	if (m.tracer == null) return;
	const t = m.tracer as *actor;
	if (t.health <= 0) return;
	const exact = bearing(m.x, m.y, t.x, t.y);
	if (exact-m.angle > HALF) {
		m.angle -= 0xc000000u;
		if (exact-m.angle < HALF) m.angle = exact;
	} else if (exact != m.angle) {
		m.angle += 0xc000000u;
		if (exact-m.angle > HALF) m.angle = exact;
	};
	fly(m, m.stats.speed);
	const slope = (t.z+40*UNIT-m.z)/flight(m, t, m.stats.speed);
	m.mz += if (slope < m.mz) -UNIT/8 else UNIT/8;
};

let corpse: nullable *actor = null;
let next_x = 0;
let next_y = 0;

export @symbol("PIT_VileCheck") fn raiseable(m: *actor) int = {
	if ((m.flags & CORPSE) == 0 || m.tics != -1 || m.stats.raise == 0) return 1;
	const reach = m.stats.radius+mobjinfo[VILE].radius;
	if (abs(m.x-next_x) > reach || abs(m.y-next_y) > reach) return 1;
	corpse = m;
	m.mx = 0;
	m.my = 0;
	m.height <<= 2;
	const fits = check(m, m.x, m.y);
	m.height >>= 2;
	return if (fits == 0) 1 else 0;
};

fn revive(m: *actor, body: *actor) void = {
	const old = m.target;
	m.target = body;
	face(m);
	m.target = old;
	set(m, 266);
	sound(body, 31);
	const info = body.stats;
	set(body, info.raise);
	body.height <<= 2;
	body.flags = info.flags;
	body.health = info.health;
	body.target = null;
};

export @symbol("A_VileChase") fn vile_chase(m: *actor) void = {
	if (m.direction != NONE) {
		next_x = m.x + m.stats.speed*xs[m.direction];
		next_y = m.y + m.stats.speed*ys[m.direction];
		const x = next_x-bmaporgx, y = next_y-bmaporgy;
		for (let i = (x-64*UNIT)>>23; i <= (x+64*UNIT)>>23; i += 1) {
			for (let j = (y-64*UNIT)>>23; j <= (y+64*UNIT)>>23; j += 1) {
				if (visit(i, j, &raiseable) == 0) {
					revive(m, corpse as *actor);
					return;
				};
			};
		};
	};
	chase(m);
};

export @symbol("A_VileStart") fn vile_start(m: *actor) void = sound(m, 54);
export @symbol("A_StartFire") fn ignite(m: *actor) void = {
	sound(m, 92);
	fire(m);
};
export @symbol("A_FireCrackle") fn crackle(m: *actor) void = {
	sound(m, 91);
	fire(m);
};
export @symbol("A_Fire") fn fire(m: *actor) void = {
	if (m.tracer == null) return;
	const t = m.tracer as *actor;
	if (sees(subst(m.target), t) == 0) return;
	const i = t.angle>>19;
	unlink(m);
	m.x = t.x+mul(24*UNIT, finesine[i+2048]);
	m.y = t.y+mul(24*UNIT, finesine[i]);
	m.z = t.z;
	link(m);
};
export @symbol("A_VileTarget") fn kindle(m: *actor) void = {
	if (m.target == null) return;
	face(m);
	const t = m.target as *actor;
	// Vanilla uses x twice before repositioning the flame.
	const f = spawn(t.x, t.x, t.z, 4);
	m.tracer = f;
	f.target = m;
	f.tracer = t;
	fire(f);
};
export @symbol("A_VileAttack") fn burn(m: *actor) void = {
	if (m.target == null) return;
	face(m);
	const t = m.target as *actor;
	if (sees(m, t) == 0) return;
	sound(m, 82);
	hurt(t, m, m, 20);
	t.mz = 1000*UNIT/t.stats.mass;
	if (m.tracer == null) return;
	const f = m.tracer as *actor, i = m.angle>>19;
	f.x = t.x-mul(24*UNIT, finesine[i+2048]);
	f.y = t.y-mul(24*UNIT, finesine[i]);
	blast(f, m, 70);
};

export @symbol("A_FatRaise") fn raise(m: *actor) void = {
	face(m);
	sound(m, 99);
};

fn volley(m: *actor, step: int, left: int, right: int) void = {
	face(m);
	m.angle += (step: uint)<<26;
	const t = subst(m.target);
	const a = missile(m, t, 9);
	if (left != 0) {
		a.angle += (left: uint)<<26;
		fly(a, a.stats.speed);
	};
	const b = missile(m, t, 9);
	b.angle += (right: uint)<<26;
	fly(b, b.stats.speed);
};

export @symbol("A_FatAttack1") fn first(m: *actor) void = volley(m, 2, 0, 2);
export @symbol("A_FatAttack2") fn second(m: *actor) void = volley(m, -2, 0, -4);
export @symbol("A_FatAttack3") fn third(m: *actor) void = volley(m, 0, -1, 1);

export @symbol("A_SkullAttack") fn charge(m: *actor) void = {
	if (m.target == null) return;
	const t = m.target as *actor;
	m.flags |= SKULL_FLY;
	sound(m, m.stats.attack);
	face(m);
	fly(m, 20*UNIT);
	m.mz = (t.z+(t.height>>1)-m.z)/flight(m, t, 20*UNIT);
};

export @symbol("A_PainShootSkull") fn skull(m: *actor, angle: uint) void = {
	let count = 0;
	for (let n = thinkercap.next; n != &thinkercap; n = n.next) {
		if (n.action == (&tick: uintptr) && (n: *actor).kind == SKULL) count += 1;
	};
	if (count > 20) return;
	const d = 4*UNIT+3*(m.stats.radius+mobjinfo[SKULL].radius)/2;
	const i = angle>>19;
	const s = spawn(m.x+mul(d, finesine[i+2048]), m.y+mul(d, finesine[i]), m.z+8*UNIT, SKULL);
	if (try_move(s, s.x, s.y) == 0) {
		hurt(s, m, m, 10000);
		return;
	};
	s.target = m.target;
	charge(s);
};

export @symbol("A_PainAttack") fn spit_skull(m: *actor) void = {
	if (m.target == null) return;
	face(m);
	skull(m, m.angle);
};
export @symbol("A_PainDie") fn release(m: *actor) void = {
	fall(m);
	skull(m, m.angle+QUARTER);
	skull(m, m.angle+HALF);
	skull(m, m.angle-QUARTER);
};
export @symbol("A_Scream") fn scream(m: *actor) void = voice(m, m.stats.cry, 59);
export @symbol("A_XScream") fn splat(m: *actor) void = sound(m, 31);
export @symbol("A_Pain") fn pain(m: *actor) void = {
	if (m.stats.hurt != 0) sound(m, m.stats.hurt);
};
export @symbol("A_Fall") fn fall(m: *actor) void = {
	m.flags &= ~2;
};
export @symbol("A_Explode") fn explode(m: *actor) void = blast(m, m.target, 128);

fn last(m: *actor) bool = {
	for (let n = thinkercap.next; n != &thinkercap; n = n.next) {
		if (n.action != (&tick: uintptr)) continue;
		const other = n: *actor;
		if (other != m && other.kind == m.kind && other.health > 0) return false;
	};
	return true;
};

export @symbol("A_KeenDie") fn keen(m: *actor) void = {
	fall(m);
	let w = line { tag = 666, ... };
	if (last(m)) door(&w, 3);
};

fn end_boss(kind: int) bool = {
	if (gamemode == 2) return gamemap == 7 && (kind == 8 || kind == 20);
	if (gameversion < 6) return gamemap == 8 && (kind != BARON || gameepisode == 1);
	switch (gameepisode) {
	case 1 => return gamemap == 8 && kind == BARON;
	case 2 => return gamemap == 8 && kind == CYBER;
	case 3 => return gamemap == 8 && kind == SPIDER;
	case 4 => return (gamemap == 6 && kind == CYBER) || (gamemap == 8 && kind == SPIDER);
	case => return gamemap == 8;
	};
};

export @symbol("A_BossDeath") fn boss(m: *actor) void = {
	if (!end_boss(m.kind)) return;
	let alive = false;
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] != 0 && players[i].health > 0) alive = true;
	};
	if (!alive || !last(m)) return;
	let w = line { tag = 666, ... };
	if (gamemode == 2 && m.kind == 20) {
		w.tag = 667;
		floor(&w, 5);
	} else if (gamemode == 2 || gameepisode == 1 || (gameepisode == 4 && gamemap == 8)) {
		floor(&w, 1);
	} else if (gameepisode == 4 && gamemap == 6) door(&w, 6)
	else leave();
};

fn step(m: *actor, cue: int) void = {
	sound(m, cue);
	chase(m);
};
export @symbol("A_Hoof") fn hoof(m: *actor) void = step(m, 84);
export @symbol("A_Metal") fn metal(m: *actor) void = step(m, 85);
export @symbol("A_BabyMetal") fn small_step(m: *actor) void = step(m, 79);
export @symbol("A_OpenShotgun2") fn open_gun(p: *player, layer: *opaque) void = sound(p.body, 5);
export @symbol("A_LoadShotgun2") fn load_gun(p: *player, layer: *opaque) void = sound(p.body, 7);
export @symbol("A_CloseShotgun2") fn shut_gun(p: *player, layer: *opaque) void = {
	sound(p.body, 6);
	refire(p, layer);
};

let spots: [32]nullable *actor = [null...];
let count = 0;
let current = 0;
let easy = false;
export @symbol("A_BrainAwake") fn awake(m: *actor) void = {
	count = 0;
	current = 0;
	for (let n = thinkercap.next; n != &thinkercap && count < 32; n = n.next) {
		if (n.action == (&tick: uintptr) && (n: *actor).kind == 27) {
			spots[count] = n: *actor;
			count += 1;
		};
	};
	sound(null, 96);
};
export @symbol("A_BrainPain") fn brain_pain(m: *actor) void = sound(null, 97);
export @symbol("A_BrainDie") fn brain_die(m: *actor) void = leave();

fn burst(x: int, y: int) void = {
	const part = spawn(x, y, 128+random()*2*UNIT, 33);
	part.mz = random()*512;
	set(part, 799);
	shorten(part, 7);
};
export @symbol("A_BrainScream") fn finale(m: *actor) void = {
	for (let x = -196; x < 320; x += 8) burst(m.x+x*UNIT, m.y-320*UNIT);
	sound(null, 98);
};
export @symbol("A_BrainExplode") fn debris(m: *actor) void = burst(m.x+jitter()*2048, m.y);

export @symbol("A_BrainSpit") fn spit(m: *actor) void = {
	easy = !easy;
	if ((gameskill <= 1 && !easy) || count == 0) return;
	const t = spots[current] as *actor;
	current = (current+1)%count;
	const cube = missile(m, t, 28);
	cube.target = t;
	if (cube.my != 0) cube.reaction = (t.y-m.y)/cube.my/(cube.state as *state).tics;
	sound(null, 94);
};

fn reinforcement(r: int) int = {
	if (r < 50) return 11;
	if (r < 90) return 12;
	if (r < 120) return 13;
	if (r < 130) return 22;
	if (r < 160) return 14;
	if (r < 162) return VILE;
	if (r < 172) return REVENANT;
	if (r < 192) return 20;
	if (r < 222) return 8;
	if (r < 246) return 17;
	return BARON;
};
export @symbol("A_SpawnSound") fn cube_sound(m: *actor) void = {
	sound(m, 95);
	arrive(m);
};
export @symbol("A_SpawnFly") fn arrive(m: *actor) void = {
	m.reaction -= 1;
	if (m.reaction != 0) return;
	const t = subst(m.target);
	sound(spawn(t.x, t.y, t.z, 29), 35);
	const a = spawn(t.x, t.y, t.z, reinforcement(random()));
	if (scan(a, 1) != 0) set(a, a.stats.see);
	teleport(a, a.x, a.y);
	remove(m);
};
export @symbol("A_PlayerScream") fn player_cry(m: *actor) void =
	sound(m, if (gamemode == 2 && m.health < -50) 58 else 57);
