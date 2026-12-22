// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const floor_z: i32 = -2147483648;
const ceiling_z: i32 = 2147483647;
const limit: i32 = 30 * unit;
const friction = 0xe800;
const hanging = 256;
const no_gravity = 512;
const no_clip = 0x1000;
const floating = 0x4000;
const missile: i32 = 0x10000;
const dropped = 0x20000;
const shadow = 0x40000;
const corpse = 0x100000;
const in_float = 0x200000;
const count_kill = 0x400000;
const count_item = 0x800000;
const skull_fly: i32 = 0x1000000;
const not_dm = 0x2000000;
const removed = ~@as(usize, 0);

const Point = extern struct {
    x: i16,
    y: i16,
    angle: i16,
    kind: i16,
    options: i16,

    fn facing(self: *const Point) u32 {
        return @as(u32, @bitCast(@divTrunc(@as(i32, self.angle), 45))) *% 0x20000000;
    }
    fn lookup(self: *const Point) i32 {
        for (0..137) |i| {
            if (mobjinfo[i].id == self.kind) return @intCast(i);
        }
        DoomErrorXYZ("P_SpawnMapThing: Unknown type %i at (%i, %i)", self.kind, self.x, self.y);
        return 0;
    }
    fn place(self: *const Point, kind: i32) *Actor {
        const z = if (mobjinfo[@intCast(kind)].flags & hanging != 0) ceiling_z else floor_z;
        const m = P_SpawnMobj(@as(i32, self.x) * unit, @as(i32, self.y) * unit, z, kind);
        m.start = self.*;
        m.angle = self.facing();
        return m;
    }
};
const Sector = extern struct { floor: i32, ceiling: i32, flat: i16, sky: i16 };
const Line = extern struct {
    vertices: [2]usize,
    delta: [2]i32,
    attributes: [5]i16,
    bounds: [4]i32,
    slope: i32,
    front: usize,
    back: ?*Sector,
};
const Info = extern struct {
    id: i32,
    spawn: i32,
    health: i32,
    see: i32,
    greeting: i32,
    wait: i32,
    attack: i32,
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
    damage: i32,
    active_sound: i32,
    flags: i32,
    raise: i32,
};
const Action = *const fn (*Actor) callconv(.c) void;
const State = extern struct { sprite: i32, frame: i32, tics: i32, action: usize, next: i32, misc: [2]i32 };
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: *Actor,
    life: i32,
    command: [16]u8,
    view: i32,
    height: i32,
    delta: i32,
    bob: i32,
    health: i32,
    armor: [2]i32,
    powers: [6]i32,
    keys: [6]i32,
    inventory: [26]i32,
    cheats: i32,
    refire: i32,
    tallies: [3]i32,
    message: ?[*]const u8,
    damage: i32,
    bonus: i32,
    attacker: ?*Actor,
    extra: i32,
    color: i32,
    skin: i32,
    layers: [2]Layer,
    secret: i32,
};
const Actor = extern struct {
    prev: ?*Actor,
    next: ?*Actor,
    action: usize,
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
    last_look: i32,
    start: Point,
    tracer: ?*Actor,

    fn install(m: *Actor, s: *const State) void {
        m.state = s;
        m.tics = s.tics;
        m.sprite = s.sprite;
        m.frame = s.frame;
    }
    fn shorten(m: *Actor) void {
        m.tics = @max(1, m.tics -% (P_Random() & 3));
    }
    fn stop(m: *Actor) void {
        m.mx = 0;
        m.my = 0;
    }
    fn steer(m: *Actor, angle: u32) void {
        m.angle = angle;
        const i = angle >> 19;
        m.mx = FixedMul(m.stats.speed, finesine[i + 2048]);
        m.my = FixedMul(m.stats.speed, finesine[i]);
    }
};

