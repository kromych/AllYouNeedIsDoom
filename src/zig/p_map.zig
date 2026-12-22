// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const step = 24 * unit;
const margin = 32 * unit;
const block_shift = 23;
const fine_shift = 19;
const half_turn: u32 = 0x80000000;

const special = 1;
const solid = 2;
const shootable = 4;
const drop_off = 0x400;
const pickup = 0x800;
const noclip = 0x1000;
const floating = 0x4000;
const teleport = 0x8000;
const missile = 0x10000;
const dropped = 0x20000;
const no_blood = 0x80000;
const skull_fly = 0x1000000;
const two_sided = 4;

const player_kind = 0;
const bruiser = 15;
const knight = 17;
const spider = 19;
const cyborg = 21;
const blood = 38;
const gibs = 895;
const no_way = 81;

const Box = extern struct {
    top: i32,
    bottom: i32,
    left: i32,
    right: i32,
};

// These are views through pointers into engine storage. Line is complete
// because its stride is needed to find a map line by address.
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    floor_pic: i16,
    ceiling_pic: i16,
    light: i16,
    special: i16,
    tag: i16,
    sound_traversed: i32,
    sound_target: ?*anyopaque,
    blocks: Box,
    origin: Origin,
    valid: i32,
    things: ?*Thing,
    action: ?*anyopaque,
    count: i32,
    lines: [*]*Line,
};
const Line = extern struct {
    vertices: [2]*anyopaque,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    sides: [2]i16,
    bounds: Box,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
    special_data: ?*anyopaque,

    fn index(self: *const Line) i32 {
        return @intCast((@intFromPtr(self) - @intFromPtr(lines)) / @sizeOf(Line));
    }

    fn floorChanges(self: *const Line) bool {
        const back = self.back orelse return true;
        return self.front.floor != back.floor;
    }

    fn ceilingChanges(self: *const Line) bool {
        const back = self.back orelse return true;
        return self.front.ceiling != back.ceiling;
    }
};
const Info = extern struct {
    number: i32,
    spawn: i32,
    states_and_sounds: [17]i32,
    damage: i32,
};
const Thing = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    sector_links: [2]usize,
    angle: u32,
    sprite: i32,
    frame: i32,
    block_links: [2]usize,
    subsector: **Sector,
    floor_z: i32,
    ceiling_z: i32,
    radius: i32,
    height: i32,
    mx: i32,
    my: i32,
    mz: i32,
    valid: i32,
    kind: i32,
    info: *Info,
    tics: i32,
    state: *anyopaque,
    flags: i32,
    health: i32,
    direction: i32,
    move_count: i32,
    target: ?*Thing,
    reaction: i32,
    threshold: i32,
    player: ?*View,

    fn has(self: *const Thing, mask: i32) bool {
        return self.flags & mask != 0;
    }
};
const Hit = extern struct {
    fraction: i32,
    is_line: c_int,
    object: extern union {
        line: *Line,
        thing: *Thing,
    },
};
const Ray = extern struct { x: i32, y: i32, dx: i32, dy: i32 };
const ThingVisitor = *const fn (*Thing) callconv(.c) c_int;
const LineVisitor = *const fn (*Line) callconv(.c) c_int;
const Traverser = *const fn (*Hit) callconv(.c) c_int;

