// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def FLOOR: int = -2147483648;
def CEILING: int = 2147483647;
def MAX_MOVE: int = 30*UNIT;
def FRICTION: int = 0xe800;
def HANGING: int = 256;
def NO_GRAVITY: int = 512;
def NO_CLIP: int = 0x1000;
def FLOAT: int = 0x4000;
def MISSILE: int = 0x10000;
def DROPPED: int = 0x20000;
def SHADOW: int = 0x40000;
def CORPSE: int = 0x100000;
def IN_FLOAT: int = 0x200000;
def COUNT_KILL: int = 0x400000;
def COUNT_ITEM: int = 0x800000;
def SKULL_FLY: int = 0x1000000;
def NOT_DM: int = 0x2000000;
def REMOVED: uintptr = ~(0: uintptr);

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
export type sector = struct { floor: int, ceiling: int, flat: i16, sky: i16 };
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
type line = struct {
	vertices: [2]uintptr, dx: int, dy: int, data: [5]i16, bounds: [4]int, slope: int,
	front: uintptr, back: nullable *sector,
};
type action = *fn(m: *actor) void;
let states: [967]state;
let mobjinfo: [137]info;
let players: [4]player;
let playeringame: [4]int;
let playerstarts: [4]point;
let deathmatchstarts: [10]point;
let deathmatch_p: *point;
let consoleplayer: int;
let gameskill: int;
let gameversion: int;
let deathmatch: int;
let netgame: int;
let nomonsters: int;
let respawnmonsters: int;
let totalkills: int;
let totalitems: int;
let leveltime: int;
let skyflatnum: int;
let ceilingline: nullable *line;
let finesine: [10240]int;
let attackrange: int;
let linetarget: nullable *actor;
export let iquehead = 0;
export let iquetail = 0;
export let itemrespawnque: [128]point = [point { ... }...];
export let itemrespawntime: [128]int = [0...];
let dummy: [28]u64 = [0...];

@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *actor;
@symbol("memset") fn fill(p: *opaque, c: int, n: size) *opaque;
@symbol("P_SetThingPosition") fn link(m: *actor) void;
@symbol("P_UnsetThingPosition") fn unlink(m: *actor) void;
@symbol("P_AddThinker") fn add(m: *actor) void;
@symbol("P_RemoveThinker") fn retire(m: *actor) void;
@symbol("P_TryMove") fn try_move(m: *actor, x: int, y: int) int;
@symbol("P_SlideMove") fn slide(m: *actor) void;
@symbol("P_CheckPosition") fn check(m: *actor, x: int, y: int) int;
@symbol("P_AproxDistance") fn distance(dx: int, dy: int) int;
@symbol("R_PointInSubsector") fn subsector(x: int, y: int) **sector;
@symbol("R_PointToAngle2") fn bearing(x: int, y: int, x2: int, y2: int) uint;
@symbol("FixedMul") fn mul(x: int, y: int) int;
@symbol("P_Random") fn random() int;
@symbol("S_StartSound") fn sound(m: *actor, id: int) void;
@symbol("S_StopSound") fn silence(m: *actor) void;
@symbol("G_PlayerReborn") fn reborn(i: int) void;
@symbol("P_SetupPsprites") fn setup(p: *player) void;
@symbol("ST_Start") fn bar() void;
@symbol("HU_Start") fn hud() void;
@symbol("P_AimLineAttack") fn aim(m: *actor, angle: uint, range: int) int;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);

fn install(m: *actor, s: *state) void = {
	m.state = s;
	m.tics = s.tics;
	m.sprite = s.sprite;
	m.frame = s.frame;
};

export @symbol("P_SetMobjState") fn set(m: *actor, n: int) int = {
	for (n != 0) {
		const s = &states[n];
		install(m, s);
		if (s.action != 0) {
			const run = s.action: action;
			run(m);
		};
		if (m.tics != 0) return 1;
		n = s.next;
	};
	m.state = null;
	remove(m);
	return 0;
};

fn shorten(m: *actor) void = {
	m.tics -= random()&3;
	if (m.tics < 1) m.tics = 1;
};

export @symbol("P_ExplodeMissile") fn explode(m: *actor) void = {
	m.mx = 0;
	m.my = 0;
	m.mz = 0;
	set(m, mobjinfo[m.kind].death);
	shorten(m);
	m.flags &= ~MISSILE;
	if (m.stats.cry != 0) sound(m, m.stats.cry);
};