extern var states: [967]State;
extern var mobjinfo: [137]Info;
extern var players: [4]Player;
extern var playeringame: [4]i32;
extern var playerstarts: [4]Point;
extern var deathmatchstarts: [10]Point;
extern var deathmatch_p: [*]Point;
extern var consoleplayer: i32;
extern var gameskill: i32;
extern var gameversion: i32;
extern var deathmatch: i32;
extern var netgame: i32;
extern var nomonsters: i32;
extern var respawnmonsters: i32;
extern var totalkills: i32;
extern var totalitems: i32;
extern var leveltime: i32;
extern var skyflatnum: i32;
extern var ceilingline: ?*Line;
extern var finesine: [10240]i32;
extern var attackrange: i32;
extern var linetarget: ?*Actor;
export var iquehead: i32 = 0;
export var iquetail: i32 = 0;
export var itemrespawnque: [128]Point = undefined;
export var itemrespawntime: [128]i32 = undefined;
var dummy: [28]u64 = @splat(0);

extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) *Actor;
extern fn memset(p: *Actor, value: i32, n: usize) *Actor;
extern fn P_SetThingPosition(m: *Actor) void;
extern fn P_UnsetThingPosition(m: *Actor) void;
extern fn P_AddThinker(m: *Actor) void;
extern fn P_RemoveThinker(m: *Actor) void;
extern fn P_TryMove(m: *Actor, x: i32, y: i32) i32;
extern fn P_SlideMove(m: *Actor) void;
extern fn P_CheckPosition(m: *Actor, x: i32, y: i32) i32;
extern fn P_AproxDistance(dx: i32, dy: i32) i32;
extern fn R_PointInSubsector(x: i32, y: i32) **Sector;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn P_Random() i32;
extern fn S_StartSound(m: *Actor, sound: i32) void;
extern fn S_StopSound(m: *Actor) void;
extern fn G_PlayerReborn(i: i32) void;
extern fn P_SetupPsprites(p: *Player) void;
extern fn ST_Start() void;
extern fn HU_Start() void;
extern fn P_AimLineAttack(m: *Actor, angle: u32, reach: i32) i32;
extern fn DoomErrorXYZ(msg: [*]const u8, a: i32, b: i32, c: i32) void;

export fn P_SetMobjState(m: *Actor, state: i32) i32 {
    var n = state;
    while (n != 0) {
        const s = &states[@intCast(n)];
        m.install(s);
        if (s.action != 0) {
            const run: Action = @ptrFromInt(s.action);
            run(m);
        }
        if (m.tics != 0) return 1;
        n = s.next;
    }
    m.state = null;
    P_RemoveMobj(m);
    return 0;
}

export fn P_ExplodeMissile(m: *Actor) void {
    m.stop();
    m.mz = 0;
    _ = P_SetMobjState(m, mobjinfo[@intCast(m.kind)].death);
    m.shorten();
    m.flags &= ~missile;
    if (m.stats.cry != 0) S_StartSound(m, m.stats.cry);
}

fn skyWall() bool {
    const line = ceilingline orelse return false;
    const back = line.back orelse return false;
    return back.sky == skyflatnum;
}

