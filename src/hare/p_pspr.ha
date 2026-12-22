// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
def BOTTOM: int = 128 * UNIT;
def TOP: int = 32 * UNIT;
def STEP: int = 6 * UNIT;
def MELEE: int = 64 * UNIT;
def RANGE: int = 2048 * UNIT;
def QUARTER: uint = 0x40000000;
def NO_CHANGE: int = 10;
def NO_AMMO: int = 5;
def CELLS: int = 40;
def ATTACK: int = 154;
def CHAIN: int = 52;
export type state = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, x: int, y: int,
};
export type layer = struct { state: nullable *state, tics: int, x: int, y: int };
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: uintptr,
	floor: int, ceiling: int, radius: int, height: int, motion: [5]int,
	stats: uintptr, tics: int, state: nullable *state,
	flags: int, health: int, direction: int, moves: int, target: nullable *actor,
};
export type player = struct {
	body: *actor, life: int, motion: [5]u8, buttons: u8, command: [10]u8,
	view: [3]int, bob: int, health: int, armor: [2]int, powers: [6]int,
	inventory: [11]int, ready: int, pending: int, owned: [9]int,
	ammo: [4]int, limits: [4]int, attack: int, using: int, cheats: int, refire: int,
	kills: int, items: int, secrets: int, message: uintptr,
	damage: int, bonus: int, attacker: uintptr, light: int, color: int, skin: int, layers: [2]layer, secret: int,
};
type weapon = struct { ammo: int, up: int, down: int, ready: int, attack: int, flash: int };
type action = *fn(p: *player, gun: *layer) void;
let states: [967]state;
let weaponinfo: [9]weapon;
let leveltime: int;
let gamemode: int;
let finesine: [10240]int;
let linetarget: nullable *actor;
export let swingx = 0;
export let swingy = 0;
export let bulletslope = 0;

@symbol("P_SetMobjState") fn animate(m: *actor, n: int) int;
@symbol("P_NoiseAlert") fn alert(target: *actor, from: *actor) void;
@symbol("S_StartSound") fn sound(m: *actor, id: int) void;
@symbol("P_Random") fn random() int;
@symbol("FixedMul") fn mul(x: int, y: int) int;
@symbol("R_PointToAngle2") fn bearing(x: int, y: int, x2: int, y2: int) uint;
@symbol("P_AimLineAttack") fn aim(m: *actor, angle: uint, range: int) int;
@symbol("P_LineAttack") fn hit(m: *actor, angle: uint, range: int, slope: int, damage: int) void;
@symbol("P_SpawnPlayerMissile") fn launch(m: *actor, kind: int) void;
@symbol("P_SpawnMobj") fn spawn(x: int, y: int, z: int, kind: int) *actor;
@symbol("P_DamageMobj") fn damage(m: *actor, inflictor: *actor, source: *actor, n: int) void;

export @symbol("P_SetPsprite") fn set(p: *player, pos: int, n: int) void = {
	const gun = &p.layers[pos];
	for (n != 0) {
		const s = &states[n];
		gun.state = s;
		gun.tics = s.tics;
		if (s.x != 0) {
			gun.x = s.x << 16;
			gun.y = s.y << 16;
		};
		if (s.action != 0) {
			const run = s.action: action;
			run(p, gun);
		};
		// The action can change the layer or remove it entirely.
		if (gun.state == null || gun.tics != 0) return;
		n = (gun.state as *state).next;
	};
	gun.state = null;
};

export @symbol("P_CalcSwing") fn swing(p: *player) void = {
	const i = (117*leveltime)&8191;
	swingx = mul(p.bob, finesine[i]);
	swingy = -mul(swingx, finesine[(i+4096)&8191]);
};

export @symbol("P_BringUpWeapon") fn bring_up(p: *player) void = {
	if (p.pending == NO_CHANGE) p.pending = p.ready;
	if (p.pending == 7) sound(p.body, 10);
	const up = weaponinfo[p.pending].up;
	p.pending = NO_CHANGE;
	p.layers[0].y = BOTTOM;
	set(p, 0, up);
};

fn replacement(p: *player) int = {
	if (p.owned[5] != 0 && p.ammo[2] != 0 && gamemode != 0) return 5;
	if (p.owned[8] != 0 && p.ammo[1] > 2 && gamemode == 2) return 8;
	if (p.owned[3] != 0 && p.ammo[0] != 0) return 3;
	if (p.owned[2] != 0 && p.ammo[1] != 0) return 2;
	if (p.ammo[0] != 0) return 1;
	if (p.owned[7] != 0) return 7;
	if (p.owned[4] != 0 && p.ammo[3] != 0) return 4;
	if (p.owned[6] != 0 && p.ammo[2] > CELLS && gamemode != 0) return 6;
	return 0;
};

