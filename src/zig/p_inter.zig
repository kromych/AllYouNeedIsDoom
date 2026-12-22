// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const bonus = 6;
const shootable = 4;
const dropped_flag = 0x20000;
const shadow = 0x40000;
const count_kill = 0x400000;
const count_item = 0x800000;
const skull_fly = 0x1000000;
const Text = [*]const u8;
const Sector = extern struct { heights: [2]i32, flats: [2]i16, light: i16, special: i16 };
const Info = extern struct {
    id: i32,
    spawn: i32,
    health: i32,
    see: i32,
    sounds: [3]i32,
    pain: i32,
    chance: i32,
    hurt: i32,
    melee: i32,
    missile: i32,
    death: i32,
    extreme: i32,
    cry: i32,
    speed: i32,
    radius: i32,
    height: i32,
    mass: i32,
};
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    angle: u32,
    sprite: i32,
    frame: i32,
    blocks: [2]usize,
    area: **Sector,
    floor: i32,
    ceiling: i32,
    radius: i32,
    height: i32,
    mx: i32,
    my: i32,
    mz: i32,
    valid: i32,
    kind: i32,
    stats: *const Info,
    tics: i32,
    state: ?*const State,
    flags: i32,
    health: i32,
    direction: i32,
    moves: i32,
    target: ?*Actor,
    reaction: i32,
    threshold: i32,
    player: ?*Player,
};
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: *Actor,
    life: i32,
    command: [16]u8,
    view: [4]i32,
    health: i32,
    armor: i32,
    protection: i32,
    powers: [6]i32,
    keys: [6]i32,
    backpack: i32,
    frags: [4]i32,
    ready: i32,
    pending: i32,
    owned: [9]i32,
    ammo: [4]i32,
    limits: [4]i32,
    attack: i32,
    used: i32,
    cheats: i32,
    refire: i32,
    kills: i32,
    items: i32,
    secrets: i32,
    message: ?Text,
    damage: i32,
    bonus_count: i32,
    attacker: ?*Actor,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,

    fn local(self: *Player) bool {
        return self == &players[@intCast(consoleplayer)];
    }
    fn index(self: *Player) usize {
        return (@intFromPtr(self) - @intFromPtr(&players[0])) / @sizeOf(Player);
    }
};
const State = extern struct { values: [3]i32, action: usize, next: [3]i32 };
const Weapon = extern struct { ammo: i32, states: [5]i32 };
extern var players: [4]Player;
extern var weaponinfo: [9]Weapon;
extern var states: [967]State;
extern var finesine: [10240]i32;
extern const DoomPickupText: [40]?Text;
extern var gameskill: i32;
extern var gamemode: i32;
extern var gameversion: i32;
extern var netgame: i32;
extern var deathmatch: i32;
extern var consoleplayer: i32;
extern var automapactive: i32;
export var maxammo = [4]i32{ 200, 50, 300, 50 };
export var clipammo = [4]i32{ 10, 4, 20, 1 };

extern fn S_StartSound(origin: ?*Actor, id: i32) void;
extern fn P_SetMobjState(m: *Actor, state: i32) i32;
extern fn P_SpawnMobj(x: i32, y: i32, z: i32, kind: i32) *Actor;
extern fn P_RemoveMobj(m: *Actor) void;
extern fn P_DropWeapon(p: *Player) void;
extern fn P_Random() i32;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn I_Tactile(on: i32, off: i32, power: i32) void;
extern fn AM_Stop() void;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn DoomErrorInt(format: Text, n: i32) noreturn;

export fn P_GiveAmmo(p: *Player, kind: i32, clips: i32) i32 {
    if (kind == 5) return 0;
    if (kind < 0 or kind >= 4) DoomErrorInt("P_GiveAmmo: bad type %i", kind);
    const i: usize = @intCast(kind);
    const old = p.ammo[i];
    if (old == p.limits[i]) return 0;
    var n = if (clips == 0) @divTrunc(clipammo[i], 2) else clips *% clipammo[i];
    if (gameskill == 0 or gameskill == 4) n *%= 2;
    p.ammo[i] = @min(old +% n, p.limits[i]);
    if (old != 0) return 1;
    switch (kind) {
        0 => if (p.ready == 0) {
            p.pending = if (p.owned[3] != 0) 3 else 1;
        },
        1 => if (p.ready <= 1 and p.owned[2] != 0) {
            p.pending = 2;
        },
        2 => if (p.ready <= 1 and p.owned[5] != 0) {
            p.pending = 5;
        },
        3 => if (p.ready == 0 and p.owned[4] != 0) {
            p.pending = 4;
        },
        else => {},
    }
    return 1;
}

