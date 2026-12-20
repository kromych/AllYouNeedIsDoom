// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const width = 320;
const height = 200 - 32;
const permanent = 1;
const cache = 8;
const commercial = 2;
const Pixels = [*]u8;

extern var I_VideoBuffer: Pixels;
extern var centery: i32;
extern var colormaps: Pixels;
extern var gamemode: c_int;
extern fn Z_Malloc(n: c_int, tag: c_int, user: ?*anyopaque) Pixels;
extern fn Z_Free(ptr: Pixels) void;
extern fn W_CacheLumpName(name: [*:0]const u8, tag: c_int) Pixels;
extern fn R_CacheFlat(name: [*]const u8) Pixels;
extern fn V_UseBuffer(buffer: Pixels) void;
extern fn V_RestoreBuffer() void;
extern fn V_DrawPatch(x: i32, y: i32, patch: Pixels) void;
extern fn V_MarkRect(x: i32, y: i32, w: i32, h: i32) void;

export var viewwidth: i32 = 0;
export var viewheight: i32 = 0;
export var scaledviewwidth: i32 = 0;
export var viewwindowx: i32 = 0;
export var viewwindowy: i32 = 0;
var rows: [800]Pixels = undefined;
var background: ?Pixels = null;

export fn R_InitBuffer(w: i32, h: i32) void {
    viewwindowx = (render_pitch - w) >> 1;
    viewwindowy = if (w == render_pitch) 0 else (height - h) >> 1;
    var y: i32 = 0;
    while (y < h) : (y += 1) {
        const start: usize = @intCast((y + viewwindowy) * render_pitch + viewwindowx);
        rows[@intCast(y)] = I_VideoBuffer + start;
    }
}

export var dc_x: i32 = 0;
export var dc_yl: i32 = 0;
export var dc_yh: i32 = 0;
export var dc_iscale: i32 = 0;
export var dc_texturemid: i32 = 0;
export var dc_source: Pixels = undefined;
export var dc_colormap: Pixels = undefined;
export var dc_translation: Pixels = undefined;
export var translationtables: Pixels = undefined;

fn column(comptime scale: i32, comptime player: bool) void {
    if (dc_yl > dc_yh) return;
    const x: usize = @intCast(dc_x * scale);
    var dest = rows[@intCast(dc_yl)] + x;
    var frac = dc_texturemid +% ((dc_yl - centery) *% dc_iscale);
    var y = dc_yl;
    while (y <= dc_yh) : (y += 1) {
        const row = frac >> 16;
        const color = if (player)
            dc_translation[dc_source[@intCast(row)]]
        else
            dc_source[@intCast(row & 127)];
        dest[0] = dc_colormap[color];
        if (scale == 2) dest[1] = dest[0];
        frac +%= dc_iscale;
        dest += @as(usize, @intCast(render_pitch));
    }
}

export fn R_DrawColumn() void {
    column(1, false);
}
export fn R_DrawColumnLow() void {
    column(2, false);
}
export fn R_DrawTranslatedColumn() void {
    column(1, true);
}
export fn R_DrawTranslatedColumnLow() void {
    column(2, true);
}

export fn R_InitTranslationTables() void {
    translationtables = Z_Malloc(3 * 256, permanent, null);
    for (0..256) |i| {
        const color: u8 = @intCast(i);
        const green = color >= 0x70 and color < 0x80;
        translationtables[i] = if (green) color - 0x10 else color;
        translationtables[i + 256] = if (green) color - 0x30 else color;
        translationtables[i + 512] = if (green) color - 0x50 else color;
    }
}

const offsets = [_]i32{
    1, -1, 1,  -1, 1, 1, -1, 1,  1, -1, 1, 1, 1,  -1, 1, 1, 1,  -1, -1, -1, -1,
    1, -1, -1, 1,  1, 1, 1,  -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, -1, -1, -1, 1,
    1, 1,  1,  -1, 1, 1, -1, 1,
};
export var fuzzpos: c_int = 0;

fn fuzz(comptime scale: i32) void {
    if (dc_yl == 0) dc_yl = 1;
    if (dc_yh == viewheight - 1) dc_yh -= 1;
    const x: usize = @intCast(dc_x * scale);
    var y = dc_yl;
    while (y <= dc_yh) : (y += 1) {
        const neighbor = y + offsets[@intCast(fuzzpos)];
        const src = rows[@intCast(neighbor)];
        const dst = rows[@intCast(y)];
        inline for (0..scale) |i| {
            dst[x + i] = colormaps[1536 + @as(usize, src[x + i])];
        }
        fuzzpos += 1;
        if (fuzzpos == offsets.len) fuzzpos = 0;
    }
}

export fn R_DrawFuzzColumn() void {
    fuzz(1);
}
export fn R_DrawFuzzColumnLow() void {
    fuzz(2);
}

export var ds_y: i32 = 0;
export var ds_x1: i32 = 0;
export var ds_x2: i32 = 0;
export var ds_xfrac: i32 = 0;
export var ds_yfrac: i32 = 0;
export var ds_xstep: i32 = 0;
export var ds_ystep: i32 = 0;
export var ds_source: Pixels = undefined;
export var ds_colormap: Pixels = undefined;

// Keep the carry from y into x when incrementing the packed coordinates.
fn coords(x: i32, y: i32) u32 {
    const u: u32 = @bitCast(x);
    const v: u32 = @bitCast(y);
    return ((u << 10) & 0xffff0000) | ((v >> 6) & 0xffff);
}