fn clamp(n: int) int = if (n < -MAX_MOVE) -MAX_MOVE else if (n > MAX_MOVE) MAX_MOVE else n;
fn sky_wall() bool = {
	if (ceilingline == null) return false;
	const area = (ceilingline as *line).back;
	return area != null && (area as *sector).sky: int == skyflatnum;
};

export @symbol("P_XYMovement") fn horizontal(m: *actor) void = {
	if (m.mx == 0 && m.my == 0) {
		if ((m.flags & SKULL_FLY) != 0) {
			m.flags &= ~SKULL_FLY;
			m.mz = 0;
			set(m, m.stats.spawn);
		};
		return;
	};
	const owner = m.player;
	m.mx = clamp(m.mx);
	m.my = clamp(m.my);
	let dx = m.mx, dy = m.my;
	for (dx != 0 || dy != 0) {
		let x = m.x, y = m.y;
		// Only positive moves trigger the original split. Division and
		// arithmetic shift round negative odd components differently.
		if (dx > MAX_MOVE/2 || dy > MAX_MOVE/2) {
			x += dx/2;
			y += dy/2;
			dx >>= 1;
			dy >>= 1;
		} else {
			x += dx;
			y += dy;
			dx = 0;
			dy = 0;
		};
		if (try_move(m, x, y) != 0) continue;
		if (m.player != null) {
			slide(m);
		} else if ((m.flags & MISSILE) != 0) {
			if (sky_wall()) {
				remove(m);
				return;
			};
			explode(m);
		} else {
			m.mx = 0;
			m.my = 0;
		};
	};
	if (owner != null && ((owner as *player).cheats & 4) != 0) {
		m.mx = 0;
		m.my = 0;
		return;
	};
	if ((m.flags & (MISSILE | SKULL_FLY)) != 0 || m.z > m.floor) return;
	if ((m.flags & CORPSE) != 0 && (m.mx > UNIT/4 || m.mx < -UNIT/4 ||
			m.my > UNIT/4 || m.my < -UNIT/4) && m.floor != (*m.area).floor) return;
	const idle = owner == null || ((owner as *player).forward == 0 && (owner as *player).side == 0);
	if (idle && m.mx > -4096 && m.mx < 4096 && m.my > -4096 && m.my < 4096) {
		if (owner != null) {
			const body = (owner as *player).body as *actor;
			for (let i = 150; i < 154; i += 1) {
				if (body.state == &states[i]) {
					set(body, 149);
					break;
				};
			};
		};
		m.mx = 0;
		m.my = 0;
	} else {
		m.mx = mul(m.mx, FRICTION);
		m.my = mul(m.my, FRICTION);
	};
};

export @symbol("P_ZMovement") fn vertical(m: *actor) void = {
	if (m.player != null && m.z < m.floor) {
		const p = m.player as *player;
		p.height -= m.floor-m.z;
		p.delta = (41*UNIT-p.height)>>3;
	};
	m.z += m.mz;
	if ((m.flags & (FLOAT | SKULL_FLY | IN_FLOAT)) == FLOAT && m.target != null) {
		const t = m.target as *actor;
		const dist = distance(m.x-t.x, m.y-t.y);
		const dz = t.z + (m.height>>1) - m.z;
		if (dz < 0 && dist < -3*dz) m.z -= 4*UNIT
		else if (dz > 0 && dist < 3*dz) m.z += 4*UNIT;
	};
	if (m.z <= m.floor) {
		const bounce = (m.flags & SKULL_FLY) != 0;
		if (gameversion >= 6 && bounce) m.mz = -m.mz;
		if (m.mz < 0) {
			if (m.player != null && m.mz < -8*UNIT) {
				const p = m.player as *player;
				p.delta = m.mz>>3;
				sound(m, 34);
			};
			m.mz = 0;
		};
		m.z = m.floor;
		if (gameversion < 6 && bounce) m.mz = -m.mz;
		if ((m.flags & (MISSILE | NO_CLIP)) == MISSILE) {
			explode(m);
			return;
		};
	} else if ((m.flags & NO_GRAVITY) == 0) {
		m.mz = if (m.mz == 0) -2*UNIT else m.mz-UNIT;
	};
	if (m.z + m.height > m.ceiling) {
		if (m.mz > 0) m.mz = 0;
		m.z = m.ceiling-m.height;
		if ((m.flags & SKULL_FLY) != 0) m.mz = -m.mz;
		if ((m.flags & (MISSILE | NO_CLIP)) == MISSILE) explode(m);
	};
};

