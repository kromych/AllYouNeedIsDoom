// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const width = 320;
const height = 200;
const Bytes = [*]u8;
const Name = [*]const u8;
const Style = enum { normal, flipped, tint, xla, shadow };
const Patch = extern struct { w: i16, h: i16, left: i16, top: i16, first: i32 };
const Clip = *const fn (*align(1) Patch, i32, i32) callconv(.c) i32;

export var tinttable: ?Bytes = null;
export var xlatab: ?Bytes = null;
export var dirtybox: [4]i32 = @splat(0);
var dest: ?Bytes = null;
var filter: ?Clip = null;
extern var I_VideoBuffer: Bytes;
extern var ui_coverage: [width * height]u8;
extern var usemouse: i32;
extern var mouse_acceleration: f32;
extern var mouse_threshold: i32;
extern fn M_AddToBox(box: *[4]i32, x: i32, y: i32) void;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern fn I_GetPaletteIndex(r: i32, g: i32, b: i32) i32;
extern fn W_CacheLumpName(name: Name, tag: i32) Bytes;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) Bytes;
extern fn Z_Free(p: Bytes) void;
extern fn M_WriteFile(path: Name, data: Bytes, length: i32) i32;
extern fn M_FileExists(path: Name) i32;
extern fn DoomShotName(out: Bytes, format: Name, index: i32, ext: Name) void;

fn check(x: i32, y: i32, w: i32, h: i32) void {
    if (x < 0 or y < 0 or w < 0 or h < 0 or x > width - w or y > height - h)
        I_Error("V_Draw: rectangle outside screen");
}

export fn V_Init() void {}
export fn V_UseBuffer(buf: Bytes) void {
    dest = buf;
}
export fn V_RestoreBuffer() void {
    dest = I_VideoBuffer;
}
export fn V_SetPatchClipCallback(callback: ?Clip) void {
    filter = callback;
}
export fn V_MarkRect(x: i32, y: i32, w: i32, h: i32) void {
    if (dest != I_VideoBuffer) return;
    M_AddToBox(&dirtybox, x, y);
    M_AddToBox(&dirtybox, x + w - 1, y + h - 1);
}

fn blit(x: i32, y: i32, w: i32, h: i32, src: Bytes, stride: i32) void {
    check(x, y, w, h);
    V_MarkRect(x, y, w, h);
    const n: usize = @intCast(w);
    var row: i32 = 0;
    while (row < h) : (row += 1) {
        const start: usize = @intCast((y + row) * width + x);
        const pos: usize = @intCast(row * stride);
        if (dest == I_VideoBuffer) @memset(ui_coverage[start..][0..n], 1);
        @memcpy(dest.?[start..][0..n], src[pos..][0..n]);
    }
}

export fn V_CopyRect(sx: i32, sy: i32, src: Bytes, w: i32, h: i32, x: i32, y: i32) void {
    check(sx, sy, w, h);
    blit(x, y, w, h, src + @as(usize, @intCast(sy * width + sx)), width);
}

export fn V_DrawBlock(x: i32, y: i32, w: i32, h: i32, src: Bytes) void {
    blit(x, y, w, h, src, w);
}

export fn V_DrawRawScreen(src: Bytes) void {
    if (dest == I_VideoBuffer) @memset(&ui_coverage, 1);
    @memcpy(dest.?[0 .. width * height], src[0 .. width * height]);
}

fn paint(left: i32, top: i32, p: *align(1) Patch, mode: Style) void {
    const x = left - p.left;
    const y = top - p.top;
    var w: i32 = p.w;
    const h: i32 = p.h;
    if (filter) |accept| {
        if ((mode == .normal or mode == .flipped or mode == .xla) and accept(p, x, y) == 0) return;
    }
    // Keep the center of widescreen pages and status bars on the original canvas.
    var first: usize = 0;
    if (mode == .normal and x == 0 and y == 0 and w > width and (h == height or h == 32)) {
        first = @intCast(@divTrunc(w - width, 2));
        w = width;
    }
    check(x, y, w, h);
    if (mode == .normal or mode == .flipped) V_MarkRect(x, y, w, h);
    const data: Bytes = @ptrCast(p);
    const starts: [*]align(1) i32 = @ptrCast(&p.first);
    const screen = dest.?;
    var col: i32 = 0;
    while (col < w) : (col += 1) {
        const index: usize = @intCast(if (mode == .flipped) w - 1 - col else col);
        var post = data + @as(usize, @intCast(starts[first + index]));
        while (post[0] != 255) {
            const row = y + post[0];
            const n: usize = post[1];
            var pos: usize = @intCast(row * width + x + col);
            for (0..n) |j| {
                const line = row + @as(i32, @intCast(j));
                if (line >= y + h) break;
                const pixel = post[3 + j];
                if (screen == I_VideoBuffer) ui_coverage[pos] = 1;
                switch (mode) {
                    .tint => screen[pos] = tinttable.?[@as(usize, screen[pos]) * 256 + pixel],
                    .xla => screen[pos] = xlatab.?[@as(usize, pixel) * 256 + screen[pos]],
                    .shadow => {
                        if (x + col + 2 < width and line + 2 < height) {
                            const shade = pos + 2 * width + 2;
                            if (screen == I_VideoBuffer) ui_coverage[shade] = 1;
                            screen[shade] = tinttable.?[@as(usize, screen[shade]) * 256];
                        }
                        screen[pos] = pixel;
                    },
                    else => screen[pos] = pixel,
                }
                pos += width;
            }
            post += n + 4;
        }
    }
}

