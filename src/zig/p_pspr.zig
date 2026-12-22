// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const bottom = 128 * unit;
const top = 32 * unit;
const step = 6 * unit;
const melee = 64 * unit;
const distance = 2048 * unit;
const quarter: u32 = 0x40000000;
const no_change = 10;
const no_ammo = 5;
const cells = 40;
const attack = 154;
const chain = 52;

const State = extern struct {
    sprite: i32,
    frame: i32,
    tics: i32,
    action: usize,
    next: i32,
    x: i32,
    y: i32,
};
const Layer = extern struct { state: ?*State, tics: i32, x: i32, y: i32 };
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    angle: u32,
    image: [2]i32,
    blocks: [2]usize,
    area: usize,
    bounds: [3]i32,
    height: i32,
    motion: [5]i32,
    info: usize,
    tics: i32,
    state: ?*State,
    flags: i32,
    health: i32,
    direction: i32,
    moves: i32,
    target: ?*Actor,
};
const Player = extern struct {
    body: *Actor,
    life: i32,
    motion: [5]u8,
    buttons: u8,
    command: [10]u8,
    view: [3]i32,
    bob: i32,
    health: i32,
    armor: [2]i32,
    powers: [6]i32,
    inventory: [11]i32,
    ready: i32,
    pending: i32,
    owned: [9]i32,
    ammo: [4]i32,
    limits: [4]i32,
    attack_down: i32,
    used: i32,
    cheats: i32,
    refire: i32,
    tallies: [3]i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    light: i32,
    color: i32,
    skin: i32,
    layers: [2]Layer,
    secret: i32,

    fn weapon(self: *Player) *const Weapon {
        return &weaponinfo[@intCast(self.ready)];
    }

    fn replacement(self: *Player) i32 {
        if (self.owned[5] != 0 and self.ammo[2] != 0 and gamemode != 0) return 5;
        if (self.owned[8] != 0 and self.ammo[1] > 2 and gamemode == 2) return 8;
        if (self.owned[3] != 0 and self.ammo[0] != 0) return 3;
        if (self.owned[2] != 0 and self.ammo[1] != 0) return 2;
        if (self.ammo[0] != 0) return 1;
        if (self.owned[7] != 0) return 7;
        if (self.owned[4] != 0 and self.ammo[3] != 0) return 4;
        if (self.owned[6] != 0 and self.ammo[2] > cells and gamemode != 0) return 6;
        return 0;
    }

    fn consume(self: *Player, count: i32) void {
        const i: usize = @intCast(self.weapon().ammo);
        if (i < 4) {
            self.ammo[i] -= count;
        } else self.limits[i - 4] -= count;
    }
};
const Weapon = extern struct { ammo: i32, up: i32, down: i32, ready: i32, attack_state: i32, flash: i32 };
const Action = *const fn (*Player, *Layer) callconv(.c) void;

extern var states: [967]State;
extern var weaponinfo: [9]Weapon;
extern var leveltime: i32;
extern var gamemode: i32;
extern var finesine: [10240]i32;
extern var linetarget: ?*Actor;
export var swingx: i32 = 0;
export var swingy: i32 = 0;
export var bulletslope: i32 = 0;

extern fn P_SetMobjState(m: *Actor, state: i32) i32;
extern fn P_NoiseAlert(target: *Actor, from: *Actor) void;
extern fn S_StartSound(m: *Actor, id: i32) void;
extern fn P_Random() i32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;
extern fn P_AimLineAttack(m: *Actor, angle: u32, reach: i32) i32;
extern fn P_LineAttack(m: *Actor, angle: u32, reach: i32, slope: i32, power: i32) void;
extern fn P_SpawnPlayerMissile(m: *Actor, kind: i32) void;
extern fn P_SpawnMobj(x: i32, y: i32, z: i32, kind: i32) *Actor;
extern fn P_DamageMobj(m: *Actor, inflictor: *Actor, source: *Actor, amount: i32) void;

export fn P_SetPsprite(p: *Player, position: i32, id: i32) void {
    const gun = &p.layers[@intCast(position)];
    var n = id;
    while (n != 0) {
        const s = &states[@intCast(n)];
        gun.state = s;
        gun.tics = s.tics;
        if (s.x != 0) {
            gun.x = s.x << 16;
            gun.y = s.y << 16;
        }
        if (s.action != 0) {
            const run: Action = @ptrFromInt(s.action);
            run(p, gun);
        }
        // Zero-duration actions can install another state, or remove the layer.
        if (gun.tics != 0) return;
        const current = gun.state orelse return;
        n = current.next;
    }
    gun.state = null;
}