fn span(comptime scale: i32) void {
    var pos = coords(ds_xfrac, ds_yfrac);
    const step = coords(ds_xstep, ds_ystep);
    const count: usize = @intCast(ds_x2 - ds_x1 + 1);
    ds_x1 *= scale;
    ds_x2 *= scale;
    var dest = rows[@intCast(ds_y)] + @as(usize, @intCast(ds_x1));
    for (0..count) |_| {
        const spot = (pos >> 26) | ((pos >> 4) & 0xfc0);
        const texel: u8 = if (art_shift == 0) ds_source[spot] else blk: {
            const shift: u5 = @intCast(art_shift);
            const side = @as(u32, 64) << shift;
            const x = (pos >> (26 - shift)) & (side - 1);
            const y = (pos >> (10 - shift)) & (side - 1);
            break :blk @intCast(flat_pixels[y * side + x]);
        };
        const color = ds_colormap[texel];
        dest[0] = color;
        if (scale == 2) dest[1] = color;
        dest += scale;
        pos +%= step;
    }
}

export fn R_DrawSpan() void {
    span(1);
}
export fn R_DrawSpanLow() void {
    span(2);
}

fn lump(name: [*:0]const u8) Pixels {
    return W_CacheLumpName(name, cache);
}

export fn R_FillBackScreen() void {
    if (scaledviewwidth == width) {
        if (background) |buf| Z_Free(buf);
        background = null;
        return;
    }
    if (background == null) background = Z_Malloc(width * height, permanent, null);
    const buf = background.?;
    const tile = R_CacheFlat(if (gamemode == commercial) "GRNROCK" else "FLOOR7_2");
    for (0..height) |y| {
        const src = tile + (y % 64) * 64;
        for (0..width / 64) |block| {
            const dst = buf + y * width + block * 64;
            @memcpy(dst[0..64], src[0..64]);
        }
    }

    V_UseBuffer(buf);
    defer V_RestoreBuffer();
    const left = viewwindowx - 8;
    const right = viewwindowx + scaledviewwidth;
    const top = viewwindowy - 8;
    const bottom = viewwindowy + viewheight;
    const t = lump("brdr_t");
    const b = lump("brdr_b");
    const l = lump("brdr_l");
    const r = lump("brdr_r");
    var x = viewwindowx;
    while (x < right) : (x += 8) {
        V_DrawPatch(x, top, t);
        V_DrawPatch(x, bottom, b);
    }
    var y = viewwindowy;
    while (y < bottom) : (y += 8) {
        V_DrawPatch(left, y, l);
        V_DrawPatch(right, y, r);
    }
    V_DrawPatch(left, top, lump("brdr_tl"));
    V_DrawPatch(right, top, lump("brdr_tr"));
    V_DrawPatch(left, bottom, lump("brdr_bl"));
    V_DrawPatch(right, bottom, lump("brdr_br"));
}

export fn R_VideoErase(start: u32, count: i32) void {
    const buf = background orelse return;
    const end = start + @as(usize, @intCast(count));
    @memcpy(I_VideoBuffer[start..end], buf[start..end]);
}

export fn R_DrawViewBorder() void {
    if (scaledviewwidth == width) return;
    const top = @divTrunc(height - viewheight, 2);
    const side = @divTrunc(width - scaledviewwidth, 2);
    const n = top * width + side;
    R_VideoErase(0, n);
    R_VideoErase(@intCast((viewheight + top) * width - side), n);
    var y: i32 = 1;
    while (y < viewheight) : (y += 1) {
        R_VideoErase(@intCast((top + y) * width - side), 2 * side);
    }
    V_MarkRect(0, 0, width, height);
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
extern var flat_pixels: [*]u16;
extern fn R_WallArt(id: i32) *const Picture;

export fn R_DrawTexture(id: i32, u: i32) void {
    if (dc_yl > dc_yh) return;
    const img = R_WallArt(id);
    const shift: u5 = @intCast(art_shift);
    const x = @as(usize, @as(u32, @bitCast(u)) >> (16 - shift)) & (img.w - 1);
    var dst = rows[@intCast(dc_yl)] + @as(usize, @intCast(dc_x));
    var frac = dc_texturemid +% ((dc_yl - centery) *% dc_iscale);
    var y = dc_yl;
    while (y <= dc_yh) : (y += 1) {
        const v = (@as(u32, @bitCast(frac)) >> (16 - shift)) & ((@as(u32, 128) << shift) - 1);
        const c = img.pixels[(v % img.h) * img.w + x];
        dst[0] = if (c == 65535) dc_colormap[dc_source[v >> shift]] else dc_colormap[c];
        dst += @as(usize, @intCast(render_pitch));
        frac +%= dc_iscale;
    }
}

// A two-sided midtexture does not repeat vertically. Leave gaps untouched.
export fn R_DrawGrate(id: i32, col: i32) void {
    if (dc_yl > dc_yh) return;
    const img = R_WallArt(id);
    const shift: u5 = @intCast(art_shift);
    const x = @as(usize, @intCast(col)) & (img.w - 1);
    var dst = rows[@intCast(dc_yl)] + @as(usize, @intCast(dc_x));
    var frac = dc_texturemid +% ((dc_yl - centery) *% dc_iscale);
    var y = dc_yl;
    while (y <= dc_yh) : (y += 1) {
        const v = @as(u32, @bitCast(frac)) >> (16 - shift);
        if (v < img.h) {
            const c = img.pixels[v * img.w + x];
            if (c != 65535) dst[0] = dc_colormap[c];
        }
        dst += @as(usize, @intCast(render_pitch));
        frac +%= dc_iscale;
    }
}
