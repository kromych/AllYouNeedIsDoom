// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const Text = [*]const u8;
const Cycle = struct { wall: bool, base: i32, count: i32 };
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    flat: i16,
    sky: i16,
    light: i16,
    special: i16,
    tag: i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: usize,
    action: ?*anyopaque,
    count: i32,
    walls: [*]*Line,
};
const Line = extern struct {
    vertices: [2]usize,
    delta: [2]i32,
    flags: i16,
    special: i16,
    tag: i16,
    faces: [2]i16,
    bounds: [4]i32,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
    data: ?*anyopaque,
};
const Side = extern struct { dx: i32, dy: i32, top: i16, bottom: i16, middle: i16, area: *Sector };
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    view: [3]i32,
    blocks: [2]usize,
    area: **Sector,
    motion: [8]i32,
    kind: i32,
    info: usize,
    tics: i32,
    state: usize,
    status: [4]i32,
    target: usize,
    reaction: [2]i32,
    player: ?*Player,
};
const Player = extern struct {
    body: *Actor,
    view: [36]u8,
    health: i32,
    armor: [2]i32,
    powers: [6]i32,
    inventory: [128]u8,
    cheats: i32,
    stats: [3]i32,
    secrets: i32,
    message: ?Text,
};
const Button = extern struct { wall: ?*Line, part: i32, texture: i32, time: i32, origin: ?*anyopaque };
const Floor = extern struct {
    link: [2]usize,
    tick: *const fn (*Floor) callconv(.c) void,
    kind: i32,
    crush: i32,
    area: *Sector,
    direction: i32,
    special: i32,
    texture: i16,
    dest: i32,
    speed: i32,
};
var cycles: [22]Cycle = undefined;
var count: usize = 0;
extern var leveltime: i32;
extern var timelimit: i32;
extern var deathmatch: i32;
extern var totalsecret: i32;
extern var lines: [*]Line;
extern var numlines: i32;
extern var sectors: [*]Sector;
extern var numsectors: i32;
extern var sides: [*]Side;
extern var texturetranslation: [*]i32;
extern var flattranslation: [*]i32;
extern var buttonlist: [16]Button;
extern var activeceilings: [30]?*anyopaque;
extern var activeplats: [30]?*anyopaque;
extern var numflats: i32;
extern var myargv: [*]Text;
export var levelTimer: i32 = 0;
export var levelTimeCount: i32 = 0;
export var numlinespecials: i16 = 0;
export var linespeciallist: [64]*Line = undefined;

extern fn R_CheckTextureNumForName(name: Text) i32;
extern fn R_CheckFlatNumForName(name: Text) i32;
extern fn R_TextureNumForName(name: Text) i32;
extern fn R_FlatNumForName(name: Text) i32;
extern fn DoomDesktop() i32;
extern var showMessages: i32;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn DoomErrorPair(msg: Text, first: Text, last: Text) noreturn;
extern fn DoomErrorInt(msg: Text, value: i32) noreturn;
extern fn DoomWarnInt(msg: Text, value: i32) void;
extern fn EV_DoDoor(w: *Line, kind: i32) i32;
extern fn EV_DoFloor(w: *Line, kind: i32) i32;
extern fn EV_DoCeiling(w: *Line, kind: i32) i32;
extern fn EV_DoPlat(w: *Line, kind: i32, amount: i32) i32;
extern fn EV_BuildStairs(w: *Line, kind: i32) i32;
extern fn EV_LightTurnOn(w: *Line, value: i32) void;
extern fn EV_StartLightStrobing(w: *Line) void;
extern fn EV_TurnTagLightsOff(w: *Line) void;
extern fn EV_StopPlat(w: *Line) void;
extern fn EV_CeilingCrushStop(w: *Line) i32;
extern fn EV_Teleport(w: *Line, side: i32, m: *Actor) i32;
extern fn G_ExitLevel() void;
extern fn G_SecretExitLevel() void;
extern fn P_ChangeSwitchTexture(w: *Line, again: i32) void;
extern fn P_DamageMobj(m: *Actor, cause: ?*Actor, source: ?*Actor, amount: i32) void;
extern fn P_Random() i32;
extern fn S_StartSound(p: *anyopaque, id: i32) void;
extern fn P_SpawnLightFlash(s: *Sector) void;
extern fn P_SpawnStrobeFlash(s: *Sector, dark: i32, sync: i32) void;
extern fn P_SpawnGlowingLight(s: *Sector) void;
extern fn P_SpawnFireFlicker(s: *Sector) void;
extern fn P_SpawnDoorCloseIn30(s: *Sector) void;
extern fn P_SpawnDoorRaiseIn5Mins(s: *Sector, i: i32) void;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) *Floor;
extern fn T_MoveFloor(f: *Floor) void;
extern fn P_AddThinker(f: *Floor) void;
extern fn M_CheckParmWithArgs(s: Text, n: i32) i32;
extern fn M_StrToInt(s: Text, n: *i32) i32;
extern fn memset(p: *anyopaque, value: i32, size: usize) *anyopaque;

