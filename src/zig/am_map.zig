// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Cheat = extern struct {
    sequence: [25]u8,
    original_len: usize,
    parameters: c_int,
    matched: usize,
    read: c_int,
    buffer: [5]u8,
};

const unit = 65536;
const width = 320;
const height = 168;
const block = 128 * unit;
const max_int = 2147483647;
const Event = extern struct { kind: i32, code: i32, key: i32, x: i32, y: i32 };
const Text = [*]const u8;
const Point = extern struct { x: i32, y: i32 };
const Stroke = extern struct { x: i32, y: i32, u: i32, v: i32 };
const Slope = extern struct { direct: i32, inverse: i32 };
const Window = struct {
    x: i32 = 0,
    y: i32 = 0,
    w: i32 = 0,
    h: i32 = 0,
    fn center(self: *Window, x: i32, y: i32) void {
        self.x = x -% @divTrunc(self.w, 2);
        self.y = y -% @divTrunc(self.h, 2);
    }
    fn middle(self: *const Window) Point {
        return .{ .x = self.x +% @divTrunc(self.w, 2), .y = self.y +% @divTrunc(self.h, 2) };
    }
};
const Actor = extern struct {
    link: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    next: ?*Actor,
    prev: usize,
    angle: u32,
};
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: *Actor,
    data: [48]u8,
    powers: [6]i32,
    stats: [37]i32,
    message: ?Text,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    attributes: [5]i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: ?*Actor,
    action: usize,
    count: i32,
    walls: usize,
};
const Wall = extern struct {
    a: *Point,
    b: *Point,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    attributes: [3]i16,
    bounds: [4]i32,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
    data: usize,
};
extern var players: [4]Player;
extern var playeringame: [4]i32;
extern var consoleplayer: i32;
extern var netgame: i32;
extern var deathmatch: i32;
extern var singledemo: i32;
extern var gamemap: i32;
extern var gameepisode: i32;
extern var viewactive: i32;
extern var vertexes: [*]Point;
extern var numvertexes: i32;
extern var lines: [*]Wall;
extern var numlines: i32;
extern var sectors: [*]Sector;
extern var numsectors: i32;
extern var bmaporgx: i32;
extern var bmaporgy: i32;
extern var finesine: [10240]i32;
extern var I_VideoBuffer: [*]u8;
extern var key_map_east: i32;
extern var key_map_west: i32;
extern var key_map_north: i32;
extern var key_map_south: i32;
extern var key_map_zoomin: i32;
extern var key_map_zoomout: i32;
extern var key_map_toggle: i32;
extern var key_map_maxzoom: i32;
extern var key_map_follow: i32;
extern var key_map_grid: i32;
extern var key_map_mark: i32;
extern var key_map_clearmark: i32;
extern fn FixedMul(a: i32, b: i32) i32;
extern fn FixedDiv(a: i32, b: i32) i32;
extern fn W_CacheLumpName(name: Text, tag: i32) *anyopaque;
extern fn W_ReleaseLumpName(name: Text) void;
extern fn ST_Responder(e: *Event) i32;
extern fn cht_CheckCheat(c: *Cheat, key: u8) i32;
extern fn DoomFormatInt(p: [*]u8, n: usize, fmt: Text, i: i32) void;
extern fn V_DrawPatch(x: i32, y: i32, p: *anyopaque) void;
extern fn V_MarkRect(x: i32, y: i32, w: i32, h: i32) void;

