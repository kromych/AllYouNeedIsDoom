// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const floating = 0x4000;
const shadow = 0x40000;
const corpse = 0x100000;
const in_float = 0x200000;
const skull_fly: i32 = 0x1000000;
const Point = extern struct {
    x: i16,
    y: i16,
    angle: i16,
    kind: i16,
    options: i16,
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

    fn fly(self: *Actor, speed: i32) void {
        const i = self.angle >> 19;
        self.mx = FixedMul(speed, finesine[i + 2048]);
        self.my = FixedMul(speed, finesine[i]);
    }
    fn flight(self: *Actor, t: *Actor, speed: i32) i32 {
        const d = P_AproxDistance(t.x -% self.x, t.y -% self.y);
        return @max(1, @divTrunc(d, speed));
    }
    fn attempt(self: *Actor, dir: i32, avoid: i32) bool {
        if (dir == none or dir == avoid) return false;
        self.direction = dir;
        return P_TryWalk(self) != 0;
    }
};
const Node = extern struct { prev: *Node, next: *Node, action: usize };
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    data: [20]u8,
    heard: i32,
    target: ?*Actor,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: usize,
    action: usize,
    count: i32,
    walls: [*]*Line,
};
const Line = extern struct {
    vertices: [2]usize,
    delta: [2]i32,
    flags: i16,
    special: i16,
    tag: i16,
    faces: [2]i16,
    bounds: [4]i32,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
    data: ?*anyopaque,
};
const Side = extern struct { dx: i32, dy: i32, top: i16, bottom: i16, middle: i16, area: *Sector };
extern var mobjinfo: [137]Info;
extern var players: [4]Player;
extern var playeringame: [4]i32;
extern var gameskill: i32;
extern var gameversion: i32;
extern var netgame: i32;
extern var finesine: [10240]i32;
const Text = [*]const u8;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn EV_DoDoor(w: *Line, kind: i32) i32;
extern fn EV_DoFloor(w: *Line, kind: i32) i32;
extern fn G_ExitLevel() void;
extern fn P_DamageMobj(m: *Actor, cause: ?*Actor, source: ?*Actor, amount: i32) void;
extern fn P_SetThingPosition(m: *Actor) void;
extern fn P_UnsetThingPosition(m: *Actor) void;
extern fn P_TryMove(m: *Actor, x: i32, y: i32) i32;
extern fn P_CheckPosition(m: *Actor, x: i32, y: i32) i32;
extern fn P_AproxDistance(dx: i32, dy: i32) i32;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn P_Random() i32;
extern fn S_StartSound(m: ?*Actor, sound: i32) void;
extern fn P_AimLineAttack(m: *Actor, angle: u32, reach: i32) i32;

extern var thinkercap: Node;
extern var gametic: i32;
extern var gamemode: i32;
extern var gameepisode: i32;
extern var gamemap: i32;
extern var fastparm: i32;
extern var validcount: i32;
extern var openrange: i32;
extern var tmfloorz: i32;
extern var floatok: i32;
extern var numspechit: i32;
extern var spechit: [20]*Line;
extern var bmaporgx: i32;
extern var bmaporgy: i32;
extern var sides: [*]Side;
extern fn P_LineOpening(w: *Line) void;
extern fn P_CheckSight(m: *Actor, t: *Actor) i32;
extern fn P_UseSpecialLine(m: *Actor, w: *Line, from: i32) i32;
extern fn P_BlockThingsIterator(x: i32, y: i32, f: *const fn (*Actor) callconv(.c) i32) i32;
extern fn P_MobjThinker(m: *Actor) void;
extern fn P_SetMobjState(m: *Actor, state: i32) i32;
extern fn P_LineAttack(m: *Actor, a: u32, reach: i32, slope: i32, damage: i32) void;
extern fn P_SpawnMissile(m: *Actor, t: *Actor, kind: i32) *Actor;
extern fn P_SpawnMobj(x: i32, y: i32, z: i32, kind: i32) *Actor;
extern fn P_RemoveMobj(m: *Actor) void;
extern fn P_SpawnPuff(x: i32, y: i32, z: i32) void;
extern fn P_RadiusAttack(m: *Actor, source: ?*Actor, amount: i32) void;
extern fn P_SubstNullMobj(m: ?*Actor) *Actor;
extern fn P_TeleportMove(m: *Actor, x: i32, y: i32) i32;
extern fn A_ReFire(p: *Player, layer: *anyopaque) void;

