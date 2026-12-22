// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def BONUS: int = 6;
def SHOOTABLE: int = 4;
def SHADOW: int = 0x40000;
def DROPPED: int = 0x20000;
def COUNT_KILL: int = 0x400000;
def COUNT_ITEM: int = 0x800000;
def SKULL_FLY: int = 0x1000000;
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
type state = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, misc: [2]int,
};
type weapon = struct { ammo: int, states: [5]int };
let players: [4]player;
let weaponinfo: [9]weapon;
let states: [967]state;
let finesine: [10240]int;
let DoomPickupText: [40]nullable *[*]u8;
let gameskill: int;
let gamemode: int;
let gameversion: int;
let netgame: int;
let deathmatch: int;
let consoleplayer: int;
let automapactive: int;
export let maxammo: [4]int = [200, 50, 300, 50];
export let clipammo: [4]int = [10, 4, 20, 1];
@symbol("S_StartSound") fn sound(source: nullable *actor, id: int) void;
@symbol("P_SetMobjState") fn animate(m: *actor, n: int) int;
@symbol("P_SpawnMobj") fn spawn(x: int, y: int, z: int, kind: int) *actor;
@symbol("P_RemoveMobj") fn remove(m: *actor) void;
@symbol("P_DropWeapon") fn drop(p: *player) void;
@symbol("P_Random") fn random() int;
@symbol("R_PointToAngle2") fn angle(x: int, y: int, x2: int, y2: int) uint;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("I_Tactile") fn tactile(on: int, off: int, power: int) void;
@symbol("AM_Stop") fn close_map() void;
@symbol("I_Error") fn fail(s: *[*]u8, ...) never;
fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);

export @symbol("P_GiveAmmo") fn ammo(p: *player, kind: int, clips: int) int = {
	if (kind == 5) return 0;
	if (kind < 0 || kind >= 4) fail(cstr("P_GiveAmmo: bad type %i\0"), kind);
	const old = p.ammo[kind];
	if (old == p.limits[kind]) return 0;
	let n = if (clips == 0) clipammo[kind]/2 else clips*clipammo[kind];
	if (gameskill == 0 || gameskill == 4) n *= 2;
	p.ammo[kind] = old+n;
	if (p.ammo[kind] > p.limits[kind]) p.ammo[kind] = p.limits[kind];
	if (old != 0) return 1;
	switch (kind) {
	case 0 =>
		if (p.ready == 0) p.pending = if (p.owned[3] != 0) 3 else 1;
	case 1 => if (p.ready <= 1 && p.owned[2] != 0) p.pending = 2;
	case 2 => if (p.ready <= 1 && p.owned[5] != 0) p.pending = 5;
	case 3 => if (p.ready == 0 && p.owned[4] != 0) p.pending = 4;
	case => void;
	};
	return 1;
};

export @symbol("P_GiveWeapon") fn equip(p: *player, w: int, dropped: int) int = {
	const fuel = weaponinfo[w].ammo;
	if (netgame != 0 && deathmatch != 2 && dropped == 0) {
		if (p.owned[w] != 0) return 0;
		p.bonus += BONUS;
		p.owned[w] = 1;
		ammo(p, fuel, if (deathmatch != 0) 5 else 2);
		p.pending = w;
		if (p == &players[consoleplayer]) sound(null, 33);
		// Leave placed weapons for the other players.
		return 0;
	};
	const more = ammo(p, fuel, if (dropped != 0) 1 else 2);
	if (p.owned[w] != 0) return more;
	p.owned[w] = 1;
	p.pending = w;
	return 1;
};

export @symbol("P_GiveBody") fn heal(p: *player, n: int) int = {
	if (p.health >= 100) return 0;
	p.health += n;
	if (p.health > 100) p.health = 100;
	p.body.health = p.health;
	return 1;
};

export @symbol("P_GiveArmor") fn armor(p: *player, kind: int) int = {
	if (p.armor >= kind*100) return 0;
	p.protection = kind;
	p.armor = kind*100;
	return 1;
};