extern fn P_BlockThingsIterator(x: i32, y: i32, visit: ThingVisitor) c_int;
extern fn P_BlockLinesIterator(x: i32, y: i32, visit: LineVisitor) c_int;
extern fn P_PathTraverse(x: i32, y: i32, x2: i32, y2: i32, flags: i32, visit: Traverser) c_int;
extern fn R_PointInSubsector(x: i32, y: i32) **Sector;
extern fn P_PointOnLineSide(x: i32, y: i32, w: *Line) c_int;
extern fn P_BoxOnLineSide(box: *Box, w: *Line) c_int;
extern fn P_LineOpening(w: *Line) void;
extern fn P_UnsetThingPosition(m: *Thing) void;
extern fn P_SetThingPosition(m: *Thing) void;
extern fn P_SetMobjState(m: *Thing, state: i32) c_int;
extern fn P_DamageMobj(m: *Thing, inflictor: ?*Thing, source: ?*Thing, amount: i32) void;
extern fn P_TouchSpecialThing(other: *Thing, m: *Thing) void;
extern fn P_CrossSpecialLine(index: i32, side: i32, m: *Thing) void;
extern fn P_ShootSpecialLine(m: *Thing, w: *Line) void;
extern fn P_UseSpecialLine(m: *Thing, w: *Line, side: i32) c_int;
extern fn P_SpawnPuff(x: i32, y: i32, z: i32) void;
extern fn P_SpawnBlood(x: i32, y: i32, z: i32, amount: i32) void;
extern fn P_SpawnMobj(x: i32, y: i32, z: i32, kind: i32) *Thing;
extern fn P_RemoveMobj(m: *Thing) void;
extern fn P_SubstNullMobj(m: ?*Thing) *Thing;
extern fn P_CheckSight(a: *Thing, b: *Thing) c_int;
extern fn S_StartSound(m: *Thing, id: i32) void;
extern fn P_Random() i32;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;
extern fn P_AproxDistance(x: i32, y: i32) i32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn FixedDiv(a: i32, b: i32) i32;
extern fn M_CheckParmWithArgs(name: [*:0]const u8, n: i32) i32;
extern fn M_StrToInt(s: [*:0]const u8, out: *i32) c_int;
extern var myargv: [*][*:0]const u8;

extern var gamemap: i32;
extern var leveltime: i32;
extern var bmaporgx: i32;
extern var bmaporgy: i32;
extern var validcount: i32;
extern var lines: [*]Line;
extern var opentop: i32;
extern var openbottom: i32;
extern var openrange: i32;
extern var lowfloor: i32;
extern var finecosine: [*]const i32;
extern const finesine: [10240]i32;
extern var trace: Ray;
extern var topslope: i32;
extern var bottomslope: i32;
extern var skyflatnum: i32;

export var tmfloorz: i32 = 0;
export var tmceilingz: i32 = 0;
export var floatok: c_int = 0;
export var ceilingline: ?*Line = null;
export var spechit: [20]*Line = undefined;
export var numspechit: i32 = 0;

const Move = struct {
    actor: *Thing,
    x: i32,
    y: i32,
    flags: i32,
    drop: i32,
    bounds: Box,

    fn overlaps(self: *const Move, other: *Thing) bool {
        const reach = other.radius +% self.actor.radius;
        return other != self.actor and @abs(other.x -% self.x) < reach and @abs(other.y -% self.y) < reach;
    }
};
var move: Move = undefined;
var crush: i32 = 0;
var nofit: i32 = 0;
var magic: i32 = 0;

fn blockX(x: i32) i32 {
    return (x -% bmaporgx) >> block_shift;
}

fn blockY(y: i32) i32 {
    return (y -% bmaporgy) >> block_shift;
}

fn beginMove(m: *Thing, x: i32, y: i32) void {
    const area = R_PointInSubsector(x, y).*;
    move = .{
        .actor = m,
        .x = x,
        .y = y,
        .flags = m.flags,
        .drop = area.floor,
        .bounds = .{
            .left = x -% m.radius,
            .right = x +% m.radius,
            .bottom = y -% m.radius,
            .top = y +% m.radius,
        },
    };
    ceilingline = null;
    tmfloorz = area.floor;
    tmceilingz = area.ceiling;
    validcount +%= 1;
    numspechit = 0;
}

fn place(m: *Thing, x: i32, y: i32) void {
    P_UnsetThingPosition(m);
    m.floor_z = tmfloorz;
    m.ceiling_z = tmceilingz;
    m.x = x;
    m.y = y;
    P_SetThingPosition(m);
}

fn scan(visit: ThingVisitor) bool {
    const right = blockX(move.bounds.right +% margin);
    const bottom = blockY(move.bounds.bottom -% margin);
    const top = blockY(move.bounds.top +% margin);
    var x = blockX(move.bounds.left -% margin);
    while (x <= right) : (x += 1) {
        var y = bottom;
        while (y <= top) : (y += 1) {
            if (P_BlockThingsIterator(x, y, visit) == 0) return false;
        }
    }
    return true;
}

