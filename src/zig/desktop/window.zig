// SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*:0]const u8;
const Texture = extern struct { id: u32, width: i32, height: i32, levels: i32, format: i32 };
const Image = extern struct { data: *anyopaque, width: i32, height: i32, levels: i32, format: i32 };
const Rect = extern struct { x: f32, y: f32, w: f32, h: f32 };
const Delta = extern struct { x: f32, y: f32 };
const Event = extern struct { kind: i32, buttons: i32, dx: i32, dy: i32, unused: i32 };

extern var DG_ScreenBuffer: [*]u32;
extern fn DoomInitTables() void;
extern fn doomgeneric_Create(argc: i32, argv: [*][*:0]u8) void;
extern fn doomgeneric_Tick() void;
extern fn I_Quit() void;
extern fn I_AtExit(run: *const fn () callconv(.c) void, error_hook: i32) void;
extern fn D_GrabMouseCallback() i32;
extern fn D_PostEvent(event: *const Event) void;
extern fn M_CheckParm(name: Text) i32;
extern fn strdup(s: Text) [*:0]u8;
extern fn free(p: *anyopaque) void;
extern fn exit(status: i32) noreturn;

extern fn GetWorkingDirectory() Text;
extern fn GetApplicationDirectory() Text;
extern fn D_SetGameDirectory(path: Text) void;
extern fn ChangeDirectory(path: Text) i32;
extern fn SetConfigFlags(flags: u32) void;
extern fn InitWindow(w: i32, h: i32, title: Text) void;
extern fn IsWindowReady() bool;
extern fn SetExitKey(key: i32) void;
extern fn CloseWindow() void;
extern fn WindowShouldClose() bool;
extern fn IsWindowFocused() bool;
extern fn GetScreenWidth() i32;
extern fn GetScreenHeight() i32;
extern fn GetRenderWidth() i32;
extern fn GetRenderHeight() i32;
extern fn GetTime() f64;
extern fn WaitTime(seconds: f64) void;
extern fn BeginDrawing() void;
extern fn EndDrawing() void;
extern fn rlClearToBlack() void;
extern fn rlLoadImageTexture(tex: *Texture, image: *const Image) void;
extern fn rlRefreshTexture(tex: *const Texture, data: *const anyopaque) void;
extern fn rlDrawImageTexture(tex: *const Texture, src: *const Rect, dst: *const Rect) void;
extern fn rlReleaseTexture(tex: *const Texture) void;
extern fn rlDrawRenderBatchActive() void;
extern fn rlReadScreenPixels(w: i32, h: i32) *anyopaque;
extern fn rlImageColors(src: *const Image) *anyopaque;
extern fn UnloadImageColors(p: *anyopaque) void;
extern fn SaveFileData(name: Text, p: *anyopaque, n: i32) bool;
extern fn IsKeyDown(key: i32) bool;
extern fn IsMouseButtonDown(index: i32) bool;
extern fn rlGetMouseDelta(delta: *Delta) void;
extern fn DisableCursor() void;
extern fn EnableCursor() void;

var texture: Texture = undefined;
extern fn R_ConfigureView() bool;
extern fn R_CycleScale(key: usize) void;
extern fn R_PresentView(dst: [*]u32) void;
var enhanced = false;
var rgba: [1280 * 800]u32 = @splat(0);
var held: [347]bool = @splat(false);
var sent: [347]u8 = @splat(0);
var captured = false;
var testing = false;
var cycle_test = false;
var timed = false;
var finished = false;
var clock: u64 = 35000;
var frames: i32 = 0;
var changes: i32 = 0;

fn source() Image {
    return .{ .data = &rgba, .width = if (enhanced) 1280 else 640, .height = if (enhanced) 800 else 400, .levels = 1, .format = 7 };
}

export fn DesktopSmoke() i32 {
    return @intFromBool(testing);
}

extern fn DoomPreferencesPath() ?Text;
extern fn DoomTempPath(path: Text) ?[*:0]u8;
extern fn DoomReplaceFile(tmp: Text, path: Text) i32;
extern fn fopen(path: Text, mode: Text) ?*anyopaque;
extern fn fread(p: *anyopaque, width: usize, n: usize, file: *anyopaque) usize;
extern fn fwrite(p: *const anyopaque, width: usize, n: usize, file: *anyopaque) usize;
extern fn fclose(file: *anyopaque) i32;
extern fn remove(path: Text) i32;
extern fn strlen(text: [*]const u8) usize;
extern fn DoomFormatInt(p: [*]u8, n: usize, fmt: Text, i: i32) void;
extern fn R_GetRenderPreference() i32;
extern fn R_GetArtPreference() i32;
extern fn R_GetFilterPreference() i32;
extern fn I_UpdateSound() void;
extern fn ST_GodMode() i32;
extern var musicVolume: i32;
extern var sfxVolume: i32;
extern var mouseSensitivity: i32;
extern var mousex: i32;
extern var screenblocks: i32;
extern var detailLevel: i32;
extern var showMessages: i32;
extern var usegamma: i32;