export fn P_XYMovement(m: *Actor) void {
    if (m.mx == 0 and m.my == 0) {
        if (m.flags & skull_fly != 0) {
            m.flags &= ~skull_fly;
            m.mz = 0;
            _ = P_SetMobjState(m, m.stats.spawn);
        }
        return;
    }
    const player = m.player;
    m.mx = @max(-limit, @min(limit, m.mx));
    m.my = @max(-limit, @min(limit, m.my));
    var dx = m.mx;
    var dy = m.my;
    while (dx != 0 or dy != 0) {
        var x = m.x;
        var y = m.y;
        // The original split is asymmetric for negative diagonal moves.
        if (dx > limit / 2 or dy > limit / 2) {
            x +%= @divTrunc(dx, 2);
            y +%= @divTrunc(dy, 2);
            dx >>= 1;
            dy >>= 1;
        } else {
            x +%= dx;
            y +%= dy;
            dx = 0;
            dy = 0;
        }
        if (P_TryMove(m, x, y) != 0) continue;
        if (m.player != null) {
            P_SlideMove(m);
        } else if (m.flags & missile != 0) {
            if (skyWall()) return P_RemoveMobj(m);
            P_ExplodeMissile(m);
        } else m.stop();
    }
    if (player != null and player.?.cheats & 4 != 0) return m.stop();
    if (m.flags & (missile | skull_fly) != 0 or m.z > m.floor) return;
    if (m.flags & corpse != 0 and (@abs(m.mx) > unit / 4 or @abs(m.my) > unit / 4) and
        m.floor != m.area.*.floor) return;
    if (@abs(m.mx) < 4096 and @abs(m.my) < 4096 and
        (player == null or (player.?.command[0] == 0 and player.?.command[1] == 0)))
    {
        if (player) |p| {
            const current = @intFromPtr(p.body.state);
            if (current >= @intFromPtr(&states[150]) and current < @intFromPtr(&states[154]))
                _ = P_SetMobjState(p.body, 149);
        }
        m.stop();
    } else {
        m.mx = FixedMul(m.mx, friction);
        m.my = FixedMul(m.my, friction);
    }
}

export fn P_ZMovement(m: *Actor) void {
    if (m.player) |p| {
        if (m.z < m.floor) {
            p.height -%= m.floor -% m.z;
            p.delta = (41 * unit -% p.height) >> 3;
        }
    }
    m.z +%= m.mz;
    if (m.flags & (floating | skull_fly | in_float) == floating and m.target != null) {
        const t = m.target.?;
        const distance = P_AproxDistance(m.x -% t.x, m.y -% t.y);
        const dz = t.z +% (m.height >> 1) -% m.z;
        if (dz < 0 and distance < -3 *% dz) {
            m.z -%= 4 * unit;
        } else if (dz > 0 and distance < 3 *% dz) m.z +%= 4 * unit;
    }
    if (m.z <= m.floor) {
        const bounce = m.flags & skull_fly != 0;
        if (gameversion >= 6 and bounce) m.mz = -%m.mz;
        if (m.mz < 0) {
            if (m.player != null and m.mz < -8 * unit) {
                m.player.?.delta = m.mz >> 3;
                S_StartSound(m, 34);
            }
            m.mz = 0;
        }
        m.z = m.floor;
        if (gameversion < 6 and bounce) m.mz = -%m.mz;
        if (m.flags & (missile | no_clip) == missile) return P_ExplodeMissile(m);
    } else if (m.flags & no_gravity == 0) {
        m.mz = if (m.mz == 0) -2 * unit else m.mz -% unit;
    }
    if (m.z +% m.height > m.ceiling) {
        if (m.mz > 0) m.mz = 0;
        m.z = m.ceiling -% m.height;
        if (m.flags & skull_fly != 0) m.mz = -%m.mz;
        if (m.flags & (missile | no_clip) == missile) P_ExplodeMissile(m);
    }
}

export fn P_MobjThinker(m: *Actor) void {
    if (m.mx != 0 or m.my != 0 or m.flags & skull_fly != 0) {
        P_XYMovement(m);
        if (m.action == removed) return;
    }
    if (m.z != m.floor or m.mz != 0) {
        P_ZMovement(m);
        if (m.action == removed) return;
    }
    if (m.tics != -1) {
        m.tics -%= 1;
        if (m.tics == 0) _ = P_SetMobjState(m, m.state.?.next);
    } else if (m.flags & count_kill != 0 and respawnmonsters != 0) {
        m.moves +%= 1;
        if (m.moves >= 12 * 35 and leveltime & 31 == 0 and P_Random() <= 4) P_NightmareRespawn(m);
    }
}