fn stomp(other: *Thing) callconv(.c) c_int {
    if (!other.has(shootable) or !move.overlaps(other)) return 1;
    const m = move.actor;
    if (m.player == null and gamemap != 30) return 0;
    P_DamageMobj(other, m, m, 10000);
    return 1;
}

export fn P_TeleportMove(m: *Thing, x: i32, y: i32) c_int {
    beginMove(m, x, y);
    if (!scan(&stomp)) return 0;
    place(m, x, y);
    return 1;
}

// Simulate the original eight-entry spechit array spilling into DOS memory.
fn overrun(w: *Line) void {
    if (magic == 0) {
        const i = M_CheckParmWithArgs("-spechit", 1);
        if (i > 0) {
            _ = M_StrToInt(myargv[@intCast(i + 1)], &magic);
        } else {
            magic = 0x01c09c98;
        }
    }
    const address = magic +% (w.index() *% 62);
    switch (numspechit) {
        9 => move.bounds.top = address,
        10 => move.bounds.bottom = address,
        11 => move.bounds.left = address,
        12 => move.bounds.right = address,
        13 => crush = address,
        14 => nofit = address,
        else => {},
    }
}

fn checkWall(w: *Line) callconv(.c) c_int {
    const b = move.bounds;
    if (b.right <= w.bounds.left or b.left >= w.bounds.right or
        b.top <= w.bounds.bottom or b.bottom >= w.bounds.top or
        P_BoxOnLineSide(&move.bounds, w) != -1) return 1;
    if (w.back == null) return 0;
    if (!move.actor.has(missile)) {
        if (w.flags & 1 != 0) return 0;
        if (move.actor.player == null and w.flags & 2 != 0) return 0;
    }
    P_LineOpening(w);
    if (opentop < tmceilingz) {
        ceilingline = w;
        tmceilingz = opentop;
    }
    tmfloorz = @max(tmfloorz, openbottom);
    move.drop = @min(move.drop, lowfloor);
    if (w.special != 0) {
        spechit[@intCast(numspechit)] = w;
        numspechit += 1;
        if (numspechit > 8) overrun(w);
    }
    return 1;
}

fn sameSpecies(a: i32, b: i32) bool {
    return a == b or (a == knight and b == bruiser) or (a == bruiser and b == knight);
}

fn checkThing(other: *Thing) callconv(.c) c_int {
    if (!other.has(solid | special | shootable) or !move.overlaps(other)) return 1;
    const m = move.actor;
    if (m.has(skull_fly)) {
        const amount = (1 + @mod(P_Random(), 8)) * m.info.damage;
        P_DamageMobj(other, m, m, amount);
        m.flags &= ~@as(i32, skull_fly);
        m.mx = 0;
        m.my = 0;
        m.mz = 0;
        _ = P_SetMobjState(m, m.info.spawn);
        return 0;
    }
    const blocked = other.has(solid);
    if (m.has(missile)) {
        if (m.z > other.z +% other.height or m.z +% m.height < other.z) return 1;
        if (m.target) |owner| {
            if (owner == other) return 1;
            if (other.kind != player_kind and sameSpecies(owner.kind, other.kind)) return 0;
        }
        if (other.has(shootable)) {
            const amount = (1 + @mod(P_Random(), 8)) * m.info.damage;
            P_DamageMobj(other, m, m.target, amount);
            return 0;
        }
    } else if (other.has(special) and move.flags & pickup != 0) {
        P_TouchSpecialThing(other, m);
    }
    return @intFromBool(!blocked);
}

export fn P_CheckPosition(m: *Thing, x: i32, y: i32) c_int {
    beginMove(m, x, y);
    if (move.flags & noclip != 0) return 1;
    if (!scan(&checkThing)) return 0;
    const right = blockX(move.bounds.right);
    const bottom = blockY(move.bounds.bottom);
    const top = blockY(move.bounds.top);
    var bx = blockX(move.bounds.left);
    while (bx <= right) : (bx += 1) {
        var by = bottom;
        while (by <= top) : (by += 1) {
            if (P_BlockLinesIterator(bx, by, &checkWall) == 0) return 0;
        }
    }
    return 1;
}

