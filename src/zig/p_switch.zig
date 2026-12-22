// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    heights: [2]i32,
    attributes: [5]i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
};
const Line = extern struct {
    vertices: [2]?*anyopaque,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    side: [2]i16,
    bounds: [4]i32,
    slope: i32,
    front: *Sector,
};
const Side = extern struct {
    dx: i32,
    dy: i32,
    top: i16,
    bottom: i16,
    middle: i16,
    sector: *Sector,
};
const Actor = extern struct {
    thinker: [3]usize,
    position: [3]i32,
    links: [2]usize,
    view: [3]i32,
    blocks: [2]usize,
    area: usize,
    motion: [9]i32,
    info: usize,
    tics: i32,
    state: usize,
    status: [4]i32,
    target: usize,
    reaction: [2]i32,
    player: ?*anyopaque,
};
const Button = extern struct {
    wall: ?*Line = null,
    part: c_int = 0,
    texture: i32 = 0,
    time: i32 = 0,
    origin: ?*anyopaque = null,
};

export var buttonlist: [16]Button = @splat(.{});
export var switchlist: [100]i32 = @splat(0);
export var numswitches: i32 = 0;
extern var sides: [*]Side;
extern var gamemode: c_int;
extern fn R_TextureNumForName(name: [*:0]const u8) i32;
extern fn S_StartSound(origin: ?*anyopaque, id: i32) void;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern fn EV_VerticalDoor(w: *Line, a: *Actor) void;
extern fn EV_DoDoor(w: *Line, kind: c_int) i32;
extern fn EV_DoLockedDoor(w: *Line, kind: c_int, a: *Actor) i32;
extern fn EV_DoFloor(w: *Line, kind: c_int) i32;
extern fn EV_DoCeiling(w: *Line, kind: c_int) i32;
extern fn EV_DoPlat(w: *Line, kind: c_int, amount: i32) i32;
extern fn EV_BuildStairs(w: *Line, kind: c_int) i32;
extern fn EV_DoDonut(w: *Line) i32;
extern fn EV_LightTurnOn(w: *Line, level: i32) void;
extern fn G_ExitLevel() void;
extern fn G_SecretExitLevel() void;

export fn P_InitSwitchList() void {
    const names = [_][]const u8{
        "BRCOM", "BRN1",  "BRN2",  "BRNGN", "BROWN", "COMM",  "COMP",  "DIRT",
        "EXIT",  "GRAY",  "GRAY1", "METAL", "PIPE",  "SLAD",  "STARG", "STON1",
        "STON2", "STONE", "STRTN", "BLUE",  "CMT",   "GARG",  "GSTON", "HOT",
        "LION",  "SATYR", "SKIN",  "VINE",  "WOOD",  "PANEL", "ROCK",  "MET2",
        "WDMET", "BRIK",  "MOD1",  "ZIM",   "STON6", "TEK",   "MARB",  "SKULL",
    };
    const count: usize = switch (gamemode) {
        2 => names.len,
        1, 3 => 29,
        else => 19,
    };
    for (names[0..count], 0..) |suffix, i| {
        var name: [9]u8 = @splat(0);
        @memcpy(name[0..3], "SW1");
        @memcpy(name[3 .. 3 + suffix.len], suffix);
        const text: [*:0]const u8 = @ptrCast(&name);
        switchlist[2 * i] = R_TextureNumForName(text);
        name[2] = '2';
        switchlist[2 * i + 1] = R_TextureNumForName(text);
    }
    numswitches = @intCast(count);
    switchlist[2 * count] = -1;
}

export fn P_StartButton(w: *Line, part: i32, image: i32, time: i32) void {
    var free: ?*Button = null;
    for (&buttonlist) |*b| {
        if (b.time != 0 and b.wall == w) return;
        if (b.time == 0 and free == null) free = b;
    }
    const slot = free orelse I_Error("P_StartButton: no button slots left!");
    slot.* = .{ .wall = w, .part = part, .texture = image, .time = time, .origin = &w.front.origin };
}

export fn P_ChangeSwitchTexture(w: *Line, again: c_int) void {
    if (again == 0) w.special = 0;
    const s = &sides[@intCast(w.side[0])];
    const parts = [_]*i16{ &s.top, &s.middle, &s.bottom };
    for (switchlist[0..@intCast(2 * numswitches)], 0..) |image, i| {
        for (parts, 0..) |part, j| {
            if (part.* != image) continue;
            S_StartSound(buttonlist[0].origin, if (w.special == 11) 24 else 23);
            part.* = @intCast(switchlist[i ^ 1]);
            if (again != 0) P_StartButton(w, @intCast(j), image, 35);
            return;
        }
    }
}

export fn P_UseSpecialLine(a: *Actor, w: *Line, from: i32) c_int {
    const code = w.special;
    if (from != 0 and code != 124) return 0;
    if (a.player == null) {
        if (w.flags & 32 != 0) return 0;
        if (code != 1 and (code < 32 or code > 34)) return 0;
    }

    const again: i32 = switch (code) {
        42, 43, 45, 60...70, 99, 114...116, 123, 132, 134, 136, 138, 139 => 1,
        else => 0,
    };
    const ok: i32 = switch (code) {
        1, 26...28, 31...34, 117, 118 => {
            EV_VerticalDoor(w, a);
            return 1;
        },
        7 => EV_BuildStairs(w, 0),
        127 => EV_BuildStairs(w, 1),
        9 => EV_DoDonut(w),
        11, 51 => {
            P_ChangeSwitchTexture(w, 0);
            if (code == 11) G_ExitLevel() else G_SecretExitLevel();
            return 1;
        },
        14, 67 => EV_DoPlat(w, 2, 32),
        15, 66 => EV_DoPlat(w, 2, 24),
        20, 68 => EV_DoPlat(w, 3, 0),
        21, 62 => EV_DoPlat(w, 1, again),
        122, 123 => EV_DoPlat(w, 4, 0),
        18, 69 => EV_DoFloor(w, 4),
        23, 60 => EV_DoFloor(w, 1),
        71, 70 => EV_DoFloor(w, 2),
        55, 65 => EV_DoFloor(w, 9),
        101, 64 => EV_DoFloor(w, 3),
        102, 45 => EV_DoFloor(w, 0),
        131, 132 => EV_DoFloor(w, 10),
        140 => EV_DoFloor(w, 12),
        41, 43 => EV_DoCeiling(w, 0),
        49 => EV_DoCeiling(w, 3),
        29, 63 => EV_DoDoor(w, 0),
        50, 42 => EV_DoDoor(w, 2),
        103, 61 => EV_DoDoor(w, 3),
        111, 114 => EV_DoDoor(w, 5),
        112, 115 => EV_DoDoor(w, 6),
        113, 116 => EV_DoDoor(w, 7),
        99, 133...137 => EV_DoLockedDoor(w, 6, a),
        138, 139 => {
            EV_LightTurnOn(w, if (code == 138) 255 else 35);
            P_ChangeSwitchTexture(w, 1);
            return 1;
        },
        else => 0,
    };
    if (ok != 0) P_ChangeSwitchTexture(w, again);
    return 1;
}