export fn V_DrawPatch(x: i32, y: i32, p: *align(1) Patch) void {
    paint(x, y, p, .normal);
}
export fn V_DrawPatchDirect(x: i32, y: i32, p: *align(1) Patch) void {
    V_DrawPatch(x, y, p);
}
export fn V_DrawPatchFlipped(x: i32, y: i32, p: *align(1) Patch) void {
    paint(x, y, p, .flipped);
}
export fn V_DrawTLPatch(x: i32, y: i32, p: *align(1) Patch) void {
    paint(x, y, p, .tint);
}
export fn V_DrawAltTLPatch(x: i32, y: i32, p: *align(1) Patch) void {
    V_DrawTLPatch(x, y, p);
}
export fn V_DrawXlaPatch(x: i32, y: i32, p: *align(1) Patch) void {
    paint(x, y, p, .xla);
}
export fn V_DrawShadowedPatch(x: i32, y: i32, p: *align(1) Patch) void {
    paint(x, y, p, .shadow);
}
export fn V_LoadTintTable() void {
    tinttable = W_CacheLumpName("TINTTAB", 1);
}
export fn V_LoadXlaTable() void {
    xlatab = W_CacheLumpName("XLATAB", 1);
}

export fn V_DrawHorizLine(x: i32, y: i32, w: i32, c: i32) void {
    if (w <= 0) return;
    const pos: usize = @intCast(y * width + x);
    @memset(ui_coverage[pos..][0..@as(usize, @intCast(w))], 1);
    @memset(I_VideoBuffer[pos..][0..@as(usize, @intCast(w))], @as(u8, @truncate(@as(u32, @bitCast(c)))));
}

export fn V_DrawVertLine(x: i32, y: i32, h: i32, c: i32) void {
    var i: i32 = 0;
    while (i < h) : (i += 1) {
        const pos: usize = @intCast((y + i) * width + x);
        ui_coverage[pos] = 1;
        I_VideoBuffer[pos] = @truncate(@as(u32, @bitCast(c)));
    }
}

export fn V_DrawFilledBox(x: i32, y: i32, w: i32, h: i32, c: i32) void {
    var i: i32 = 0;
    while (i < h) : (i += 1) V_DrawHorizLine(x, y + i, w, c);
}

export fn V_DrawBox(x: i32, y: i32, w: i32, h: i32, c: i32) void {
    V_DrawHorizLine(x, y, w, c);
    V_DrawHorizLine(x, y + h - 1, w, c);
    V_DrawVertLine(x, y, h, c);
    V_DrawVertLine(x + w - 1, y, h, c);
}

fn word(buf: Bytes, pos: usize, value: i32) void {
    const v: u16 = @intCast(value);
    buf[pos] = @truncate(v);
    buf[pos + 1] = @truncate(v >> 8);
}

export fn WritePCXfile(path: Name, data: Bytes, w: i32, h: i32, palette: Bytes) void {
    const buf = Z_Malloc(w * h * 2 + 1000, 1, null);
    defer Z_Free(buf);
    @memset(buf[0..128], 0);
    buf[0] = 10;
    buf[1] = 5;
    buf[2] = 1;
    buf[3] = 8;
    word(buf, 8, w - 1);
    word(buf, 10, h - 1);
    word(buf, 12, w);
    word(buf, 14, h);
    buf[65] = 1;
    word(buf, 66, w);
    word(buf, 68, 2);
    var n: usize = 128;
    for (0..@as(usize, @intCast(w * h))) |i| {
        if (data[i] >= 192) {
            buf[n] = 193;
            n += 1;
        }
        buf[n] = data[i];
        n += 1;
    }
    buf[n] = 12;
    n += 1;
    @memcpy(buf[n..][0..768], palette[0..768]);
    _ = M_WriteFile(path, buf, @intCast(n + 768));
}

export fn V_ScreenShot(format: Name) void {
    var name: [16]u8 = undefined;
    for (0..100) |i| {
        DoomShotName(&name, format, @intCast(i), "pcx");
        if (M_FileExists(&name) == 0) {
            WritePCXfile(&name, I_VideoBuffer, width, height, W_CacheLumpName("PLAYPAL", 8));
            return;
        }
    }
    I_Error("V_ScreenShot: no available filename");
}

export fn V_DrawMouseSpeedBox(speed: i32) void {
    const bg = I_GetPaletteIndex(119, 119, 119);
    const border = I_GetPaletteIndex(85, 85, 85);
    const red = I_GetPaletteIndex(255, 0, 0);
    const black = I_GetPaletteIndex(0, 0, 0);
    const yellow = I_GetPaletteIndex(255, 255, 0);
    const white = I_GetPaletteIndex(255, 255, 255);
    const a = mouse_acceleration;
    const limit = mouse_threshold;
    if (usemouse == 0 or limit <= 0 or a <= 0 or (a > 0.99 and a < 1.01)) return;
    V_DrawFilledBox(190, 15, 120, 9, bg);
    V_DrawBox(190, 15, 120, 9, border);
    const original = if (speed < limit) speed else limit + @as(i32, @intFromFloat(@as(f32, @floatFromInt(speed - limit)) / a));
    const n = @min(119, @divTrunc(original * 40, limit));
    V_DrawHorizLine(191, 19, 118, black);
    V_DrawHorizLine(191, 19, @min(n, 40), white);
    if (n >= 40) V_DrawHorizLine(230, 19, n - 40, yellow);
    V_DrawVertLine(230, 16, 7, red);
}