const none = 8;
const vile = 3;
const revenant = 5;
const baron = 15;
const skull = 18;
const spider = 19;
const cyber = 21;
const quarter: u32 = 0x40000000;
const half: u32 = 0x80000000;
const xs = [8]i32{ unit, 47000, 0, -47000, -unit, -47000, 0, 47000 };
const ys = [8]i32{ 0, 47000, unit, 47000, 0, -47000, -unit, -47000 };
var sound_source: ?*Actor = null;

export fn P_RecursiveSound(s: *Sector, blocks: i32) void {
    if (s.valid == validcount and s.heard <= blocks + 1) return;
    s.valid = validcount;
    s.heard = blocks + 1;
    s.target = sound_source;
    var i: usize = 0;
    while (i < s.count) : (i += 1) {
        const w = s.walls[i];
        if (w.flags & 4 == 0) continue;
        P_LineOpening(w);
        if (openrange <= 0) continue;
        const a = sides[@intCast(w.faces[0])].area;
        const other = if (a == s) sides[@intCast(w.faces[1])].area else a;
        if (w.flags & 64 == 0) P_RecursiveSound(other, blocks) else if (blocks == 0) P_RecursiveSound(other, 1);
    }
}

export fn P_NoiseAlert(t: *Actor, emitter: *Actor) void {
    sound_source = t;
    validcount +%= 1;
    P_RecursiveSound(emitter.area.*, 0);
}

export fn P_CheckMeleeRange(m: *Actor) i32 {
    const t = m.target orelse return 0;
    if (P_AproxDistance(t.x -% m.x, t.y -% m.y) >= 44 * unit + t.stats.radius) return 0;
    return P_CheckSight(m, t);
}

export fn P_CheckMissileRange(m: *Actor) i32 {
    const t = m.target orelse return 0;
    if (P_CheckSight(m, t) == 0) return 0;
    if (m.flags & 64 != 0) {
        m.flags &= ~@as(i32, 64);
        return 1;
    }
    if (m.reaction != 0) return 0;
    var d = P_AproxDistance(m.x -% t.x, m.y -% t.y) -% 64 * unit;
    if (m.stats.melee == 0) d -%= 128 * unit;
    d >>= 16;
    switch (m.kind) {
        vile => if (d > 896) return 0,
        revenant => {
            if (d < 196) return 0;
            d >>= 1;
        },
        cyber, spider, skull => d >>= 1,
        else => {},
    }
    const limit: i32 = if (m.kind == cyber) 160 else 200;
    return @intFromBool(P_Random() >= @min(d, limit));
}

export fn P_Move(m: *Actor) i32 {
    if (m.direction == none) return 0;
    if (m.direction < 0 or m.direction > 7) I_Error("Weird actor->movedir!");
    const dir: usize = @intCast(m.direction);
    const x = m.x +% m.stats.speed *% xs[dir];
    const y = m.y +% m.stats.speed *% ys[dir];
    if (P_TryMove(m, x, y) != 0) {
        m.flags &= ~@as(i32, in_float);
        if (m.flags & floating == 0) m.z = m.floor;
        return 1;
    }
    if (m.flags & floating != 0 and floatok != 0) {
        m.z +%= if (m.z < tmfloorz) @as(i32, 4 * unit) else -4 * unit;
        m.flags |= in_float;
        return 1;
    }
    if (numspechit <= 0) return 0;
    m.direction = none;
    var opened: i32 = 0;
    while (numspechit > 0) {
        numspechit -= 1;
        if (P_UseSpecialLine(m, spechit[@intCast(numspechit)], 0) != 0) opened = 1;
    }
    numspechit = -1;
    return opened;
}

export fn P_TryWalk(m: *Actor) i32 {
    if (P_Move(m) == 0) return 0;
    m.moves = P_Random() & 15;
    return 1;
}

