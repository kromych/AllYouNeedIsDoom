// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    heights: [2]i32,
    pictures: [2]i16,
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
    lines: [*]*anyopaque,

    fn lowest(self: *Sector) i32 {
        return P_FindMinSurroundingLight(self, self.light);
    }

    fn highest(self: *Sector) i32 {
        var level: i32 = 0;
        for (0..@intCast(self.count)) |i| {
            const other = getNextSector(self.lines[i], self) orelse continue;
            level = @max(level, other.light);
        }
        return level;
    }
};

const Lamp = extern struct {
    prev: *anyopaque,
    next: *anyopaque,
    tick: usize,
    area: *Sector,
};

const Fire = extern struct {
    base: Lamp,
    count: i32,
    max: i32,
    min: i32,
};
const Flash = extern struct {
    base: Lamp,
    count: i32,
    max: i32,
    min: i32,
    bright: i32,
    dark: i32,
};
// The save format places the minimum before the maximum for strobes.
const Strobe = extern struct {
    base: Lamp,
    count: i32,
    min: i32,
    max: i32,
    dark: i32,
    bright: i32,
};
const Glow = extern struct {
    base: Lamp,
    min: i32,
    max: i32,
    direction: i32,
};

extern var sectors: [*]Sector;
extern fn Z_Malloc(bytes: c_int, tag: c_int, owner: ?*anyopaque) *Lamp;
extern fn P_AddThinker(node: *Lamp) void;
extern fn P_Random() i32;
extern fn P_FindSectorFromLineTag(line: *anyopaque, after: i32) i32;
extern fn P_FindMinSurroundingLight(s: *Sector, value: i32) i32;
extern fn getNextSector(line: *anyopaque, s: *Sector) ?*Sector;

const level_special = 6;
const slow_dark = 35;
const bright_time = 5;
const glow_step = 8;

fn attach(comptime T: type, s: *Sector, tick: *const fn (*T) callconv(.c) void) *T {
    const lamp = Z_Malloc(@sizeOf(T), level_special, null);
    P_AddThinker(lamp);
    lamp.area = s;
    lamp.tick = @intFromPtr(tick);
    s.special = 0;
    return @ptrCast(lamp);
}

export fn T_FireFlicker(f: *Fire) void {
    f.count -= 1;
    if (f.count != 0) return;
    const s = f.base.area;
    const amount = (P_Random() & 3) * 16;
    s.light = @intCast(if (s.light - amount < f.min) f.min else f.max - amount);
    f.count = 4;
}

export fn P_SpawnFireFlicker(s: *Sector) void {
    const f = attach(Fire, s, &T_FireFlicker);
    f.max = s.light;
    f.min = s.lowest() + 16;
    f.count = 4;
}

export fn T_LightFlash(f: *Flash) void {
    f.count -= 1;
    if (f.count != 0) return;
    const s = f.base.area;
    const bright = s.light == f.max;
    s.light = @intCast(if (bright) f.min else f.max);
    f.count = (P_Random() & (if (bright) f.dark else f.bright)) + 1;
}

export fn P_SpawnLightFlash(s: *Sector) void {
    const f = attach(Flash, s, &T_LightFlash);
    f.max = s.light;
    f.min = s.lowest();
    f.bright = 64;
    f.dark = 7;
    f.count = (P_Random() & f.bright) + 1;
}

export fn T_StrobeFlash(f: *Strobe) void {
    f.count -= 1;
    if (f.count != 0) return;
    const s = f.base.area;
    const dark = s.light == f.min;
    s.light = @intCast(if (dark) f.max else f.min);
    f.count = if (dark) f.bright else f.dark;
}

export fn P_SpawnStrobeFlash(s: *Sector, dark: i32, sync: c_int) void {
    const f = attach(Strobe, s, &T_StrobeFlash);
    f.dark = dark;
    f.bright = bright_time;
    f.max = s.light;
    f.min = s.lowest();
    if (f.min == f.max) f.min = 0;
    f.count = if (sync != 0) 1 else (P_Random() & 7) + 1;
}

export fn T_Glow(g: *Glow) void {
    const s = g.base.area;
    const next = s.light + glow_step * g.direction;
    if ((g.direction < 0 and next <= g.min) or (g.direction > 0 and next >= g.max)) {
        g.direction = -g.direction;
    } else {
        s.light = @intCast(next);
    }
}

export fn P_SpawnGlowingLight(s: *Sector) void {
    const g = attach(Glow, s, &T_Glow);
    g.max = s.light;
    g.min = s.lowest();
    g.direction = -1;
}

const Tagged = struct {
    line: *anyopaque,
    index: i32 = -1,

    fn next(self: *Tagged) ?*Sector {
        self.index = P_FindSectorFromLineTag(self.line, self.index);
        if (self.index < 0) return null;
        return &sectors[@intCast(self.index)];
    }
};

export fn EV_StartLightStrobing(line: *anyopaque) void {
    var tagged = Tagged{ .line = line };
    while (tagged.next()) |s| {
        if (s.action == null) P_SpawnStrobeFlash(s, slow_dark, 0);
    }
}

export fn EV_TurnTagLightsOff(line: *anyopaque) void {
    var tagged = Tagged{ .line = line };
    while (tagged.next()) |s| s.light = @intCast(s.lowest());
}

export fn EV_LightTurnOn(line: *anyopaque, bright: i32) void {
    var tagged = Tagged{ .line = line };
    var level = bright;
    while (tagged.next()) |s| {
        // The first nonzero maximum carries over to subsequent sectors.
        if (level == 0) level = s.highest();
        s.light = @intCast(level);
    }
}