// Shared desktop settings. Bindings contain raylib keyboard codes.
const labels = [_]Text{
    "render_scale=",      "art_scale=",    "mmpx=",        "music_volume=",  "sfx_volume=",
    "mouse_sensitivity=", "screenblocks=", "detaillevel=", "show_messages=", "usegamma=",
    "key_forward=",       "key_backward=", "key_left=",    "key_right=",     "key_use=",
    "key_fire=",          "key_run=",      "always_run=",
};
var prefs = [_]i32{ 4, 8, 0, 8, 8, 5, 10, 0, 1, 0, 87, 83, 65, 68, 69, 341, 340, 0 };
var config: ?Text = null;

export fn DesktopPreference(i: i32, fallback: i32) i32 {
    return if (i >= 0 and i < prefs.len) prefs[@intCast(i)] else fallback;
}

fn valid(i: usize, n: i32) bool {
    return switch (i) {
        0, 1 => n == 1 or n == 2 or n == 4 or (i == 1 and n == 8),
        2, 7, 8, 17 => n <= 1,
        3, 4 => n <= 15,
        5 => n <= 9,
        6 => n >= 3 and n <= 11,
        9 => n <= 4,
        else => (n >= 32 and n <= 96) or (n >= 340 and n <= 346),
    };
}

fn parse(line: [*]const u8, count: usize) void {
    var n = count;
    if (n > 0 and line[n - 1] == '\r') n -= 1;
    for (0..labels.len) |i| {
        const key = labels[i];
        const end = strlen(key);
        if (n <= end or n > end + 3) continue;
        var j: usize = 0;
        while (j < end and line[j] == key[j]) j += 1;
        if (j != end) continue;
        var value: i32 = 0;
        while (j < n) : (j += 1) {
            if (line[j] < '0' or line[j] > '9') return;
            value = value * 10 + @as(i32, line[j]) - '0';
        }
        if (valid(i, value)) prefs[i] = value;
        return;
    }
}

fn restore() void {
    if ((testing or timed) and M_CheckParm("-test-prefs") == 0) return;
    const path = DoomPreferencesPath() orelse return;
    config = path;
    const file = fopen(path, "rb") orelse return;
    var data: [4096]u8 = undefined;
    const n = fread(&data, 1, data.len, file);
    _ = fclose(file);
    if (n == data.len) {
        config = null;
        return;
    }
    var start: usize = 0;
    for (0..n + 1) |i| {
        if (i != n and data[i] != '\n') continue;
        parse(data[start..].ptr, i - start);
        start = i + 1;
    }
    musicVolume = prefs[3];
    sfxVolume = prefs[4];
    mouseSensitivity = prefs[5];
    screenblocks = prefs[6];
    detailLevel = prefs[7];
    showMessages = prefs[8];
    usegamma = prefs[9];
}

export fn DesktopRemember() void {
    const path = config orelse return;
    if (R_GetRenderPreference() != 0) {
        prefs[0] = R_GetRenderPreference();
        prefs[1] = R_GetArtPreference();
        prefs[2] = R_GetFilterPreference();
    }
    prefs[3] = musicVolume;
    prefs[4] = sfxVolume;
    prefs[5] = mouseSensitivity;
    prefs[6] = screenblocks;
    prefs[7] = detailLevel;
    prefs[8] = showMessages;
    prefs[9] = usegamma;
    const tmp = DoomTempPath(path) orelse return;
    defer free(tmp);
    const file = fopen(tmp, "wb") orelse return;
    var ok = true;
    for (0..labels.len) |i| {
        var number: [16]u8 = undefined;
        DoomFormatInt(&number, number.len, "%i\n", prefs[i]);
        const key = labels[i];
        const n = strlen(&number);
        const len = strlen(key);
        if (fwrite(key, 1, len, file) != len or fwrite(&number, 1, n, file) != n) {
            ok = false;
            break;
        }
    }
    if (fclose(file) != 0 or !ok or DoomReplaceFile(tmp, path) != 0) _ = remove(tmp);
}