export fn P_NewChaseDir(m: *Actor) void {
    const t = m.target orelse I_Error("P_NewChaseDir: called with no target");
    const old = m.direction;
    const back = if (old == none) none else old ^ 4;
    const dx = t.x -% m.x;
    const dy = t.y -% m.y;
    var x: i32 = if (dx > 10 * unit) 0 else if (dx < -10 * unit) 4 else none;
    var y: i32 = if (dy > 10 * unit) 2 else if (dy < -10 * unit) 6 else none;
    if (x != none and y != none) {
        const diagonal = if (x == 0 and y == 6) 7 else @divTrunc(x + y, 2);
        if (m.attempt(diagonal, back)) return;
    }
    if (P_Random() > 200 or @abs(dy) > @abs(dx)) {
        const tmp = x;
        x = y;
        y = tmp;
    }
    if (m.attempt(x, back) or m.attempt(y, back) or m.attempt(old, none)) return;
    const mask: i32 = if (P_Random() & 1 == 1) 0 else 7;
    var i: i32 = 0;
    while (i < 8) : (i += 1) {
        if (m.attempt(i ^ mask, back)) return;
    }
    if (!m.attempt(back, none)) m.direction = none;
}

fn visible(m: *Actor, t: *Actor, around: i32) bool {
    if (P_CheckSight(m, t) == 0) return false;
    if (around != 0) return true;
    const angle = R_PointToAngle2(m.x, m.y, t.x, t.y) -% m.angle;
    return angle <= quarter or angle >= 3 * quarter or P_AproxDistance(t.x -% m.x, t.y -% m.y) <= 64 * unit;
}

export fn P_LookForPlayers(m: *Actor, around: i32) i32 {
    const stop = (m.last_look - 1) & 3;
    var seen: i32 = 0;
    for (0..12) |_| {
        const i: usize = @intCast(m.last_look);
        if (playeringame[i] != 0) {
            if (seen == 2 or m.last_look == stop) return 0;
            seen += 1;
            const p = &players[i];
            if (p.health > 0 and visible(m, p.body, around)) {
                m.target = p.body;
                return 1;
            }
        }
        m.last_look = (m.last_look + 1) & 3;
    }
    return 0;
}

fn voice(m: *Actor, id: i32, base: i32) void {
    if (id == 0) return;
    var sound = id;
    if (id >= base and id < base + 3) {
        sound = base + @mod(P_Random(), 3);
    } else if (id >= base + 3 and id < base + 5) {
        sound = base + 3 + @mod(P_Random(), 2);
    }
    S_StartSound(if (m.kind == spider or m.kind == cyber) null else m, sound);
}

export fn A_Look(m: *Actor) void {
    m.threshold = 0;
    var heard = false;
    if (m.area.*.target) |t| {
        if (t.flags & 4 != 0) {
            m.target = t;
            heard = m.flags & 32 == 0 or P_CheckSight(m, t) != 0;
        }
    }
    if (!heard and P_LookForPlayers(m, 0) == 0) return;
    voice(m, m.stats.greeting, 36);
    _ = P_SetMobjState(m, m.stats.see);
}

export fn A_Chase(m: *Actor) void {
    if (m.reaction != 0) m.reaction -%= 1;
    if (m.threshold != 0) m.threshold = if (m.target == null or m.target.?.health <= 0) 0 else m.threshold - 1;
    if (m.direction < 8) {
        m.angle &= 0xe0000000;
        const turn: i32 = @bitCast(m.angle -% (@as(u32, @bitCast(m.direction)) << 29));
        if (turn > 0) m.angle -%= quarter / 2 else if (turn < 0) m.angle +%= quarter / 2;
    }
    if (m.target == null or m.target.?.flags & 4 == 0) {
        if (P_LookForPlayers(m, 1) == 0) _ = P_SetMobjState(m, m.stats.spawn);
        return;
    }
    if (m.flags & 128 != 0) {
        m.flags &= ~@as(i32, 128);
        if (gameskill != 4 and fastparm == 0) P_NewChaseDir(m);
        return;
    }
    if (m.stats.melee != 0 and P_CheckMeleeRange(m) != 0) {
        if (m.stats.attack != 0) S_StartSound(m, m.stats.attack);
        _ = P_SetMobjState(m, m.stats.melee);
        return;
    }
    if (m.stats.missile != 0 and (gameskill >= 4 or fastparm != 0 or m.moves == 0) and P_CheckMissileRange(m) != 0) {
        _ = P_SetMobjState(m, m.stats.missile);
        m.flags |= 128;
        return;
    }
    if (netgame != 0 and m.threshold == 0 and P_CheckSight(m, m.target.?) == 0 and P_LookForPlayers(m, 1) != 0) return;
    m.moves -%= 1;
    if (m.moves < 0 or P_Move(m) == 0) P_NewChaseDir(m);
    if (m.stats.active_sound != 0 and P_Random() < 3) S_StartSound(m, m.stats.active_sound);
}

