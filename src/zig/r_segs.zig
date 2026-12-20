// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const quarter: u32 = 0x40000000;
const half: u32 = 0x80000000;
const lowest: i32 = -2147483648;
const highest: i32 = 2147483647;
const above = 2;
const below = 1;

const Vertex = extern struct { x: i32, y: i32 };
const Sector = extern struct { floor: i32, ceiling: i32, flat: i16, sky: i16, light: i16 };
const Face = extern struct { dx: i32, dy: i32, top: i16, bottom: i16, middle: i16 };
const Line = extern struct { ends: [2]*Vertex, dx: i32, dy: i32, flags: i16 };
const Segment = extern struct {
    a: *Vertex,
    b: *Vertex,
    offset: i32,
    angle: u32,
    side: *Face,
    wall: *Line,
    front: *Sector,
    back: ?*Sector,
};
const Clips = [*]i16;
const DrawSeg = extern struct {
    wall: *Segment,
    first: i32,
    last: i32,
    scale: i32,
    end: i32,
    step: i32,
    mask: i32,
    bottom: i32,
    top: i32,
    upper: ?Clips,
    lower: ?Clips,
    columns: ?Clips,
};
const Plane = extern struct { info: [5]i32, top: [322]u8, bottom: [322]u8 };
const Edge = struct { y: i32 = 0, step: i32 = 0 };
const Layer = struct { texture: i32 = 0, origin: i32 = 0 };
const Bytes = [*]u8;

extern var drawsegs: [256]DrawSeg;
extern var ds_p: [*]DrawSeg;
extern var curline: *Segment;
extern var sidedef: *Face;
extern var linedef: *Line;
extern var frontsector: *Sector;
extern var backsector: ?*Sector;
extern var floorplane: ?*Plane;
extern var ceilingplane: ?*Plane;
extern var lastopening: Clips;
extern var openings: [1280 * 64]i16;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern var floorclip: [1280]i16;
extern var ceilingclip: [1280]i16;
extern var screenheightarray: [1280]i16;
extern var negonearray: [1280]i16;
extern var texturetranslation: [*]i32;
extern var textureheight: [*]i32;
extern var skyflatnum: i32;
extern var viewangle: u32;
extern var viewz: i32;
extern var viewheight: i32;
extern var centeryfrac: i32;
extern var xtoviewangle: [1281]u32;
extern const finesine: [10240]i32;
extern const finetangent: [4096]i32;
extern var scalelight: [16][48]Bytes;
extern var extralight: i32;
extern var fixedcolormap: ?Bytes;
extern var mfloorclip: Clips;
extern var mceilingclip: Clips;
extern var spryscale: i32;
extern var sprtopscreen: i32;
extern var dc_texturemid: i32;
extern var dc_x: i32;
extern var dc_yl: i32;
extern var dc_yh: i32;
extern var dc_iscale: i32;
extern var dc_source: Bytes;
extern var dc_colormap: Bytes;
extern var colfunc: *const fn () callconv(.c) void;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn R_PointToDist(x: i32, y: i32) i32;
extern fn R_ScaleFromGlobalAngle(angle: u32) i32;
extern fn R_CheckPlane(p: *Plane, first: i32, last: i32) *Plane;
extern fn R_GetColumn(tex: i32, col: i32) Bytes;
extern fn R_DrawMaskedColumn(p: Bytes) void;

export var rw_normalangle: u32 = 0;
export var rw_angle1: u32 = 0;
export var rw_distance: i32 = 0;
export var rw_x: i32 = 0;
export var rw_stopx: i32 = 0;
export var walllights: ?[*]Bytes = null;
export var segtextured: i32 = 0;
export var markfloor: i32 = 0;
export var markceiling: i32 = 0;
var scale: i32 = 0;
var step: i32 = 0;
var offset: i32 = 0;
var center: u32 = 0;
var top: Edge = .{};
var bottom: Edge = .{};
var high: Edge = .{};
var low: Edge = .{};
var upper: Layer = .{};
var lower: Layer = .{};
var middle: Layer = .{};
var masked: ?Clips = null;

fn light(s: *Segment) void {
    var level = (@as(i32, s.front.light) >> 4) + extralight;
    if (s.a.y == s.b.y) {
        level -= 1;
    } else if (s.a.x == s.b.x) {
        level += 1;
    }
    walllights = &scalelight[@intCast(@max(0, @min(15, level)))];
}

fn shade(factor: i32) Bytes {
    const index = @as(u32, @bitCast(factor)) / (@as(u32, @intCast(render_pitch)) / 320) >> 12;
    return walllights.?[@min(index, 47)];
}

fn inverse(factor: i32) i32 {
    return @bitCast(@as(u32, 0xffffffff) / @as(u32, @bitCast(factor)));
}

