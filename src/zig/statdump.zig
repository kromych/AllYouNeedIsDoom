// Copyright (C) 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Player = extern struct {
    active: i32,
    kills: i32,
    items: i32,
    secrets: i32,
    time: i32,
    frags: [4]i32,
    score: i32,
};

pub const Level = extern struct {
    episode: i32,
    secret: i32,
    last: i32,
    next: i32,
    kills: i32,
    items: i32,
    secrets: i32,
    frags: i32,
    par: i32,
    local: i32,
    players: [4]Player,
};

var captures: [32]Level = undefined;
var count: usize = 0;
extern fn M_ParmExists(name: [*:0]const u8) i32;

export fn StatCopy(stats: *const Level) void {
    if (M_ParmExists("-statdump") == 0 or count == captures.len) return;
    captures[count] = stats.*;
    count += 1;
}

export fn DoomStatAt(index: u32) ?*const Level {
    return if (index < count) &captures[index] else null;
}

// The pinned build captures levels in memory with text output disabled.
export fn StatDump() void {}