var letter: i32 = -1;
var sources: [256]i32 = @splat(0);
var help_test = false;
var cheat_test = false;

export fn DesktopInputText() i32 {
    return letter;
}

fn simulated(i: usize) bool {
    if (help_test) return i == 290 and frames >= 55 and frames < 60;
    if (cheat_test) {
        const sequence = [_]usize{ 'I', 'D', 'D', 'Q', 'D' };
        const t = frames - 55;
        return t >= 0 and t < 30 and @mod(t, 6) < 2 and sequence[@intCast(@divTrunc(t, 6))] == i;
    }
    return (i == 'W' and frames >= 55 and frames < 73) or (i == 341 and frames >= 65 and frames < 101) or
        (cycle_test and ((i == 300 and frames >= 75 and frames < 80) or
            (i == 301 and ((frames >= 85 and frames < 90) or (frames >= 95 and frames < 100)))));
}

export fn DG_Init() void {
    D_SetGameDirectory(GetApplicationDirectory());
    testing = M_CheckParm("-smoke") != 0;
    timed = M_CheckParm("-window-test") != 0;
    help_test = testing and M_CheckParm("-test-help") != 0;
    cheat_test = testing and M_CheckParm("-test-cheats") != 0;
    restore();
    enhanced = R_ConfigureView();
    @memset(DG_ScreenBuffer[0 .. 640 * 400], 0);
    cycle_test = testing and M_CheckParm("-cycle-scales") != 0;
    if (testing) return;
    const cwd = strdup(GetWorkingDirectory());
    SetConfigFlags(if (timed) 0x2084 else 0x2004); // Hide the high-DPI window during tests
    InitWindow(960, 720, "All You Need Is Doom");
    _ = ChangeDirectory(cwd);
    free(cwd);
    if (!IsWindowReady()) exit(1);
    SetExitKey(0);
    const image = source();
    rlLoadImageTexture(&texture, &image);
    if (texture.id == 0) exit(1);
}

// Keep the application title when the engine announces the IWAD.
export fn DG_SetWindowTitle(_: Text) void {}

export fn DG_GetTicksMs() u32 {
    if (testing) return @intCast((clock + 34) / 35);
    return 1000 + @as(u32, @intFromFloat(GetTime() * 1000.0));
}

export fn DG_SleepMs(ms: u32) void {
    if (testing) clock += @as(u64, ms) * 35 else WaitTime(@as(f64, @floatFromInt(ms)) / 1000.0);
}

extern fn rlGetMouseWheelMove(delta: *Delta) void;
var scroll: f32 = 0;
var turn: f32 = 0;
var posted: i32 = 0;
fn mouse() void {
    const active = IsWindowFocused() and D_GrabMouseCallback() != 0;
    if (active != captured) {
        if (active) DisableCursor() else EnableCursor();
        captured = active;
        scroll = 0;
        turn = 0;
        posted = 0;
        const e = Event{ .kind = 2, .buttons = 0, .dx = 0, .dy = 0, .unused = 0 };
        D_PostEvent(&e);
    } else if (active) {
        var delta: Delta = undefined;
        rlGetMouseDelta(&delta);
        turn += delta.x;
        rlGetMouseWheelMove(&delta);
        scroll += delta.y;
    }
}

// The game keeps the last movement it was sent and clears mousex on use.
// Send the unused movement again, or an event without any would erase it.
// An open menu would take the buttons for a choice.
fn postMouse() void {
    if (!captured or D_GrabMouseCallback() == 0) return;
    var e = Event{ .kind = 2, .buttons = 0, .dx = 0, .dy = 0, .unused = 0 };
    if (IsMouseButtonDown(0)) e.buttons |= 1;
    if (IsMouseButtonDown(1)) e.buttons |= 2;
    if (@abs(scroll) >= 1) {
        var pulse = e;
        pulse.buttons |= if (scroll > 0) @as(i32, 8) else 16;
        D_PostEvent(&pulse);
        scroll = 0;
    }
    if (mousex == 0) turn -= @floatFromInt(posted);
    e.dx = @intFromFloat(turn);
    posted = e.dx;
    D_PostEvent(&e);
}

fn snapshot(path: Text, pixels: *anyopaque, size: i32) void {
    defer UnloadImageColors(pixels);
    if (!SaveFileData(path, pixels, size)) exit(2);
}

