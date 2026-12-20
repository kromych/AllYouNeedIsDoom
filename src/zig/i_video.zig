// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const width = 320;
const height = 200;
const pitch = 640;
const Text = [*:0]const u8;

export var I_VideoBuffer: ?[*]u8 = null;
export var usegamma: i32 = 0;
export var fb_scaling: i32 = 1;
export var screenvisible: c_int = 0;
export var screensaver_mode: c_int = 0;
export var usemouse: c_int = 0;
export var mouse_acceleration: f32 = 2.0;
export var mouse_threshold: i32 = 10;

extern var gammatable: [5][256]u8;
extern var myargv: [*]Text;
extern var DG_ScreenBuffer: [*]u8;
extern fn DG_DrawFrame() void;
extern fn DG_SetWindowTitle(s: Text) void;
extern fn M_CheckParmWithArgs(arg: Text, count: i32) i32;
extern fn DoomVideoLog(bits: i32, scale: i32, manual: i32) void;
extern fn I_InitInput() void;
extern fn I_GetEvent() void;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) [*]u8;
extern fn Z_Free(ptr: [*]u8) void;
extern fn I_Error(fmt: Text, ...) noreturn;
extern fn strcmp(a: Text, b: Text) c_int;
extern fn atoi(s: Text) c_int;
extern fn puts(s: Text) c_int;

var bits: i32 = 32;
var wide: [256]u32 = @splat(0);
var narrow: [256]u16 = @splat(0);

