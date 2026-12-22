// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const wait_time = 3 * 35;
const level_special = 6;
const start = 18;
const stop = 19;
const stone = 22;
const Result = enum(c_int) { moving, crushed, past };
const Motion = enum(c_int) {
    lower,
    raise,
    press,
    crush,
    fast,
    silent,

    fn repeats(self: Motion) bool {
        return switch (self) {
            .crush, .fast, .silent => true,
            else => false,
        };
    }
};
const Lift = enum(c_int) { cycle, return_lift, change, nearest, express };
const Status = enum(c_int) { up, down, waiting, stopped };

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
    lines: ?*anyopaque,

    fn sound(self: *Sector, id: c_int) void {
        S_StartSound(&self.origin, id);
    }
};
const Line = extern struct {
    vertices: [2]usize,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    side: [2]i16,
};
const Side = extern struct {
    offsets: [2]i32,
    textures: [3]i16,
    area: *Sector,
};
const Thinker = extern struct {
    prev: *anyopaque,
    next: *anyopaque,
    tick: usize,
};
const Ceiling = extern struct {
    node: Thinker,
    kind: Motion,
    area: *Sector,
    low: i32,
    high: i32,
    speed: i32,
    crush: c_int,
    direction: i32,
    tag: i32,
    saved: i32,
};
const Platform = extern struct {
    node: Thinker,
    area: *Sector,
    speed: i32,
    low: i32,
    high: i32,
    wait: i32,
    count: i32,
    status: Status,
    saved: Status,
    crush: c_int,
    tag: i32,
    kind: Lift,
};

extern var sectors: [*]Sector;
extern var sides: [*]Side;
extern var leveltime: i32;
extern fn P_AddThinker(t: *Thinker) void;
extern fn P_RemoveThinker(t: *Thinker) void;
extern fn P_FindSectorFromLineTag(w: *Line, after: i32) i32;
extern fn P_FindHighestCeilingSurrounding(s: *Sector) i32;
extern fn P_FindLowestFloorSurrounding(s: *Sector) i32;
extern fn P_FindHighestFloorSurrounding(s: *Sector) i32;
extern fn P_FindNextHighestFloor(s: *Sector, height: i32) i32;
extern fn P_Random() i32;
extern fn S_StartSound(origin: ?*anyopaque, id: c_int) void;
extern fn Z_Malloc(bytes: c_int, tag: c_int, owner: ?*anyopaque) *Thinker;
extern fn I_Error(fmt: [*:0]const u8, ...) void;
extern fn T_MovePlane(s: *Sector, speed: i32, dest: i32, crush: c_int, plane: i32, dir: i32) Result;

export var activeceilings: [30]?*Ceiling = @splat(null);
export var activeplats: [30]?*Platform = @splat(null);

fn attach(comptime T: type, s: *Sector, tick: *const fn (*T) callconv(.c) void) *T {
    const node = Z_Malloc(@sizeOf(T), level_special, null);
    P_AddThinker(node);
    node.tick = @intFromPtr(tick);
    s.action = node;
    const mover: *T = @ptrCast(node);
    mover.area = s;
    return mover;
}

export fn P_AddActiveCeiling(c: *Ceiling) void {
    for (&activeceilings) |*slot| {
        if (slot.* != null) continue;
        slot.* = c;
        return;
    }
}

export fn P_RemoveActiveCeiling(c: *Ceiling) void {
    for (&activeceilings) |*slot| {
        if (slot.* != c) continue;
        c.area.action = null;
        P_RemoveThinker(&c.node);
        slot.* = null;
        return;
    }
}

export fn EV_CeilingCrushStop(w: *Line) c_int {
    var changed = false;
    for (activeceilings) |slot| {
        const c = slot orelse continue;
        if (c.tag != w.tag or c.direction == 0) continue;
        c.saved = c.direction;
        c.direction = 0;
        c.node.tick = 0;
        changed = true;
    }
    return @intFromBool(changed);
}

export fn P_ActivateInStasisCeiling(w: *Line) void {
    for (activeceilings) |slot| {
        const c = slot orelse continue;
        if (c.tag != w.tag or c.direction != 0) continue;
        c.direction = c.saved;
        c.node.tick = @intFromPtr(&T_MoveCeiling);
    }
}