export fn P_GiveWeapon(p: *Player, weapon: i32, dropped: i32) i32 {
    const i: usize = @intCast(weapon);
    const fuel = weaponinfo[i].ammo;
    if (netgame != 0 and deathmatch != 2 and dropped == 0) {
        if (p.owned[i] != 0) return 0;
        p.bonus_count += bonus;
        p.owned[i] = 1;
        _ = P_GiveAmmo(p, fuel, if (deathmatch != 0) 5 else 2);
        p.pending = weapon;
        if (p.local()) S_StartSound(null, 33);
        return 0; // Leave placed weapons for the other players.
    }
    const more = P_GiveAmmo(p, fuel, if (dropped != 0) 1 else 2);
    if (p.owned[i] != 0) return more;
    p.owned[i] = 1;
    p.pending = weapon;
    return 1;
}

export fn P_GiveBody(p: *Player, n: i32) i32 {
    if (p.health >= 100) return 0;
    p.health = @min(100, p.health + n);
    p.body.health = p.health;
    return 1;
}

export fn P_GiveArmor(p: *Player, kind: i32) i32 {
    if (p.armor >= kind * 100) return 0;
    p.protection = kind;
    p.armor = kind * 100;
    return 1;
}

export fn P_GiveCard(p: *Player, key: i32) void {
    const i: usize = @intCast(key);
    if (p.keys[i] != 0) return;
    p.bonus_count = bonus;
    p.keys[i] = 1;
}

export fn P_GivePower(p: *Player, power: i32) i32 {
    switch (power) {
        0 => p.powers[0] = 30 * 35,
        1 => {
            _ = P_GiveBody(p, 100);
            p.powers[1] = 1;
        },
        2 => {
            p.powers[2] = 60 * 35;
            p.body.flags |= shadow;
        },
        3 => p.powers[3] = 60 * 35,
        4 => {
            if (p.powers[4] != 0) return 0;
            p.powers[4] = 1;
        },
        5 => p.powers[5] = 120 * 35,
        else => return 0,
    }
    return 1;
}

export fn P_TouchSpecialThing(item: *Actor, m: *Actor) void {
    const dz = item.z -% m.z;
    if (dz > m.height or dz < -8 * unit or m.health <= 0) return;
    const p = m.player orelse return;
    const s = item.sprite;
    const dropped = item.flags & dropped_flag != 0;
    var effect: i32 = 32;
    var message = s - 55;
    switch (s) {
        55, 56 => if (P_GiveArmor(p, s - 54) == 0) return,
        60, 70 => {
            p.health = @min(200, p.health + @as(i32, if (s == 60) 1 else 100));
            p.body.health = p.health;
            if (s == 70) effect = 93;
        },
        61 => {
            p.armor = @min(200, p.armor + 1);
            if (p.protection == 0) p.protection = 1;
        },
        62...67 => {
            const keys = [6]i32{ 0, 2, 1, 3, 5, 4 };
            const key = keys[@intCast(s - 62)];
            if (p.keys[@intCast(key)] == 0) p.message = DoomPickupText[@intCast(message)];
            P_GiveCard(p, key);
            if (netgame != 0) return;
            message = -1;
        },
        68, 69 => {
            if (P_GiveBody(p, if (s == 68) 10 else 25) == 0) return;
            if (s == 69 and p.health < 25) message = 39;
        },
        74 => {
            if (gamemode != 2) return;
            p.health = 200;
            p.body.health = 200;
            _ = P_GiveArmor(p, 2);
            effect = 93;
        },
        71...73, 75...77 => {
            if (P_GivePower(p, if (s < 74) s - 71 else s - 72) == 0) return;
            if (s == 72 and p.ready != 0) p.pending = 0;
            effect = 93;
        },
        78...85 => {
            const kinds = [4]i32{ 0, 3, 2, 1 };
            var n: i32 = if (s & 1 == 0) 1 else 5;
            if (s == 78 and dropped) n = 0;
            if (P_GiveAmmo(p, kinds[@intCast((s - 78) >> 1)], n) == 0) return;
        },
        86 => {
            for (0..4) |i| {
                if (p.backpack == 0) p.limits[i] *= 2;
                _ = P_GiveAmmo(p, @intCast(i), 1);
            }
            p.backpack = 1;
        },
        87...93 => {
            const guns = [7]i32{ 6, 3, 7, 4, 5, 2, 8 };
            const found = dropped and (s == 88 or s >= 92);
            if (P_GiveWeapon(p, guns[@intCast(s - 87)], @intFromBool(found)) == 0) return;
            effect = 33;
        },
        else => I_Error("P_SpecialThing: Unknown gettable thing"),
    }
    if (message >= 0) p.message = DoomPickupText[@intCast(message)];
    if (item.flags & count_item != 0) p.items += 1;
    P_RemoveMobj(item);
    p.bonus_count += bonus;
    if (p.local()) S_StartSound(null, effect);
}

