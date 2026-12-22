// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const limit = 128;
const shadow = 0x40000;
const bright = 0x8000;
const translation = 0xc000000;
const Bytes = [*]u8;
const Name = [*]const u8;
const Draw = *const fn () callconv(.c) void;

const Frame = extern struct {
    rotate: i32 = -1,
    lumps: [8]i16 = @splat(-1),
    flips: [8]u8 = @splat(255),
};
const Sprite = extern struct { count: i32, frames: [*]Frame };
const Lump = extern struct { name: [8]u8, file: usize, position: u32, length: u32, cache: usize, next: usize };
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    heights: [2]i32,
    flats: [2]i16,
    light: i16,
    attributes: [2]i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: ?*Actor,
};
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    next: ?*Actor,
    prev: ?*Actor,
    angle: u32,
    sprite: i32,
    frame: i32,
    links: [2]usize,
    area: **Sector,
    motion: [9]i32,
    info: usize,
    tics: i32,
    state: usize,
    flags: i32,
};
const State = extern struct { sprite: i32, frame: i32 };
const Overlay = extern struct { state: ?*State, tics: i32, x: i32, y: i32 };
const Player = extern struct {
    body: *Actor,
    stats: [48]u8,
    powers: [6]i32,
    inventory: [37]i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    weapons: [2]Overlay,
};
const Visible = extern struct {
    prev: ?*Visible = null,
    next: ?*Visible = null,
    first: i32 = 0,
    last: i32 = 0,
    x: i32 = 0,
    y: i32 = 0,
    bottom: i32 = 0,
    top: i32 = 0,
    start: i32 = 0,
    scale: i32 = 0,
    step: i32 = 0,
    origin: i32 = 0,
    patch: i32 = 0,
    colors: ?Bytes = null,
    flags: i32 = 0,
};
const DrawSeg = extern struct {
    wall: *anyopaque,
    first: i32,
    last: i32,
    scale: i32,
    end: i32,
    step: i32,
    mask: i32,
    bottom: i32,
    top: i32,
    above: ?[*]i16,
    below: ?[*]i16,
    columns: ?[*]i16,
};

export var pspritescale: i32 = 0;
export var pspriteiscale: i32 = 0;
export var negonearray: [1280]i16 = @splat(0);
export var screenheightarray: [1280]i16 = @splat(0);
export var sprites: [*]Sprite = undefined;
export var numsprites: i32 = 0;
export var vissprites: [limit]Visible = @splat(.{});
export var vissprite_p: ?[*]Visible = null;
export var vsprsortedhead: Visible = .{};
export var overflowsprite: Visible = .{};
export var mfloorclip: [*]i16 = undefined;
export var mceilingclip: [*]i16 = undefined;
export var spryscale: i32 = 0;
export var sprtopscreen: i32 = 0;
var staged: [29]Frame = @splat(.{});
var count: usize = 0;
var used: usize = 0;
var clip_top: [1280]i16 = undefined;
var clip_bottom: [1280]i16 = undefined;
var light: usize = 0;

extern var firstspritelump: i32;
extern var lastspritelump: i32;
extern var lumpinfo: [*]Lump;
extern var modifiedgame: i32;
extern var spritewidth: [*]i32;
extern var spriteoffset: [*]i32;
extern var spritetopoffset: [*]i32;
extern var drawsegs: [256]DrawSeg;
extern var ds_p: [*]DrawSeg;
extern var viewplayer: *Player;
extern var viewangleoffset: i32;
extern var viewwidth: i32;
extern var viewheight: i32;
extern var viewx: i32;
extern var viewy: i32;
extern var viewz: i32;
extern var viewsin: i32;
extern var viewcos: i32;
extern var centeryfrac: i32;
extern var centerxfrac: i32;
extern var projection: i32;
extern var detailshift: i32;
extern var validcount: i32;
extern var extralight: i32;
extern var scalelight: [16][48]Bytes;
extern var fixedcolormap: ?Bytes;
extern var colormaps: Bytes;
extern var translationtables: Bytes;
extern var dc_source: Bytes;
extern var dc_translation: Bytes;
extern var dc_colormap: ?Bytes;
extern var dc_x: i32;
extern var dc_yl: i32;
extern var dc_yh: i32;
extern var dc_iscale: i32;
extern var dc_texturemid: i32;
extern var colfunc: Draw;
extern var basecolfunc: Draw;
extern var transcolfunc: Draw;
extern var fuzzcolfunc: Draw;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) *anyopaque;
extern fn W_GetNumForName(name: Name) i32;
extern fn W_CacheLumpNum(id: i32, tag: i32) Bytes;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn FixedDiv(a: i32, b: i32) i32;
extern fn R_PointToAngle(x: i32, y: i32) u32;
extern fn R_PointOnSegSide(x: i32, y: i32, wall: *anyopaque) i32;
extern fn R_RenderMaskedSegRange(d: *DrawSeg, first: i32, last: i32) void;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern fn strncasecmp(a: Name, b: Name, n: usize) i32;