export @symbol("P_GiveCard") fn card(p: *player, key: int) void = {
	if (p.keys[key] != 0) return;
	p.bonus = BONUS;
	p.keys[key] = 1;
};

export @symbol("P_GivePower") fn power(p: *player, i: int) int = {
	switch (i) {
	case 0 => p.powers[i] = 30*35;
	case 1 => heal(p, 100); p.powers[i] = 1;
	case 2 => p.powers[i] = 60*35; p.body.flags |= SHADOW;
	case 3 => p.powers[i] = 60*35;
	case 4 =>
		if (p.powers[i] != 0) return 0;
		p.powers[i] = 1;
	case 5 => p.powers[i] = 120*35;
	case => return 0;
	};
	return 1;
};

export @symbol("P_TouchSpecialThing") fn touch(item: *actor, m: *actor) void = {
	const dz = item.z - m.z;
	if (dz > m.height || dz < -8*UNIT || m.health <= 0 || m.player == null) return;
	const p = m.player as *player;
	const s = item.sprite;
	const dropped = (item.flags & DROPPED) != 0;
	let effect = 32;
	let message = s-55;
	switch (s) {
	case 55, 56 => if (armor(p, s-54) == 0) return;
	case 60, 70 =>
		p.health += if (s == 60) 1 else 100;
		if (p.health > 200) p.health = 200;
		p.body.health = p.health;
		if (s == 70) effect = 93;
	case 61 =>
		p.armor += 1;
		if (p.armor > 200) p.armor = 200;
		if (p.protection == 0) p.protection = 1;
	case 62, 63, 64, 65, 66, 67 =>
		const cards: [6]int = [0, 2, 1, 3, 5, 4];
		const key = cards[s-62];
		if (p.keys[key] == 0) p.message = DoomPickupText[message];
		card(p, key);
		if (netgame != 0) return;
		message = -1;
	case 68, 69 =>
		if (heal(p, if (s == 68) 10 else 25) == 0) return;
		if (s == 69 && p.health < 25) message = 39;
	case 74 =>
		if (gamemode != 2) return;
		p.health = 200;
		p.body.health = 200;
		armor(p, 2);
		effect = 93;
	case 71, 72, 73, 75, 76, 77 =>
		if (power(p, if (s < 74) s-71 else s-72) == 0) return;
		if (s == 72 && p.ready != 0) p.pending = 0;
		effect = 93;
	case 78, 79, 80, 81, 82, 83, 84, 85 =>
		const kinds: [4]int = [0, 3, 2, 1];
		let n = if (s%2 == 0) 1 else 5;
		if (s == 78 && dropped) n = 0;
		if (ammo(p, kinds[(s-78)/2], n) == 0) return;
	case 86 =>
		for (let i = 0; i < 4; i += 1) {
			if (p.backpack == 0) p.limits[i] *= 2;
			ammo(p, i, 1);
		};
		p.backpack = 1;
	case 87, 88, 89, 90, 91, 92, 93 =>
		const weapons: [7]int = [6, 3, 7, 4, 5, 2, 8];
		const found = dropped && (s == 88 || s >= 92);
		if (equip(p, weapons[s-87], if (found) 1 else 0) == 0) return;
		effect = 33;
	case => fail(cstr("P_SpecialThing: Unknown gettable thing\0"));
	};
	if (message >= 0) p.message = DoomPickupText[message];
	if ((item.flags & COUNT_ITEM) != 0) p.items += 1;
	remove(item);
	p.bonus += BONUS;
	if (p == &players[consoleplayer]) sound(null, effect);
};

fn player_index(p: *player) int =
	((p: uintptr) - (&players[0]: uintptr)): int / (size(player): int);

