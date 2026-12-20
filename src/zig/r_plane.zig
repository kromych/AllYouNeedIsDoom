// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const width = 320;
const height = 800;
const unused = 255;
const Plane = extern struct {
    z: i32 = 0,
    picture: i32 = 0,
    light: i32 = 0,
    first: i32 = 0,
    last: i32 = 0,
    // The two guard columns let the span walker read both sides of an edge.
    top: [width + 2]u8 = @splat(0),
    bottom: [width + 2]u8 = @splat(0),
};
const Row = struct { z: i32 = 0, distance: i32 = 0, dx: i32 = 0, dy: i32 = 0 };
const Bytes = [*]u8;
const Draw = *const fn () callconv(.c) void;

export var visplanes: [512]Plane = @splat(.{});
export var lastvisplane: ?[*]Plane = null;
export var floorplane: ?*Plane = null;
export var ceilingplane: ?*Plane = null;
export var openings: [1280 * 64]i16 = @splat(0);
export var lastopening: ?[*]i16 = null;
export var floorclip: [1280]i16 = @splat(0);
export var ceilingclip: [1280]i16 = @splat(0);
export var yslope: [height]i32 = @splat(0);
export var distscale: [1280]i32 = @splat(0);
export var planeheight: i32 = 0;
var used: usize = 0;
var start: [height]i32 = @splat(0);
var cache: [height]Row = @splat(.{});
var base_x: i32 = 0;
var base_y: i32 = 0;
var light: usize = 0;

extern var viewwidth: i32;
extern var viewheight: i32;
extern var viewx: i32;
extern var viewy: i32;
extern var viewz: i32;
extern var viewangle: u32;
extern var xtoviewangle: [1281]u32;
extern var centerxfrac: i32;
extern var detailshift: i32;
extern var pspriteiscale: i32;
extern var skyflatnum: i32;
extern var skytexture: i32;
extern var skytexturemid: i32;
extern fn R_FlatLump(pic: i32) i32;
extern var extralight: i32;
extern var zlight: [16][128]Bytes;
extern var fixedcolormap: ?Bytes;
extern var colormaps: Bytes;
extern const finesine: [10240]i32;
extern var finecosine: [*]const i32;

extern var ds_xfrac: i32;
extern var ds_yfrac: i32;
extern var ds_xstep: i32;
extern var ds_ystep: i32;
extern var ds_x1: i32;
extern var ds_x2: i32;
extern var ds_y: i32;
extern var ds_colormap: Bytes;
extern var ds_source: Bytes;
extern var spanfunc: Draw;
extern var dc_yl: i32;
extern var dc_yh: i32;
extern var dc_x: i32;
extern var dc_iscale: i32;
extern var dc_texturemid: i32;
extern var dc_colormap: Bytes;
extern var dc_source: Bytes;
extern var colfunc: Draw;

extern fn FixedMul(x: i32, y: i32) i32;
extern fn FixedDiv(x: i32, y: i32) i32;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern fn R_GetColumn(texture: i32, x: i32) Bytes;
extern fn W_CacheLumpNum(i: i32, tag: i32) Bytes;
extern fn W_ReleaseLumpNum(i: i32) void;

export fn R_InitPlanes() void {}

export fn R_ClearPlanes() void {
    for (0..@as(usize, @intCast(viewwidth))) |x| {
        floorclip[x] = @intCast(viewheight);
        ceilingclip[x] = -1;
    }
    used = 0;
    lastvisplane = &visplanes;
    lastopening = &openings;
    for (&cache) |*r| r.z = 0;
    const a = (viewangle -% 0x40000000) >> 19;
    base_x = FixedDiv(finecosine[a], centerxfrac);
    base_y = -%FixedDiv(finesine[a], centerxfrac);
}

fn create(z: i32, pic: i32, level: i32, first: i32, last: i32) *Plane {
    if (used == visplanes.len) I_Error("R_FindPlane: no more visplanes");
    const p = &visplanes[used];
    used += 1;
    lastvisplane = visplanes[used..].ptr;
    p.z = z;
    p.picture = pic;
    p.light = level;
    p.first = first;
    p.last = last;
    if (viewwidth > width) {
        @memset(edges[used - 1].top[1..@intCast(viewwidth + 1)], 65535);
    } else @memset(p.top[1 .. width + 1], unused);
    return p;
}

export fn R_FindPlane(z: i32, pic: i32, level: i32) *Plane {
    const h = if (pic == skyflatnum) 0 else z;
    const illumination = if (pic == skyflatnum) 0 else level;
    for (visplanes[0..used]) |*p| {
        if (p.z == h and p.picture == pic and p.light == illumination) return p;
    }
    return create(h, pic, illumination, @max(width, viewwidth), -1);
}

export fn R_CheckPlane(p: *Plane, first: i32, last: i32) *Plane {
    const end = @min(last, p.last);
    var x = @max(first, p.first);
    while (x <= end) : (x += 1) {
        if (upper(p, @intCast(x + 1)) != 65535) return create(p.z, p.picture, p.light, first, last);
    }
    p.first = @min(first, p.first);
    p.last = @max(last, p.last);
    return p;
}