export fn I_SetPalette(src: [*]const u8) void {
    const ramp = &gammatable[@intCast(usegamma)];
    for (0..256) |i| {
        const r: u32 = ramp[src[3 * i]];
        const g: u32 = ramp[src[3 * i + 1]];
        const b: u32 = ramp[src[3 * i + 2]];
        wide[i] = (r << 16) | (g << 8) | b;
        narrow[i] = @intCast(((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3));
    }
}

export fn cmap_to_rgb565(dst: [*]u16, src: [*]const u8, count: i32) void {
    const scale: usize = @intCast(fb_scaling);
    for (0..@as(usize, @intCast(count))) |i| dst[i * scale] = narrow[src[i]];
}

fn expand(comptime T: type, dst: [*]T, src: []const u8, colors: *const [256]T) void {
    const scale: usize = @intCast(fb_scaling);
    for (src, 0..) |index, i| {
        const color = colors[index];
        for (0..scale) |x| dst[i * scale + x] = color;
    }
}

export fn cmap_to_fb(dst: [*]u8, src: [*]const u8, count: i32) void {
    const row = src[0..@intCast(count)];
    if (bits == 16) {
        expand(u16, @ptrCast(@alignCast(dst)), row, &narrow);
    } else {
        expand(u32, @ptrCast(@alignCast(dst)), row, &wide);
    }
}

export fn I_InitGraphics() void {
    const mode = M_CheckParmWithArgs("-gfxmode", 1);
    bits = 32;
    if (mode > 0) {
        const value = myargv[@intCast(mode + 1)];
        if (strcmp(value, "rgb565") == 0) {
            bits = 16;
        } else if (strcmp(value, "rgba8888") != 0) {
            I_Error("Unknown gfxmode value");
        }
    }
    const scaling = M_CheckParmWithArgs("-scaling", 1);
    fb_scaling = if (scaling > 0) atoi(myargv[@intCast(scaling + 1)]) else 2;
    if (fb_scaling < 1 or fb_scaling > 2) I_Error("Invalid framebuffer scale");
    DoomVideoLog(bits, fb_scaling, scaling);
    I_VideoBuffer = Z_Malloc(width * height, 1, null);
    screenvisible = 1;
    I_InitInput();
}

export fn I_ShutdownGraphics() void {
    Z_Free(I_VideoBuffer.?);
}

export fn I_FinishUpdate() void {
    const scale: usize = @intCast(fb_scaling);
    const bytes: usize = if (bits == 16) 2 else 4;
    const stride = pitch * bytes;
    const left = (pitch - width * scale) / 2;
    for (0..height) |y| {
        const row = DG_ScreenBuffer + (y * scale * pitch + left) * bytes;
        cmap_to_fb(row, I_VideoBuffer.? + y * width, width);
        if (scale == 2) @memcpy(row[stride .. 2 * stride], row[0..stride]);
    }
    DG_DrawFrame();
}

export fn I_ReadScreen(dst: [*]u8) void {
    @memcpy(dst[0 .. width * height], I_VideoBuffer.?[0 .. width * height]);
}

// The original lookup uses an independent, all-zero 565 table.
export fn I_GetPaletteIndex(_: i32, _: i32, _: i32) i32 {
    _ = puts("I_GetPaletteIndex");
    return 0;
}

export fn I_SetWindowTitle(s: Text) void {
    DG_SetWindowTitle(s);
}
export fn I_StartTic() void {
    I_GetEvent();
}
export fn I_StartFrame() void {}
export fn I_UpdateNoBlit() void {}
export fn I_BeginRead() void {}
export fn I_EndRead() void {}
export fn I_GraphicsCheckCommandLine() void {}
export fn I_SetGrabMouseCallback(_: ?*const fn () callconv(.c) c_int) void {}
export fn I_EnableLoadingDisk() void {}
export fn I_BindVideoVariables() void {}
export fn I_DisplayFPSDots(_: c_int) void {}
export fn I_CheckIsScreensaver() void {}

// The world has a separate indexed target. Keep the original buffer for
// the status bar, menus, transitions and save thumbnails.
export var render_pitch: i32 = 320;
export var art_shift: u8 = 0;
export var world_rows: usize = 0;
// Input can arrive between drawing walls and sprites. Latch it once per view.
var requested: usize = 0;
var render_factor: usize = 1;
var artwork: u8 = 3;
var mmpx = false;
export fn R_GetFilterPreference() i32 {
    return @intFromBool(mmpx);
}
var cached_shift: u8 = 0;
extern fn R_ClearArt() void;
var world: [1280 * 800]u8 = @splat(0);
// A menu pixel can match the world sample but cover other subpixels.
export var ui_coverage: [width * height]u8 = @splat(0);
var saved: ?[*]u8 = null;

extern fn DesktopPreference(index: i32, fallback: i32) i32;
export fn R_GetRenderPreference() i32 {
    return @intCast(requested);
}
export fn R_GetArtPreference() i32 {
    return @as(i32, 1) << @intCast(artwork);
}

fn factor(name: Text, index: i32, maximum: u8) u8 {
    if (M_CheckParmWithArgs(name, 0) == 0) {
        const n = DesktopPreference(index, maximum);
        return if (n > 0 and n <= maximum and n & (n - 1) == 0) @intCast(n) else maximum;
    }
    const i = M_CheckParmWithArgs(name, 1);
    if (i != 0) {
        const arg = myargv[@intCast(i + 1)];
        if (strcmp(arg, "1") == 0) return 1;
        if (strcmp(arg, "2") == 0) return 2;
        if (strcmp(arg, "4") == 0) return 4;
        if (maximum == 8 and strcmp(arg, "8") == 0) return 8;
    }
    I_Error("Use 1, 2 or 4 for -render-scale and 1, 2, 4 or 8 for -art-scale.");
}

export fn R_ConfigureView() bool {
    if (M_CheckParmWithArgs("-classic", 0) != 0) return false;
    requested = factor("-render-scale", 0, 4);
    artwork = @ctz(factor("-art-scale", 1, 8));
    mmpx = M_CheckParmWithArgs("-mmpx", 0) != 0 or
        (M_CheckParmWithArgs("-scale2x", 0) == 0 and DesktopPreference(2, 0) == 1);
    return true;
}

export fn R_CycleScale(key: usize) void {
    if (key == 300) {
        requested = if (requested == 4) 1 else requested * 2;
    } else artwork = (artwork + 1) % 4;
}

export fn R_BeginView() bool {
    if (requested == 0) return false;
    if (cached_shift != artwork) {
        R_ClearArt();
        cached_shift = artwork;
    }
    render_factor = requested;
    saved = I_VideoBuffer;
    I_VideoBuffer = &world;
    render_pitch = @intCast(width * render_factor);
    art_shift = artwork;
    return true;
}

export fn R_EndView(h: i32) void {
    const scale = render_factor;
    world_rows = @as(usize, @intCast(h)) / scale;
    for (0..world_rows) |y| {
        for (0..width) |x| {
            const i = y * width + x;
            ui_coverage[i] = 0;
            saved.?[i] = world[(y * width * scale + x) * scale];
        }
    }
    I_VideoBuffer = saved;
    render_pitch = width;
    art_shift = 0;
}

export fn R_PresentView(dst: [*]u32) void {
    const ui = I_VideoBuffer.?;
    const scale = render_factor;
    const ratio = 4 / scale;
    var colors: [256]u32 = undefined;
    for (0..256) |i| {
        const p = wide[i];
        colors[i] = 0xff000000 | ((p & 255) << 16) | (p & 0xff00) | (p >> 16);
    }
    for (0..800) |y| {
        const row = dst + y * 1280;
        if (y % ratio != 0) {
            @memcpy(row[0..1280], (row - 1280)[0..1280]);
            continue;
        }
        for (0..width) |x| {
            const i = y / 4 * width + x;
            if (y / 4 < world_rows and ui_coverage[i] == 0) {
                const src = (y / ratio * width + x) * scale;
                inline for (0..4) |j| row[4 * x + j] = colors[world[src + j / ratio]];
            } else {
                @memset(row[4 * x ..][0..4], colors[ui[i]]);
            }
        }
    }
}