export fn P_TryMove(m: *Thing, x: i32, y: i32) c_int {
    floatok = 0;
    if (P_CheckPosition(m, x, y) == 0) return 0;
    if (!m.has(noclip)) {
        if (tmceilingz -% tmfloorz < m.height) return 0;
        floatok = 1;
        if (!m.has(teleport) and (tmceilingz -% m.z < m.height or tmfloorz -% m.z > step)) return 0;
        if (!m.has(drop_off | floating) and tmfloorz -% move.drop > step) return 0;
    }
    const old_x = m.x;
    const old_y = m.y;
    place(m, x, y);
    if (!m.has(teleport | noclip)) {
        while (numspechit > 0) {
            numspechit -= 1;
            const w = spechit[@intCast(numspechit)];
            const before = P_PointOnLineSide(old_x, old_y, w);
            if (before != P_PointOnLineSide(m.x, m.y, w) and w.special != 0)
                P_CrossSpecialLine(w.index(), before, m);
        }
        numspechit = -1;
    }
    return 1;
}

export fn P_ThingHeightClip(m: *Thing) c_int {
    const on_floor = m.z == m.floor_z;
    _ = P_CheckPosition(m, m.x, m.y);
    m.floor_z = tmfloorz;
    m.ceiling_z = tmceilingz;
    if (on_floor) {
        m.z = m.floor_z;
    } else if (m.z +% m.height > m.ceiling_z) {
        m.z = m.ceiling_z -% m.height;
    }
    return @intFromBool(m.ceiling_z -% m.floor_z >= m.height);
}

const Slide = struct {
    actor: *Thing,
    wall: ?*Line = null,
    nearest: i32 = unit + 1,

    fn probe(self: *const Slide, x: i32, y: i32) void {
        _ = P_PathTraverse(x, y, x +% self.actor.mx, y +% self.actor.my, 1, &slideHit);
    }
};
var slide: Slide = undefined;

fn slideHit(hit: *Hit) callconv(.c) c_int {
    const w = hit.object.line;
    const m = slide.actor;
    if (w.flags & two_sided == 0) {
        if (P_PointOnLineSide(m.x, m.y, w) != 0) return 1;
    } else {
        P_LineOpening(w);
        if (openrange >= m.height and opentop -% m.z >= m.height and openbottom -% m.z <= step)
            return 1;
    }
    if (hit.fraction < slide.nearest) {
        slide.nearest = hit.fraction;
        slide.wall = w;
    }
    return 0;
}

fn project(m: *Thing, w: *Line, dx: i32, dy: i32) void {
    switch (w.slope) {
        0 => {
            m.mx = dx;
            m.my = 0;
        },
        1 => {
            m.mx = 0;
            m.my = dy;
        },
        else => {
            var along = R_PointToAngle2(0, 0, w.dx, w.dy);
            if (P_PointOnLineSide(m.x, m.y, w) == 1) along +%= half_turn;
            var delta = R_PointToAngle2(0, 0, dx, dy) -% along;
            if (delta > half_turn) delta +%= half_turn;
            const length = FixedMul(P_AproxDistance(dx, dy), finecosine[delta >> fine_shift]);
            m.mx = FixedMul(length, finecosine[along >> fine_shift]);
            m.my = FixedMul(length, finesine[along >> fine_shift]);
        },
    }
}

export fn P_SlideMove(m: *Thing) void {
    for (0..2) |_| {
        const rx = if (m.mx > 0) m.radius else -m.radius;
        const ry = if (m.my > 0) m.radius else -m.radius;
        slide = .{ .actor = m };
        slide.probe(m.x +% rx, m.y +% ry);
        slide.probe(m.x -% rx, m.y +% ry);
        slide.probe(m.x +% rx, m.y -% ry);
        const wall = slide.wall orelse break;

        const advance = slide.nearest -% 0x800;
        if (advance > 0) {
            const x = m.x +% FixedMul(m.mx, advance);
            const y = m.y +% FixedMul(m.my, advance);
            if (P_TryMove(m, x, y) == 0) break;
        }
        const rest = @min(unit, unit -% slide.nearest);
        if (rest <= 0) return;
        project(m, wall, FixedMul(m.mx, rest), FixedMul(m.my, rest));
        if (P_TryMove(m, m.x +% m.mx, m.y +% m.my) != 0) return;
    }
    if (P_TryMove(m, m.x, m.y +% m.my) == 0)
        _ = P_TryMove(m, m.x +% m.mx, m.y);
}

