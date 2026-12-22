// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Command = extern struct {
    forward: i8 = 0,
    side: i8 = 0,
    turn: i16 = 0,
    chat: u8 = 0,
    buttons: u8 = 0,
    check: u8 = 0,
    extra: u8 = 0,
    inventory: i32 = 0,
    look: u8 = 0,
    artifact: u8 = 0,
};
const Batch = struct {
    commands: [8]Command = @splat(.{}),
    active: [8]c_int = @splat(0),

    fn squash(self: *Batch) void {
        for (&self.commands) |*cmd| {
            cmd.chat = 0;
            if (cmd.buttons & 128 != 0) cmd.buttons = 0;
        }
    }
};
const Task = *const fn () callconv(.c) void;
const Hooks = extern struct {
    events: Task,
    build: *const fn (*Command, i32) callconv(.c) void,
    run: *const fn (*[8]Command, *[8]c_int) callconv(.c) void,
    menu: Task,
};
const Connection = extern struct {
    mode: i32,
    mission: i32,
    low_res: i32,
    observer: i32 = 0,
    capacity: i32 = 4,
    freedoom: i32 = 0,
    wad: [20]u8 = undefined,
    patch: [20]u8 = @splat(0),
    player_class: i32 = 0,
};
const Settings = extern struct {
    dup: i32 = 1,
    extra: i32 = 1,
    deathmatch: i32,
    episode: i32,
    no_monsters: i32,
    fast: i32,
    respawn: i32,
    map: i32,
    skill: i32,
    version: i32,
    low_res: i32,
    sync: i32 = 0,
    limit: i32,
    save: i32,
    random: i32 = 0,
    count: i32 = 1,
    local: i32 = 0,
    classes: [8]i32 = @splat(0),
};

extern var drone: c_int;
extern var net_client_connected: c_int;
extern fn I_GetTimeMS() i32;
extern fn I_GetTime() i32;
extern fn I_Sleep(ms: i32) void;
extern fn I_StartTic() void;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern fn I_AtExit(callback: Task, on_error: c_int) void;
extern fn puts(s: [*:0]const u8) c_int;

export var gametic: i32 = 0;
export var ticdup: i32 = 0;
export var singletics: c_int = 0;
export var offsetms: i32 = 0;
export var lasttime: i32 = 0;

var hooks: *const Hooks = undefined;
var ring: [128]Batch = @splat(.{});
var made: i32 = 0;
var received: i32 = 0;
var single_class: i32 = 0;
var new_sync = true;
var skipped: i32 = 0;
var previous: i32 = 0;
var playing: [8]c_int = @splat(0);
var frame: usize = 0;
var ahead: [4]bool = @splat(false);
var old_count: i32 = 0;

export fn D_RegisterLoopCallbacks(h: *const Hooks) void {
    hooks = h;
}

export fn D_QuitNetGame() void {}

export fn D_InitNetGame(info: *const Connection) c_int {
    I_AtExit(&D_QuitNetGame, 1);
    single_class = info.player_class;
    return 0;
}

export fn D_StartNetGame(s: *Settings, _: ?*anyopaque) void {
    s.local = 0;
    s.count = 1;
    s.classes[0] = single_class;
    s.sync = 0;
    s.extra = 1;
    s.dup = 1;
    ticdup = s.dup;
    new_sync = false;
}

fn now() i32 {
    var ms = I_GetTimeMS();
    if (new_sync) ms +%= @divTrunc(offsetms, 65536);
    return @divTrunc(@divTrunc(ms *% 35, 1000), ticdup);
}

export fn D_StartGameLoop() void {
    lasttime = now();
}

fn batch(tic: i32) *Batch {
    return &ring[@intCast(@mod(tic, 128))];
}