export fn P_SpawnMobj(x: i32, y: i32, z: i32, kind: i32) *Actor {
    const m = Z_Malloc(@sizeOf(Actor), 5, null);
    _ = memset(m, 0, @sizeOf(Actor));
    const stats = &mobjinfo[@intCast(kind)];
    m.kind = kind;
    m.stats = stats;
    m.x = x;
    m.y = y;
    m.radius = stats.radius;
    m.height = stats.height;
    m.flags = stats.flags;
    m.health = stats.health;
    if (gameskill != 4) m.reaction = stats.wait;
    m.last_look = P_Random() & 3;
    m.install(&states[@intCast(stats.spawn)]);
    P_SetThingPosition(m);
    m.floor = m.area.*.floor;
    m.ceiling = m.area.*.ceiling;
    m.z = if (z == floor_z) m.floor else if (z == ceiling_z) m.ceiling -% m.height else z;
    m.action = @intFromPtr(&P_MobjThinker);
    P_AddThinker(m);
    return m;
}

export fn P_RemoveMobj(m: *Actor) void {
    if (m.flags & (1 | dropped) == 1 and m.kind != 56 and m.kind != 58) {
        itemrespawnque[@intCast(iquehead)] = m.start;
        itemrespawntime[@intCast(iquehead)] = leveltime;
        iquehead = (iquehead + 1) & 127;
        if (iquehead == iquetail) iquetail = (iquetail + 1) & 127;
    }
    P_UnsetThingPosition(m);
    S_StopSound(m);
    P_RemoveThinker(m);
}

export fn P_NightmareRespawn(old: *Actor) void {
    const at = &old.start;
    const x = @as(i32, at.x) * unit;
    const y = @as(i32, at.y) * unit;
    if (P_CheckPosition(old, x, y) == 0) return;
    S_StartSound(P_SpawnMobj(old.x, old.y, old.area.*.floor, 39), 35);
    S_StartSound(P_SpawnMobj(x, y, R_PointInSubsector(x, y).*.floor, 39), 35);
    const m = at.place(old.kind);
    if (at.options & 8 != 0) m.flags |= 32;
    m.reaction = 18;
    P_RemoveMobj(old);
}

export fn P_RespawnSpecials() void {
    if (deathmatch != 2 or iquehead == iquetail) return;
    if (leveltime -% itemrespawntime[@intCast(iquetail)] < 30 * 35) return;
    const at = &itemrespawnque[@intCast(iquetail)];
    const x = @as(i32, at.x) * unit;
    const y = @as(i32, at.y) * unit;
    S_StartSound(P_SpawnMobj(x, y, R_PointInSubsector(x, y).*.floor, 40), 90);
    _ = at.place(at.lookup());
    iquetail = (iquetail + 1) & 127;
}

export fn P_SpawnPlayer(at: *const Point) void {
    const id = @as(i32, at.kind) - 1;
    if (id < 0 or id >= 4 or playeringame[@intCast(id)] == 0) return;
    const p = &players[@intCast(id)];
    if (p.life == 2) G_PlayerReborn(id);
    const m = P_SpawnMobj(@as(i32, at.x) * unit, @as(i32, at.y) * unit, floor_z, 0);
    m.flags |= id << 26;
    m.angle = at.facing();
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
    p.height = 41 * unit;
    P_SetupPsprites(p);
    if (deathmatch != 0) {
        for (0..6) |i| p.keys[i] = 1;
    }
    if (id == consoleplayer) {
        ST_Start();
        HU_Start();
    }
}