export var linetarget: ?*Thing = null;
export var attackrange: i32 = 0;
var shooter: *Thing = undefined;
var shoot_z: i32 = 0;
var aim: i32 = 0;
var power: i32 = 0;

fn aimHit(hit: *Hit) callconv(.c) c_int {
    const dist = FixedMul(attackrange, hit.fraction);
    if (hit.is_line != 0) {
        const w = hit.object.line;
        if (w.flags & two_sided == 0) return 0;
        P_LineOpening(w);
        if (openbottom >= opentop) return 0;
        if (w.floorChanges()) bottomslope = @max(bottomslope, FixedDiv(openbottom -% shoot_z, dist));
        if (w.ceilingChanges()) topslope = @min(topslope, FixedDiv(opentop -% shoot_z, dist));
        return @intFromBool(topslope > bottomslope);
    }
    const m = hit.object.thing;
    if (m == shooter or !m.has(shootable)) return 1;
    const top = FixedDiv(m.z +% m.height -% shoot_z, dist);
    if (top < bottomslope) return 1;
    const bottom = FixedDiv(m.z -% shoot_z, dist);
    if (bottom > topslope) return 1;
    aim = @divTrunc(@min(top, topslope) +% @max(bottom, bottomslope), 2);
    linetarget = m;
    return 0;
}

fn passes(w: *Line, dist: i32) bool {
    if (w.flags & two_sided == 0) return false;
    P_LineOpening(w);
    if (w.floorChanges() and FixedDiv(openbottom -% shoot_z, dist) > aim) return false;
    if (w.ceilingChanges() and FixedDiv(opentop -% shoot_z, dist) < aim) return false;
    return true;
}

fn shootHit(hit: *Hit) callconv(.c) c_int {
    const dist = FixedMul(attackrange, hit.fraction);
    if (hit.is_line != 0) {
        const w = hit.object.line;
        if (w.special != 0) P_ShootSpecialLine(shooter, w);
        if (passes(w, dist)) return 1;
    } else {
        const m = hit.object.thing;
        if (m == shooter or !m.has(shootable)) return 1;
        if (FixedDiv(m.z +% m.height -% shoot_z, dist) < aim) return 1;
        if (FixedDiv(m.z -% shoot_z, dist) > aim) return 1;
    }

    const setback: i32 = if (hit.is_line != 0) 4 else 10;
    const frac = hit.fraction -% FixedDiv(setback * unit, attackrange);
    const x = trace.x +% FixedMul(trace.dx, frac);
    const y = trace.y +% FixedMul(trace.dy, frac);
    const z = shoot_z +% FixedMul(aim, FixedMul(frac, attackrange));
    if (hit.is_line != 0) {
        const w = hit.object.line;
        if (w.front.ceiling_pic == skyflatnum) {
            if (z > w.front.ceiling) return 0;
            if (w.back) |back| {
                if (back.ceiling_pic == skyflatnum) return 0;
            }
        }
        P_SpawnPuff(x, y, z);
    } else {
        const m = hit.object.thing;
        if (m.has(no_blood)) {
            P_SpawnPuff(x, y, z);
        } else {
            P_SpawnBlood(x, y, z, power);
        }
        if (power != 0) P_DamageMobj(m, shooter, shooter, power);
    }
    return 0;
}

fn fire(m: *Thing, direction: u32, reach: i32, visit: Traverser) void {
    const a = direction >> fine_shift;
    shooter = m;
    shoot_z = m.z +% (m.height >> 1) +% (8 * unit);
    attackrange = reach;
    const x = m.x +% ((reach >> 16) *% finecosine[a]);
    const y = m.y +% ((reach >> 16) *% finesine[a]);
    _ = P_PathTraverse(m.x, m.y, x, y, 3, visit);
}