export @symbol("P_KillMobj") fn kill(source: nullable *actor, t: *actor) void = {
	t.flags &= ~(SHOOTABLE | 0x4000 | SKULL_FLY);
	if (t.kind != 18) t.flags &= ~512;
	t.flags |= 0x100000 | 0x400;
	t.height >>= 2;
	const counts = (t.flags & COUNT_KILL) != 0;
	if (source != null && (source as *actor).player != null) {
		const killer = (source as *actor).player as *player;
		if (counts) killer.kills += 1;
		if (t.player != null) killer.frags[player_index(t.player as *player)] += 1;
	} else if (netgame == 0 && counts) players[0].kills += 1;
	if (t.player != null) {
		const p = t.player as *player;
		if (source == null) p.frags[player_index(p)] += 1;
		t.flags &= ~2;
		p.life = 1;
		drop(p);
		if (p == &players[consoleplayer] && automapactive != 0) close_map();
	};
	const info = t.stats;
	const extreme = t.health < -info.health && info.extreme != 0;
	animate(t, if (extreme) info.extreme else info.death);
	t.tics -= random()&3;
	if (t.tics < 1) t.tics = 1;
	if (gameversion == 9) return;
	let kind = 0;
	switch (t.kind) {
	case 1, 23 => kind = 63;
	case 2 => kind = 77;
	case 10 => kind = 73;
	case => return;
	};
	const item = spawn(t.x, t.y, -2147483648, kind);
	item.flags |= DROPPED;
};

fn knockback(t: *actor, from: *actor, source: nullable *actor, amount: int) void = {
	if ((t.flags & 0x1000) != 0) return;
	if (source != null) {
		const p = (source as *actor).player;
		if (p != null && (p as *player).ready == 7) return;
	};
	let direction = angle(from.x, from.y, t.x, t.y);
	let thrust = amount*(UNIT/8)*100 / t.stats.mass;
	if (amount < 40 && amount > t.health && t.z-from.z > 64*UNIT && (random()&1) != 0) {
		direction += 0x80000000u;
		thrust *= 4;
	};
	const i = direction>>19;
	t.mx += mul(thrust, finesine[i+2048]);
	t.my += mul(thrust, finesine[i]);
};

export @symbol("P_DamageMobj") fn damage(t: *actor, inflictor: nullable *actor,
		source: nullable *actor, amount: int) void = {
	if ((t.flags & SHOOTABLE) == 0 || t.health <= 0) return;
	if ((t.flags & SKULL_FLY) != 0) {
		t.mx = 0;
		t.my = 0;
		t.mz = 0;
	};
	if (t.player != null && gameskill == 0) amount >>= 1;
	if (inflictor != null) knockback(t, inflictor as *actor, source, amount);
	if (t.player != null) {
		const p = t.player as *player;
		if ((*t.area).special == 11 && amount >= t.health) amount = t.health-1;
		if (amount < 1000 && ((p.cheats&2) != 0 || p.powers[0] != 0)) return;
		if (p.protection != 0) {
			let saved = if (p.protection == 1) amount/3 else amount/2;
			if (p.armor <= saved) {
				saved = p.armor;
				p.protection = 0;
			};
			p.armor -= saved;
			amount -= saved;
		};
		p.health -= amount;
		if (p.health < 0) p.health = 0;
		p.attacker = source;
		p.damage += amount;
		if (p.damage > 100) p.damage = 100;
		if (p == &players[consoleplayer]) tactile(40, 10, 40+2*(if (amount < 100) amount else 100));
	};
	t.health -= amount;
	if (t.health <= 0) {
		kill(source, t);
		return;
	};
	if (random() < t.stats.chance && (t.flags & SKULL_FLY) == 0) {
		t.flags |= 64;
		animate(t, t.stats.pain);
	};
	t.reaction = 0;
	if ((t.threshold == 0 || t.kind == 3) && source != null && source != t && (source as *actor).kind != 3) {
		t.target = source;
		t.threshold = 100;
		if (t.state == &states[t.stats.spawn] && t.stats.see != 0) animate(t, t.stats.see);
	};
};