export fn T_MoveCeiling(c: *Ceiling) void {
    const s = c.area;
    const result = switch (c.direction) {
        1 => T_MovePlane(s, c.speed, c.high, 0, 1, 1),
        -1 => T_MovePlane(s, c.speed, c.low, c.crush, 1, -1),
        else => return,
    };
    if (leveltime & 7 == 0 and c.kind != .silent) s.sound(stone);
    switch (result) {
        .moving => {},
        .past => {
            if (!c.kind.repeats()) return P_RemoveActiveCeiling(c);
            if (c.kind == .silent) s.sound(stop);
            if (c.direction < 0 and c.kind != .fast) c.speed = unit;
            c.direction = -c.direction;
        },
        .crushed => {
            if (c.direction < 0 and c.kind != .lower and c.kind != .fast) c.speed = unit / 8;
        },
    }
}

export fn EV_DoCeiling(w: *Line, kind: Motion) c_int {
    if (kind.repeats()) P_ActivateInStasisCeiling(w);
    var added = false;
    var i = P_FindSectorFromLineTag(w, -1);
    while (i >= 0) : (i = P_FindSectorFromLineTag(w, i)) {
        const s = &sectors[@intCast(i)];
        if (s.action != null) continue;
        const c = attach(Ceiling, s, &T_MoveCeiling);
        c.kind = kind;
        c.tag = s.tag;
        c.crush = @intFromBool(kind.repeats());
        c.speed = if (kind == .fast) 2 * unit else unit;
        if (kind == .raise) {
            c.direction = 1;
            c.high = P_FindHighestCeilingSurrounding(s);
        } else {
            c.direction = -1;
            if (kind.repeats()) c.high = s.ceiling;
            c.low = s.floor;
            if (kind != .lower) c.low +%= 8 * unit;
        }
        P_AddActiveCeiling(c);
        added = true;
    }
    return @intFromBool(added);
}

export fn P_AddActivePlat(p: *Platform) void {
    for (&activeplats) |*slot| {
        if (slot.* != null) continue;
        slot.* = p;
        return;
    }
    I_Error("P_AddActivePlat: no more plats!");
}

export fn P_RemoveActivePlat(p: *Platform) void {
    for (&activeplats) |*slot| {
        if (slot.* != p) continue;
        p.area.action = null;
        P_RemoveThinker(&p.node);
        slot.* = null;
        return;
    }
    I_Error("P_RemoveActivePlat: can't find plat!");
}

export fn EV_StopPlat(w: *Line) void {
    for (activeplats) |slot| {
        const p = slot orelse continue;
        if (p.tag != w.tag or p.status == .stopped) continue;
        p.saved = p.status;
        p.status = .stopped;
        p.node.tick = 0;
    }
}

export fn P_ActivateInStasis(tag: i32) void {
    for (activeplats) |slot| {
        const p = slot orelse continue;
        if (p.tag != tag or p.status != .stopped) continue;
        p.status = p.saved;
        p.node.tick = @intFromPtr(&T_PlatRaise);
    }
}

export fn T_PlatRaise(p: *Platform) void {
    const s = p.area;
    switch (p.status) {
        .stopped => return,
        .waiting => {
            p.count -%= 1;
            if (p.count == 0) {
                p.status = if (s.floor == p.low) .up else .down;
                s.sound(start);
            }
            return;
        },
        .up => {
            const result = T_MovePlane(s, p.speed, p.high, p.crush, 0, 1);
            if ((p.kind == .change or p.kind == .nearest) and leveltime & 7 == 0) s.sound(stone);
            if (result == .crushed and p.crush == 0) {
                p.count = p.wait;
                p.status = .down;
                s.sound(start);
            }
            if (result != .past) return;
        },
        .down => {
            if (T_MovePlane(s, p.speed, p.low, 0, 0, -1) != .past) return;
        },
    }
    const finished = p.status == .up and p.kind != .cycle;
    p.count = p.wait;
    p.status = .waiting;
    s.sound(stop);
    if (finished) P_RemoveActivePlat(p);
}

