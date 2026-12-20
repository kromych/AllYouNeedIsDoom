// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const quarter: u32 = 0x40000000;
const half: u32 = 0x80000000;
const south: u32 = 0xc0000000;
const fine = 19;

const Vertex = extern struct { x: i32, y: i32 };
const Segment = extern struct { a: *Vertex, b: *Vertex };
const Node = extern struct {
    x: i32,
    y: i32,
    dx: i32,
    dy: i32,
    bounds: [2][4]i32,
    children: [2]u16,
};
const Leaf = extern struct { sector: ?*anyopaque, count: i16, first: i16 };
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    angle: u32,
};
const Player = extern struct {
    body: *Actor,
    state: i32,
    command: [16]u8,
    z: i32,
    stats: [49]i32,
    message: ?[*]u8,
    damage: i32,
    bonus: i32,
    attacker: ?*Actor,
    extra: i32,
    light: i32,
};
const Draw = *const fn () callconv(.c) void;
const Light = ?[*]u8;

export var viewangleoffset: i32 = 0;
export var validcount: i32 = 1;
export var framecount: i32 = 0;
export var sscount: i32 = 0;
export var linecount: i32 = 0;
export var loopcount: i32 = 0;
export var viewx: i32 = 0;
export var viewy: i32 = 0;
export var viewz: i32 = 0;
export var viewangle: u32 = 0;
export var viewcos: i32 = 0;
export var viewsin: i32 = 0;
export var viewplayer: ?*Player = null;
export var clipangle: u32 = 0;
export var viewangletox: [4096]i32 = @splat(0);
export var xtoviewangle: [1281]u32 = @splat(0);
export var centerx: i32 = 0;
export var centery: i32 = 0;
export var centerxfrac: i32 = 0;
export var centeryfrac: i32 = 0;
export var projection: i32 = 0;
export var detailshift: i32 = 0;
export var extralight: i32 = 0;
export var fixedcolormap: Light = null;
export var scalelight: [16][48]Light = @splat(@splat(null));
export var scalelightfixed: [48]Light = @splat(null);
export var zlight: [16][128]Light = @splat(@splat(null));
export var colfunc: ?Draw = null;
export var basecolfunc: ?Draw = null;
export var fuzzcolfunc: ?Draw = null;
export var transcolfunc: ?Draw = null;
export var spanfunc: ?Draw = null;
export var setsizeneeded: i32 = 0;
export var setblocks: i32 = 0;
export var setdetail: i32 = 0;

extern var nodes: [*]Node;
extern var numnodes: i32;
extern var subsectors: [*]Leaf;
extern var rw_normalangle: u32;
extern var rw_distance: i32;
extern var walllights: [*]Light;
extern var viewwidth: i32;
extern var viewheight: i32;
extern var scaledviewwidth: i32;
extern var screenblocks: i32;
extern var detailLevel: i32;
extern var pspritescale: i32;
extern var pspriteiscale: i32;
extern var screenheightarray: [1280]i16;
extern var distscale: [1280]i32;
extern var yslope: [800]i32;
extern var colormaps: [*]u8;
extern const finetangent: [4096]i32;
extern const finesine: [10240]i32;
extern var finecosine: [*]const i32;
extern const tantoangle: [2049]u32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn FixedDiv(a: i32, b: i32) i32;
extern fn SlopeDiv(a: u32, b: u32) i32;
extern fn R_DrawColumn() void;
extern fn R_DrawColumnLow() void;
extern fn R_DrawFuzzColumn() void;
extern fn R_DrawFuzzColumnLow() void;
extern fn R_DrawTranslatedColumn() void;
extern fn R_DrawTranslatedColumnLow() void;
extern fn R_DrawSpan() void;
extern fn R_DrawSpanLow() void;
extern fn R_InitBuffer(width: i32, height: i32) void;
extern fn R_InitData() void;
extern fn R_InitPlanes() void;
extern fn R_InitSkyMap() void;
extern fn R_InitTranslationTables() void;
extern fn R_ClearClipSegs() void;
extern fn R_ClearDrawSegs() void;
extern fn R_ClearPlanes() void;
extern fn R_ClearSprites() void;
extern fn NetUpdate() void;
extern fn R_RenderBSPNode(i: i32) void;
extern fn R_DrawPlanes() void;
extern fn R_DrawMasked() void;
extern fn putchar(c: i32) i32;

export fn R_AddPointToBox(x: i32, y: i32, box: *[4]i32) void {
    box[2] = @min(box[2], x);
    box[3] = @max(box[3], x);
    box[1] = @min(box[1], y);
    box[0] = @max(box[0], y);
}

