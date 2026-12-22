// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const block_shift = 23;
const no_sector = 8;
const no_blockmap = 16;
const infinity = 0x7fffffff;

const Vertex = extern struct { x: i32, y: i32 };
const Box = extern struct { top: i32, bottom: i32, left: i32, right: i32 };
const Ray = extern struct { x: i32, y: i32, dx: i32, dy: i32 };
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    attributes: [5]i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: ?*Actor,
};
const Line = extern struct {
    a: *Vertex,
    b: *Vertex,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    sides: [2]i16,
    bounds: Box,
    slope: c_int,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
    data: ?*anyopaque,
};
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    snext: ?*Actor,
    sprev: ?*Actor,
    angle: u32,
    sprite: i32,
    frame: i32,
    bnext: ?*Actor,
    bprev: ?*Actor,
    leaf: **Sector,
    floor: i32,
    ceiling: i32,
    radius: i32,
    motion: [6]i32,
    info: usize,
    tics: i32,
    state: usize,
    flags: i32,
};
const Hit = extern struct { frac: i32 = 0, wall: c_int = 0, object: ?*anyopaque = null };
const VisitLine = *const fn (*Line) callconv(.c) c_int;
const VisitActor = *const fn (*Actor) callconv(.c) c_int;
const VisitHit = *const fn (*Hit) callconv(.c) c_int;

extern fn FixedMul(a: i32, b: i32) i32;
extern fn FixedDiv(a: i32, b: i32) i32;
extern fn R_PointInSubsector(x: i32, y: i32) **Sector;
extern var bmaporgx: i32;
extern var bmaporgy: i32;
extern var bmapwidth: i32;
extern var bmapheight: i32;
extern var blocklinks: [*]?*Actor;
extern var blockmap: [*]i16;
extern var blockmaplump: [*]i16;
extern var lines: [*]Line;
extern var validcount: i32;
extern var bulletslope: i32;
extern var playerstarts: [20]i16;

export var opentop: i32 = 0;
export var openbottom: i32 = 0;
export var openrange: i32 = 0;
export var lowfloor: i32 = 0;
export var trace = Ray{ .x = 0, .y = 0, .dx = 0, .dy = 0 };
export var intercepts: [189]Hit = @splat(.{});
export var intercept_p: ?[*]Hit = null;
export var earlyout: c_int = 0;
export var ptflags: c_int = 0;

fn magnitude(x: i32) i32 {
    return if (x < 0) -%x else x;
}

export fn P_AproxDistance(dx: i32, dy: i32) i32 {
    const x = magnitude(dx);
    const y = magnitude(dy);
    return x +% y -% (@min(x, y) >> 1);
}

fn wallRay(w: *Line) Ray {
    return .{ .x = w.a.x, .y = w.a.y, .dx = w.dx, .dy = w.dy };
}

export fn P_MakeDivline(w: *Line, d: *Ray) void {
    d.* = wallRay(w);
}

fn side(x: i32, y: i32, d: Ray, partition: bool) c_int {
    if (d.dx == 0) return @intFromBool(if (x <= d.x) d.dy > 0 else d.dy < 0);
    if (d.dy == 0) return @intFromBool(if (y <= d.y) d.dx < 0 else d.dx > 0);
    const a = x -% d.x;
    const b = y -% d.y;
    if (!partition) return @intFromBool(FixedMul(b, d.dx >> 16) >= FixedMul(d.dy >> 16, a));
    if ((d.dy ^ d.dx ^ a ^ b) < 0) return @intFromBool((d.dy ^ a) < 0);
    return @intFromBool(FixedMul(b >> 8, d.dx >> 8) >= FixedMul(d.dy >> 8, a >> 8));
}

export fn P_PointOnLineSide(x: i32, y: i32, w: *Line) c_int {
    return side(x, y, wallRay(w), false);
}

export fn P_PointOnDivlineSide(x: i32, y: i32, d: *Ray) c_int {
    return side(x, y, d.*, true);
}

export fn P_BoxOnLineSide(b: *Box, w: *Line) c_int {
    const pair: [2]i32 = switch (w.slope) {
        0 => .{ @intFromBool((b.top > w.a.y) != (w.dx < 0)), @intFromBool((b.bottom > w.a.y) != (w.dx < 0)) },
        1 => .{ @intFromBool((b.right < w.a.x) != (w.dy < 0)), @intFromBool((b.left < w.a.x) != (w.dy < 0)) },
        2 => .{ P_PointOnLineSide(b.left, b.top, w), P_PointOnLineSide(b.right, b.bottom, w) },
        3 => .{ P_PointOnLineSide(b.right, b.top, w), P_PointOnLineSide(b.left, b.bottom, w) },
        else => return 0,
    };
    return if (pair[0] == pair[1]) pair[0] else -1;
}