fn jitter() i32 {
    const first = P_Random();
    return first - P_Random();
}

export fn A_FaceTarget(m: *Actor) void {
    const t = m.target orelse return;
    m.flags &= ~@as(i32, 32);
    m.angle = R_PointToAngle2(m.x, m.y, t.x, t.y);
    if (t.flags & shadow != 0) m.angle +%= @as(u32, @bitCast(jitter())) << 21;
}

fn gun(m: *Actor, shots: usize, pistol: bool) void {
    if (m.target == null) return;
    if (!pistol) S_StartSound(m, 2);
    A_FaceTarget(m);
    const base = m.angle;
    const slope = P_AimLineAttack(m, base, 2048 * unit);
    if (pistol) S_StartSound(m, 1);
    for (0..shots) |_| {
        const angle = base +% (@as(u32, @bitCast(jitter())) << 20);
        P_LineAttack(m, angle, 2048 * unit, slope, (@mod(P_Random(), 5) + 1) * 3);
    }
}
export fn A_PosAttack(m: *Actor) void {
    gun(m, 1, true);
}
export fn A_SPosAttack(m: *Actor) void {
    gun(m, 3, false);
}
export fn A_CPosAttack(m: *Actor) void {
    gun(m, 1, false);
}

fn repeat(m: *Actor, limit: i32) void {
    A_FaceTarget(m);
    if (P_Random() < limit) return;
    if (m.target == null or m.target.?.health <= 0 or P_CheckSight(m, m.target.?) == 0) {
        _ = P_SetMobjState(m, m.stats.see);
    }
}
export fn A_CPosRefire(m: *Actor) void {
    repeat(m, 40);
}
export fn A_SpidRefire(m: *Actor) void {
    repeat(m, 10);
}

fn strike(m: *Actor, projectile: i32, die: i32, scale: i32, cue: i32) void {
    const t = m.target orelse return;
    if (projectile != 16) A_FaceTarget(m);
    if (die != 0 and P_CheckMeleeRange(m) != 0) {
        if (cue != 0) S_StartSound(m, cue);
        P_DamageMobj(t, m, m, (@mod(P_Random(), die) + 1) * scale);
    } else if (projectile != 0) {
        _ = P_SpawnMissile(m, t, projectile);
    }
}
export fn A_BspiAttack(m: *Actor) void {
    strike(m, 36, 0, 0, 0);
}
export fn A_TroopAttack(m: *Actor) void {
    strike(m, 31, 8, 3, 55);
}
export fn A_SargAttack(m: *Actor) void {
    strike(m, 0, 10, 4, 0);
}
export fn A_HeadAttack(m: *Actor) void {
    strike(m, 32, 6, 10, 0);
}
export fn A_CyberAttack(m: *Actor) void {
    strike(m, 33, 0, 0, 0);
}
export fn A_BruisAttack(m: *Actor) void {
    strike(m, 16, 8, 10, 55);
}
export fn A_SkelFist(m: *Actor) void {
    strike(m, 0, 10, 6, 53);
}
export fn A_SkelWhoosh(m: *Actor) void {
    if (m.target == null) return;
    A_FaceTarget(m);
    S_StartSound(m, 56);
}

export fn A_SkelMissile(m: *Actor) void {
    const t = m.target orelse return;
    A_FaceTarget(m);
    m.z +%= 16 * unit;
    const shot = P_SpawnMissile(m, t, 6);
    m.z -%= 16 * unit;
    shot.x +%= shot.mx;
    shot.y +%= shot.my;
    shot.tracer = m.target;
}

export fn A_Tracer(m: *Actor) void {
    if (gametic & 3 != 0) return;
    P_SpawnPuff(m.x, m.y, m.z);
    const smoke = P_SpawnMobj(m.x -% m.mx, m.y -% m.my, m.z, 7);
    smoke.mz = unit;
    smoke.tics = @max(1, smoke.tics -% (P_Random() & 3));
    const t = m.tracer orelse return;
    if (t.health <= 0) return;
    const exact = R_PointToAngle2(m.x, m.y, t.x, t.y);
    if (exact -% m.angle > half) {
        m.angle -%= 0xc000000;
        if (exact -% m.angle < half) m.angle = exact;
    } else if (exact != m.angle) {
        m.angle +%= 0xc000000;
        if (exact -% m.angle > half) m.angle = exact;
    }
    m.fly(m.stats.speed);
    const slope = @divTrunc(t.z +% 40 * unit -% m.z, m.flight(t, m.stats.speed));
    m.mz +%= if (slope < m.mz) @as(i32, -unit / 8) else unit / 8;
}