fn side(x: i32, y: i32, a: i32, b: i32, dx: i32, dy: i32) i32 {
    if (dx == 0) return @intFromBool(if (x <= a) dy > 0 else dy < 0);
    if (dy == 0) return @intFromBool(if (y <= b) dx < 0 else dx > 0);
    const u = x -% a;
    const v = y -% b;
    if ((dx ^ dy ^ u ^ v) < 0) return @intFromBool((dy ^ u) < 0);
    return @intFromBool(FixedMul(v, dx >> 16) >= FixedMul(dy >> 16, u));
}

export fn R_PointOnSide(x: i32, y: i32, n: *const Node) i32 {
    return side(x, y, n.x, n.y, n.dx, n.dy);
}

export fn R_PointOnSegSide(x: i32, y: i32, s: *const Segment) i32 {
    return side(x, y, s.a.x, s.a.y, s.b.x -% s.a.x, s.b.y -% s.a.y);
}

export fn R_PointInSubsector(x: i32, y: i32) *Leaf {
    if (numnodes == 0) return &subsectors[0];
    var i: usize = @intCast(numnodes - 1);
    while (i & 0x8000 == 0) {
        const n = &nodes[i];
        i = n.children[@intCast(R_PointOnSide(x, y, n))];
    }
    return &subsectors[i & 0x7fff];
}

export fn R_PointToAngle(x: i32, y: i32) u32 {
    const u = x -% viewx;
    const v = y -% viewy;
    if (u == 0 and v == 0) return 0;
    const dx: i32 = @bitCast(@abs(u));
    const dy: i32 = @bitCast(@abs(v));
    if (dx > dy) {
        const a = tantoangle[@intCast(SlopeDiv(@bitCast(dy), @bitCast(dx)))];
        if (u < 0) return if (v < 0) half + a else half - 1 - a;
        return if (v < 0) 0 -% a else a;
    }
    const a = tantoangle[@intCast(SlopeDiv(@bitCast(dx), @bitCast(dy)))];
    if (v < 0) return if (u < 0) south - 1 - a else south + a;
    return if (u < 0) quarter + a else quarter - 1 - a;
}

export fn R_PointToAngle2(x: i32, y: i32, tx: i32, ty: i32) u32 {
    viewx = x;
    viewy = y;
    return R_PointToAngle(tx, ty);
}

export fn R_PointToDist(x: i32, y: i32) i32 {
    const dx: i32 = @bitCast(@abs(x -% viewx));
    const dy: i32 = @bitCast(@abs(y -% viewy));
    const major = @max(dx, dy);
    if (major == 0) return 0;
    const slope = FixedDiv(@min(dx, dy), major);
    const a = tantoangle[@intCast(slope >> 5)] + quarter;
    return FixedDiv(major, finesine[a >> fine]);
}

export fn R_ScaleFromGlobalAngle(a: u32) i32 {
    const num = FixedMul(projection, finesine[(quarter +% a -% rw_normalangle) >> fine]) << @intCast(detailshift);
    const den = FixedMul(rw_distance, finesine[(quarter +% a -% viewangle) >> fine]);
    if (den <= num >> 16) return 64 * unit;
    return @max(256, @min(64 * unit, FixedDiv(num, den)));
}

// Both tables are compiled into the engine.
export fn R_InitPointToAngle() void {}
export fn R_InitTables() void {}

export fn R_InitTextureMapping() void {
    const focal = FixedDiv(centerxfrac, finetangent[3072]);
    for (0..4096) |i| {
        const t = finetangent[i];
        viewangletox[i] = if (t > 2 * unit) -1 else if (t < -2 * unit) viewwidth + 1 else @max(-1, @min(viewwidth + 1, (centerxfrac - FixedMul(t, focal) + unit - 1) >> 16));
    }
    // Keep the guard columns until we have inverted the table.
    var next: usize = 0;
    var x = viewwidth;
    while (x >= 0) : (x -= 1) {
        while (viewangletox[next] > x) next += 1;
        xtoviewangle[@intCast(x)] = (@as(u32, @intCast(next)) << fine) -% quarter;
    }
    for (0..4096) |i| viewangletox[i] = @max(0, @min(viewwidth, viewangletox[i]));
    clipangle = xtoviewangle[0];
}

fn shade(light: usize, falloff: i32) [*]u8 {
    const start: i32 = @intCast((15 - light) * 4);
    const index = @max(0, @min(31, start - @divTrunc(falloff, 2)));
    return colormaps + @as(usize, @intCast(index)) * 256;
}