export fn P_AimLineAttack(m: ?*Thing, direction: u32, reach: i32) i32 {
    topslope = 100 * unit / 160;
    bottomslope = -topslope;
    linetarget = null;
    fire(P_SubstNullMobj(m), direction, reach, &aimHit);
    return if (linetarget != null) aim else 0;
}

export fn P_LineAttack(m: *Thing, direction: u32, reach: i32, slope: i32, amount: i32) void {
    aim = slope;
    power = amount;
    fire(m, direction, reach, &shootHit);
}

var user: *Thing = undefined;

fn useHit(hit: *Hit) callconv(.c) c_int {
    const w = hit.object.line;
    if (w.special == 0) {
        P_LineOpening(w);
        if (openrange > 0) return 1;
        S_StartSound(user, no_way);
    } else {
        _ = P_UseSpecialLine(user, w, P_PointOnLineSide(user.x, user.y, w));
    }
    return 0;
}

export fn P_UseLines(player: **Thing) void {
    user = player.*;
    const a = user.angle >> fine_shift;
    const x = user.x +% (64 *% finecosine[a]);
    const y = user.y +% (64 *% finesine[a]);
    _ = P_PathTraverse(user.x, user.y, x, y, 1, &useHit);
}

const Blast = struct {
    spot: *Thing,
    owner: ?*Thing,
    power: i32,
};
var blast: Blast = undefined;

fn blastHit(m: *Thing) callconv(.c) c_int {
    if (!m.has(shootable) or m.kind == cyborg or m.kind == spider) return 1;
    const dx = @abs(m.x -% blast.spot.x);
    const dy = @abs(m.y -% blast.spot.y);
    const d: i32 = @bitCast(@max(dx, dy));
    const dist = @max(0, (d -% m.radius) >> 16);
    if (dist < blast.power and P_CheckSight(m, blast.spot) != 0)
        P_DamageMobj(m, blast.spot, blast.owner, blast.power - dist);
    return 1;
}

export fn P_RadiusAttack(spot: *Thing, owner: ?*Thing, amount: i32) void {
    const reach = amount << 16;
    const left = blockX(spot.x -% reach);
    const right = blockX(spot.x +% reach);
    const top = blockY(spot.y +% reach);
    blast = .{ .spot = spot, .owner = owner, .power = amount };
    var y = blockY(spot.y -% reach);
    while (y <= top) : (y += 1) {
        var x = left;
        while (x <= right) : (x += 1) {
            _ = P_BlockThingsIterator(x, y, &blastHit);
        }
    }
}

fn scatter() i32 {
    const first = P_Random();
    return (first - P_Random()) << 12;
}

fn changeHit(m: *Thing) callconv(.c) c_int {
    if (P_ThingHeightClip(m) != 0) return 1;
    if (m.health <= 0) {
        _ = P_SetMobjState(m, gibs);
        m.flags &= ~@as(i32, solid);
        m.height = 0;
        m.radius = 0;
    } else if (m.has(dropped)) {
        P_RemoveMobj(m);
    } else if (m.has(shootable)) {
        nofit = 1;
        if (crush != 0 and leveltime & 3 == 0) {
            P_DamageMobj(m, null, null, 10);
            const spray = P_SpawnMobj(m.x, m.y, m.z +% @divTrunc(m.height, 2), blood);
            spray.mx = scatter();
            spray.my = scatter();
        }
    }
    return 1;
}

export fn P_ChangeSector(area: *Sector, crunch: c_int) c_int {
    nofit = 0;
    crush = crunch;
    var x = area.blocks.left;
    while (x <= area.blocks.right) : (x += 1) {
        var y = area.blocks.bottom;
        while (y <= area.blocks.top) : (y += 1) {
            _ = P_BlockThingsIterator(x, y, &changeHit);
        }
    }
    return nofit;
}