export fn R_InstallSpriteLump(id: i32, index: u32, rot: u32, flip: i32) void {
    if (index >= 29 or rot > 8) I_Error("R_InstallSpriteLump: invalid frame or rotation");
    count = @max(count, index + 1);
    const f = &staged[index];
    if (f.rotate == 0 or (rot == 0 and f.rotate == 1)) I_Error("R_InitSprites: conflicting rotations");
    const image: i16 = @intCast(id - firstspritelump);
    if (rot == 0) {
        f.rotate = 0;
        for (0..8) |j| {
            f.lumps[j] = image;
            f.flips[j] = @intCast(flip);
        }
    } else {
        f.rotate = 1;
        if (f.lumps[rot - 1] != -1) I_Error("R_InitSprites: duplicate rotation");
        f.lumps[rot - 1] = image;
        f.flips[rot - 1] = @intCast(flip);
    }
}

export fn R_InitSpriteDefs(names: [*]?Name) void {
    var n: usize = 0;
    while (names[n] != null) n += 1;
    numsprites = @intCast(n);
    if (n == 0) return;
    sprites = @ptrCast(@alignCast(Z_Malloc(@intCast(n * @sizeOf(Sprite)), 1, null)));
    for (0..n) |i| {
        count = 0;
        for (0..29) |j| staged[j] = .{};
        var j = firstspritelump;
        while (j <= lastspritelump) : (j += 1) {
            const name = &lumpinfo[@intCast(j)].name;
            if (strncasecmp(name, names[i].?, 4) != 0) continue;
            const id = if (modifiedgame != 0) W_GetNumForName(name) else j;
            R_InstallSpriteLump(id, name[4] -% 'A', name[5] -% '0', 0);
            if (name[6] != 0) R_InstallSpriteLump(j, name[6] -% 'A', name[7] -% '0', 1);
        }
        sprites[i].count = @intCast(count);
        if (count == 0) continue;
        const frames: [*]Frame = @ptrCast(@alignCast(Z_Malloc(@intCast(count * @sizeOf(Frame)), 1, null)));
        for (0..count) |k| {
            for (0..8) |r| {
                if (staged[k].lumps[r] == -1) I_Error("R_InitSprites: missing frame or rotation");
            }
            frames[k] = staged[k];
        }
        sprites[i].frames = frames;
    }
}

export fn R_InitSprites(names: [*]?Name) void {
    for (0..1280) |i| negonearray[i] = -1;
    R_InitSpriteDefs(names);
}

export fn R_ClearSprites() void {
    used = 0;
    vissprite_p = &vissprites;
}

export fn R_NewVisSprite() *Visible {
    if (used == limit) return &overflowsprite;
    const v = &vissprites[used];
    used += 1;
    vissprite_p = vissprites[used..].ptr;
    return v;
}

export fn R_DrawMaskedColumn(pixels: Bytes) void {
    const base = dc_texturemid;
    const x: usize = @intCast(dc_x);
    var p = pixels;
    while (p[0] != 255) {
        const y = sprtopscreen +% spryscale *% p[0];
        const end = y +% spryscale *% p[1];
        dc_yl = @max((y +% (unit - 1)) >> 16, @as(i32, mceilingclip[x]) + 1);
        dc_yh = @min((end -% 1) >> 16, @as(i32, mfloorclip[x]) - 1);
        if (dc_yl <= dc_yh) {
            dc_source = p + 3;
            dc_texturemid = base -% @as(i32, p[0]) * unit;
            colfunc();
        }
        p += @as(usize, p[1]) + 4;
    }
    dc_texturemid = base;
}