fn animate(wall: bool, first: Text, last: Text) void {
    const base = if (wall) R_CheckTextureNumForName(first) else R_CheckFlatNumForName(first);
    if (base == -1) return;
    const end = if (wall) R_TextureNumForName(last) else R_FlatNumForName(last);
    if (end <= base) DoomErrorPair("P_InitPicAnims: bad cycle from %s to %s", first, last);
    cycles[count] = .{ .wall = wall, .base = base, .count = end - base + 1 };
    count += 1;
}

export fn P_InitPicAnims() void {
    count = 0;
    animate(false, "NUKAGE1", "NUKAGE3");
    animate(false, "FWATER1", "FWATER4");
    animate(false, "SWATER1", "SWATER4");
    animate(false, "LAVA1", "LAVA4");
    animate(false, "BLOOD1", "BLOOD3");
    animate(false, "RROCK05", "RROCK08");
    animate(false, "SLIME01", "SLIME04");
    animate(false, "SLIME05", "SLIME08");
    animate(false, "SLIME09", "SLIME12");
    animate(true, "BLODGR1", "BLODGR4");
    animate(true, "SLADRIP1", "SLADRIP3");
    animate(true, "BLODRIP1", "BLODRIP4");
    animate(true, "FIREWALA", "FIREWALL");
    animate(true, "GSTFONT1", "GSTFONT3");
    animate(true, "FIRELAV3", "FIRELAVA");
    animate(true, "FIREMAG1", "FIREMAG3");
    animate(true, "FIREBLU1", "FIREBLU2");
    animate(true, "ROCKRED1", "ROCKRED3");
    animate(true, "BFALL1", "BFALL4");
    animate(true, "SFALL1", "SFALL4");
    animate(true, "WFALL1", "WFALL4");
    animate(true, "DBRAIN1", "DBRAIN4");
}

fn index(i: i32) usize {
    return @intCast(i);
}
export fn getSide(s: i32, i: i32, n: i32) *Side {
    return &sides[index(sectors[index(s)].walls[index(i)].faces[index(n)])];
}
export fn getSector(s: i32, i: i32, n: i32) *Sector {
    return getSide(s, i, n).area;
}
export fn twoSided(s: i32, i: i32) i32 {
    return sectors[index(s)].walls[index(i)].flags & 4;
}
export fn getNextSector(w: *Line, s: *Sector) ?*Sector {
    if (w.flags & 4 == 0) return null;
    return if (w.front == s) w.back else w.front;
}

export fn P_FindSectorFromLineTag(w: *Line, after: i32) i32 {
    var i = after + 1;
    while (i < numsectors) : (i += 1) {
        if (sectors[index(i)].tag == w.tag) return i;
    }
    return -1;
}