// p_telept. A blocked first destination ends the search.
const Command = extern struct {
    forward: i8,
    side: i8,
    turn: i16,
    chat: u8,
    buttons: u8,
    check: u8,
    buttons2: u8,
    inventory: i32,
    look: u8,
    item: u8,
};
const View = extern struct {
    owner: *Thing,
    state: i32,
    cmd: Command,
    z: i32,
    height: i32,
    delta: i32,
    bob: i32,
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
    message: ?[*:0]const u8,
    damage: i32,
    bonus: i32,
    attacker: ?*Thing,
    extra: i32,
    light: i32,
};
const Node = extern struct {
    prev: *Node,
    next: *Node,
    action: usize,
};
extern var thinkercap: Node;
extern var sectors: [*]Sector;
extern var gameversion: c_int;
extern fn P_MobjThinker(m: *Thing) void;
extern fn P_FindSectorFromLineTag(w: *Line, after: i32) i32;
const final_doom = 7;
const destination = 41;
const teleport_fog = 39;
const teleport_sound = 35;

fn fog(x: i32, y: i32, z: i32) void {
    S_StartSound(P_SpawnMobj(x, y, z, teleport_fog), teleport_sound);
}

fn arrive(m: *Thing, dest: *Thing) c_int {
    const x = m.x;
    const y = m.y;
    const z = m.z;
    if (P_TeleportMove(m, dest.x, dest.y) == 0) return 0;
    if (gameversion != final_doom) m.z = m.floor_z;
    if (m.player) |p| p.z = m.z +% p.height;
    fog(x, y, z);
    const a = dest.angle >> fine_shift;
    fog(dest.x +% (20 *% finecosine[a]), dest.y +% (20 *% finesine[a]), m.z);
    if (m.player != null) m.reaction = 18;
    m.angle = dest.angle;
    m.mx = 0;
    m.my = 0;
    m.mz = 0;
    return 1;
}

export fn EV_Teleport(w: *Line, from: c_int, m: *Thing) c_int {
    if (m.has(missile) or from == 1) return 0;
    var i = P_FindSectorFromLineTag(w, -1);
    while (i >= 0) : (i = P_FindSectorFromLineTag(w, i)) {
        var t = thinkercap.next;
        while (t != &thinkercap) : (t = t.next) {
            if (t.action != @intFromPtr(&P_MobjThinker)) continue;
            const dest: *Thing = @ptrCast(t);
            if (dest.kind == destination and dest.subsector.* == &sectors[@intCast(i)])
                return arrive(m, dest);
        }
    }
    return 0;
}

// Player input, camera and power timers.
const Animation = extern struct {
    sprite: i32,
    frame: i32,
    tics: i32,
    action: usize,
    next: i32,
    args: [2]i32,
};
extern var states: [967]Animation;
extern var gamemode: c_int;
extern fn P_MovePsprites(p: *View) void;
extern fn P_PlayerInSpecialSector(p: *View) void;
export var onground: c_int = 0;

const eye = 41 * unit;
const quarter_turn: u32 = 0x40000000;
const five_degrees: u32 = quarter_turn / 18;
const idle = 149;
const run = 150;
const just_attacked = 128;
const shadow = 0x40000;
const use_button = 2;
const change = 4;

export fn P_Thrust(p: *View, dir: u32, amount: i32) void {
    const a = dir >> fine_shift;
    p.owner.mx +%= FixedMul(amount, finecosine[a]);
    p.owner.my +%= FixedMul(amount, finesine[a]);
}

export fn P_CalcHeight(p: *View) void {
    const m = p.owner;
    const speed = FixedMul(m.mx, m.mx) +% FixedMul(m.my, m.my);
    p.bob = @min(speed >> 2, 16 * unit);
    if (p.cheats & 4 != 0 or onground == 0) {
        p.z = m.z +% p.height;
        return;
    }
    const a: usize = @intCast((409 *% leveltime) & 8191);
    const swing = FixedMul(@divTrunc(p.bob, 2), finesine[a]);
    if (p.state == 0) {
        p.height +%= p.delta;
        if (p.height > eye) {
            p.height = eye;
            p.delta = 0;
        }
        if (p.height < eye / 2) {
            p.height = eye / 2;
            if (p.delta <= 0) p.delta = 1;
        }
        if (p.delta != 0) {
            p.delta +%= unit / 4;
            if (p.delta == 0) p.delta = 1;
        }
    }
    p.z = @min(m.z +% p.height +% swing, m.ceiling_z -% 4 * unit);
}