fn build() bool {
    const current = @divTrunc(gametic, ticdup);
    I_StartTic();
    hooks.events();
    hooks.menu();
    if (drone != 0) return false;
    const limit: i32 = if (!new_sync) 5 else if (net_client_connected == 0) 3 else 9;
    if (made - current >= limit) return false;
    var cmd = Command{};
    hooks.build(&cmd, made);
    const slot = batch(made);
    slot.commands[0] = cmd;
    slot.active[0] = 1;
    made += 1;
    return true;
}

export fn NetUpdate() void {
    if (singletics != 0) return;
    const time = now();
    var count = time - lasttime - skipped;
    lasttime = time;
    skipped = @max(-count, 0);
    while (count > 0) : (count -= 1) {
        if (!build()) break;
    }
}

export fn D_ReceiveTic(cmds: ?*const [8]Command, mask: ?*const [8]c_int) void {
    if (cmds == null and mask == null) {
        if (drone != 0) I_Error("Disconnected from server in drone mode.");
        _ = puts("Disconnected from server.");
        return;
    }
    const slot = batch(received);
    for (0..8) |i| {
        if (i == 0 and drone == 0) continue;
        slot.commands[i] = cmds.?[i];
        slot.active[i] = mask.?[i];
    }
    received += 1;
}

fn synchronize() void {
    frame +%= 1;
    if (playing[0] != 0) return;
    for (playing) |present| {
        if (present == 0) continue;
        if (made <= received) lasttime -= 1;
        ahead[frame & 3] = old_count > received;
        old_count = made;
        if (ahead[0] and ahead[1] and ahead[2] and ahead[3]) skipped = 1;
        return;
    }
}

fn active() bool {
    if (drone == 0) return true;
    if (net_client_connected == 0) return false;
    for (playing) |present| {
        if (present != 0) return true;
    }
    return false;
}

export fn TryRunTics() void {
    const entered = @divTrunc(I_GetTime(), ticdup);
    const elapsed = entered - previous;
    previous = entered;
    if (singletics != 0) {
        _ = build();
    } else NetUpdate();

    var low = made;
    var count = low - @divTrunc(gametic, ticdup);
    if (!new_sync) {
        if (elapsed < count - 1) {
            count = elapsed + 1;
        } else if (elapsed < count) {
            count = elapsed;
        }
        if (net_client_connected != 0) synchronize();
    }
    count = @max(count, 1);
    while (!active() or low < @divTrunc(gametic, ticdup) + count) {
        NetUpdate();
        low = made;
        if (low < @divTrunc(gametic, ticdup)) I_Error("TryRunTics: lowtic < gametic");
        if (@divTrunc(I_GetTime(), ticdup) > entered) return;
        I_Sleep(1);
    }
    while (count > 0) : (count -= 1) {
        if (!active()) return;
        const slot = batch(@divTrunc(gametic, ticdup));
        if (net_client_connected == 0) @memset(slot.active[1..], 0);
        var i: i32 = 0;
        while (i < ticdup) : (i += 1) {
            if (@divTrunc(gametic, ticdup) > low) I_Error("gametic>lowtic");
            playing = slot.active;
            hooks.run(&slot.commands, &slot.active);
            gametic += 1;
            slot.squash();
        }
        NetUpdate();
    }
}

// DOOM uses four of the eight command slots.
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: usize,
    stats: [55]i32,
    message: ?[*:0]const u8,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
extern var players: [4]Player;
extern var playeringame: [4]c_int;
extern var gamemode: c_int;
extern var gamemission: c_int;
extern var gameversion: c_int;
extern var viewangleoffset: u32;
extern var consoleplayer: i32;
extern var deathmatch: i32;
extern var startepisode: i32;
extern var startmap: i32;
extern var startskill: i32;
extern var startloadgame: i32;
extern var lowres_turn: c_int;
extern var nomonsters: c_int;
extern var fastparm: c_int;
extern var respawnparm: c_int;
extern var timelimit: i32;
extern var netgame: c_int;
extern var autostart: c_int;
extern var demorecording: c_int;
extern var demoplayback: c_int;
extern var advancedemo: c_int;