const Field = enum { floor, ceiling, light };
fn extreme(s: *Sector, field: Field, high: bool, start: i32) i32 {
    var value = start;
    for (0..index(s.count)) |i| {
        const other = getNextSector(s.walls[i], s) orelse continue;
        const n: i32 = switch (field) {
            .floor => other.floor,
            .ceiling => other.ceiling,
            .light => other.light,
        };
        value = if (high) @max(n, value) else @min(n, value);
    }
    return value;
}

export fn P_FindLowestFloorSurrounding(s: *Sector) i32 {
    return extreme(s, .floor, false, s.floor);
}
export fn P_FindHighestFloorSurrounding(s: *Sector) i32 {
    return extreme(s, .floor, true, -500 * unit);
}
export fn P_FindLowestCeilingSurrounding(s: *Sector) i32 {
    return extreme(s, .ceiling, false, 2147483647);
}
export fn P_FindHighestCeilingSurrounding(s: *Sector) i32 {
    return extreme(s, .ceiling, true, 0);
}
export fn P_FindMinSurroundingLight(s: *Sector, max: i32) i32 {
    return extreme(s, .light, false, max);
}

export fn P_FindNextHighestFloor(s: *Sector, current: i32) i32 {
    var best = current;
    var threshold = current;
    var found: usize = 0;
    for (0..index(s.count)) |i| {
        const other = getNextSector(s.walls[i], s) orelse continue;
        if (other.floor <= threshold) continue;
        // On the 22nd match Vanilla overwrote the comparison threshold.
        if (found == 21) threshold = other.floor;
        if (found == 22) I_Error("Sector with more than 22 adjoining sectors. Vanilla will crash here");
        if (found == 0 or other.floor < best) best = other.floor;
        found += 1;
    }
    return best;
}

fn monsterCanCross(kind: i32, code: i16) bool {
    if (kind == 16 or (kind >= 31 and kind <= 35)) return false;
    return switch (code) {
        4, 10, 39, 88, 97, 125, 126 => true,
        else => false,
    };
}

export fn P_CrossSpecialLine(i: i32, side: i32, m: *Actor) void {
    const w = &lines[index(i)];
    const code = w.special;
    if (m.player == null and !monsterCanCross(m.kind, code)) return;
    switch (code) {
        2, 86 => _ = EV_DoDoor(w, 3),
        3, 75 => _ = EV_DoDoor(w, 2),
        4, 90 => _ = EV_DoDoor(w, 0),
        5, 91 => _ = EV_DoFloor(w, 3),
        6, 77 => _ = EV_DoCeiling(w, 4),
        8 => _ = EV_BuildStairs(w, 0),
        10, 88 => _ = EV_DoPlat(w, 1, 0),
        12, 80 => EV_LightTurnOn(w, 0),
        13, 81 => EV_LightTurnOn(w, 255),
        16, 76 => _ = EV_DoDoor(w, 1),
        17 => EV_StartLightStrobing(w),
        19, 83 => _ = EV_DoFloor(w, 0),
        22, 95 => _ = EV_DoPlat(w, 3, 0),
        25, 73 => _ = EV_DoCeiling(w, 3),
        30, 96 => _ = EV_DoFloor(w, 5),
        35, 79 => EV_LightTurnOn(w, 35),
        36, 98 => _ = EV_DoFloor(w, 2),
        37, 84 => _ = EV_DoFloor(w, 6),
        38, 82 => _ = EV_DoFloor(w, 1),
        39, 97 => _ = EV_Teleport(w, side, m),
        40 => {
            _ = EV_DoCeiling(w, 1);
            _ = EV_DoFloor(w, 1);
        },
        44, 72 => _ = EV_DoCeiling(w, 2),
        52 => return G_ExitLevel(),
        53, 87 => _ = EV_DoPlat(w, 0, 0),
        54, 89 => EV_StopPlat(w),
        56, 94 => _ = EV_DoFloor(w, 9),
        57, 74 => _ = EV_CeilingCrushStop(w),
        58, 92 => _ = EV_DoFloor(w, 7),
        59, 93 => _ = EV_DoFloor(w, 8),
        100 => _ = EV_BuildStairs(w, 1),
        104 => EV_TurnTagLightsOff(w),
        108, 105 => _ = EV_DoDoor(w, 5),
        109, 106 => _ = EV_DoDoor(w, 6),
        110, 107 => _ = EV_DoDoor(w, 7),
        119, 128 => _ = EV_DoFloor(w, 4),
        121, 120 => _ = EV_DoPlat(w, 4, 0),
        124 => return G_SecretExitLevel(),
        125, 126 => {
            if (m.player != null) return;
            _ = EV_Teleport(w, side, m);
        },
        130, 129 => _ = EV_DoFloor(w, 10),
        141 => _ = EV_DoCeiling(w, 5),
        else => return,
    }
    switch (code) {
        72...98, 105...107, 120, 126, 128, 129 => return,
        else => w.special = 0,
    }
}