export fn P_InterceptVector(path: *Ray, edge: *Ray) i32 {
    const den = FixedMul(edge.dy >> 8, path.dx) -% FixedMul(edge.dx >> 8, path.dy);
    if (den == 0) return 0;
    const num = FixedMul((edge.x -% path.x) >> 8, edge.dy) +% FixedMul((path.y -% edge.y) >> 8, edge.dx);
    return FixedDiv(num, den);
}

export fn P_LineOpening(w: *Line) void {
    if (w.sides[1] == -1) {
        openrange = 0;
        return;
    }
    const a = w.front;
    const b = w.back.?;
    opentop = @min(a.ceiling, b.ceiling);
    openbottom = @max(a.floor, b.floor);
    lowfloor = @min(a.floor, b.floor);
    openrange = opentop -% openbottom;
}

fn block(x: i32, y: i32) ?usize {
    if (x < 0 or y < 0 or x >= bmapwidth or y >= bmapheight) return null;
    return @intCast(y * bmapwidth + x);
}

fn location(a: *Actor) ?usize {
    return block((a.x -% bmaporgx) >> block_shift, (a.y -% bmaporgy) >> block_shift);
}

export fn P_UnsetThingPosition(a: *Actor) void {
    if (a.flags & no_sector == 0) {
        if (a.snext) |next| next.sprev = a.sprev;
        if (a.sprev) |prev| {
            prev.snext = a.snext;
        } else {
            a.leaf.*.things = a.snext;
        }
    }
    if (a.flags & no_blockmap == 0) {
        if (a.bnext) |next| next.bprev = a.bprev;
        if (a.bprev) |prev| {
            prev.bnext = a.bnext;
        } else if (location(a)) |i| {
            blocklinks[i] = a.bnext;
        }
    }
}

export fn P_SetThingPosition(a: *Actor) void {
    a.leaf = R_PointInSubsector(a.x, a.y);
    if (a.flags & no_sector == 0) {
        const s = a.leaf.*;
        a.sprev = null;
        a.snext = s.things;
        if (a.snext) |next| next.sprev = a;
        s.things = a;
    }
    if (a.flags & no_blockmap == 0) {
        a.bprev = null;
        a.bnext = null;
        const i = location(a) orelse return;
        a.bnext = blocklinks[i];
        if (a.bnext) |next| next.bprev = a;
        blocklinks[i] = a;
    }
}

export fn P_BlockLinesIterator(x: i32, y: i32, visit: VisitLine) c_int {
    const i = block(x, y) orelse return 1;
    var j: usize = @intCast(blockmap[i]);
    while (blockmaplump[j] != -1) : (j += 1) {
        const w = &lines[@intCast(blockmaplump[j])];
        if (w.valid == validcount) continue;
        w.valid = validcount;
        if (visit(w) == 0) return 0;
    }
    return 1;
}

export fn P_BlockThingsIterator(x: i32, y: i32, visit: VisitActor) c_int {
    const i = block(x, y) orelse return 1;
    var next = blocklinks[i];
    while (next) |a| {
        if (visit(a) == 0) return 0;
        next = a.bnext;
    }
    return 1;
}

// Map DOS word offsets to the variables affected by long traces.
fn legacyWord(index: usize, value: i32) void {
    switch (index) {
        3 => lowfloor = value,
        4 => openbottom = value,
        5 => opentop = value,
        6 => openrange = value,
        40 => bulletslope = value,
        44...53 => {
            const i = (index - 44) * 2;
            playerstarts[i] = @truncate(value);
            playerstarts[i + 1] = @truncate(value >> 16);
        },
        55 => bmapwidth = value,
        57 => bmaporgx = value,
        58 => bmaporgy = value,
        60 => bmapheight = value,
        else => {},
    }
}

fn count() usize {
    return (@intFromPtr(intercept_p.?) - @intFromPtr(&intercepts)) / @sizeOf(Hit);
}

