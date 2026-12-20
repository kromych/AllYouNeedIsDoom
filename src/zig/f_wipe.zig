// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
extern var I_VideoBuffer: [*]u8;
extern fn I_ReadScreen(dest: [*]u8) void;
extern fn V_DrawBlock(x: i32, y: i32, w: i32, h: i32, buf: [*]u8) void;
extern fn V_MarkRect(x: i32, y: i32, w: i32, h: i32) void;
extern fn M_Random() i32;
extern fn Z_Malloc(bytes: c_int, tag: c_int, owner: ?*anyopaque) *anyopaque;
extern fn Z_Free(p: *anyopaque) void;

var active = false;
var before: [*]u8 = undefined;
var after: [*]u8 = undefined;
var heights: [*]i32 = undefined;

fn alloc(comptime T: type, n: usize) [*]T {
    return @ptrCast(@alignCast(Z_Malloc(@intCast(n * @sizeOf(T)), 1, null)));
}

fn capture() [*]u8 {
    const buf = alloc(u8, 320 * 200);
    I_ReadScreen(buf);
    return buf;
}

export fn wipe_StartScreen(_: i32, _: i32, _: i32, _: i32) c_int {
    before = capture();
    return 0;
}

export fn wipe_EndScreen(x: i32, y: i32, w: i32, h: i32) c_int {
    after = capture();
    V_DrawBlock(x, y, w, h, before);
    return 0;
}

fn pairs(buf: [*]u8) [*]u16 {
    return @ptrCast(@alignCast(buf));
}

fn transpose(buf: [*]u16, cols: usize, h: usize) void {
    const tmp = alloc(u16, cols * h);
    defer Z_Free(@ptrCast(tmp));
    for (0..h) |y| {
        for (0..cols) |x| tmp[x * h + y] = buf[y * cols + x];
    }
    @memcpy(buf[0 .. cols * h], tmp[0 .. cols * h]);
}

fn initMelt(w: usize, h: usize) void {
    transpose(pairs(before), w / 2, h);
    transpose(pairs(after), w / 2, h);
    // Two pixels share a column, but the RNG advances for each pixel.
    heights = alloc(i32, w);
    heights[0] = -@mod(M_Random(), 16);
    for (1..w) |x| {
        const p = heights[x - 1] + @mod(M_Random(), 3) - 1;
        heights[x] = @min(0, @max(-15, p));
    }
}

fn melt(cols: usize, h: usize, ticks: usize) bool {
    const src = pairs(before);
    const target = pairs(after);
    const dst = pairs(I_VideoBuffer);
    var done = true;
    for (0..ticks) |_| {
        for (0..cols) |x| {
            if (heights[x] < 0) {
                heights[x] += 1;
                done = false;
                continue;
            }
            const p: usize = @intCast(heights[x]);
            if (p >= h) continue;
            const split = @min(h, if (p < 16) 2 * p + 1 else p + 8);
            for (p..split) |y| dst[y * cols + x] = target[x * h + y];
            for (split..h) |y| dst[y * cols + x] = src[x * h + y - split];
            heights[x] = @intCast(split);
            done = false;
        }
    }
    return done;
}

fn fade(n: usize, ticks: i32) bool {
    var done = true;
    for (0..n) |i| {
        const a: i32 = I_VideoBuffer[i];
        const b: i32 = after[i];
        if (a == b) continue;
        done = false;
        I_VideoBuffer[i] = @intCast(@min(a + ticks, @max(a - ticks, b)));
    }
    return done;
}

export fn wipe_ScreenWipe(kind: c_int, _: i32, _: i32, width: i32, height: i32, ticks: i32) c_int {
    const w: usize = @intCast(width);
    const h: usize = @intCast(height);
    if (!active) {
        active = true;
        @memcpy(I_VideoBuffer[0 .. w * h], before[0 .. w * h]);
        if (kind == 1) initMelt(w, h);
    }
    V_MarkRect(0, 0, width, height);
    const done = if (kind == 1) melt(w / 2, h, @intCast(ticks)) else fade(w * h, ticks);
    if (!done) return 0;
    active = false;
    if (kind == 1) {
        Z_Free(@ptrCast(heights));
        Z_Free(@ptrCast(before));
        Z_Free(@ptrCast(after));
    }
    return 1;
}