export fn R_DrawVisSprite(v: *Visible, _: i32, _: i32) void {
    const data = W_CacheLumpNum(firstspritelump + v.patch, 8);
    const columns: [*]align(1) const i32 = @ptrCast(data + 8);
    dc_colormap = v.colors;
    if (v.colors == null) {
        colfunc = fuzzcolfunc;
    } else if (v.flags & translation != 0) {
        colfunc = transcolfunc;
        dc_translation = translationtables + @as(usize, @intCast(((v.flags & translation) >> 18) - 256));
    }
    dc_iscale = @as(i32, @bitCast(@abs(v.step))) >> @intCast(detailshift);
    dc_texturemid = v.origin;
    spryscale = v.scale;
    sprtopscreen = centeryfrac -% FixedMul(v.origin, v.scale);
    if (art_shift != 0 and dc_colormap != null) {
        drawArt(v, R_SpriteArt(firstspritelump + v.patch, data));
        colfunc = basecolfunc;
        return;
    }
    var frac = v.start;
    dc_x = v.first;
    while (dc_x <= v.last) : (dc_x += 1) {
        const pos = columns[@intCast(frac >> 16)];
        R_DrawMaskedColumn(data + @as(usize, @intCast(pos)));
        frac +%= v.step;
    }
    colfunc = basecolfunc;
}

fn selectLight(room: *Sector) void {
    const level = (@as(i32, room.light) >> 4) + extralight;
    light = @intCast(@max(0, @min(15, level)));
}

fn palette(invisible: bool, frame: i32, level: i32) ?Bytes {
    if (invisible) return null;
    if (fixedcolormap) |colors| return colors;
    if (frame & bright != 0) return colormaps;
    return scalelight[light][@intCast(@min(47, level))];
}

fn place(v: *Visible, first: i32, last: i32, id: usize, flip: bool, scale: i32, inverse: i32) void {
    v.first = @max(0, first);
    v.last = @min(viewwidth - 1, last);
    v.patch = @intCast(id);
    v.scale = scale << @intCast(detailshift);
    v.step = if (flip) -%inverse else inverse;
    v.start = if (flip) spritewidth[id] - 1 else 0;
    v.start +%= v.step *% (v.first - first);
}

export fn R_ProjectSprite(m: *Actor) void {
    const x = m.x -% viewx;
    const y = m.y -% viewy;
    const depth = FixedMul(x, viewcos) +% FixedMul(y, viewsin);
    if (depth < 4 * unit) return;
    const lateral = FixedMul(x, viewsin) -% FixedMul(y, viewcos);
    if (@abs(lateral) > (depth << 2)) return;
    const scale = FixedDiv(projection, depth);
    const f = &sprites[@intCast(m.sprite)].frames[@intCast(m.frame & 0x7fff)];
    const rot = if (f.rotate != 0) (R_PointToAngle(m.x, m.y) -% m.angle +% 0x90000000) >> 29 else 0;
    const id: usize = @intCast(f.lumps[rot]);
    const left = lateral -% spriteoffset[id];
    const first = (centerxfrac +% FixedMul(left, scale)) >> 16;
    const last = ((centerxfrac +% FixedMul(left +% spritewidth[id], scale)) >> 16) - 1;
    if (first > viewwidth or last < 0) return;
    const v = R_NewVisSprite();
    place(v, first, last, id, f.flips[rot] != 0, scale, FixedDiv(unit, scale));
    v.flags = m.flags;
    v.x = m.x;
    v.y = m.y;
    v.bottom = m.z;
    v.top = m.z +% spritetopoffset[id];
    v.origin = v.top -% viewz;
    v.colors = palette(m.flags & shadow != 0, m.frame, @divTrunc(scale, @divTrunc(render_pitch, 320)) >> @intCast(12 - detailshift));
}

export fn R_AddSprites(room: *Sector) void {
    if (room.valid == validcount) return;
    room.valid = validcount;
    selectLight(room);
    var item = room.things;
    while (item) |m| : (item = m.next) R_ProjectSprite(m);
}

export fn R_DrawPSprite(p: *Overlay) void {
    const st = p.state.?;
    const f = &sprites[@intCast(st.sprite)].frames[@intCast(st.frame & 0x7fff)];
    const id: usize = @intCast(f.lumps[0]);
    const left = p.x -% (160 * unit) -% spriteoffset[id];
    const first = (centerxfrac +% FixedMul(left, pspritescale)) >> 16;
    const last = ((centerxfrac +% FixedMul(left +% spritewidth[id], pspritescale)) >> 16) - 1;
    if (first > viewwidth or last < 0) return;
    var v = Visible{};
    place(&v, first, last, id, f.flips[0] != 0, pspritescale, pspriteiscale);
    v.origin = 100 * unit + unit / 2 -% p.y +% spritetopoffset[id];
    const cloak = viewplayer.powers[2];
    v.colors = palette(cloak > 128 or cloak & 8 != 0, st.frame, 47);
    R_DrawVisSprite(&v, v.first, v.last);
}