export fn R_InitLightTables() void {
    for (0..128) |j| {
        const scale = FixedDiv(160 * unit, @intCast((j + 1) << 20)) >> 12;
        for (0..16) |i| zlight[i][j] = shade(i, scale);
    }
}

export fn R_SetViewSize(blocks: i32, detail: i32) void {
    setsizeneeded = 1;
    setblocks = blocks;
    setdetail = detail;
}

export fn R_ExecuteSetViewSize() void {
    setsizeneeded = 0;
    scaledviewwidth = if (setblocks == 11) 320 else setblocks * 32;
    viewheight = if (setblocks == 11) 200 else @divTrunc(setblocks * 168, 10) & ~@as(i32, 7);
    const multiplier = @divTrunc(render_pitch, 320);
    scaledviewwidth *= multiplier;
    viewheight *= multiplier;
    detailshift = setdetail;
    viewwidth = scaledviewwidth >> @intCast(detailshift);
    centerx = viewwidth >> 1;
    centery = viewheight >> 1;
    centerxfrac = centerx * unit;
    centeryfrac = centery * unit;
    projection = centerxfrac;
    const low = detailshift != 0;
    colfunc = if (low) &R_DrawColumnLow else &R_DrawColumn;
    basecolfunc = colfunc;
    fuzzcolfunc = if (low) &R_DrawFuzzColumnLow else &R_DrawFuzzColumn;
    transcolfunc = if (low) &R_DrawTranslatedColumnLow else &R_DrawTranslatedColumn;
    spanfunc = if (low) &R_DrawSpanLow else &R_DrawSpan;

    R_InitBuffer(scaledviewwidth, viewheight);
    R_InitTextureMapping();
    pspritescale = @divTrunc(unit * viewwidth, 320);
    pspriteiscale = @divTrunc(unit * 320, viewwidth);
    for (0..@as(usize, @intCast(viewwidth))) |x| {
        screenheightarray[x] = @intCast(viewheight);
        distscale[x] = FixedDiv(unit, @intCast(@abs(finecosine[xtoviewangle[x] >> fine])));
    }
    for (0..@as(usize, @intCast(viewheight))) |y| {
        const dy = (@as(i32, @intCast(y)) - centery) * unit + unit / 2;
        yslope[y] = FixedDiv(scaledviewwidth * (unit / 2), @intCast(@abs(dy)));
    }
    for (0..16) |i| {
        for (0..48) |j| scalelight[i][j] = shade(i, @divTrunc(@as(i32, @intCast(j)) * render_pitch, scaledviewwidth));
    }
}

export fn R_Init() void {
    R_InitData();
    _ = putchar('.');
    R_InitPointToAngle();
    _ = putchar('.');
    R_InitTables();
    _ = putchar('.');
    R_SetViewSize(screenblocks, detailLevel);
    R_InitPlanes();
    _ = putchar('.');
    R_InitLightTables();
    _ = putchar('.');
    R_InitSkyMap();
    R_InitTranslationTables();
    _ = putchar('.');
    framecount = 0;
}

export fn R_SetupFrame(p: *Player) void {
    viewplayer = p;
    viewx = p.body.x;
    viewy = p.body.y;
    viewz = p.z;
    viewangle = p.body.angle +% @as(u32, @bitCast(viewangleoffset));
    extralight = p.extra;
    viewsin = finesine[viewangle >> fine];
    viewcos = finecosine[viewangle >> fine];
    sscount = 0;
    fixedcolormap = null;
    if (p.light != 0) {
        fixedcolormap = colormaps + @as(usize, @intCast(p.light * 256));
        walllights = &scalelightfixed;
        for (0..48) |i| scalelightfixed[i] = fixedcolormap;
    }
    framecount +%= 1;
    validcount +%= 1;
}

export fn R_RenderPlayerView(p: *Player) void {
    const enhanced = setblocks >= 10 and setdetail == 0 and R_BeginView();
    if (enhanced) R_ExecuteSetViewSize();
    R_SetupFrame(p);
    R_ClearClipSegs();
    R_ClearDrawSegs();
    R_ClearPlanes();
    R_ClearSprites();
    NetUpdate();
    R_RenderBSPNode(numnodes - 1);
    NetUpdate();
    R_DrawPlanes();
    NetUpdate();
    R_DrawMasked();
    if (enhanced) {
        R_EndView(viewheight);
        R_ExecuteSetViewSize();
    }
    NetUpdate();
}

extern var render_pitch: i32;
extern fn R_BeginView() bool;
extern fn R_EndView(h: i32) void;