export fn R_RenderMaskedSegRange(d: *DrawSeg, first: i32, last: i32) void {
    const s = d.wall;
    const f = s.front;
    const b = s.back.?;
    curline = s;
    frontsector = f;
    backsector = b;
    const tex = texturetranslation[@intCast(s.side.middle)];
    light(s);
    const cols = d.columns.?;
    step = d.step;
    spryscale = d.scale +% (first - d.first) *% step;
    mfloorclip = d.lower.?;
    mceilingclip = d.upper.?;
    const origin = if (s.wall.flags & 16 != 0) @max(f.floor, b.floor) +% textureheight[@intCast(tex)] else @min(f.ceiling, b.ceiling);
    dc_texturemid = origin -% viewz +% s.side.dy;
    if (fixedcolormap) |table| dc_colormap = table;
    const done: i16 = if (art_shift == 0) 32767 else -1;
    dc_x = first;
    while (dc_x <= last) : (dc_x += 1) {
        const x: usize = @intCast(dc_x);
        if (cols[x] != done) {
            if (fixedcolormap == null) dc_colormap = shade(spryscale);
            sprtopscreen = centeryfrac -% FixedMul(dc_texturemid, spryscale);
            dc_iscale = inverse(spryscale);
            if (art_shift == 0) {
                R_DrawMaskedColumn(R_GetColumn(tex, cols[x]) - 3);
            } else {
                dc_yl = @max(0, @as(i32, mceilingclip[x]) + 1);
                dc_yh = @min(viewheight - 1, @as(i32, mfloorclip[x]) - 1);
                R_DrawGrate(tex, cols[x]);
            }
            cols[x] = done;
        }
        spryscale +%= step;
    }
}

fn mark(p: ?*Plane, x: usize, first: i32, last: i32) void {
    if (first > last) return;
    R_MarkPlane(p.?, x, first, last);
}

fn draw(part: Layer, col: i32, first: i32, last: i32) void {
    dc_yl = first;
    dc_yh = last;
    dc_texturemid = part.origin;
    dc_source = R_GetColumn(part.texture, col >> 16);
    if (art_shift != 0) R_DrawTexture(part.texture, col) else colfunc();
}

export fn R_RenderSegLoop() void {
    while (rw_x < rw_stopx) : (rw_x += 1) {
        const x: usize = @intCast(rw_x);
        const first = @as(i32, ceilingclip[x]) + 1;
        const last = @as(i32, floorclip[x]) - 1;
        const y1 = @max((top.y +% 4095) >> 12, first);
        const y2 = @min(bottom.y >> 12, last);
        if (markceiling != 0) mark(ceilingplane, x, first, @min(y1 - 1, last));
        if (markfloor != 0) mark(floorplane, x, @max(y2 + 1, first), last);
        var col: i32 = 0;
        if (segtextured != 0) {
            const a = (center +% xtoviewangle[x]) >> 19;
            // The reference continues into the sine table for edge-on walls.
            const t = if (a < 4096) finetangent[a] else finesine[a - 4096];
            col = offset -% FixedMul(t, rw_distance);
            dc_colormap = shade(scale);
            dc_x = rw_x;
            dc_iscale = inverse(scale);
        }
        if (middle.texture != 0) {
            draw(middle, col, y1, y2);
            ceilingclip[x] = @intCast(viewheight);
            floorclip[x] = -1;
        } else {
            if (upper.texture != 0) {
                const end = @min(high.y >> 12, last);
                high.y +%= high.step;
                if (end >= y1) draw(upper, col, y1, end);
                ceilingclip[x] = @truncate(@max(end, y1 - 1));
            } else if (markceiling != 0) ceilingclip[x] = @truncate(y1 - 1);
            if (lower.texture != 0) {
                const start = @max((low.y +% 4095) >> 12, @as(i32, ceilingclip[x]) + 1);
                low.y +%= low.step;
                if (start <= y2) draw(lower, col, start, y2);
                floorclip[x] = @truncate(@min(start, y2 + 1));
            } else if (markfloor != 0) floorclip[x] = @truncate(y2 + 1);
            if (masked) |cols| {
                // Scaled columns fit in 15 bits. Reserve -1 for consumed columns.
                const u = if (art_shift == 0) col >> 16 else (col >> @intCast(16 - art_shift)) & 32767;
                cols[x] = @truncate(u);
            }
        }
        scale +%= step;
        top.y +%= top.step;
        bottom.y +%= bottom.step;
    }
}

// Save the visible interval, keeping the indices in screen coordinates.
fn reserve(first: i32) Clips {
    const n: usize = @intCast(rw_stopx - first);
    const used = (@intFromPtr(lastopening) - @intFromPtr(&openings)) / @sizeOf(i16);
    if (used + n > openings.len) I_Error("R_StoreWallRange: no more openings");
    const base = lastopening - @as(usize, @intCast(first));
    lastopening += n;
    return base;
}

fn save(src: Clips, first: i32) Clips {
    const dst = reserve(first);
    var i: usize = @intCast(first);
    while (i < rw_stopx) : (i += 1) dst[i] = src[i];
    return dst;
}

fn edge(height: i32) Edge {
    const h = height >> 4;
    return .{ .y = (centeryfrac >> 4) -% FixedMul(h, scale), .step = -%FixedMul(step, h) };
}