var body: ?*Actor = null;
var next_x: i32 = 0;
var next_y: i32 = 0;

export fn PIT_VileCheck(m: *Actor) i32 {
    if (m.flags & corpse == 0 or m.tics != -1 or m.stats.raise == 0) return 1;
    const reach: u32 = @intCast(m.stats.radius + mobjinfo[vile].radius);
    if (@abs(m.x -% next_x) > reach or @abs(m.y -% next_y) > reach) return 1;
    body = m;
    m.mx = 0;
    m.my = 0;
    m.height <<= 2;
    const fits = P_CheckPosition(m, m.x, m.y);
    m.height >>= 2;
    return @intFromBool(fits == 0);
}

fn revive(m: *Actor, fallen: *Actor) void {
    const old = m.target;
    m.target = fallen;
    A_FaceTarget(m);
    m.target = old;
    _ = P_SetMobjState(m, 266);
    S_StartSound(fallen, 31);
    const info = fallen.stats;
    _ = P_SetMobjState(fallen, info.raise);
    fallen.height <<= 2;
    fallen.flags = info.flags;
    fallen.health = info.health;
    fallen.target = null;
}

export fn A_VileChase(m: *Actor) void {
    if (m.direction != none) {
        const dir: usize = @intCast(m.direction);
        next_x = m.x +% m.stats.speed *% xs[dir];
        next_y = m.y +% m.stats.speed *% ys[dir];
        const x = next_x -% bmaporgx;
        const y = next_y -% bmaporgy;
        var i = (x -% 64 * unit) >> 23;
        while (i <= (x +% 64 * unit) >> 23) : (i += 1) {
            var j = (y -% 64 * unit) >> 23;
            while (j <= (y +% 64 * unit) >> 23) : (j += 1) {
                if (P_BlockThingsIterator(i, j, &PIT_VileCheck) == 0) return revive(m, body.?);
            }
        }
    }
    A_Chase(m);
}
export fn A_VileStart(m: *Actor) void {
    S_StartSound(m, 54);
}
export fn A_StartFire(m: *Actor) void {
    S_StartSound(m, 92);
    A_Fire(m);
}
export fn A_FireCrackle(m: *Actor) void {
    S_StartSound(m, 91);
    A_Fire(m);
}

export fn A_Fire(m: *Actor) void {
    const t = m.tracer orelse return;
    if (P_CheckSight(P_SubstNullMobj(m.target), t) == 0) return;
    const i = t.angle >> 19;
    P_UnsetThingPosition(m);
    m.x = t.x +% FixedMul(24 * unit, finesine[i + 2048]);
    m.y = t.y +% FixedMul(24 * unit, finesine[i]);
    m.z = t.z;
    P_SetThingPosition(m);
}
export fn A_VileTarget(m: *Actor) void {
    const t = m.target orelse return;
    A_FaceTarget(m);
    // The original uses x twice before moving the flame.
    const f = P_SpawnMobj(t.x, t.x, t.z, 4);
    m.tracer = f;
    f.target = m;
    f.tracer = t;
    A_Fire(f);
}
export fn A_VileAttack(m: *Actor) void {
    const t = m.target orelse return;
    A_FaceTarget(m);
    if (P_CheckSight(m, t) == 0) return;
    S_StartSound(m, 82);
    P_DamageMobj(t, m, m, 20);
    t.mz = @divTrunc(1000 * unit, t.stats.mass);
    const f = m.tracer orelse return;
    const i = m.angle >> 19;
    f.x = t.x -% FixedMul(24 * unit, finesine[i + 2048]);
    f.y = t.y -% FixedMul(24 * unit, finesine[i]);
    P_RadiusAttack(f, m, 70);
}

fn fireball(m: *Actor, t: *Actor, offset: i32) void {
    const shot = P_SpawnMissile(m, t, 9);
    if (offset == 0) return;
    shot.angle +%= @as(u32, @bitCast(offset)) << 26;
    shot.fly(shot.stats.speed);
}