export var automapactive: i32 = 0;
export var cheat_amap: Cheat = .{ .sequence = .{ 105, 100, 100, 116, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, .original_len = 4, .parameters = 0, .matched = 0, .read = 0, .buffer = .{ 0, 0, 0, 0, 0 } };
var fb: [*]u8 = undefined;
var local: *Player = undefined;
var view: Window = .{};
var saved: Window = .{};
var low: Point = undefined;
var high: Point = undefined;
var pan: Point = undefined;
var previous: Point = .{ .x = max_int, .y = 0 };
var zoom: i32 = unit;
var scale: i32 = 13107;
var inverse: i32 = 0;
var minimum: i32 = 0;
var maximum: i32 = 0;
var episode: i32 = -1;
var level: i32 = -1;
var stopped = true;
var follow = true;
var grid = false;
var full = false;
var reveal: i32 = 0;
var markers: [10]Point = undefined;
var digits: [10]*anyopaque = undefined;
var next_mark: usize = 0;
var message: [20]u8 = undefined;
var ticks: i32 = 0;
var light: i32 = 0;
var next_tick: i32 = 0;
var phase: usize = 0;
const levels = [_]i32{ 0, 4, 7, 10, 12, 14, 15, 15 };

fn pixels(n: i32) i32 {
    return FixedMul(n, scale) >> 16;
}
fn world(n: i32) i32 {
    return FixedMul(n << 16, inverse);
}
fn projectX(x: i32) i32 {
    return pixels(x -% view.x);
}
fn projectY(y: i32) i32 {
    return height - pixels(y -% view.y);
}
fn ratio(a: i32, b: i32) i32 {
    if (b != 0) return FixedDiv(a, b);
    return if (a < 0) -max_int else max_int;
}
export fn AM_getIslope(s: *const Stroke, result: *Slope) void {
    const dx = s.u -% s.x;
    const dy = s.y -% s.v;
    result.inverse = ratio(dx, dy);
    result.direct = ratio(dy, dx);
}
export fn AM_activateNewScale() void {
    const p = view.middle();
    view.w = world(width);
    view.h = world(height);
    view.center(p.x, p.y);
}
export fn AM_saveScaleAndLoc() void {
    saved = view;
}
export fn AM_restoreScaleAndLoc() void {
    view = saved;
    if (follow) view.center(local.body.x, local.body.y);
    scale = FixedDiv(width * unit, view.w);
    inverse = FixedDiv(unit, scale);
}
export fn AM_addMark() void {
    markers[next_mark] = view.middle();
    next_mark = (next_mark + 1) % 10;
}
export fn AM_clearMarks() void {
    for (0..10) |i| markers[i].x = -1;
    next_mark = 0;
}
export fn AM_findMinMaxBoundaries() void {
    low = .{ .x = max_int, .y = max_int };
    high = .{ .x = -max_int, .y = -max_int };
    var i: usize = 0;
    while (i < numvertexes) : (i += 1) {
        const p = vertexes[i];
        if (p.x < low.x) low.x = p.x else if (p.x > high.x) high.x = p.x;
        if (p.y < low.y) low.y = p.y else if (p.y > high.y) high.y = p.y;
    }
    const x = FixedDiv(width * unit, high.x -% low.x);
    const y = FixedDiv(height * unit, high.y -% low.y);
    minimum = @min(x, y);
    maximum = FixedDiv(height * unit, 32 * unit);
}
export fn AM_changeWindowLoc() void {
    if (pan.x != 0 or pan.y != 0) {
        follow = false;
        previous.x = max_int;
    }
    const p = view.middle();
    view.center(@min(high.x, @max(low.x, p.x +% pan.x)), @min(high.y, @max(low.y, p.y +% pan.y)));
}
export fn AM_initVariables() void {
    automapactive = 1;
    fb = I_VideoBuffer;
    previous.x = max_int;
    ticks = 0;
    light = 0;
    pan = .{ .x = 0, .y = 0 };
    zoom = unit;
    view.w = world(width);
    view.h = world(height);
    var id: usize = @intCast(consoleplayer);
    if (playeringame[id] == 0) {
        id = 0;
        for (0..4) |i| {
            if (playeringame[i] != 0) {
                id = i;
                break;
            }
        }
    }
    local = &players[id];
    view.center(local.body.x, local.body.y);
    AM_changeWindowLoc();
    AM_saveScaleAndLoc();
    var e = Event{ .kind = 1, .code = 0x616d6500, .key = 0, .x = 0, .y = 0 };
    _ = ST_Responder(&e);
}

fn pictures(cache: bool) void {
    var name = [9]u8{ 'A', 'M', 'M', 'N', 'U', 'M', '0', 0, 0 };
    for (0..10) |i| {
        name[6] = @intCast(48 + i);
        if (cache) digits[i] = W_CacheLumpName(&name, 1) else W_ReleaseLumpName(&name);
    }
}
export fn AM_loadPics() void {
    pictures(true);
}
export fn AM_unloadPics() void {
    pictures(false);
}
export fn AM_LevelInit() void {
    AM_clearMarks();
    AM_findMinMaxBoundaries();
    scale = FixedDiv(minimum, 45875);
    if (scale > maximum) scale = minimum;
    inverse = FixedDiv(unit, scale);
}
export fn AM_Stop() void {
    AM_unloadPics();
    automapactive = 0;
    // Match the original exit notification's field order.
    var e = Event{ .kind = 0, .code = 1, .key = 0x616d7800, .x = 0, .y = 0 };
    _ = ST_Responder(&e);
    stopped = true;
}
export fn AM_Start() void {
    if (!stopped) AM_Stop();
    stopped = false;
    if (level != gamemap or episode != gameepisode) {
        AM_LevelInit();
        level = gamemap;
        episode = gameepisode;
    }
    AM_initVariables();
    AM_loadPics();
}
fn rescale(s: i32) void {
    scale = s;
    inverse = FixedDiv(unit, s);
    AM_activateNewScale();
}
export fn AM_minOutWindowScale() void {
    rescale(minimum);
}
export fn AM_maxOutWindowScale() void {
    rescale(maximum);
}
export fn AM_changeWindowScale() void {
    const s = FixedMul(scale, zoom);
    if (s < minimum) AM_minOutWindowScale() else if (s > maximum) AM_maxOutWindowScale() else rescale(s);
}

fn press(k: i32) i32 {
    if (k == key_map_east or k == key_map_west) {
        if (follow) return 0;
        pan.x = if (k == key_map_east) world(4) else -%world(4);
    } else if (k == key_map_north or k == key_map_south) {
        if (follow) return 0;
        pan.y = if (k == key_map_north) world(4) else -%world(4);
    } else if (k == key_map_zoomout) {
        zoom = 64250;
    } else if (k == key_map_zoomin) {
        zoom = 66846;
    } else if (k == key_map_toggle) {
        full = false;
        viewactive = 1;
        AM_Stop();
    } else if (k == key_map_maxzoom) {
        full = !full;
        if (full) {
            AM_saveScaleAndLoc();
            AM_minOutWindowScale();
        } else AM_restoreScaleAndLoc();
    } else if (k == key_map_follow) {
        follow = !follow;
        previous.x = max_int;
        local.message = if (follow) "Follow Mode ON" else "Follow Mode OFF";
    } else if (k == key_map_grid) {
        grid = !grid;
        local.message = if (grid) "Grid ON" else "Grid OFF";
    } else if (k == key_map_mark) {
        DoomFormatInt(&message, 20, "Marked Spot %d", @intCast(next_mark));
        local.message = &message;
        AM_addMark();
    } else if (k == key_map_clearmark) {
        AM_clearMarks();
        local.message = "All Marks Cleared";
    } else return 0;
    return 1;
}
fn byte(n: i32) u8 {
    return @truncate(@as(u32, @bitCast(n)));
}
export fn AM_Responder(e: *const Event) i32 {
    const k = e.code;
    if (automapactive == 0) {
        if (e.kind != 0 or k != key_map_toggle) return 0;
        AM_Start();
        viewactive = 0;
        return 1;
    }
    if (e.kind == 0) {
        const used = press(k);
        if (deathmatch == 0 and cht_CheckCheat(&cheat_amap, byte(e.key)) != 0) {
            reveal = @mod(reveal + 1, 3);
            return 0;
        }
        return used;
    }
    if (e.kind == 1) {
        if (k == key_map_east or k == key_map_west) {
            if (!follow) pan.x = 0;
        } else if (k == key_map_north or k == key_map_south) {
            if (!follow) pan.y = 0;
        } else if (k == key_map_zoomout or k == key_map_zoomin) zoom = unit;
    }
    return 0;
}
export fn AM_doFollowPlayer() void {
    const m = local.body;
    if (previous.x == m.x and previous.y == m.y) return;
    view.center(world(pixels(m.x)), world(pixels(m.y)));
    previous = .{ .x = m.x, .y = m.y };
}
export fn AM_updateLightLev() void {
    if (ticks <= next_tick) return;
    light = levels[phase];
    phase = (phase + 1) % 8;
    next_tick = ticks +% 6 -% @rem(ticks, 6);
}
export fn AM_Ticker() void {
    if (automapactive == 0) return;
    ticks +%= 1;
    if (follow) AM_doFollowPlayer();
    if (zoom != unit) AM_changeWindowScale();
    if (pan.x != 0 or pan.y != 0) AM_changeWindowLoc();
}
export fn AM_clearFB(color: i32) void {
    @memset(fb[0 .. width * height], byte(color));
}

fn outside(x: i32, y: i32) u8 {
    var code: u8 = if (x < 0) 1 else if (x >= width) 2 else 0;
    if (y < 0) code |= 8 else if (y >= height) code |= 4;
    return code;
}
export fn AM_clipMline(s: *const Stroke, f: *Stroke) i32 {
    if ((s.x < view.x and s.u < view.x) or (s.y < view.y and s.v < view.y) or
        (s.x > view.x +% view.w and s.u > view.x +% view.w) or
        (s.y > view.y +% view.h and s.v > view.y +% view.h)) return 0;
    f.* = .{ .x = projectX(s.x), .y = projectY(s.y), .u = projectX(s.u), .v = projectY(s.v) };
    while (true) {
        const a = outside(f.x, f.y);
        const b = outside(f.u, f.v);
        if (a & b != 0) return 0;
        if (a | b == 0) return 1;
        const side = if (a != 0) a else b;
        const dx = f.u - f.x;
        const dy = f.v - f.y;
        var x: i32 = undefined;
        var y: i32 = undefined;
        if (side & 12 != 0) {
            const row: i32 = if (side & 8 != 0) 0 else height;
            x = f.x + @divTrunc(dx *% (row - f.y), dy);
            y = if (row == 0) 0 else height - 1;
        } else {
            x = if (side & 2 != 0) width - 1 else 0;
            y = f.y + @divTrunc(dy *% (x - f.x), dx);
        }
        if (a != 0) {
            f.x = x;
            f.y = y;
        } else {
            f.u = x;
            f.v = y;
        }
    }
}
export fn AM_drawFline(f: *const Stroke, color: i32) void {
    if (outside(f.x, f.y) | outside(f.u, f.v) != 0) return;
    var x = f.x;
    var y = f.y;
    const dx: i32 = @intCast(@abs(f.u - x));
    const dy: i32 = @intCast(@abs(f.v - y));
    const sx: i32 = if (x > f.u) -1 else 1;
    const sy: i32 = if (y > f.v) -1 else 1;
    var err = dx - dy;
    while (true) {
        fb[@intCast(y * width + x)] = byte(color);
        if (x == f.u and y == f.v) return;
        const twice = 2 * err;
        if (twice >= -dy) {
            err -= dy;
            x += sx;
        }
        if (twice <= dx) {
            err += dx;
            y += sy;
        }
    }
}
export fn AM_drawMline(s: *const Stroke, color: i32) void {
    var f: Stroke = undefined;
    if (AM_clipMline(s, &f) != 0) AM_drawFline(&f, color);
}
fn segment(x: i32, y: i32, u: i32, v: i32, color: i32) void {
    const s = Stroke{ .x = x, .y = y, .u = u, .v = v };
    AM_drawMline(&s, color);
}

fn firstLine(n: i32, origin: i32) i32 {
    const rem = @rem(n -% origin, block);
    return if (rem == 0) n else n +% block -% rem;
}
export fn AM_drawGrid(color: i32) void {
    const right = view.x +% view.w;
    const top = view.y +% view.h;
    var x = firstLine(view.x, bmaporgx);
    while (x < right) : (x +%= block) segment(x, view.y, x, top, color);
    var y = firstLine(view.y, bmaporgy);
    while (y < top) : (y +%= block) segment(view.x, y, right, y, color);
}

fn paint(w: *const Wall) ?i32 {
    if (reveal == 0 and w.flags & 128 != 0) return null;
    if (reveal == 0 and w.flags & 256 == 0) return if (local.powers[4] != 0) 99 else null;
    const back = w.back orelse return 176 + light;
    if (w.special == 39) return 184;
    if (w.flags & 32 != 0) return 176 + light;
    if (back.floor != w.front.floor) return 64 + light;
    if (back.ceiling != w.front.ceiling) return 231 + light;
    return if (reveal != 0) 96 + light else null;
}
export fn AM_drawWalls() void {
    var i: usize = 0;
    while (i < numlines) : (i += 1) {
        const w = &lines[i];
        if (paint(w)) |color| segment(w.a.x, w.a.y, w.b.x, w.b.y, color);
    }
}

export fn AM_rotate(x: *i32, y: *i32, angle: u32) void {
    const i = angle >> 19;
    const c = finesine[i + 2048];
    const s = finesine[i];
    const tmp = FixedMul(x.*, c) -% FixedMul(y.*, s);
    y.* = FixedMul(x.*, s) +% FixedMul(y.*, c);
    x.* = tmp;
}
export fn AM_drawLineCharacter(shape: [*]const Stroke, n: i32, factor: i32, angle: u32, color: i32, x: i32, y: i32) void {
    var i: usize = 0;
    while (i < n) : (i += 1) {
        var s = shape[i];
        if (factor != 0) {
            s.x = FixedMul(factor, s.x);
            s.y = FixedMul(factor, s.y);
            s.u = FixedMul(factor, s.u);
            s.v = FixedMul(factor, s.v);
        }
        if (angle != 0) {
            AM_rotate(&s.x, &s.y, angle);
            AM_rotate(&s.u, &s.v, angle);
        }
        segment(s.x +% x, s.y +% y, s.u +% x, s.v +% y, color);
    }
}
fn edge(m: *Actor, color: i32, x: i32, y: i32, u: i32, v: i32) void {
    const shape = [1]Stroke{.{ .x = x, .y = y, .u = u, .v = v }};
    AM_drawLineCharacter(&shape, 1, 0, m.angle, color, m.x, m.y);
}
fn arrow(m: *Actor, color: i32, detailed: bool) void {
    const r = @divTrunc(128 * unit, 7);
    const tail = -r + @divTrunc(r, 8);
    const h: i32 = if (detailed) @divTrunc(r, 6) else @divTrunc(r, 4);
    edge(m, color, tail, 0, r, 0);
    var sign: i32 = 1;
    while (sign >= -1) : (sign -= 2) {
        edge(m, color, r, 0, r - r / 2, sign * h);
        edge(m, color, tail, 0, -r - @divTrunc(r, 8), sign * h);
        edge(m, color, -r + @divTrunc(3 * r, 8), 0, tail, sign * h);
    }
    if (!detailed) return;
    edge(m, color, -r / 2, 0, -r / 2, -h);
    edge(m, color, -r / 2, -h, -r / 2 + h, -h);
    edge(m, color, -r / 2 + h, -h, -r / 2 + h, r / 4);
    edge(m, color, -h, 0, -h, -h);
    edge(m, color, -h, -h, 0, -h);
    edge(m, color, 0, -h, 0, r / 4);
    const y = -@divTrunc(r, 7);
    const tip = @divTrunc(r, 32);
    edge(m, color, h, r / 4, h, y);
    edge(m, color, h, y, h + tip, y - tip);
    edge(m, color, h + tip, y - tip, h + @divTrunc(r, 10), y);
}
export fn AM_drawPlayers() void {
    if (netgame == 0) return arrow(local.body, 209, reveal != 0);
    const colors = [4]i32{ 112, 96, 64, 176 };
    for (0..4) |i| {
        const p = &players[i];
        if (playeringame[i] == 0 or (deathmatch != 0 and singledemo == 0 and p != local)) continue;
        arrow(p.body, if (p.powers[2] != 0) 246 else colors[i], false);
    }
}

export fn AM_drawThings(color: i32, _: i32) void {
    const triangle = [3]Stroke{
        .{ .x = -32768, .y = -45875, .u = unit, .v = 0 },
        .{ .x = unit, .y = 0, .u = -32768, .v = 45875 },
        .{ .x = -32768, .y = 45875, .u = -32768, .v = -45875 },
    };
    var i: usize = 0;
    while (i < numsectors) : (i += 1) {
        var t = sectors[i].things;
        while (t) |m| {
            AM_drawLineCharacter(&triangle, 3, 16 * unit, m.angle, color + light, m.x, m.y);
            t = m.next;
        }
    }
}
export fn AM_drawMarks() void {
    for (0..10) |i| {
        if (markers[i].x == -1) continue;
        const x = projectX(markers[i].x);
        const y = projectY(markers[i].y);
        if (x >= 0 and x <= width - 5 and y >= 0 and y <= height - 6) V_DrawPatch(x, y, digits[i]);
    }
}
export fn AM_drawCrosshair(color: i32) void {
    fb[width * (height + 1) / 2] = byte(color);
}
export fn AM_Drawer() void {
    if (automapactive == 0) return;
    AM_clearFB(0);
    if (grid) AM_drawGrid(104);
    AM_drawWalls();
    AM_drawPlayers();
    if (reveal == 2) AM_drawThings(112, 16);
    AM_drawCrosshair(96);
    AM_drawMarks();
    V_MarkRect(0, 0, width, height);
}