fn record(frac: i32, wall: c_int, object: *anyopaque) c_int {
    if (frac < 0) return 1;
    const i = count();
    if (i >= intercepts.len) return 0;
    intercepts[i] = .{ .frac = frac, .wall = wall, .object = object };
    if (i > 128) {
        const pos = (i - 129) * 3;
        legacyWord(pos, frac);
        legacyWord(pos + 1, wall);
        legacyWord(pos + 2, @bitCast(@as(u32, @truncate(@intFromPtr(object)))));
    }
    intercept_p = intercept_p.? + 1;
    return 1;
}

export fn PIT_AddLineIntercepts(w: *Line) c_int {
    const large = trace.dx > 16 * unit or trace.dx < -16 * unit or
        trace.dy > 16 * unit or trace.dy < -16 * unit;
    if (large) {
        if (side(w.a.x, w.a.y, trace, true) == side(w.b.x, w.b.y, trace, true)) return 1;
    } else {
        const start = P_PointOnLineSide(trace.x, trace.y, w);
        if (start == P_PointOnLineSide(trace.x +% trace.dx, trace.y +% trace.dy, w)) return 1;
    }
    var edge = wallRay(w);
    const frac = P_InterceptVector(&trace, &edge);
    if (earlyout != 0 and frac >= 0 and frac < unit and w.back == null) return 0;
    return record(frac, 1, w);
}

export fn PIT_AddThingIntercepts(a: *Actor) c_int {
    const r = a.radius;
    const h = if ((trace.dx ^ trace.dy) > 0) r else -r;
    var edge = Ray{ .x = a.x -% r, .y = a.y +% h, .dx = 2 * r, .dy = -2 * h };
    if (side(edge.x, edge.y, trace, true) == side(a.x +% r, a.y -% h, trace, true)) return 1;
    return record(P_InterceptVector(&trace, &edge), 0, a);
}

export fn P_TraverseIntercepts(visit: VisitHit, limit: i32) c_int {
    const hits = intercepts[0..count()];
    for (0..hits.len) |_| {
        var best: i32 = infinity;
        var chosen: ?*Hit = null;
        for (hits) |*hit| {
            if (hit.frac >= best) continue;
            best = hit.frac;
            chosen = hit;
        }
        if (best > limit) return 1;
        const hit = chosen orelse return 1;
        if (visit(hit) == 0) return 0;
        hit.frac = infinity;
    }
    return 1;
}

const Axis = struct {
    step: i32,
    crossing: i32,
    delta: i32,

    fn init(x: i32, y: i32, end: i32, dy: i32) Axis {
        const first = x >> block_shift;
        const last = end >> block_shift;
        var partial: i32 = unit;
        var step: i32 = 0;
        var delta: i32 = 256 * unit;
        if (first != last) {
            partial = (x >> 7) & (unit - 1);
            step = if (last > first) 1 else -1;
            if (step == 1) partial = unit - partial;
            delta = FixedDiv(dy, magnitude(end -% x));
        }
        return .{ .step = step, .crossing = (y >> 7) +% FixedMul(partial, delta), .delta = delta };
    }

    fn advance(self: *Axis, cell: *i32) void {
        self.crossing +%= self.delta;
        cell.* += self.step;
    }
};

export fn P_PathTraverse(x1: i32, y1: i32, x2: i32, y2: i32, flags: c_int, visit: VisitHit) c_int {
    earlyout = flags & 4;
    validcount +%= 1;
    intercept_p = &intercepts;
    var x = x1 -% bmaporgx;
    var y = y1 -% bmaporgy;
    if (x & (128 * unit - 1) == 0) x +%= unit;
    if (y & (128 * unit - 1) == 0) y +%= unit;
    const endx = x2 -% bmaporgx;
    const endy = y2 -% bmaporgy;
    trace = .{ .x = x +% bmaporgx, .y = y +% bmaporgy, .dx = endx -% x, .dy = endy -% y };
    var across = Axis.init(x, y, endx, trace.dy);
    var down = Axis.init(y, x, endy, trace.dx);
    var cx = x >> block_shift;
    var cy = y >> block_shift;
    for (0..64) |_| {
        if (flags & 1 != 0 and P_BlockLinesIterator(cx, cy, &PIT_AddLineIntercepts) == 0) return 0;
        if (flags & 2 != 0 and P_BlockThingsIterator(cx, cy, &PIT_AddThingIntercepts) == 0) return 0;
        if (cx == endx >> block_shift and cy == endy >> block_shift) break;
        if (across.crossing >> 16 == cy) {
            across.advance(&cx);
        } else if (down.crossing >> 16 == cx) {
            down.advance(&cy);
        }
    }
    return P_TraverseIntercepts(visit, unit);
}