fn volley(m: *Actor, turn: i32, left: i32, right: i32) void {
    A_FaceTarget(m);
    m.angle +%= @as(u32, @bitCast(turn)) << 26;
    const t = P_SubstNullMobj(m.target);
    fireball(m, t, left);
    fireball(m, t, right);
}
export fn A_FatRaise(m: *Actor) void {
    A_FaceTarget(m);
    S_StartSound(m, 99);
}
export fn A_FatAttack1(m: *Actor) void {
    volley(m, 2, 0, 2);
}
export fn A_FatAttack2(m: *Actor) void {
    volley(m, -2, 0, -4);
}
export fn A_FatAttack3(m: *Actor) void {
    volley(m, 0, -1, 1);
}

export fn A_SkullAttack(m: *Actor) void {
    const t = m.target orelse return;
    m.flags |= skull_fly;
    S_StartSound(m, m.stats.attack);
    A_FaceTarget(m);
    m.fly(20 * unit);
    m.mz = @divTrunc(t.z +% (t.height >> 1) -% m.z, m.flight(t, 20 * unit));
}

const Actors = struct {
    cursor: *Node,

    fn start() Actors {
        return .{ .cursor = thinkercap.next };
    }
    fn next(self: *Actors) ?*Actor {
        while (self.cursor != &thinkercap) {
            const n = self.cursor;
            self.cursor = n.next;
            if (n.action == @intFromPtr(&P_MobjThinker)) return @ptrCast(n);
        }
        return null;
    }
};

export fn A_PainShootSkull(m: *Actor, angle: u32) void {
    var total: usize = 0;
    var it = Actors.start();
    while (it.next()) |other| {
        if (other.kind == skull) total += 1;
    }
    if (total > 20) return;
    const d = 4 * unit + @divTrunc(3 * (m.stats.radius + mobjinfo[skull].radius), 2);
    const i = angle >> 19;
    const x = m.x +% FixedMul(d, finesine[i + 2048]);
    const y = m.y +% FixedMul(d, finesine[i]);
    const s = P_SpawnMobj(x, y, m.z +% 8 * unit, skull);
    if (P_TryMove(s, x, y) == 0) {
        P_DamageMobj(s, m, m, 10000);
        return;
    }
    s.target = m.target;
    A_SkullAttack(s);
}
export fn A_PainAttack(m: *Actor) void {
    if (m.target == null) return;
    A_FaceTarget(m);
    A_PainShootSkull(m, m.angle);
}
export fn A_PainDie(m: *Actor) void {
    A_Fall(m);
    A_PainShootSkull(m, m.angle +% quarter);
    A_PainShootSkull(m, m.angle +% half);
    A_PainShootSkull(m, m.angle -% quarter);
}
export fn A_Scream(m: *Actor) void {
    voice(m, m.stats.cry, 59);
}
export fn A_XScream(m: *Actor) void {
    S_StartSound(m, 31);
}
export fn A_Pain(m: *Actor) void {
    if (m.stats.hurt != 0) S_StartSound(m, m.stats.hurt);
}
export fn A_Fall(m: *Actor) void {
    m.flags &= ~@as(i32, 2);
}
export fn A_Explode(m: *Actor) void {
    P_RadiusAttack(m, m.target, 128);
}

fn last(m: *Actor) bool {
    var it = Actors.start();
    while (it.next()) |other| {
        if (other != m and other.kind == m.kind and other.health > 0) return false;
    }
    return true;
}

export fn A_KeenDie(m: *Actor) void {
    A_Fall(m);
    var w: Line = undefined;
    w.tag = 666;
    if (last(m)) _ = EV_DoDoor(&w, 3);
}

fn endBoss(kind: i32) bool {
    if (gamemode == 2) return gamemap == 7 and (kind == 8 or kind == 20);
    if (gameversion < 6) return gamemap == 8 and (kind != baron or gameepisode == 1);
    return switch (gameepisode) {
        1 => gamemap == 8 and kind == baron,
        2 => gamemap == 8 and kind == cyber,
        3 => gamemap == 8 and kind == spider,
        4 => (gamemap == 6 and kind == cyber) or (gamemap == 8 and kind == spider),
        else => gamemap == 8,
    };
}
export fn A_BossDeath(m: *Actor) void {
    if (!endBoss(m.kind)) return;
    var alive = false;
    for (0..4) |i| {
        if (playeringame[i] != 0 and players[i].health > 0) alive = true;
    }
    if (!alive or !last(m)) return;
    var w: Line = undefined;
    w.tag = 666;
    if (gamemode == 2 and m.kind == 20) {
        w.tag = 667;
        _ = EV_DoFloor(&w, 5);
    } else if (gamemode == 2 or gameepisode == 1 or (gameepisode == 4 and gamemap == 8)) {
        _ = EV_DoFloor(&w, 1);
    } else if (gameepisode == 4 and gamemap == 6) {
        _ = EV_DoDoor(&w, 6);
    } else G_ExitLevel();
}