export fn P_ShootSpecialLine(m: *Actor, w: *Line) void {
    if (m.player == null and w.special != 46) return;
    switch (w.special) {
        24 => {
            _ = EV_DoFloor(w, 3);
            P_ChangeSwitchTexture(w, 0);
        },
        46 => {
            _ = EV_DoDoor(w, 3);
            P_ChangeSwitchTexture(w, 1);
        },
        47 => {
            _ = EV_DoPlat(w, 3, 0);
            P_ChangeSwitchTexture(w, 0);
        },
        else => {},
    }
}

export fn P_PlayerInSpecialSector(p: *Player) void {
    const m = p.body;
    const s = m.area.*;
    if (m.z != s.floor) return;
    const suit = p.powers[3] != 0;
    const due = leveltime & 31 == 0;
    switch (s.special) {
        5, 7 => {
            if (!suit and due) P_DamageMobj(m, null, null, if (s.special == 5) 10 else 5);
        },
        4, 16 => {
            if ((!suit or P_Random() < 5) and due) P_DamageMobj(m, null, null, 20);
        },
        9 => {
            p.secrets += 1;
            if (DoomDesktop() != 0 and showMessages != 0 and p.message == null)
                p.message = "A secret is revealed!";
            s.special = 0;
        },
        11 => {
            p.cheats &= ~@as(i32, 2);
            if (due) P_DamageMobj(m, null, null, 20);
            if (p.health <= 10) G_ExitLevel();
        },
        else => DoomErrorInt("P_PlayerInSpecialSector: unknown special %i", s.special),
    }
}

export fn P_UpdateSpecials() void {
    if (levelTimer == 1) {
        levelTimeCount -%= 1;
        if (levelTimeCount == 0) G_ExitLevel();
    }
    for (0..count) |i| {
        const a = &cycles[i];
        const dest = if (a.wall) texturetranslation else flattranslation;
        var j = a.base;
        while (j < a.base + a.count) : (j += 1) {
            dest[index(j)] = a.base + @rem(@divTrunc(leveltime, 8) + j, a.count);
        }
    }
    for (0..index(numlinespecials)) |i| {
        const w = linespeciallist[i];
        if (w.special == 48) sides[index(w.faces[0])].dx +%= unit;
    }
    for (0..16) |i| {
        const b = &buttonlist[i];
        if (b.time == 0) continue;
        b.time -= 1;
        if (b.time != 0) continue;
        const s = &sides[index(b.wall.?.faces[0])];
        switch (b.part) {
            0 => s.top = @truncate(b.texture),
            1 => s.middle = @truncate(b.texture),
            2 => s.bottom = @truncate(b.texture),
            else => {},
        }
        S_StartSound(@ptrCast(&b.origin), 23);
        _ = memset(b, 0, @sizeOf(Button));
    }
}

var configured = false;
var fallback_height: i32 = 0;
var fallback_flat: i32 = 22;