export fn EV_DoPlat(w: *Line, kind: Lift, amount: i32) c_int {
    if (kind == .cycle) P_ActivateInStasis(w.tag);
    var added = false;
    var i = P_FindSectorFromLineTag(w, -1);
    while (i >= 0) : (i = P_FindSectorFromLineTag(w, i)) {
        const s = &sectors[@intCast(i)];
        if (s.action != null) continue;
        const p = attach(Platform, s, &T_PlatRaise);
        p.kind = kind;
        p.tag = w.tag;
        p.crush = 0;
        switch (kind) {
            .change, .nearest => {
                s.picture = sides[@intCast(w.side[0])].area.picture;
                p.speed = unit / 2;
                p.wait = 0;
                p.status = .up;
                if (kind == .nearest) {
                    p.high = P_FindNextHighestFloor(s, s.floor);
                    s.special = 0;
                } else p.high = s.floor +% (amount *% unit);
                s.sound(stone);
            },
            else => {
                p.low = @min(P_FindLowestFloorSurrounding(s), s.floor);
                p.wait = wait_time;
                if (kind == .cycle) {
                    p.speed = unit;
                    p.high = @max(P_FindHighestFloorSurrounding(s), s.floor);
                    p.status = if (P_Random() & 1 == 0) .up else .down;
                } else {
                    p.speed = if (kind == .express) 8 * unit else 4 * unit;
                    p.high = s.floor;
                    p.status = .down;
                }
                s.sound(start);
            },
        }
        P_AddActivePlat(p);
        added = true;
    }
    return @intFromBool(added);
}

// Vertical doors.
const DoorKind = enum(c_int) {
    normal,
    reopen,
    close,
    open,
    delay,
    fast_raise,
    fast_open,
    fast_close,

    fn fast(self: DoorKind) bool {
        return switch (self) {
            .fast_raise, .fast_open, .fast_close => true,
            else => false,
        };
    }
};
const Door = extern struct {
    node: Thinker,
    kind: DoorKind,
    area: *Sector,
    top: i32,
    speed: i32,
    direction: i32,
    wait: i32,
    count: i32,

    fn create(s: *Sector, kind: DoorKind, dir: i32) *Door {
        const d = attach(Door, s, &T_VerticalDoor);
        d.kind = kind;
        d.speed = if (kind.fast()) 8 * unit else 2 * unit;
        d.direction = dir;
        d.wait = 150;
        return d;
    }

    fn finish(self: *Door) void {
        self.area.action = null;
        P_RemoveThinker(&self.node);
    }
};
const Inventory = extern struct {
    body: usize,
    before_keys: [18]i32,
    keys: [6]i32,
    before_message: [31]i32,
    message: ?[*:0]const u8,

    fn hasKey(self: *Inventory, color: usize, message: [*:0]const u8) bool {
        if (self.keys[color] != 0 or self.keys[color + 3] != 0) return true;
        self.message = message;
        S_StartSound(null, 34);
        return false;
    }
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
    player: ?*Inventory,
};
extern fn P_FindLowestCeilingSurrounding(s: *Sector) i32;
extern fn write(fd: i32, data: [*]const u8, n: usize) isize;
const opening = 20;
const closing = 21;
const quick_open = 88;
const quick_close = 89;

export fn T_VerticalDoor(d: *Door) void {
    const s = d.area;
    switch (d.direction) {
        0 => {
            d.count -= 1;
            if (d.count != 0) return;
            switch (d.kind) {
                .normal, .fast_raise => {
                    d.direction = -1;
                    s.sound(if (d.kind == .normal) closing else quick_close);
                },
                .reopen => {
                    d.direction = 1;
                    s.sound(opening);
                },
                else => {},
            }
        },
        2 => {
            d.count -= 1;
            if (d.count != 0 or d.kind != .delay) return;
            d.direction = 1;
            d.kind = .normal;
            s.sound(opening);
        },
        -1 => switch (T_MovePlane(s, d.speed, s.floor, 0, 1, -1)) {
            .past => switch (d.kind) {
                .fast_raise, .fast_close => {
                    d.finish();
                    s.sound(quick_close);
                },
                .normal, .close => d.finish(),
                .reopen => {
                    d.direction = 0;
                    d.count = 30 * 35;
                },
                else => {},
            },
            .crushed => {
                if (d.kind == .close or d.kind == .fast_close) return;
                d.direction = 1;
                s.sound(opening);
            },
            .moving => {},
        },
        1 => {
            if (T_MovePlane(s, d.speed, d.top, 0, 1, 1) != .past) return;
            switch (d.kind) {
                .normal, .fast_raise => {
                    d.direction = 0;
                    d.count = d.wait;
                },
                .reopen, .open, .fast_open => d.finish(),
                else => {},
            }
        },
        else => {},
    }
}