export @symbol("P_DropWeapon") fn drop(p: *player) void =
	set(p, 0, weaponinfo[p.ready].down);

export @symbol("P_CheckAmmo") fn check(p: *player) int = {
	const ammo = weaponinfo[p.ready].ammo;
	const need = if (p.ready == 6) CELLS else if (p.ready == 8) 2 else 1;
	if (ammo == NO_AMMO || p.ammo[ammo] >= need) return 1;
	p.pending = replacement(p);
	drop(p);
	return 0;
};

export @symbol("P_FireWeapon") fn fire(p: *player) void = {
	if (check(p) == 0) return;
	animate(p.body, ATTACK);
	set(p, 0, weaponinfo[p.ready].attack);
	alert(p.body, p.body);
};

export @symbol("A_WeaponReady") fn ready(p: *player, gun: *layer) void = {
	if (p.body.state == &states[ATTACK] || p.body.state == &states[ATTACK+1])
		animate(p.body, 149);
	if (p.ready == 7 && gun.state == &states[67]) sound(p.body, 11);
	if (p.pending != NO_CHANGE || p.health == 0) {
		drop(p);
		return;
	};
	if ((p.buttons & 1) == 0) {
		p.attack = 0;
	} else if (p.attack == 0 || (p.ready != 4 && p.ready != 6)) {
		p.attack = 1;
		fire(p);
		return;
	};
	const angle = (leveltime*128)&8191;
	gun.x = UNIT + mul(p.bob, finesine[angle+2048]);
	gun.y = TOP + mul(p.bob, finesine[angle&4095]);
};

export @symbol("A_ReFire") fn refire(p: *player, gun: *layer) void = {
	_ = gun;
	if ((p.buttons&1) != 0 && p.pending == NO_CHANGE && p.health != 0) {
		p.refire += 1;
		fire(p);
	} else {
		p.refire = 0;
		check(p);
	};
};

export @symbol("A_CheckReload") fn reload(p: *player, gun: *layer) void = {
	_ = gun;
	check(p);
};

export @symbol("A_Lower") fn lower(p: *player, gun: *layer) void = {
	gun.y += STEP;
	if (gun.y < BOTTOM) return;
	if (p.life == 1) {
		gun.y = BOTTOM;
	} else if (p.health == 0) {
		set(p, 0, 0);
	} else {
		p.ready = p.pending;
		bring_up(p);
	};
};

export @symbol("A_Raise") fn raise(p: *player, gun: *layer) void = {
	gun.y -= STEP;
	if (gun.y > TOP) return;
	gun.y = TOP;
	set(p, 0, weaponinfo[p.ready].ready);
};

export @symbol("A_GunFlash") fn flash(p: *player, gun: *layer) void = {
	_ = gun;
	animate(p.body, ATTACK+1);
	set(p, 1, weaponinfo[p.ready].flash);
};

export @symbol("P_SetupPsprites") fn setup(p: *player) void = {
	p.layers[0].state = null;
	p.layers[1].state = null;
	p.pending = p.ready;
	bring_up(p);
};

export @symbol("P_MovePsprites") fn move(p: *player) void = {
	for (let i = 0; i < 2; i += 1) {
		const gun = &p.layers[i];
		if (gun.state == null || gun.tics == -1) continue;
		gun.tics -= 1;
		if (gun.tics == 0) set(p, i, (gun.state as *state).next);
	};
	p.layers[1].x = p.layers[0].x;
	p.layers[1].y = p.layers[0].y;
};

// Keep the order of the two draws explicit. Every shot advances the demo RNG.
fn spread() int = {
	const first = random();
	return first-random();
};

fn strike(p: *player, saw: bool) void = {
	const m = p.body;
	let power = (random()%10+1)*2;
	if (!saw && p.powers[1] != 0) power *= 10;
	const angle = m.angle + ((spread(): uint)<<18);
	const reach = if (saw) MELEE+1 else MELEE;
	const slope = aim(m, angle, reach);
	hit(m, angle, reach, slope, power);
	if (linetarget == null) {
		if (saw) sound(m, 12);
		return;
	};
	sound(m, if (saw) 13 else 83);
	const other = linetarget as *actor;
	const facing = bearing(m.x, m.y, other.x, other.y);
	if (!saw) {
		m.angle = facing;
		return;
	};
	const delta = facing-m.angle;
	if (delta > 0x80000000u) {
		if (delta: int < -53687091) m.angle = facing+QUARTER/21
		else m.angle -= QUARTER/20;
	} else if (delta > QUARTER/20) m.angle = facing-QUARTER/21
	else m.angle += QUARTER/20;
	m.flags |= 128;
};