export @symbol("P_MobjThinker") fn tick(m: *actor) void = {
	if (m.mx != 0 || m.my != 0 || (m.flags & SKULL_FLY) != 0) {
		horizontal(m);
		if (m.action == REMOVED) return;
	};
	if (m.z != m.floor || m.mz != 0) {
		vertical(m);
		if (m.action == REMOVED) return;
	};
	if (m.tics != -1) {
		m.tics -= 1;
		if (m.tics == 0) set(m, (m.state as *state).next);
	} else if ((m.flags & COUNT_KILL) != 0 && respawnmonsters != 0) {
		m.moves += 1;
		if (m.moves >= 12*35 && (leveltime&31) == 0 && random() <= 4) nightmare(m);
	};
};

export @symbol("P_SpawnMobj") fn spawn(x: int, y: int, z: int, kind: int) *actor = {
	const m = zone(size(actor): int, 5, null);
	fill(m, 0, size(actor));
	const i = &mobjinfo[kind];
	m.kind = kind;
	m.stats = i;
	m.x = x;
	m.y = y;
	m.radius = i.radius;
	m.height = i.height;
	m.flags = i.flags;
	m.health = i.health;
	if (gameskill != 4) m.reaction = i.wait;
	m.lastlook = random()%4;
	// Spawn states do not run their callbacks until the next transition.
	install(m, &states[i.spawn]);
	link(m);
	m.floor = (*m.area).floor;
	m.ceiling = (*m.area).ceiling;
	m.z = if (z == FLOOR) m.floor else if (z == CEILING) m.ceiling-i.height else z;
	m.action = &tick: uintptr;
	add(m);
	return m;
};

export @symbol("P_RemoveMobj") fn remove(m: *actor) void = {
	if ((m.flags & (1 | DROPPED)) == 1 && m.kind != 56 && m.kind != 58) {
		itemrespawnque[iquehead] = m.start;
		itemrespawntime[iquehead] = leveltime;
		iquehead = (iquehead+1)&127;
		if (iquehead == iquetail) iquetail = (iquetail+1)&127;
	};
	unlink(m);
	silence(m);
	retire(m);
};

fn lookup(at: *point) int = {
	for (let i = 0; i < 137; i += 1) {
		if (mobjinfo[i].id == at.kind: int) return i;
	};
	fail(cstr("P_SpawnMapThing: Unknown type %i at (%i, %i)\0"),
		at.kind: int, at.x: int, at.y: int);
};

fn facing(at: *point) uint = ((at.angle: int / 45): uint)*0x20000000u;
fn place(at: *point, kind: int) *actor = {
	const z = if ((mobjinfo[kind].flags & HANGING) != 0) CEILING else FLOOR;
	const m = spawn((at.x: int)*UNIT, (at.y: int)*UNIT, z, kind);
	m.start = *at;
	m.angle = facing(at);
	return m;
};

export @symbol("P_NightmareRespawn") fn nightmare(old: *actor) void = {
	const at = &old.start;
	const x = (at.x: int)*UNIT, y = (at.y: int)*UNIT;
	if (check(old, x, y) == 0) return;
	sound(spawn(old.x, old.y, (*old.area).floor, 39), 35);
	sound(spawn(x, y, (*subsector(x, y)).floor, 39), 35);
	const m = place(at, old.kind);
	if ((at.options & 8) != 0) m.flags |= 32;
	m.reaction = 18;
	remove(old);
};

export @symbol("P_RespawnSpecials") fn respawn() void = {
	if (deathmatch != 2 || iquehead == iquetail) return;
	if (leveltime - itemrespawntime[iquetail] < 30*35) return;
	const at = &itemrespawnque[iquetail];
	const x = (at.x: int)*UNIT, y = (at.y: int)*UNIT;
	sound(spawn(x, y, (*subsector(x, y)).floor, 40), 90);
	place(at, lookup(at));
	iquetail = (iquetail+1)&127;
};

export @symbol("P_SpawnPlayer") fn join(at: *point) void = {
	const id = (at.kind: int)-1;
	if (id < 0 || id >= 4 || playeringame[id] == 0) return;
	const p = &players[id];
	if (p.life == 2) reborn(id);
	const m = spawn((at.x: int)*UNIT, (at.y: int)*UNIT, FLOOR, 0);
	m.flags |= id<<26;
	m.angle = facing(at);
	m.player = p;
	m.health = p.health;
	p.body = m;
	p.life = 0;
	p.refire = 0;
	p.message = null;
	p.damage = 0;
	p.bonus = 0;
	p.extra = 0;
	p.color = 0;
	p.height = 41*UNIT;
	setup(p);
	if (deathmatch != 0) {
		for (let i = 0; i < 6; i += 1) p.keys[i] = 1;
	};
	if (id == consoleplayer) {
		bar();
		hud();
	};
};