fn silhouette(d: *DrawSeg, f: *Sector, b: *Sector) void {
    d.mask = 0;
    d.upper = null;
    d.lower = null;
    if (f.floor > b.floor or b.floor > viewz) {
        d.mask |= below;
        d.bottom = if (f.floor > b.floor) f.floor else highest;
    }
    if (f.ceiling < b.ceiling or b.ceiling < viewz) {
        d.mask |= above;
        d.top = if (f.ceiling < b.ceiling) f.ceiling else lowest;
    }
    if (b.ceiling <= f.floor) {
        d.lower = &negonearray;
        d.bottom = highest;
        d.mask |= below;
    }
    if (b.floor >= f.ceiling) {
        d.upper = &screenheightarray;
        d.top = lowest;
        d.mask |= above;
    }
}

fn surfaces(d: *DrawSeg) void {
    const f = frontsector;
    const s = sidedef;
    const unpeg = linedef.flags & 16 != 0;
    var roof = f.ceiling -% viewz;
    const base = f.floor -% viewz;
    middle.texture = 0;
    upper.texture = 0;
    lower.texture = 0;
    masked = null;
    markfloor = 1;
    markceiling = 1;
    if (backsector) |b| {
        silhouette(d, f, b);
        const hi = b.ceiling -% viewz;
        const lo = b.floor -% viewz;
        if (f.sky == skyflatnum and b.sky == skyflatnum) roof = hi;
        if (b.ceiling > f.floor and b.floor < f.ceiling and f.light == b.light) {
            if (lo == base and b.flat == f.flat) markfloor = 0;
            if (hi == roof and b.sky == f.sky) markceiling = 0;
        }
        if (hi < roof) {
            upper.texture = texturetranslation[@intCast(s.top)];
            upper.origin = s.dy +% (if (linedef.flags & 8 != 0) roof else hi +% textureheight[@intCast(s.top)]);
            high = edge(hi);
        }
        if (lo > base) {
            lower.texture = texturetranslation[@intCast(s.bottom)];
            lower.origin = s.dy +% (if (unpeg) roof else lo);
            low = edge(lo);
        }
        if (s.middle != 0) masked = reserve(rw_x);
    } else {
        middle.texture = texturetranslation[@intCast(s.middle)];
        middle.origin = s.dy +% (if (unpeg) base +% textureheight[@intCast(s.middle)] else roof);
        d.mask = above | below;
        d.upper = &screenheightarray;
        d.lower = &negonearray;
        d.bottom = highest;
        d.top = lowest;
    }
    d.columns = masked;
    top = edge(roof);
    bottom = edge(base);
    if (f.floor >= viewz) markfloor = 0;
    if (f.ceiling <= viewz and f.sky != skyflatnum) markceiling = 0;
    segtextured = middle.texture | upper.texture | lower.texture | @as(i32, @intFromBool(masked != null));
}

export fn R_StoreWallRange(first: i32, last: i32) void {
    if (ds_p == drawsegs[256..].ptr) return;
    const d = &ds_p[0];
    const s = curline;
    sidedef = s.side;
    linedef = s.wall;
    linedef.flags |= 256;
    rw_normalangle = s.angle +% quarter;
    const diff = rw_normalangle -% rw_angle1;
    const a = @min(quarter, if (diff > half) 0 -% diff else diff);
    const hyp = R_PointToDist(s.a.x, s.a.y);
    rw_distance = FixedMul(hyp, finesine[(quarter - a) >> 19]);
    rw_x = first;
    rw_stopx = last + 1;
    d.first = first;
    d.last = last;
    d.wall = s;
    scale = R_ScaleFromGlobalAngle(viewangle +% xtoviewangle[@intCast(first)]);
    d.scale = scale;
    d.end = scale;
    if (last > first) {
        d.end = R_ScaleFromGlobalAngle(viewangle +% xtoviewangle[@intCast(last)]);
        step = @divTrunc(d.end - scale, last - first);
        d.step = step;
    }
    surfaces(d);
    if (segtextured != 0) {
        offset = FixedMul(hyp, finesine[a >> 19]);
        if (diff < half) offset = -%offset;
        offset +%= sidedef.dx +% s.offset;
        center = quarter +% viewangle -% rw_normalangle;
        if (fixedcolormap == null) light(s);
    }
    if (markceiling != 0) ceilingplane = R_CheckPlane(ceilingplane.?, first, last);
    if (markfloor != 0) floorplane = R_CheckPlane(floorplane.?, first, last);
    R_RenderSegLoop();

    if (masked != null) {
        if (d.mask & above == 0) d.top = lowest;
        if (d.mask & below == 0) d.bottom = highest;
        d.mask = above | below;
    }
    if (d.mask & above != 0 and d.upper == null) d.upper = save(&ceilingclip, first);
    if (d.mask & below != 0 and d.lower == null) d.lower = save(&floorclip, first);
    ds_p += 1;
}

extern var render_pitch: i32;
extern var art_shift: u8;
extern fn R_MarkPlane(p: *Plane, x: usize, a: i32, b: i32) void;
extern fn R_DrawTexture(id: i32, u: i32) void;
extern fn R_DrawGrate(id: i32, col: i32) void;
