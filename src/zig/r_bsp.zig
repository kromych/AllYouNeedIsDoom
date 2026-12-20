// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Vertex = extern struct { x: i32, y: i32 };
const Sector = extern struct { floor: i32, ceiling: i32, flat: i16, sky: i16, light: i16 };
const Side = extern struct { dx: i32, dy: i32, top: i16, bottom: i16, middle: i16 };
const Segment = extern struct {
    a: *Vertex,
    b: *Vertex,
    distance: i32,
    angle: u32,
    face: *Side,
    wall: *anyopaque,
    front: *Sector,
    back: ?*Sector,
};
const Leaf = extern struct { area: *Sector, count: i16, first: i16 };
const Node = extern struct { partition: [4]i32, boxes: [2][4]i32, children: [2]u16 };
const DrawSeg = extern struct {
    line: ?*Segment = null,
    x1: i32 = 0,
    x2: i32 = 0,
    scales: [3]i32 = @splat(0),
    mask: i32 = 0,
    bottom: i32 = 0,
    top: i32 = 0,
    clips: [3]?[*]i16 = @splat(null),
};
const Span = extern struct { first: i32 = 0, last: i32 = 0 };

extern var viewwidth: i32;
extern var viewx: i32;
extern var viewy: i32;
extern var viewz: i32;
extern var viewangle: u32;
extern var clipangle: u32;
extern var viewangletox: [4096]i32;
extern var rw_angle1: u32;
extern var sscount: i32;
extern var skyflatnum: i32;
extern var floorplane: ?*anyopaque;
extern var ceilingplane: ?*anyopaque;
extern var subsectors: [*]Leaf;
extern var nodes: [*]Node;
extern var segs: [*]Segment;
extern fn R_PointToAngle(x: i32, y: i32) u32;
extern fn R_PointOnSide(x: i32, y: i32, n: *Node) i32;
extern fn R_FindPlane(height: i32, pic: i32, light: i32) *anyopaque;
extern fn R_AddSprites(s: *Sector) void;
extern fn R_StoreWallRange(first: i32, last: i32) void;

export var curline: ?*Segment = null;
export var sidedef: ?*Side = null;
export var linedef: ?*anyopaque = null;
export var frontsector: ?*Sector = null;
export var backsector: ?*Sector = null;
export var drawsegs: [256]DrawSeg = @splat(.{});
export var ds_p: ?[*]DrawSeg = null;
export var solidsegs: [642]Span = @splat(.{});
export var newend: ?[*]Span = null;
var count: usize = 0;

export fn R_ClearDrawSegs() void {
    ds_p = &drawsegs;
}

export fn R_ClearClipSegs() void {
    solidsegs[0] = .{ .first = -0x7fffffff, .last = -1 };
    solidsegs[1] = .{ .first = viewwidth, .last = 0x7fffffff };
    count = 2;
    newend = solidsegs[count..].ptr;
}

// Render the visible gaps in order. Windows never close a gap.
fn clip(first: i32, last: i32, solid: bool) void {
    var i: usize = 0;
    while (solidsegs[i].last < first - 1) i += 1;
    var j = i;
    var cursor = first;
    var result = Span{ .first = first, .last = last };
    while (j < count and solidsegs[j].first <= last + 1 and cursor <= last) : (j += 1) {
        const p = solidsegs[j];
        if (cursor < p.first) R_StoreWallRange(cursor, p.first - 1);
        cursor = @min(p.last, last) + 1;
        result.first = @min(p.first, result.first);
        result.last = @max(p.last, result.last);
    }
    if (cursor <= last) R_StoreWallRange(cursor, last);
    if (!solid) return;
    if (j == i) {
        var k = count;
        while (k > i) : (k -= 1) solidsegs[k] = solidsegs[k - 1];
    } else {
        for (j..count) |k| solidsegs[i + 1 + k - j] = solidsegs[k];
    }
    solidsegs[i] = result;
    count = count + 1 - (j - i);
    newend = solidsegs[count..].ptr;
}