export @symbol("P_SpawnMapThing") fn populate(at: *point) void = {
	const id = at.kind: int;
	if (id == 11) {
		const end = (&deathmatchstarts: uintptr)+size([10]point);
		if ((deathmatch_p: uintptr) < end) {
			*deathmatch_p = *at;
			deathmatch_p = ((deathmatch_p: uintptr) + size(point)): *point;
		};
		return;
	};
	if (id <= 0) return;
	if (id <= 4) {
		playerstarts[id-1] = *at;
		if (deathmatch == 0) join(at);
		return;
	};
	if (netgame == 0 && (at.options & 16) != 0) return;
	if (gameskill < 0) return;
	const mask = if (gameskill <= 1) 1 else if (gameskill >= 3) 4 else 2;
	if (((at.options: int) & mask) == 0) return;
	const kind = lookup(at);
	const flags = mobjinfo[kind].flags;
	if (deathmatch != 0 && (flags & NOT_DM) != 0) return;
	if (nomonsters != 0 && (kind == 18 || (flags & COUNT_KILL) != 0)) return;
	const m = place(at, kind);
	if (m.tics > 0) m.tics = 1+random()%m.tics;
	if ((m.flags & COUNT_KILL) != 0) totalkills += 1;
	if ((m.flags & COUNT_ITEM) != 0) totalitems += 1;
	if ((at.options & 8) != 0) m.flags |= 32;
};

fn spread() int = {
	const first = random();
	return first-random();
};

export @symbol("P_SpawnPuff") fn puff(x: int, y: int, z: int) void = {
	const m = spawn(x, y, z+(spread()<<10), 37);
	m.mz = UNIT;
	shorten(m);
	if (attackrange == 64*UNIT) set(m, 95);
};

export @symbol("P_SpawnBlood") fn blood(x: int, y: int, z: int, damage: int) void = {
	const m = spawn(x, y, z+(spread()<<10), 38);
	m.mz = 2*UNIT;
	shorten(m);
	if (damage < 9) set(m, 92)
	else if (damage <= 12) set(m, 91);
};

export @symbol("P_CheckMissileSpawn") fn launch(m: *actor) void = {
	shorten(m);
	m.x += m.mx>>1;
	m.y += m.my>>1;
	m.z += m.mz>>1;
	if (try_move(m, m.x, m.y) == 0) explode(m);
};

export @symbol("P_SubstNullMobj") fn subst(m: nullable *actor) *actor = {
	if (m != null) return m as *actor;
	const zero = &dummy: *actor;
	zero.x = 0;
	zero.y = 0;
	zero.z = 0;
	zero.flags = 0;
	return zero;
};

fn projectile(src: *actor, kind: int) *actor = {
	const m = spawn(src.x, src.y, src.z+32*UNIT, kind);
	if (m.stats.greeting != 0) sound(m, m.stats.greeting);
	m.target = src;
	return m;
};

fn steer(m: *actor, angle: uint) void = {
	m.angle = angle;
	const i = angle>>19;
	m.mx = mul(m.stats.speed, finesine[i+2048]);
	m.my = mul(m.stats.speed, finesine[i]);
};

export @symbol("P_SpawnMissile") fn missile(src: *actor, dst: *actor, kind: int) *actor = {
	const m = projectile(src, kind);
	let angle = bearing(src.x, src.y, dst.x, dst.y);
	if ((dst.flags & SHADOW) != 0) angle += (spread(): uint)<<20;
	steer(m, angle);
	const time = distance(dst.x-src.x, dst.y-src.y)/m.stats.speed;
	m.mz = (dst.z-src.z)/(if (time < 1) 1 else time);
	launch(m);
	return m;
};

export @symbol("P_SpawnPlayerMissile") fn fire(src: *actor, kind: int) void = {
	let angle = src.angle;
	let slope = aim(src, angle, 1024*UNIT);
	if (linetarget == null) {
		angle += 1u<<26;
		slope = aim(src, angle, 1024*UNIT);
	};
	if (linetarget == null) {
		angle -= 2u<<26;
		slope = aim(src, angle, 1024*UNIT);
	};
	if (linetarget == null) {
		angle = src.angle;
		slope = 0;
	};
	const m = projectile(src, kind);
	steer(m, angle);
	m.mz = mul(m.stats.speed, slope);
	launch(m);
};