export fn P_CalcSwing(p: *Player) void {
    const angle: usize = @intCast((117 *% leveltime) & 8191);
    swingx = FixedMul(p.bob, finesine[angle]);
    swingy = -%FixedMul(swingx, finesine[(angle + 4096) & 8191]);
}

export fn P_BringUpWeapon(p: *Player) void {
    if (p.pending == no_change) p.pending = p.ready;
    if (p.pending == 7) S_StartSound(p.body, 10);
    const up = weaponinfo[@intCast(p.pending)].up;
    p.pending = no_change;
    p.layers[0].y = bottom;
    P_SetPsprite(p, 0, up);
}

export fn P_DropWeapon(p: *Player) void {
    P_SetPsprite(p, 0, p.weapon().down);
}

export fn P_CheckAmmo(p: *Player) i32 {
    const ammo = p.weapon().ammo;
    const need: i32 = switch (p.ready) {
        6 => cells,
        8 => 2,
        else => 1,
    };
    if (ammo == no_ammo or p.ammo[@intCast(ammo)] >= need) return 1;
    p.pending = p.replacement();
    P_DropWeapon(p);
    return 0;
}

export fn P_FireWeapon(p: *Player) void {
    if (P_CheckAmmo(p) == 0) return;
    _ = P_SetMobjState(p.body, attack);
    P_SetPsprite(p, 0, p.weapon().attack_state);
    P_NoiseAlert(p.body, p.body);
}

export fn A_WeaponReady(p: *Player, gun: *Layer) void {
    if (p.body.state == &states[attack] or p.body.state == &states[attack + 1])
        _ = P_SetMobjState(p.body, 149);
    if (p.ready == 7 and gun.state == &states[67]) S_StartSound(p.body, 11);
    if (p.pending != no_change or p.health == 0) return P_DropWeapon(p);
    if (p.buttons & 1 == 0) {
        p.attack_down = 0;
    } else if (p.attack_down == 0 or (p.ready != 4 and p.ready != 6)) {
        p.attack_down = 1;
        return P_FireWeapon(p);
    }
    const angle: usize = @intCast((128 *% leveltime) & 8191);
    gun.x = unit +% FixedMul(p.bob, finesine[angle + 2048]);
    gun.y = top +% FixedMul(p.bob, finesine[angle & 4095]);
}

export fn A_ReFire(p: *Player, _: *Layer) void {
    if (p.buttons & 1 != 0 and p.pending == no_change and p.health != 0) {
        p.refire += 1;
        P_FireWeapon(p);
    } else {
        p.refire = 0;
        _ = P_CheckAmmo(p);
    }
}

export fn A_CheckReload(p: *Player, _: *Layer) void {
    _ = P_CheckAmmo(p);
}

export fn A_Lower(p: *Player, gun: *Layer) void {
    gun.y += step;
    if (gun.y < bottom) return;
    if (p.life == 1) {
        gun.y = bottom;
    } else if (p.health == 0) {
        P_SetPsprite(p, 0, 0);
    } else {
        p.ready = p.pending;
        P_BringUpWeapon(p);
    }
}

export fn A_Raise(p: *Player, gun: *Layer) void {
    gun.y -= step;
    if (gun.y > top) return;
    gun.y = top;
    P_SetPsprite(p, 0, p.weapon().ready);
}

export fn A_GunFlash(p: *Player, _: *Layer) void {
    _ = P_SetMobjState(p.body, attack + 1);
    P_SetPsprite(p, 1, p.weapon().flash);
}

export fn P_SetupPsprites(p: *Player) void {
    for (&p.layers) |*layer| layer.state = null;
    p.pending = p.ready;
    P_BringUpWeapon(p);
}

export fn P_MovePsprites(p: *Player) void {
    for (&p.layers, 0..) |*layer, i| {
        const current = layer.state orelse continue;
        if (layer.tics == -1) continue;
        layer.tics -= 1;
        if (layer.tics == 0) P_SetPsprite(p, @intCast(i), current.next);
    }
    p.layers[1].x = p.layers[0].x;
    p.layers[1].y = p.layers[0].y;
}

fn spread() i32 {
    const first = P_Random();
    return first - P_Random();
}