export fn P_KillMobj(source: ?*Actor, t: *Actor) void {
    t.flags &= ~@as(i32, shootable | 0x4000 | skull_fly);
    if (t.kind != 18) t.flags &= ~@as(i32, 512);
    t.flags |= 0x100000 | 0x400;
    t.height >>= 2;

    const counts = t.flags & count_kill != 0;
    const killer = if (source) |m| m.player else null;
    if (killer) |p| {
        if (counts) p.kills += 1;
        if (t.player) |victim| p.frags[victim.index()] += 1;
    } else if (netgame == 0 and counts) players[0].kills += 1;
    if (t.player) |p| {
        if (source == null) p.frags[p.index()] += 1;
        t.flags &= ~@as(i32, 2);
        p.life = 1;
        P_DropWeapon(p);
        if (p.local() and automapactive != 0) AM_Stop();
    }

    const info = t.stats;
    const extreme = t.health < -info.health and info.extreme != 0;
    _ = P_SetMobjState(t, if (extreme) info.extreme else info.death);
    t.tics = @max(1, t.tics - (P_Random() & 3));
    if (gameversion == 9) return;
    const kind: i32 = switch (t.kind) {
        1, 23 => 63,
        2 => 77,
        10 => 73,
        else => return,
    };
    const item = P_SpawnMobj(t.x, t.y, -2147483648, kind);
    item.flags |= dropped_flag;
}

fn knockback(t: *Actor, from: *Actor, source: ?*Actor, amount: i32) void {
    if (t.flags & 0x1000 != 0) return;
    if (source) |m| {
        if (m.player) |p| {
            if (p.ready == 7) return;
        }
    }
    var angle = R_PointToAngle2(from.x, from.y, t.x, t.y);
    var thrust = @divTrunc(amount *% (unit / 8) *% 100, t.stats.mass);
    if (amount < 40 and amount > t.health and t.z -% from.z > 64 * unit and P_Random() & 1 != 0) {
        angle +%= 0x80000000;
        thrust *%= 4;
    }
    const i = angle >> 19;
    t.mx +%= FixedMul(thrust, finesine[i + 2048]);
    t.my +%= FixedMul(thrust, finesine[i]);
}

export fn P_DamageMobj(t: *Actor, inflictor: ?*Actor, source: ?*Actor, damage: i32) void {
    if (t.flags & shootable == 0 or t.health <= 0) return;
    if (t.flags & skull_fly != 0) {
        t.mx = 0;
        t.my = 0;
        t.mz = 0;
    }
    var amount = damage;
    if (t.player != null and gameskill == 0) amount >>= 1;
    if (inflictor) |from| knockback(t, from, source, amount);

    if (t.player) |p| {
        if (t.area.*.special == 11 and amount >= t.health) amount = t.health - 1;
        if (amount < 1000 and (p.cheats & 2 != 0 or p.powers[0] != 0)) return;
        if (p.protection != 0) {
            const fraction: i32 = if (p.protection == 1) 3 else 2;
            const saved = @min(p.armor, @divTrunc(amount, fraction));
            if (p.armor == saved) p.protection = 0;
            p.armor -= saved;
            amount -= saved;
        }
        p.health = @max(0, p.health -% amount);
        p.attacker = source;
        p.damage = @min(100, p.damage +% amount);
        if (p.local()) I_Tactile(40, 10, 40 + 2 * @min(100, amount));
    }
    t.health -%= amount;
    if (t.health <= 0) return P_KillMobj(source, t);
    if (P_Random() < t.stats.chance and t.flags & skull_fly == 0) {
        t.flags |= 64;
        _ = P_SetMobjState(t, t.stats.pain);
    }
    t.reaction = 0;
    if (source) |other| {
        if ((t.threshold == 0 or t.kind == 3) and other != t and other.kind != 3) {
            t.target = other;
            t.threshold = 100;
            if (t.state == &states[@intCast(t.stats.spawn)] and t.stats.see != 0)
                _ = P_SetMobjState(t, t.stats.see);
        }
    }
}