export fn P_MovePlayer(p: *View) void {
    const m = p.owner;
    const turn: u32 = @bitCast(@as(i32, p.cmd.turn));
    m.angle +%= turn << 16;
    onground = @intFromBool(m.z <= m.floor_z);
    if (onground != 0) {
        if (p.cmd.forward != 0) P_Thrust(p, m.angle, @as(i32, p.cmd.forward) * 2048);
        if (p.cmd.side != 0) P_Thrust(p, m.angle -% quarter_turn, @as(i32, p.cmd.side) * 2048);
    }
    if ((p.cmd.forward != 0 or p.cmd.side != 0) and m.state == @as(*anyopaque, &states[idle])) {
        _ = P_SetMobjState(m, run);
    }
}

export fn P_DeathThink(p: *View) void {
    P_MovePsprites(p);
    const m = p.owner;
    p.height = @max(6 * unit, p.height -% unit);
    p.delta = 0;
    onground = @intFromBool(m.z <= m.floor_z);
    P_CalcHeight(p);
    var fade = true;
    if (p.attacker) |enemy| {
        if (enemy != m) {
            const facing = R_PointToAngle2(m.x, m.y, enemy.x, enemy.y);
            const delta = facing -% m.angle;
            if (delta < five_degrees or delta > 0 -% five_degrees) {
                m.angle = facing;
            } else {
                fade = false;
                m.angle +%= if (delta < half_turn) five_degrees else 0 -% five_degrees;
            }
        }
    }
    if (fade and p.damage != 0) p.damage -= 1;
    if (p.cmd.buttons & use_button != 0) p.state = 2;
}

const fist = 0;
const shotgun = 2;
const plasma = 5;
const bfg = 6;
const saw = 7;
const double_gun = 8;

fn selectWeapon(p: *View) void {
    const key = (p.cmd.buttons >> 3) & 7;
    const weapon: i32 = switch (key) {
        fist => if (p.owned[saw] != 0 and !(p.ready == saw and p.powers[1] != 0)) saw else fist,
        shotgun => if (gamemode == 2 and p.owned[double_gun] != 0 and p.ready != double_gun)
            double_gun
        else
            shotgun,
        plasma, bfg => if (gamemode == 0) return else key,
        else => key,
    };
    if (p.owned[@intCast(weapon)] != 0 and p.ready != weapon) p.pending = weapon;
}

fn countDown(n: *i32) void {
    if (n.* != 0) n.* -%= 1;
}

fn fadePowers(p: *View) void {
    if (p.powers[1] != 0) p.powers[1] +%= 1;
    countDown(&p.powers[0]);
    if (p.powers[2] != 0) {
        p.powers[2] -= 1;
        if (p.powers[2] == 0) p.owner.flags &= ~@as(i32, shadow);
    }
    countDown(&p.powers[5]);
    countDown(&p.powers[3]);
    countDown(&p.damage);
    countDown(&p.bonus);
    const invulnerable = p.powers[0] != 0;
    const remaining = if (invulnerable) p.powers[0] else p.powers[5];
    p.light = if (remaining > 128 or remaining & 8 != 0)
        (if (invulnerable) @as(i32, 32) else 1)
    else
        0;
}

export fn P_PlayerThink(p: *View) void {
    const m = p.owner;
    if (p.cheats & 1 != 0) {
        m.flags |= noclip;
    } else {
        m.flags &= ~@as(i32, noclip);
    }
    if (m.has(just_attacked)) {
        p.cmd.turn = 0;
        p.cmd.forward = 100;
        p.cmd.side = 0;
        m.flags &= ~@as(i32, just_attacked);
    }
    if (p.state == 1) return P_DeathThink(p);
    if (m.reaction != 0) {
        m.reaction -= 1;
    } else {
        P_MovePlayer(p);
    }
    P_CalcHeight(p);
    if (m.subsector.*.special != 0) P_PlayerInSpecialSector(p);
    if (p.cmd.buttons & 128 != 0) p.cmd.buttons = 0;
    if (p.cmd.buttons & change != 0) selectWeapon(p);
    if (p.cmd.buttons & use_button != 0) {
        if (p.used == 0) {
            P_UseLines(&p.owner);
            p.used = 1;
        }
    } else {
        p.used = 0;
    }
    P_MovePsprites(p);
    fadePowers(p);
}