extern fn M_CheckParm(key: [*:0]const u8) c_int;
extern fn W_Checksum(digest: *[20]u8) void;
extern fn W_CheckNumForName(name: [*:0]const u8) i32;
extern fn D_ProcessEvents() void;
extern fn G_BuildTiccmd(cmd: *Command, tic: i32) void;
extern fn G_CheckDemoStatus() c_int;
extern fn D_DoAdvanceDemo() void;
extern fn G_Ticker() void;
extern fn M_Ticker() void;
extern fn DoomPlayerLog(skill: i32, mode: i32, map: i32, episode: i32, player: i32, count: i32) void;
extern fn DoomTimeLimitLog(minutes: i32) void;

export var netcmds: ?*[8]Command = null;
const leave = "Player 1 left the game";
var notice: [leave.len:0]u8 = leave.*;

fn play(cmds: *[8]Command, mask: *[8]c_int) callconv(.c) void {
    for (0..4) |i| {
        if (demoplayback != 0 or playeringame[i] == 0 or mask[i] != 0) continue;
        notice[7] = '1' + @as(u8, @intCast(i));
        playeringame[i] = 0;
        players[@intCast(consoleplayer)].message = &notice;
        if (demorecording != 0) _ = G_CheckDemoStatus();
    }
    netcmds = cmds;
    if (advancedemo != 0) D_DoAdvanceDemo();
    G_Ticker();
}

var actions: Hooks = undefined;

fn reduced() c_int {
    return @intFromBool(M_CheckParm("-record") > 0 and M_CheckParm("-longtics") == 0);
}

export fn D_ConnectNetGame() void {
    var info = Connection{ .mode = gamemode, .mission = gamemission, .low_res = reduced() };
    if (M_CheckParm("-left") > 0) {
        viewangleoffset = 0x40000000;
        info.observer = 1;
    }
    if (M_CheckParm("-right") > 0) {
        viewangleoffset = 0xc0000000;
        info.observer = 1;
    }
    W_Checksum(&info.wad);
    info.freedoom = @intFromBool(W_CheckNumForName("FREEDOOM") >= 0);
    netgame = D_InitNetGame(&info);
    if (M_CheckParm("-solo-net") > 0) netgame = 1;
}

export fn D_CheckNetGame() void {
    if (netgame != 0) autostart = 1;
    // Install addresses after the engine and the port have been linked.
    actions.events = &D_ProcessEvents;
    actions.build = &G_BuildTiccmd;
    actions.run = &play;
    actions.menu = &M_Ticker;
    D_RegisterLoopCallbacks(&actions);
    var s = Settings{
        .deathmatch = deathmatch,
        .episode = startepisode,
        .map = startmap,
        .skill = startskill,
        .save = startloadgame,
        .version = gameversion,
        .no_monsters = nomonsters,
        .fast = fastparm,
        .respawn = respawnparm,
        .limit = timelimit,
        .low_res = reduced(),
    };
    D_StartNetGame(&s, null);
    deathmatch = s.deathmatch;
    startepisode = s.episode;
    startmap = s.map;
    startskill = s.skill;
    startloadgame = s.save;
    lowres_turn = s.low_res;
    nomonsters = s.no_monsters;
    fastparm = s.fast;
    respawnparm = s.respawn;
    timelimit = s.limit;
    consoleplayer = s.local;
    if (lowres_turn != 0) {
        _ = puts("NOTE: Turning resolution is reduced; this is probably because there is a client recording a Vanilla demo.");
    }
    for (&playeringame, 0..) |*present, i| present.* = @intFromBool(i < s.count);
    DoomPlayerLog(startskill, deathmatch, startmap, startepisode, consoleplayer + 1, s.count);
    if (timelimit <= 0 or deathmatch == 0) return;
    if (timelimit == 20 and M_CheckParm("-avg") != 0) {
        _ = puts("Austin Virtual Gaming: Levels will end after 20 minutes");
    } else {
        DoomTimeLimitLog(timelimit);
    }
}