export fn EV_DoDoor(w: *Line, kind: DoorKind) c_int {
    const down = kind == .close or kind == .fast_close or kind == .reopen;
    var started = false;
    var index = P_FindSectorFromLineTag(w, -1);
    while (index >= 0) : (index = P_FindSectorFromLineTag(w, index)) {
        const s = &sectors[@intCast(index)];
        if (s.action != null) continue;
        const d = Door.create(s, kind, if (down) -1 else 1);
        d.top = if (kind == .reopen) s.ceiling else P_FindLowestCeilingSurrounding(s) -% 4 * unit;
        if (down) {
            s.sound(if (kind.fast()) quick_close else closing);
        } else if (d.top != s.ceiling) {
            s.sound(if (kind.fast()) quick_open else opening);
        }
        started = true;
    }
    return @intFromBool(started);
}

export fn EV_DoLockedDoor(w: *Line, kind: DoorKind, m: *Actor) c_int {
    const p = m.player orelse return 0;
    const allowed = switch (w.special) {
        99, 133 => p.hasKey(0, "You need a blue key to activate this object"),
        134, 135 => p.hasKey(2, "You need a red key to activate this object"),
        136, 137 => p.hasKey(1, "You need a yellow key to activate this object"),
        else => true,
    };
    return if (allowed) EV_DoDoor(w, kind) else 0;
}

export fn EV_VerticalDoor(w: *Line, m: *Actor) void {
    const allowed = switch (w.special) {
        26, 32 => (m.player orelse return).hasKey(0, "You need a blue key to open this door"),
        27, 34 => (m.player orelse return).hasKey(1, "You need a yellow key to open this door"),
        28, 33 => (m.player orelse return).hasKey(2, "You need a red key to open this door"),
        else => true,
    };
    if (!allowed) return;
    const kind: DoorKind = switch (w.special) {
        31...34 => .open,
        117 => .fast_raise,
        118 => .fast_open,
        else => .normal,
    };
    const s = sides[@intCast(w.side[1])].area;
    const once = kind == .open or kind == .fast_open;
    if (s.action != null and !once) {
        const old: *Door = @ptrCast(@alignCast(s.action.?));
        if (old.direction == -1) {
            old.direction = 1;
        } else if (m.player != null) {
            if (old.node.tick == @intFromPtr(&T_PlatRaise)) {
                const lift: *Platform = @ptrCast(old);
                lift.wait = -1;
            } else {
                if (old.node.tick != @intFromPtr(&T_VerticalDoor)) {
                    const warn = "EV_VerticalDoor: Tried to close something that wasn't a door.\n";
                    _ = write(2, warn, warn.len);
                }
                old.direction = -1;
            }
        }
        return;
    }
    s.sound(if (kind.fast()) quick_open else opening);
    const d = Door.create(s, kind, 1);
    if (once) w.special = 0;
    d.top = P_FindLowestCeilingSurrounding(s) -% 4 * unit;
}

export fn P_SpawnDoorCloseIn30(s: *Sector) void {
    const d = Door.create(s, .normal, 0);
    s.special = 0;
    d.count = 30 * 35;
}

export fn P_SpawnDoorRaiseIn5Mins(s: *Sector, _: i32) void {
    const d = Door.create(s, .delay, 2);
    s.special = 0;
    d.top = P_FindLowestCeilingSurrounding(s) -% 4 * unit;
    d.count = 5 * 60 * 35;
}