fn donutDefaults() void {
    if (configured) return;
    configured = true;
    const p = M_CheckParmWithArgs("-donut", 2);
    if (p <= 0) return;
    _ = M_StrToInt(myargv[index(p + 1)], &fallback_height);
    _ = M_StrToInt(myargv[index(p + 2)], &fallback_flat);
    if (fallback_flat >= numflats) {
        DoomWarnInt("DonutOverrun: The second parameter for \"-donut\" switch should be greater than 0 and less than number of flats (%d). Using default value (22) instead. \n", numflats);
        fallback_flat = 22;
    }
}

fn attach(s: *Sector, direction: i32, dest: i32, pic: i16) void {
    const f = Z_Malloc(@sizeOf(Floor), 6, null);
    P_AddThinker(f);
    s.action = f;
    f.tick = &T_MoveFloor;
    f.kind = if (direction == 1) 11 else 0;
    f.crush = 0;
    f.direction = direction;
    f.area = s;
    f.speed = unit / 2;
    if (direction == 1) {
        f.texture = pic;
        f.special = 0;
    }
    f.dest = dest;
}

export fn EV_DoDonut(w: *Line) i32 {
    var result: i32 = 0;
    var i = P_FindSectorFromLineTag(w, -1);
    while (i >= 0) : (i = P_FindSectorFromLineTag(w, i)) {
        const pillar = &sectors[index(i)];
        if (pillar.action != null) continue;
        result = 1;
        const ring = getNextSector(pillar.walls[0], pillar) orelse {
            DoomWarnInt("EV_DoDonut: linedef had no second sidedef! Unexpected behavior may occur in Vanilla Doom. \n", 0);
            break;
        };
        for (0..index(ring.count)) |j| {
            const other = ring.walls[j].back;
            if (other == pillar) continue;
            if (other == null) {
                DoomWarnInt("EV_DoDonut: WARNING: emulating buffer overrun due to NULL back sector. Unexpected behavior may occur in Vanilla Doom.\n", 0);
                donutDefaults();
            }
            const h = if (other) |s| s.floor else fallback_height;
            const flat: i16 = if (other) |s| s.flat else @truncate(fallback_flat);
            attach(ring, 1, h, flat);
            attach(pillar, -1, h, 0);
            break;
        }
    }
    return result;
}

export fn P_SpawnSpecials() void {
    levelTimer = @intFromBool(timelimit > 0 and deathmatch != 0);
    if (levelTimer != 0) levelTimeCount = timelimit *% 60 *% 35;
    for (0..index(numsectors)) |i| {
        const s = &sectors[i];
        switch (s.special) {
            1 => P_SpawnLightFlash(s),
            2 => P_SpawnStrobeFlash(s, 15, 0),
            3 => P_SpawnStrobeFlash(s, 35, 0),
            4 => {
                P_SpawnStrobeFlash(s, 15, 0);
                s.special = 4;
            },
            8 => P_SpawnGlowingLight(s),
            9 => totalsecret += 1,
            10 => P_SpawnDoorCloseIn30(s),
            12 => P_SpawnStrobeFlash(s, 35, 1),
            13 => P_SpawnStrobeFlash(s, 15, 1),
            14 => P_SpawnDoorRaiseIn5Mins(s, @intCast(i)),
            17 => P_SpawnFireFlicker(s),
            else => {},
        }
    }
    numlinespecials = 0;
    for (0..index(numlines)) |i| {
        if (lines[i].special != 48) continue;
        if (numlinespecials >= 64) I_Error("Too many scrolling wall linedefs! (Vanilla limit is 64)");
        linespeciallist[index(numlinespecials)] = &lines[i];
        numlinespecials += 1;
    }
    _ = memset(&activeceilings, 0, @sizeOf(@TypeOf(activeceilings)));
    _ = memset(&activeplats, 0, @sizeOf(@TypeOf(activeplats)));
    _ = memset(&buttonlist, 0, @sizeOf(@TypeOf(buttonlist)));
}