export fn A_Hoof(m: *Actor) void {
    S_StartSound(m, 84);
    A_Chase(m);
}
export fn A_Metal(m: *Actor) void {
    S_StartSound(m, 85);
    A_Chase(m);
}
export fn A_BabyMetal(m: *Actor) void {
    S_StartSound(m, 79);
    A_Chase(m);
}
export fn A_OpenShotgun2(p: *Player, _: *anyopaque) void {
    S_StartSound(p.body, 5);
}
export fn A_LoadShotgun2(p: *Player, _: *anyopaque) void {
    S_StartSound(p.body, 7);
}
export fn A_CloseShotgun2(p: *Player, layer: *anyopaque) void {
    S_StartSound(p.body, 6);
    A_ReFire(p, layer);
}

var spots: [32]*Actor = undefined;
var count: usize = 0;
var current: usize = 0;
var easy = false;
export fn A_BrainAwake(_: *Actor) void {
    count = 0;
    current = 0;
    var it = Actors.start();
    while (it.next()) |t| {
        if (count == spots.len) break;
        if (t.kind == 27) {
            spots[count] = t;
            count += 1;
        }
    }
    S_StartSound(null, 96);
}
export fn A_BrainPain(_: *Actor) void {
    S_StartSound(null, 97);
}
export fn A_BrainDie(_: *Actor) void {
    G_ExitLevel();
}

fn burst(x: i32, y: i32) void {
    const part = P_SpawnMobj(x, y, 128 + P_Random() * 2 * unit, 33);
    part.mz = P_Random() * 512;
    _ = P_SetMobjState(part, 799);
    part.tics = @max(1, part.tics -% (P_Random() & 7));
}
export fn A_BrainScream(m: *Actor) void {
    var x: i32 = -196;
    while (x < 320) : (x += 8) burst(m.x +% x * unit, m.y -% 320 * unit);
    S_StartSound(null, 98);
}
export fn A_BrainExplode(m: *Actor) void {
    burst(m.x +% jitter() * 2048, m.y);
}
export fn A_BrainSpit(m: *Actor) void {
    easy = !easy;
    if ((gameskill <= 1 and !easy) or count == 0) return;
    const t = spots[current];
    current = (current + 1) % count;
    const cube = P_SpawnMissile(m, t, 28);
    cube.target = t;
    if (cube.my != 0) cube.reaction = @divTrunc(@divTrunc(t.y -% m.y, cube.my), cube.state.?.tics);
    S_StartSound(null, 94);
}

fn reinforcement(r: i32) i32 {
    return switch (r) {
        0...49 => 11,
        50...89 => 12,
        90...119 => 13,
        120...129 => 22,
        130...159 => 14,
        160...161 => vile,
        162...171 => revenant,
        172...191 => 20,
        192...221 => 8,
        222...245 => 17,
        else => baron,
    };
}
export fn A_SpawnSound(m: *Actor) void {
    S_StartSound(m, 95);
    A_SpawnFly(m);
}
export fn A_SpawnFly(m: *Actor) void {
    m.reaction -%= 1;
    if (m.reaction != 0) return;
    const t = P_SubstNullMobj(m.target);
    S_StartSound(P_SpawnMobj(t.x, t.y, t.z, 29), 35);
    const a = P_SpawnMobj(t.x, t.y, t.z, reinforcement(P_Random()));
    if (P_LookForPlayers(a, 1) != 0) _ = P_SetMobjState(a, a.stats.see);
    _ = P_TeleportMove(a, a.x, a.y);
    P_RemoveMobj(m);
}
export fn A_PlayerScream(m: *Actor) void {
    S_StartSound(m, if (gamemode == 2 and m.health < -50) 58 else 57);
}