fn strike(p: *Player, saw: bool) void {
    const m = p.body;
    var power = 2 * (@mod(P_Random(), 10) + 1);
    if (!saw and p.powers[1] != 0) power *= 10;
    const angle = m.angle +% (@as(u32, @bitCast(spread())) << 18);
    const reach: i32 = if (saw) melee + 1 else melee;
    const slope = P_AimLineAttack(m, angle, reach);
    P_LineAttack(m, angle, reach, slope, power);
    const target = linetarget orelse {
        if (saw) S_StartSound(m, 12);
        return;
    };
    S_StartSound(m, if (saw) 13 else 83);
    const facing = R_PointToAngle2(m.x, m.y, target.x, target.y);
    if (!saw) {
        m.angle = facing;
        return;
    }
    const delta = facing -% m.angle;
    if (delta > 0x80000000) {
        m.angle = if (@as(i32, @bitCast(delta)) < -53687091) facing +% (quarter / 21) else m.angle -% (quarter / 20);
    } else {
        m.angle = if (delta > quarter / 20) facing -% (quarter / 21) else m.angle +% (quarter / 20);
    }
    m.flags |= 128;
}

export fn A_Punch(p: *Player, _: *Layer) void {
    strike(p, false);
}
export fn A_Saw(p: *Player, _: *Layer) void {
    strike(p, true);
}

export fn A_FireMissile(p: *Player, _: *Layer) void {
    p.consume(1);
    P_SpawnPlayerMissile(p.body, 33);
}
export fn A_FireBFG(p: *Player, _: *Layer) void {
    p.consume(cells);
    P_SpawnPlayerMissile(p.body, 35);
}
export fn A_FirePlasma(p: *Player, _: *Layer) void {
    p.consume(1);
    P_SetPsprite(p, 1, p.weapon().flash + (P_Random() & 1));
    P_SpawnPlayerMissile(p.body, 34);
}

export fn P_BulletSlope(m: *Actor) void {
    const angle = m.angle;
    bulletslope = P_AimLineAttack(m, angle, distance / 2);
    if (linetarget == null) bulletslope = P_AimLineAttack(m, angle +% (1 << 26), distance / 2);
    if (linetarget == null) bulletslope = P_AimLineAttack(m, angle -% (1 << 26), distance / 2);
}

export fn P_GunShot(m: *Actor, accurate: i32) void {
    const power = 5 * (@mod(P_Random(), 3) + 1);
    var angle = m.angle;
    if (accurate == 0) angle +%= @as(u32, @bitCast(spread())) << 18;
    P_LineAttack(m, angle, distance, bulletslope, power);
}

fn rounds(p: *Player, count: i32, offset: i32) void {
    _ = P_SetMobjState(p.body, attack + 1);
    p.consume(count);
    P_SetPsprite(p, 1, p.weapon().flash + offset);
    P_BulletSlope(p.body);
}

export fn A_FirePistol(p: *Player, _: *Layer) void {
    S_StartSound(p.body, 1);
    rounds(p, 1, 0);
    P_GunShot(p.body, @intFromBool(p.refire == 0));
}

export fn A_FireShotgun(p: *Player, _: *Layer) void {
    S_StartSound(p.body, 2);
    rounds(p, 1, 0);
    for (0..7) |_| P_GunShot(p.body, 0);
}

export fn A_FireShotgun2(p: *Player, _: *Layer) void {
    S_StartSound(p.body, 4);
    rounds(p, 2, 0);
    for (0..20) |_| {
        const power = 5 * (@mod(P_Random(), 3) + 1);
        const angle = p.body.angle +% (@as(u32, @bitCast(spread())) << 19);
        const pitch = bulletslope +% (spread() << 5);
        P_LineAttack(p.body, angle, distance, pitch, power);
    }
}

export fn A_FireCGun(p: *Player, gun: *Layer) void {
    S_StartSound(p.body, 1);
    if (p.ammo[@intCast(p.weapon().ammo)] == 0) return;
    const offset = (@intFromPtr(gun.state.?) - @intFromPtr(&states[chain])) / @sizeOf(State);
    rounds(p, 1, @intCast(offset));
    P_GunShot(p.body, @intFromBool(p.refire == 0));
}

export fn A_Light0(p: *Player, _: *Layer) void {
    p.light = 0;
}
export fn A_Light1(p: *Player, _: *Layer) void {
    p.light = 1;
}
export fn A_Light2(p: *Player, _: *Layer) void {
    p.light = 2;
}
export fn A_BFGsound(p: *Player, _: *Layer) void {
    S_StartSound(p.body, 9);
}

export fn A_BFGSpray(m: *Actor) void {
    const source = m.target.?;
    for (0..40) |i| {
        const angle = m.angle -% (quarter / 2) +% (quarter / 40) * @as(u32, @intCast(i));
        _ = P_AimLineAttack(source, angle, distance / 2);
        const target = linetarget orelse continue;
        _ = P_SpawnMobj(target.x, target.y, target.z +% (target.height >> 2), 42);
        var power: i32 = 0;
        for (0..15) |_| power += (P_Random() & 7) + 1;
        P_DamageMobj(target, source, source, power);
    }
}
