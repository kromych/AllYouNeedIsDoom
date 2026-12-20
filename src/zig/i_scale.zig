// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Palette = [*]const u8;
const Mode = extern struct {
    width: i32,
    height: i32,
    init: ?*const fn (Palette) callconv(.c) void = null,
    draw: *const fn (i32, i32, i32, i32) callconv(.c) i32,
    poor: i32 = 0,
};

extern fn Z_Malloc(bytes: i32, tag: i32, owner: ?*anyopaque) [*]u8;
extern fn Z_Free(ptr: [*]u8) void;
extern fn M_CheckParm(name: [*:0]const u8) i32;
extern fn puts(line: [*:0]const u8) i32;

var source: [*]const u8 = undefined;
var target: [*]u8 = undefined;
var pitch: usize = 0;
var fifth: ?[*]u8 = null;
var two_fifths: ?[*]u8 = null;
var half: ?[*]u8 = null;

export fn I_InitScale(src: [*]const u8, dst: [*]u8, stride: i32) void {
    source = src;
    target = dst;
    pitch = @intCast(stride);
}

fn closest(p: Palette, rgb: [3]i32) u8 {
    var best: u8 = 0;
    var distance: i32 = 200000;
    for (0..256) |i| {
        const r = rgb[0] - p[i * 3];
        const g = rgb[1] - p[i * 3 + 1];
        const b = rgb[2] - p[i * 3 + 2];
        const d = r * r + g * g + b * b;
        if (d == 0) return @intCast(i);
        if (d < distance) {
            best = @intCast(i);
            distance = d;
        }
    }
    return best;
}

fn table(p: Palette, weight: i32) [*]u8 {
    const t = Z_Malloc(65536, 1, null);
    for (0..256) |a| {
        for (0..256) |b| {
            var rgb: [3]i32 = undefined;
            for (0..3) |c| {
                const x: i32 = p[3 * a + c];
                const y: i32 = p[3 * b + c];
                rgb[c] = @divTrunc(x * weight + y * (100 - weight), 100);
            }
            t[a * 256 + b] = closest(p, rgb);
        }
    }
    return t;
}

fn stretchTables(p: Palette) callconv(.c) void {
    if (fifth != null) return;
    _ = puts("I_InitStretchTables: Generating lookup tables....");
    fifth = table(p, 20);
    two_fifths = table(p, 40);
}

fn halfTable(p: Palette) callconv(.c) void {
    if (half != null) return;
    _ = puts("I_InitSquashTable: Generating lookup table..");
    half = table(p, 50);
}

export fn I_ResetScaleTables(p: Palette) void {
    if (fifth) |t| {
        Z_Free(t);
        Z_Free(two_fifths.?);
        _ = puts("I_ResetScaleTables: Regenerating lookup tables..");
        fifth = table(p, 20);
        two_fifths = table(p, 40);
    }
    if (half) |t| {
        Z_Free(t);
        _ = puts("I_ResetScaleTables: Regenerating lookup table..");
        half = table(p, 50);
    }
}

// The first sample covers up to five fifths of an output pixel.
// At 800x600, a pair of inputs covers exactly five outputs.
fn sample(index: usize, stride: usize, coverage: usize, span: usize) u8 {
    if (coverage >= span) return source[index];
    const a: usize = source[index];
    const b: usize = source[index + stride];
    if (span == 2) return half.?[a * 256 + b];
    return switch (coverage) {
        1 => fifth.?[a * 256 + b],
        2 => two_fifths.?[a * 256 + b],
        3 => two_fifths.?[b * 256 + a],
        else => fifth.?[b * 256 + a],
    };
}

fn repeat(line: []u8, n: usize) void {
    for (1..n) |i| {
        const dst = line.ptr + i * pitch;
        @memcpy(dst[0..line.len], line);
    }
}

fn magnify(n: usize, x: usize, y: usize, right: usize, bottom: usize) void {
    for (y..bottom) |j| {
        const line = target + j * n * pitch;
        for (x..right) |i| {
            @memset(line[i * n ..][0..n], source[320 * j + i]);
        }
        repeat(line[x * n .. right * n], n);
    }
}

fn stretch(n: usize) void {
    const scan = n == 5 and M_CheckParm("-scanline") > 0;
    const period = n * 6;
    for (0..n * 240) |j| {
        const line = target + j * pitch;
        if (scan and j % 3 == 2) {
            @memset(line[0..1600], 0);
            continue;
        }
        const row = 5 * j / period;
        const coverage = period - 5 * j % period;
        for (0..320) |i| {
            @memset(line[i * n ..][0..n], sample(row * 320 + i, 320, coverage, 5));
        }
    }
}

fn squash(n: usize) void {
    const width: usize = if (n == 3) 800 else n * 256;
    const span: usize = if (n == 3) 2 else 5;
    const period: usize = if (n == 3) 5 else 4 * n;
    for (0..200) |j| {
        const line = target + j * n * pitch;
        for (0..width) |i| {
            const pos = i * span;
            line[i] = sample(320 * j + pos / period, 1, period - pos % period, span);
        }
        repeat(line[0..width], n);
    }
}

const Aspect = enum { plain, tall, narrow };
fn mode(comptime kind: Aspect, comptime n: usize) Mode {
    const Callback = struct {
        fn draw(x: i32, y: i32, r: i32, b: i32) callconv(.c) i32 {
            if (kind == .plain) {
                magnify(n, @intCast(x), @intCast(y), @intCast(r), @intCast(b));
            } else {
                if (x != 0 or y != 0 or r != 320 or b != 200) return 0;
                if (kind == .tall) stretch(n) else squash(n);
            }
            return 1;
        }
    };
    return .{
        .width = if (kind == .narrow) (if (n == 3) 800 else 256 * n) else 320 * n,
        .height = if (kind == .tall) 240 * n else 200 * n,
        .init = if (kind == .plain) null else if (kind == .narrow and n == 3) &halfTable else &stretchTables,
        .draw = &Callback.draw,
        .poor = @intFromBool(kind != .plain and n == 1),
    };
}

export var mode_scale_1x = mode(.plain, 1);
export var mode_scale_2x = mode(.plain, 2);
export var mode_scale_3x = mode(.plain, 3);
export var mode_scale_4x = mode(.plain, 4);
export var mode_scale_5x = mode(.plain, 5);
export var mode_stretch_1x = mode(.tall, 1);
export var mode_stretch_2x = mode(.tall, 2);
export var mode_stretch_3x = mode(.tall, 3);
export var mode_stretch_4x = mode(.tall, 4);
export var mode_stretch_5x = mode(.tall, 5);
export var mode_squash_1x = mode(.narrow, 1);
export var mode_squash_2x = mode(.narrow, 2);
export var mode_squash_3x = mode(.narrow, 3);
export var mode_squash_4x = mode(.narrow, 4);
export var mode_squash_5x = mode(.narrow, 5);