export fn R_ClipSolidWallSegment(first: i32, last: i32) void {
    clip(first, last, true);
}

export fn R_ClipPassWallSegment(first: i32, last: i32) void {
    clip(first, last, false);
}

fn project(start: u32, end: u32) ?Span {
    const arc = start -% end;
    const width = 2 * clipangle;
    var a = start -% viewangle;
    var b = end -% viewangle;
    if (a +% clipangle > width) {
        if (a +% clipangle -% width >= arc) return null;
        a = clipangle;
    }
    if (clipangle -% b > width) {
        if (clipangle -% b -% width >= arc) return null;
        b = 0 -% clipangle;
    }
    const left = viewangletox[(a +% 0x40000000) >> 19];
    const right = viewangletox[(b +% 0x40000000) >> 19];
    if (left >= right) return null;
    return .{ .first = left, .last = right - 1 };
}

export fn R_AddLine(s: *Segment) void {
    curline = s;
    const a = R_PointToAngle(s.a.x, s.a.y);
    const b = R_PointToAngle(s.b.x, s.b.y);
    if (a -% b >= 0x80000000) return;
    rw_angle1 = a;
    const visible = project(a, b) orelse return;
    backsector = s.back;
    const f = frontsector.?;
    if (s.back) |z| {
        if (z.ceiling > f.floor and z.floor < f.ceiling) {
            if (z.ceiling == f.ceiling and z.floor == f.floor and z.sky == f.sky and
                z.flat == f.flat and z.light == f.light and s.face.middle == 0) return;
            clip(visible.first, visible.last, false);
            return;
        }
    }
    clip(visible.first, visible.last, true);
}

const corners = [11][4]usize{
    .{ 3, 0, 2, 1 }, .{ 3, 0, 2, 0 }, .{ 3, 1, 2, 0 }, @splat(0),
    .{ 2, 0, 2, 1 }, @splat(0),       .{ 3, 1, 3, 0 }, @splat(0),
    .{ 2, 0, 3, 1 }, .{ 2, 1, 3, 1 }, .{ 2, 1, 3, 0 },
};

export fn R_CheckBBox(box: *[4]i32) c_int {
    const col: usize = if (viewx <= box[2]) 0 else if (viewx < box[3]) 1 else 2;
    const row: usize = if (viewy >= box[0]) 0 else if (viewy > box[1]) 1 else 2;
    if (col == 1 and row == 1) return 1;
    const c = corners[4 * row + col];
    const a = R_PointToAngle(box[c[0]], box[c[1]]);
    const b = R_PointToAngle(box[c[2]], box[c[3]]);
    if (a -% b >= 0x80000000) return 1;
    const visible = project(a, b) orelse return 0;
    for (solidsegs[0..count]) |p| {
        if (p.last >= visible.last) return @intFromBool(visible.first < p.first);
    }
    return 1;
}

export fn R_Subsector(index: i32) void {
    sscount += 1;
    const sub = &subsectors[@intCast(index)];
    const s = sub.area;
    frontsector = s;
    floorplane = if (s.floor < viewz) R_FindPlane(s.floor, s.flat, s.light) else null;
    ceilingplane = if (s.ceiling > viewz or s.sky == skyflatnum) R_FindPlane(s.ceiling, s.sky, s.light) else null;
    R_AddSprites(s);
    const first: usize = @intCast(sub.first);
    for (0..@as(usize, @intCast(sub.count))) |i| R_AddLine(&segs[first + i]);
}

export fn R_RenderBSPNode(index: i32) void {
    if (index & 0x8000 != 0) {
        R_Subsector(if (index == -1) 0 else index & 0x7fff);
        return;
    }
    const n = &nodes[@intCast(index)];
    const side: usize = @intCast(R_PointOnSide(viewx, viewy, n));
    R_RenderBSPNode(n.children[side]);
    if (R_CheckBBox(&n.boxes[side ^ 1]) != 0) R_RenderBSPNode(n.children[side ^ 1]);
}
