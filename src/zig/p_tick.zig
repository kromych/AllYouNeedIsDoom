// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Thinker = extern struct {
    prev: *Thinker,
    next: *Thinker,
    action: usize,
};
const Action = *const fn (*Thinker) callconv(.c) void;
const removed = ~@as(usize, 0);

// The C harness checks this player stride and the view_z offset.
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    actor: ?*anyopaque,
    state: i32,
    command: [16]u8,
    view_z: i32,
    stats: [49]i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
extern var players: [4]Player;
extern var playeringame: [4]c_int;
extern var consoleplayer: c_int;
extern var paused: c_int;
extern var netgame: c_int;
extern var menuactive: c_int;
extern var demoplayback: c_int;
extern fn P_PlayerThink(player: *Player) void;
extern fn P_UpdateSpecials() void;
extern fn P_RespawnSpecials() void;
extern fn Z_Free(node: *Thinker) void;

export var leveltime: c_int = 0;
export var thinkercap: Thinker = undefined;

export fn P_InitThinkers() void {
    thinkercap = .{ .prev = &thinkercap, .next = &thinkercap, .action = 0 };
}

export fn P_AddThinker(node: *Thinker) void {
    node.prev = thinkercap.prev;
    node.next = &thinkercap;
    thinkercap.prev.next = node;
    thinkercap.prev = node;
}

export fn P_RemoveThinker(node: *Thinker) void {
    node.action = removed;
}

export fn P_AllocateThinker(_: *Thinker) void {}

export fn P_RunThinkers() void {
    var node = thinkercap.next;
    while (node != &thinkercap) {
        if (node.action == removed) {
            const next = node.next;
            next.prev = node.prev;
            node.prev.next = next;
            Z_Free(node);
            node = next;
        } else {
            if (node.action != 0) {
                const action: Action = @ptrFromInt(node.action);
                action(node);
            }
            // An action may have appended another thinker to this tic.
            node = node.next;
        }
    }
}

export fn P_Ticker() void {
    if (paused != 0) return;
    if (netgame == 0 and menuactive != 0 and demoplayback == 0 and
        players[@intCast(consoleplayer)].view_z != 1) return;
    for (0..players.len) |i| {
        if (playeringame[i] != 0) P_PlayerThink(&players[i]);
    }
    P_RunThinkers();
    P_UpdateSpecials();
    P_RespawnSpecials();
    leveltime +%= 1;
}
