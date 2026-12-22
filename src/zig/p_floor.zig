// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const level_special = 6;
const stone = 22;
const stop = 19;
const two_sided = 4;
const Result = enum(c_int) { moving, crushed, past };
const Motion = enum(c_int) {
    lower,
    lowest,
    quick_down,
    raise,
    nearest,
    texture,
    replace,
    step,
    copy,
    crush,
    quick_up,
    donut,
    large,
};

const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    picture: i16,
    ceiling_pic: i16,
    light: i16,
    special: i16,
    tag: i16,
    traversed: i32,
    target: ?*anyopaque,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: ?*anyopaque,
    action: ?*anyopaque,
    count: i32,
    lines: [*]*Line,

    fn attach(self: *Sector) *Floor {
        const f = Z_Malloc(@sizeOf(Floor), level_special, null);
        P_AddThinker(f);
        self.action = f;
        f.tick = &T_MoveFloor;
        f.area = self;
        f.direction = 1;
        return f;
    }

    fn nextStep(self: *Sector, picture: i16, step: i32, height: *i32) ?*Sector {
        for (0..@intCast(self.count)) |j| {
            const edge = self.lines[j];
            if (edge.flags & two_sided == 0 or edge.front != self) continue;
            const back = edge.back orelse continue;
            if (back.picture != picture) continue;
            height.* +%= step;
            if (back.action == null) return back;
        }
        return null;
    }
};

const Line = extern struct {
    vertices: [2]usize,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    sides: [2]i16,
    bounds: [4]i32,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
};
const Side = extern struct {
    offsets: [2]i32,
    top: i16,
    bottom: i16,
    middle: i16,
    area: *Sector,
};
const Floor = extern struct {
    prev: *anyopaque,
    next: *anyopaque,
    tick: *const fn (*Floor) callconv(.c) void,
    kind: Motion,
    crush: c_int,
    area: *Sector,
    direction: i32,
    special: i32,
    picture: i16,
    dest: i32,
    speed: i32,

    fn replacement(self: *Floor, i: i32) void {
        var s = self.area;
        self.picture = s.picture;
        // The neighbor's line count supplies the next bound in vanilla.
        var j: i32 = 0;
        while (j < s.count) : (j += 1) {
            if (twoSided(i, j) == 0) continue;
            const first = getSide(i, j, 0).area;
            s = if (first == self.area) getSide(i, j, 1).area else first;
            if (s.floor != self.dest) continue;
            self.picture = s.picture;
            self.special = s.special;
            return;
        }
    }
};

extern var leveltime: i32;
extern var sectors: [*]Sector;
extern var textureheight: [*]i32;
extern fn P_AddThinker(f: *Floor) void;
extern fn P_RemoveThinker(f: *Floor) void;
extern fn P_ChangeSector(s: *Sector, crush: c_int) c_int;
extern fn P_FindSectorFromLineTag(w: *Line, after: i32) i32;
extern fn P_FindLowestCeilingSurrounding(s: *Sector) i32;
extern fn P_FindHighestFloorSurrounding(s: *Sector) i32;
extern fn P_FindLowestFloorSurrounding(s: *Sector) i32;
extern fn P_FindNextHighestFloor(s: *Sector, start: i32) i32;
extern fn getSide(area: i32, wall: i32, which: i32) *Side;
extern fn twoSided(area: i32, wall: i32) c_int;
extern fn Z_Malloc(bytes: c_int, tag: c_int, owner: ?*anyopaque) *Floor;
extern fn S_StartSound(origin: *anyopaque, id: c_int) void;

export fn T_MovePlane(s: *Sector, speed: i32, dest: i32, crush: c_int, plane: i32, dir: i32) Result {
    const height = if (plane == 1) &s.ceiling else &s.floor;
    const old = height.*;
    const next = old +% (dir *% speed);
    const past = if (dir < 0) next < dest else next > dest;
    height.* = if (past) dest else next;
    const blocked = P_ChangeSector(s, crush) != 0;
    if (blocked and (past or plane == 0 or dir < 0)) {
        if (past or crush == 0 or (plane == 0 and dir < 0)) {
            height.* = old;
            _ = P_ChangeSector(s, crush);
        }
        if (!past) return .crushed;
    }
    return if (past) .past else .moving;
}

