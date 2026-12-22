// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const leaf_bit = 0x8000;
const two_sided = 4;

const Ray = extern struct {
    x: i32,
    y: i32,
    dx: i32,
    dy: i32,
};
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
    things: usize,
    action: usize,
    count: i32,
    walls: usize,

    fn index(self: *const Sector) usize {
        return (@intFromPtr(self) - @intFromPtr(sectors)) / @sizeOf(Sector);
    }
};
const Leaf = extern struct {
    area: *Sector,
    count: i16,
    first: i16,
};
const Thing = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    view: [3]i32,
    blocks: [2]usize,
    sub: *Leaf,
    floor: i32,
    ceiling: i32,
    radius: i32,
    height: i32,
};
const Vertex = extern struct { x: i32, y: i32 };
const Line = extern struct {
    a: *Vertex,
    b: *Vertex,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    sides: [2]i16,
    bounds: [4]i32,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
};
const Branch = extern struct {
    plane: Ray,
    bounds: [8]i32,
    children: [2]u16,
};

const Segment = extern struct {
    vertices: [2]*Vertex,
    offset: i32,
    angle: u32,
    side: *anyopaque,
    wall: *Line,
    front: *Sector,
    back: ?*Sector,

    fn clear(self: *const Segment) bool {
        const w = self.wall;
        if (w.valid == validcount) return true;
        w.valid = validcount;
        const a = w.a;
        const b = w.b;
        if (P_DivlineSide(a.x, a.y, &strace) == P_DivlineSide(b.x, b.y, &strace)) return true;
        const wall = Ray{ .x = a.x, .y = a.y, .dx = b.x -% a.x, .dy = b.y -% a.y };
        if (P_DivlineSide(strace.x, strace.y, &wall) == P_DivlineSide(t2x, t2y, &wall)) return true;
        if (w.back == null or w.flags & two_sided == 0) return false;
        const front = self.front;
        const back = self.back orelse return false;
        if (front.floor == back.floor and front.ceiling == back.ceiling) return true;
        const top = @min(front.ceiling, back.ceiling);
        const bottom = @max(front.floor, back.floor);
        if (bottom >= top) return false;
        const frac = P_InterceptVector2(&strace, &wall);
        if (front.floor != back.floor)
            bottomslope = @max(bottomslope, FixedDiv(bottom -% sightzstart, frac));
        if (front.ceiling != back.ceiling)
            topslope = @min(topslope, FixedDiv(top -% sightzstart, frac));
        return topslope > bottomslope;
    }
};

extern var sectors: [*]Sector;
extern var subsectors: [*]Leaf;
extern var segs: [*]Segment;
extern var nodes: [*]Branch;
extern var numsectors: i32;
extern var numnodes: i32;
extern var validcount: i32;
extern var rejectmatrix: [*]u8;
extern fn FixedMul(x: i32, y: i32) i32;
extern fn FixedDiv(x: i32, y: i32) i32;

export var strace: Ray = undefined;
export var sightzstart: i32 = 0;
export var topslope: i32 = 0;
export var bottomslope: i32 = 0;
export var t2x: i32 = 0;
export var t2y: i32 = 0;
export var sightcounts: [2]i32 = .{ 0, 0 };

export fn P_DivlineSide(x: i32, y: i32, r: *const Ray) c_int {
    if (r.dx == 0) {
        if (x == r.x) return 2;
        return @intFromBool(if (x < r.x) r.dy > 0 else r.dy < 0);
    }
    if (r.dy == 0) {
        // Horizontal partitions use the original x versus y test.
        if (x == r.y) return 2;
        return @intFromBool(if (y <= r.y) r.dx < 0 else r.dx > 0);
    }
    const left = (r.dy >> 16) *% ((x -% r.x) >> 16);
    const right = ((y -% r.y) >> 16) *% (r.dx >> 16);
    return if (left == right) 2 else @intFromBool(right > left);
}

export fn P_InterceptVector2(path: *const Ray, wall: *const Ray) i32 {
    const den = FixedMul(wall.dy >> 8, path.dx) -% FixedMul(wall.dx >> 8, path.dy);
    if (den == 0) return 0;
    const num = FixedMul((wall.x -% path.x) >> 8, wall.dy) +%
        FixedMul((path.y -% wall.y) >> 8, wall.dx);
    return FixedDiv(num, den);
}

export fn P_CrossSubsector(i: i32) c_int {
    const sub = &subsectors[@intCast(i)];
    const start: usize = @intCast(sub.first);
    for (0..@intCast(sub.count)) |j| {
        if (!segs[start + j].clear()) return 0;
    }
    return 1;
}

export fn P_CrossBSPNode(i: i32) c_int {
    if (i == -1) return P_CrossSubsector(0);
    if (i & leaf_bit != 0) return P_CrossSubsector(i & ~@as(i32, leaf_bit));
    const node = &nodes[@intCast(i)];
    const near: usize = @intCast(P_DivlineSide(strace.x, strace.y, &node.plane) & 1);
    if (P_CrossBSPNode(node.children[near]) == 0) return 0;
    if (near == P_DivlineSide(t2x, t2y, &node.plane)) return 1;
    return P_CrossBSPNode(node.children[near ^ 1]);
}

export fn P_CheckSight(a: *const Thing, b: *const Thing) c_int {
    const count: usize = @intCast(numsectors);
    const pair = a.sub.area.index() * count + b.sub.area.index();
    const bit = @as(u8, 1) << @intCast(pair & 7);
    if (rejectmatrix[pair >> 3] & bit != 0) {
        sightcounts[0] +%= 1;
        return 0;
    }
    sightcounts[1] +%= 1;
    validcount +%= 1;
    sightzstart = a.z +% a.height -% (a.height >> 2);
    topslope = b.z +% b.height -% sightzstart;
    bottomslope = b.z -% sightzstart;
    t2x = b.x;
    t2y = b.y;
    strace = .{ .x = a.x, .y = a.y, .dx = b.x -% a.x, .dy = b.y -% a.y };
    return P_CrossBSPNode(numnodes - 1);
}