export fn R_MapPlane(y: i32, first: i32, last: i32) void {
    const r = &cache[@intCast(y)];
    if (r.z != planeheight) {
        r.z = planeheight;
        r.distance = FixedMul(planeheight, yslope[@intCast(y)]);
        r.dx = FixedMul(r.distance, base_x);
        r.dy = FixedMul(r.distance, base_y);
    }
    ds_xstep = r.dx;
    ds_ystep = r.dy;
    const length = FixedMul(r.distance, distscale[@intCast(first)]);
    const a = (viewangle +% xtoviewangle[@intCast(first)]) >> 19;
    ds_xfrac = viewx +% FixedMul(finecosine[a], length);
    ds_yfrac = -%viewy -% FixedMul(finesine[a], length);
    const index = @min(@as(u32, @bitCast(r.distance)) >> 20, 127);
    ds_colormap = fixedcolormap orelse zlight[light][index];
    ds_y = y;
    ds_x1 = first;
    ds_x2 = last;
    spanfunc();
}

export fn R_MakeSpans(x: i32, old_top: i32, old_bottom: i32, top: i32, bottom: i32) void {
    var a = old_top;
    var b = old_bottom;
    var c = top;
    var d = bottom;
    while (a < c and a <= b) : (a += 1) R_MapPlane(a, start[@intCast(a)], x - 1);
    while (b > d and b >= a) : (b -= 1) R_MapPlane(b, start[@intCast(b)], x - 1);
    while (c < a and c <= d) : (c += 1) start[@intCast(c)] = x;
    while (d > b and d >= c) : (d -= 1) start[@intCast(d)] = x;
}

fn drawSky(p: *const Plane) void {
    dc_iscale = pspriteiscale >> @intCast(detailshift);
    dc_colormap = colormaps;
    dc_texturemid = skytexturemid;
    var x = p.first;
    while (x <= p.last) : (x += 1) {
        dc_yl = upper(p, @intCast(x + 1));
        dc_yh = lower(p, @intCast(x + 1));
        if (dc_yl > dc_yh) continue;
        dc_x = x;
        const angle = viewangle +% xtoviewangle[@intCast(x)];
        dc_source = R_GetColumn(skytexture, @intCast(angle >> 22));
        // One turn covers 1024 columns. Keep 16 fractional bits for scaled art.
        if (art_shift != 0) R_DrawTexture(skytexture, @intCast(angle >> 6)) else colfunc();
    }
}

export fn R_DrawPlanes() void {
    for (visplanes[0..used]) |*p| {
        if (p.first > p.last) continue;
        if (p.picture == skyflatnum) {
            drawSky(p);
            continue;
        }
        const lump = R_FlatLump(p.picture);
        ds_source = W_CacheLumpNum(lump, 1);
        if (art_shift != 0) R_SelectFlat(lump, ds_source);
        defer W_ReleaseLumpNum(lump);
        planeheight = @bitCast(@abs(p.z -% viewz));
        light = @intCast(@max(0, @min(15, (p.light >> 4) + extralight)));
        if (viewwidth > width) {
            bounds(p).top[@intCast(p.first)] = 65535;
            bounds(p).top[@intCast(p.last + 2)] = 65535;
        } else {
            p.top[@intCast(p.first)] = unused;
            p.top[@intCast(p.last + 2)] = unused;
        }
        var x: usize = @intCast(p.first);
        while (x <= @as(usize, @intCast(p.last + 1))) : (x += 1) {
            R_MakeSpans(@intCast(x), upper(p, x), lower(p, x), upper(p, x + 1), lower(p, x + 1));
        }
    }
}

// Keep the original plane ABI for classic views. Taller views require
// 16-bit rows, with a sentinel beyond the bottom of the screen.
const Bounds = struct {
    top: [1282]u16 = @splat(0),
    bottom: [1282]u16 = @splat(0),
};
var edges: [visplanes.len]Bounds = @splat(.{});
extern var art_shift: u8;
extern fn R_DrawTexture(id: i32, u: i32) void;
extern fn R_SelectFlat(id: i32, data: Bytes) void;

fn bounds(p: *const Plane) *Bounds {
    return &edges[(@intFromPtr(p) - @intFromPtr(&visplanes)) / @sizeOf(Plane)];
}

fn upper(p: *const Plane, x: usize) i32 {
    if (viewwidth > width) return bounds(p).top[x];
    return if (p.top[x] == unused) 65535 else p.top[x];
}

fn lower(p: *const Plane, x: usize) i32 {
    return if (viewwidth > width) bounds(p).bottom[x] else p.bottom[x];
}

export fn R_MarkPlane(p: *Plane, x: usize, a: i32, b: i32) void {
    if (viewwidth > width) {
        const e = bounds(p);
        e.top[x + 1] = @intCast(a);
        e.bottom[x + 1] = @intCast(b);
    } else {
        p.top[x + 1] = @intCast(a);
        p.bottom[x + 1] = @intCast(b);
    }
}