export fn P_SpawnMapThing(at: *const Point) void {
    const id: i32 = at.kind;
    if (id == 11) {
        if (@intFromPtr(deathmatch_p) < @intFromPtr(&deathmatchstarts) + @sizeOf([10]Point)) {
            deathmatch_p[0] = at.*;
            deathmatch_p += 1;
        }
        return;
    }
    if (id <= 0) return;
    if (id <= 4) {
        playerstarts[@intCast(id - 1)] = at.*;
        if (deathmatch == 0) P_SpawnPlayer(at);
        return;
    }
    if ((netgame == 0 and at.options & 16 != 0) or gameskill < 0) return;
    const mask: i16 = if (gameskill <= 1) 1 else if (gameskill >= 3) 4 else 2;
    if (at.options & mask == 0) return;
    const kind = at.lookup();
    const flags = mobjinfo[@intCast(kind)].flags;
    if (deathmatch != 0 and flags & not_dm != 0) return;
    if (nomonsters != 0 and (kind == 18 or flags & count_kill != 0)) return;
    const m = at.place(kind);
    if (m.tics > 0) m.tics = 1 + @mod(P_Random(), m.tics);
    if (m.flags & count_kill != 0) totalkills += 1;
    if (m.flags & count_item != 0) totalitems += 1;
    if (at.options & 8 != 0) m.flags |= 32;
}

fn spread() i32 {
    const first = P_Random();
    return first - P_Random();
}

export fn P_SpawnPuff(x: i32, y: i32, z: i32) void {
    const m = P_SpawnMobj(x, y, z +% (spread() << 10), 37);
    m.mz = unit;
    m.shorten();
    if (attackrange == 64 * unit) _ = P_SetMobjState(m, 95);
}

export fn P_SpawnBlood(x: i32, y: i32, z: i32, damage: i32) void {
    const m = P_SpawnMobj(x, y, z +% (spread() << 10), 38);
    m.mz = 2 * unit;
    m.shorten();
    if (damage <= 12) _ = P_SetMobjState(m, if (damage < 9) 92 else 91);
}

export fn P_CheckMissileSpawn(m: *Actor) void {
    m.shorten();
    m.x +%= m.mx >> 1;
    m.y +%= m.my >> 1;
    m.z +%= m.mz >> 1;
    if (P_TryMove(m, m.x, m.y) == 0) P_ExplodeMissile(m);
}

export fn P_SubstNullMobj(m: ?*Actor) *Actor {
    if (m) |actor| return actor;
    const fallback: *Actor = @ptrCast(&dummy);
    fallback.x = 0;
    fallback.y = 0;
    fallback.z = 0;
    fallback.flags = 0;
    return fallback;
}

fn projectile(src: *Actor, kind: i32) *Actor {
    const m = P_SpawnMobj(src.x, src.y, src.z +% (32 * unit), kind);
    if (m.stats.greeting != 0) S_StartSound(m, m.stats.greeting);
    m.target = src;
    return m;
}

export fn P_SpawnMissile(src: *Actor, dest: *Actor, kind: i32) *Actor {
    const m = projectile(src, kind);
    var angle = R_PointToAngle2(src.x, src.y, dest.x, dest.y);
    if (dest.flags & shadow != 0) angle +%= @as(u32, @bitCast(spread())) << 20;
    m.steer(angle);
    const distance = P_AproxDistance(dest.x -% src.x, dest.y -% src.y);
    const time = @max(1, @divTrunc(distance, m.stats.speed));
    m.mz = @divTrunc(dest.z -% src.z, time);
    P_CheckMissileSpawn(m);
    return m;
}

export fn P_SpawnPlayerMissile(src: *Actor, kind: i32) void {
    var angle = src.angle;
    var slope = P_AimLineAttack(src, angle, 1024 * unit);
    if (linetarget == null) {
        angle +%= 1 << 26;
        slope = P_AimLineAttack(src, angle, 1024 * unit);
    }
    if (linetarget == null) {
        angle -%= 2 << 26;
        slope = P_AimLineAttack(src, angle, 1024 * unit);
    }
    if (linetarget == null) {
        angle = src.angle;
        slope = 0;
    }
    const m = projectile(src, kind);
    m.steer(angle);
    m.mz = FixedMul(m.stats.speed, slope);
    P_CheckMissileSpawn(m);
}