export fn R_DrawPlayerSprites() void {
    selectLight(viewplayer.body.area.*);
    mfloorclip = &screenheightarray;
    mceilingclip = &negonearray;
    for (0..2) |i| {
        const p = &viewplayer.weapons[i];
        if (p.state != null) R_DrawPSprite(p);
    }
}

// Insert each image after the last one with equal scale.
export fn R_SortVisSprites() void {
    const head = &vsprsortedhead;
    head.next = head;
    head.prev = head;
    for (0..used) |i| {
        const v = &vissprites[i];
        var prev = head.prev.?;
        while (prev != head and prev.scale > v.scale) prev = prev.prev.?;
        const next = prev.next.?;
        v.prev = prev;
        v.next = next;
        prev.next = v;
        next.prev = v;
    }
}

fn wallCount() usize {
    return (@intFromPtr(ds_p) - @intFromPtr(&drawsegs)) / @sizeOf(DrawSeg);
}

export fn R_DrawSprite(v: *Visible) void {
    const start: usize = @intCast(v.first);
    const stop: usize = @intCast(v.last + 1);
    for (start..stop) |x| {
        clip_bottom[x] = -2;
        clip_top[x] = -2;
    }
    var i = wallCount();
    while (i > 0) {
        i -= 1;
        const d = &drawsegs[i];
        const first = @max(d.first, v.first);
        const last = @min(d.last, v.last);
        if (first > last or (d.mask == 0 and d.columns == null)) continue;
        if (@max(d.scale, d.end) < v.scale or
            (@min(d.scale, d.end) < v.scale and R_PointOnSegSide(v.x, v.y, d.wall) == 0))
        {
            if (d.columns != null) R_RenderMaskedSegRange(d, first, last);
            continue;
        }
        const below = d.mask & 1 != 0 and v.bottom < d.bottom;
        const above = d.mask & 2 != 0 and v.top > d.top;
        var x: usize = @intCast(first);
        while (x <= last) : (x += 1) {
            if (below and clip_bottom[x] == -2) clip_bottom[x] = d.below.?[x];
            if (above and clip_top[x] == -2) clip_top[x] = d.above.?[x];
        }
    }
    for (start..stop) |x| {
        if (clip_bottom[x] == -2) clip_bottom[x] = @intCast(viewheight);
        if (clip_top[x] == -2) clip_top[x] = -1;
    }
    mfloorclip = &clip_bottom;
    mceilingclip = &clip_top;
    R_DrawVisSprite(v, v.first, v.last);
}

export fn R_DrawMasked() void {
    R_SortVisSprites();
    const head = &vsprsortedhead;
    var v = head.next.?;
    while (v != head) : (v = v.next.?) R_DrawSprite(v);
    var i = wallCount();
    while (i > 0) {
        i -= 1;
        const d = &drawsegs[i];
        if (d.columns != null) R_RenderMaskedSegRange(d, d.first, d.last);
    }
    if (viewangleoffset == 0) R_DrawPlayerSprites();
}

const Picture = extern struct {
    pixels: [*]u16 = undefined,
    w: usize = 0,
    h: usize = 0,
    id: i32 = 0,
    shift: u8 = 0,
};
extern var art_shift: u8;

extern var render_pitch: i32;
extern var I_VideoBuffer: Bytes;
extern fn R_SpriteArt(id: i32, data: Name) *const Picture;

fn drawArt(v: *Visible, img: *const Picture) void {
    const shift: u5 = @intCast(art_shift);
    const lightmap = dc_colormap.?;
    const h: i32 = @intCast(img.h >> shift);
    const upper = @max(0, (sprtopscreen +% (unit - 1)) >> 16);
    const lower = @min(viewheight - 1, (sprtopscreen +% (spryscale *% h) -% 1) >> 16);
    var frac = v.start;
    var column = v.first;
    while (column <= v.last) : (column += 1) {
        const u = @as(u32, @bitCast(frac)) >> (16 - shift);
        frac +%= v.step;
        if (u >= img.w) continue;
        const x: usize = @intCast(column);
        const a = @max(upper, @as(i32, mceilingclip[x]) + 1);
        const b = @min(lower, @as(i32, mfloorclip[x]) - 1);
        var y: i32 = @intCast(a);
        while (y <= b) : (y += 1) {
            const q = v.origin +% ((y - (centeryfrac >> 16)) *% dc_iscale);
            const row = @as(u32, @bitCast(q)) >> (16 - shift);
            if (row >= img.h) continue;
            const c = img.pixels[row * img.w + u];
            if (c == 65535) continue;
            const k = if (v.flags & translation != 0) dc_translation[c] else c;
            I_VideoBuffer[@intCast(y * render_pitch + column)] = lightmap[k];
        }
    }
}