export fn T_MoveFloor(f: *Floor) void {
    const s = f.area;
    const result = T_MovePlane(s, f.speed, f.dest, f.crush, 0, f.direction);
    if (leveltime & 7 == 0) S_StartSound(&s.origin, stone);
    if (result != .past) return;
    s.action = null;
    if ((f.direction == 1 and f.kind == .donut) or (f.direction == -1 and f.kind == .replace)) {
        s.special = @truncate(f.special);
        s.picture = f.picture;
    }
    P_RemoveThinker(f);
    S_StartSound(&s.origin, stop);
}

fn shortest(i: i32, count: i32) i32 {
    var height: i32 = 0x7fffffff;
    var j: i32 = 0;
    while (j < count) : (j += 1) {
        if (twoSided(i, j) == 0) continue;
        for (0..2) |k| {
            const texture = getSide(i, j, @intCast(k)).bottom;
            if (texture >= 0) height = @min(height, textureheight[@intCast(texture)]);
        }
    }
    return height;
}

export fn EV_DoFloor(w: *Line, kind: Motion) c_int {
    var added = false;
    var i = P_FindSectorFromLineTag(w, -1);
    while (i >= 0) : (i = P_FindSectorFromLineTag(w, i)) {
        const s = &sectors[@intCast(i)];
        if (s.action != null) continue;
        const f = s.attach();
        f.kind = kind;
        f.crush = 0;
        f.speed = unit;
        switch (kind) {
            .lower, .quick_down => {
                f.direction = -1;
                f.dest = P_FindHighestFloorSurrounding(s);
                if (kind == .quick_down) {
                    f.speed *= 4;
                    if (f.dest != s.floor) f.dest +%= 8 * unit;
                }
            },
            .lowest, .replace => {
                f.direction = -1;
                f.dest = P_FindLowestFloorSurrounding(s);
                if (kind == .replace) f.replacement(i);
            },
            .raise, .crush => {
                f.dest = @min(P_FindLowestCeilingSurrounding(s), s.ceiling);
                if (kind == .crush) {
                    f.crush = 1;
                    f.dest -%= 8 * unit;
                }
            },
            .quick_up, .nearest => {
                f.dest = P_FindNextHighestFloor(s, s.floor);
                if (kind == .quick_up) f.speed *= 4;
            },
            .step, .copy => {
                f.dest = s.floor +% (24 * unit);
                if (kind == .copy) {
                    s.picture = w.front.picture;
                    s.special = w.front.special;
                }
            },
            .large => f.dest = s.floor +% (512 * unit),
            .texture => f.dest = s.floor +% shortest(i, s.count),
            .donut => {}, // EV_DoDonut sets up its own thinker.
        }
        added = true;
    }
    return @intFromBool(added);
}

export fn EV_BuildStairs(w: *Line, fast: c_int) c_int {
    const speed: i32 = if (fast == 0) unit / 4 else 4 * unit;
    const step: i32 = if (fast == 0) 8 * unit else 16 * unit;
    var added = false;
    var i = P_FindSectorFromLineTag(w, -1);
    while (i >= 0) : (i = P_FindSectorFromLineTag(w, i)) {
        const first = &sectors[@intCast(i)];
        if (first.action != null) continue;
        added = true;
        var height = first.floor +% step;
        var current: ?*Sector = first;
        while (current) |s| {
            i = @intCast((@intFromPtr(s) - @intFromPtr(sectors)) / @sizeOf(Sector));
            const f = s.attach();
            f.speed = speed;
            f.dest = height;
            current = s.nextStep(first.picture, step, &height);
        }
    }
    return @intFromBool(added);
}