export @symbol("A_Punch") fn punch(p: *player, gun: *layer) void = {
	_ = gun;
	strike(p, false);
};
export @symbol("A_Saw") fn saw(p: *player, gun: *layer) void = {
	_ = gun;
	strike(p, true);
};

fn consume(p: *player, count: int) void = {
	const i = weaponinfo[p.ready].ammo;
	if (i < 4) p.ammo[i] -= count else p.limits[i-4] -= count;
};

export @symbol("A_FireMissile") fn rocket(p: *player, gun: *layer) void = {
	_ = gun;
	consume(p, 1);
	launch(p.body, 33);
};
export @symbol("A_FireBFG") fn bfg(p: *player, gun: *layer) void = {
	_ = gun;
	consume(p, CELLS);
	launch(p.body, 35);
};
export @symbol("A_FirePlasma") fn plasma(p: *player, gun: *layer) void = {
	_ = gun;
	consume(p, 1);
	set(p, 1, weaponinfo[p.ready].flash+(random()&1));
	launch(p.body, 34);
};

export @symbol("P_BulletSlope") fn slope(m: *actor) void = {
	const angle = m.angle;
	bulletslope = aim(m, angle, RANGE/2);
	if (linetarget == null) bulletslope = aim(m, angle+(1u<<26), RANGE/2);
	if (linetarget == null) bulletslope = aim(m, angle-(1u<<26), RANGE/2);
};

export @symbol("P_GunShot") fn shot(m: *actor, accurate: int) void = {
	const power = 5*(random()%3+1);
	let angle = m.angle;
	if (accurate == 0) angle += (spread(): uint)<<18;
	hit(m, angle, RANGE, bulletslope, power);
};

fn rounds(p: *player, count: int, flash_delta: int) void = {
	animate(p.body, ATTACK+1);
	consume(p, count);
	set(p, 1, weaponinfo[p.ready].flash+flash_delta);
	slope(p.body);
};

export @symbol("A_FirePistol") fn pistol(p: *player, gun: *layer) void = {
	_ = gun;
	sound(p.body, 1);
	rounds(p, 1, 0);
	shot(p.body, if (p.refire == 0) 1 else 0);
};
export @symbol("A_FireShotgun") fn shotgun(p: *player, gun: *layer) void = {
	_ = gun;
	sound(p.body, 2);
	rounds(p, 1, 0);
	for (let i = 0; i < 7; i += 1) shot(p.body, 0);
};
export @symbol("A_FireShotgun2") fn double_barrel(p: *player, gun: *layer) void = {
	_ = gun;
	sound(p.body, 4);
	rounds(p, 2, 0);
	for (let i = 0; i < 20; i += 1) {
		const power = 5*(random()%3+1);
		const angle = p.body.angle + ((spread(): uint)<<19);
		const vertical = bulletslope + (spread()<<5);
		hit(p.body, angle, RANGE, vertical, power);
	};
};
export @symbol("A_FireCGun") fn chaingun(p: *player, gun: *layer) void = {
	sound(p.body, 1);
	if (p.ammo[weaponinfo[p.ready].ammo] == 0) return;
	const flash_delta = (((gun.state as *state): uintptr) - (&states[CHAIN]: uintptr)) / size(state);
	rounds(p, 1, flash_delta: int);
	shot(p.body, if (p.refire == 0) 1 else 0);
};

export @symbol("A_Light0") fn dark(p: *player, gun: *layer) void = {
	_ = gun;
	p.light = 0;
};
export @symbol("A_Light1") fn dim(p: *player, gun: *layer) void = {
	_ = gun;
	p.light = 1;
};
export @symbol("A_Light2") fn bright(p: *player, gun: *layer) void = {
	_ = gun;
	p.light = 2;
};
export @symbol("A_BFGsound") fn hum(p: *player, gun: *layer) void = {
	_ = gun;
	sound(p.body, 9);
};
export @symbol("A_BFGSpray") fn spray(m: *actor) void = {
	const source = m.target as *actor;
	for (let i = 0u; i < 40; i += 1) {
		const angle = m.angle - QUARTER/2 + QUARTER/40*i;
		aim(source, angle, RANGE/2);
		if (linetarget == null) continue;
		const t = linetarget as *actor;
		spawn(t.x, t.y, t.z+(t.height>>2), 42);
		let power = 0;
		for (let j = 0; j < 15; j += 1) power += (random()&7)+1;
		damage(t, source, source, power);
	};
};