export fn DG_DrawFrame() void {
    frames += 1;
    if (testing) {
        clock += 1000;
        if (frames != 120) return;
    }
    if (enhanced) {
        R_PresentView(&rgba);
    } else {
        for (0..640 * 400) |i| {
            const p = DG_ScreenBuffer[i];
            rgba[i] = 0xff000000 | ((p & 255) << 16) | (p & 0xff00) | ((p >> 16) & 255);
        }
    }
    if (testing) {
        const image = source();
        snapshot("video.rgba", rlImageColors(&image), image.width * image.height * 4);
        return;
    }
    rlRefreshTexture(&texture, &rgba);
    const w: f32 = @floatFromInt(GetScreenWidth());
    const h: f32 = @floatFromInt(GetScreenHeight());
    const unit = @min(w / 4.0, h / 3.0);
    const src = Rect{ .x = 0, .y = 0, .w = @floatFromInt(source().width), .h = @floatFromInt(source().height) };
    const dst = Rect{ .x = w / 2 - 2 * unit, .y = h / 2 - 1.5 * unit, .w = 4 * unit, .h = 3 * unit };
    BeginDrawing();
    rlClearToBlack();
    rlDrawImageTexture(&texture, &src, &dst);
    if (timed and frames == 120) {
        rlDrawRenderBatchActive();
        const rw = GetRenderWidth();
        const rh = GetRenderHeight();
        snapshot("window.rgba", rlReadScreenPixels(rw, rh), rw * rh * 4);
    }
    EndDrawing();
    I_UpdateSound(); // Wipes can present many frames in one game tick.
    if (!timed) mouse();
}

fn keyCode(k: i32) u8 {
    if (testing or D_GrabMouseCallback() != 0) {
        const actions = [_]u8{ 173, 175, 160, 161, 162, 163, 182 };
        for (0..actions.len) |i| {
            if (prefs[10 + i] == k) return actions[i];
        }
        if (k == ' ') return 162;
    }
    return switch (k) {
        256 => 27,
        257 => 13,
        258 => 9,
        259 => 127,
        262 => 174,
        263 => 172,
        264 => 175,
        265 => 173,
        284 => 255,
        290...299 => @intCast(k - 103),
        300, 301 => @intCast(k - 85),
        340, 344 => 182,
        341, 345 => 163,
        342, 346 => 184,
        'A'...'Z' => @intCast(k + 32),
        else => if (k < 128) @intCast(k) else 0,
    };
}

// The melt draws frames without asking for input.
export fn DG_DropMouse() void {
    turn = 0;
    posted = 0;
    scroll = 0;
}

var polling = false;
export fn DG_GetKey(pressed: *i32, key: *u8) i32 {
    // The mouse goes first, as a key can open the menu. A release ends the poll.
    if (!polling) postMouse();
    polling = false;
    for (32..held.len) |i| {
        const active = if (testing) simulated(i) else IsWindowFocused() and IsKeyDown(@intCast(i));
        if (active == held[i]) continue;
        held[i] = active;
        if (i == 268) {
            if (active and D_GrabMouseCallback() != 0) prefs[17] = 1 - prefs[17];
            continue;
        }
        if (enhanced and (i == 300 or i == 301)) {
            if (active) R_CycleScale(i);
            continue;
        }
        if (active) sent[i] = keyCode(@intCast(i));
        if (sent[i] == 0) continue;
        const code = sent[i];
        if (active) sources[code] += 1 else sources[code] -= 1;
        if (sources[code] != @as(i32, @intFromBool(active))) continue;
        letter = if (i >= 'A' and i <= 'Z') @intCast(i + 32) else -1;
        pressed.* = @intFromBool(active);
        key.* = sent[i];
        changes += 1;
        polling = active;
        return 1;
    }
    return 0;
}

fn finish() callconv(.c) void {
    finished = true;
}

export fn main(argc: i32, argv: [*][*:0]u8) i32 {
    DoomInitTables();
    doomgeneric_Create(argc, argv);
    I_AtExit(&finish, 0);
    I_AtExit(&DesktopRemember, 0);
    while (!finished) {
        if (testing and frames >= 120) {
            DesktopRemember();
            const expected: i32 = if (help_test) 2 else if (cheat_test) 10 else 4;
            if (cheat_test and ST_GodMode() == 0) return 4;
            return if (changes == expected) 0 else 3;
        }
        if (!testing and (WindowShouldClose() or (timed and frames >= 120))) {
            I_Quit();
            break;
        }
        doomgeneric_Tick();
    }
    if (!testing) {
        rlReleaseTexture(&texture);
        CloseWindow();
    }
    return 0;
}
