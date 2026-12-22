// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const unit = 65536;
const Point = extern struct {
    x: i16,
    y: i16,
    angle: i16,
    kind: i16,
    options: i16,
};
const Sector = extern struct { floor: i32, ceiling: i32, flat: i16, sky: i16 };
const Info = extern struct {
    id: i32,
    spawn: i32,
    health: i32,
    see: i32,
    greeting: i32,
    wait: i32,
    attack: i32,
    pain: i32,
    chance: i32,
    hurt: i32,
    melee: i32,
    missile: i32,
    death: i32,
    extreme: i32,
    cry: i32,
    speed: i32,
    radius: i32,
    height: i32,
    mass: i32,
    damage: i32,
    active_sound: i32,
    flags: i32,
    raise: i32,
};
const State = extern struct { sprite: i32, frame: i32, tics: i32, action: usize, next: i32, misc: [2]i32 };
const Actor = extern struct {
    prev: ?*Actor,
    next: ?*Actor,
    action: usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    angle: u32,
    sprite: i32,
    frame: i32,
    blocks: [2]usize,
    area: **Sector,
    floor: i32,
    ceiling: i32,
    radius: i32,
    height: i32,
    mx: i32,
    my: i32,
    mz: i32,
    valid: i32,
    kind: i32,
    stats: *const Info,
    tics: i32,
    state: ?*const State,
    flags: i32,
    health: i32,
    direction: i32,
    moves: i32,
    target: ?*Actor,
    reaction: i32,
    threshold: i32,
    player: ?*Player,
    last_look: i32,
    start: Point,
    tracer: ?*Actor,
};
extern var states: [967]State;
extern var mobjinfo: [137]Info;
extern var playerstarts: [4]Point;
extern var deathmatchstarts: [10]Point;
extern var deathmatch_p: [*]Point;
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
const Text = [*]const u8;
const Layer = extern struct { state: usize = 0, values: [3]i32 = @splat(0) };
const Player = extern struct {
    body: ?*Actor = null,
    life: i32 = 0,
    cmd: Command = .{},
    view: [4]i32 = @splat(0),
    health: i32 = 0,
    armor: i32 = 0,
    protection: i32 = 0,
    powers: [6]i32 = @splat(0),
    keys: [6]i32 = @splat(0),
    backpack: i32 = 0,
    frags: [4]i32 = @splat(0),
    ready: i32 = 0,
    pending: i32 = 0,
    owned: [9]i32 = @splat(0),
    ammo: [4]i32 = @splat(0),
    limits: [4]i32 = @splat(0),
    attack: i32 = 0,
    used: i32 = 0,
    cheats: i32 = 0,
    refire: i32 = 0,
    kills: i32 = 0,
    items: i32 = 0,
    secrets: i32 = 0,
    message: ?Text = null,
    damage: i32 = 0,
    bonus_count: i32 = 0,
    attacker: ?*Actor = null,
    extra: i32 = 0,
    color: i32 = 0,
    skin: i32 = 0,
    layers: [2]Layer = @splat(.{}),
    secret: i32 = 0,
};
const Score = extern struct {
    active: i32 = 0,
    kills: i32 = 0,
    items: i32 = 0,
    secrets: i32 = 0,
    time: i32 = 0,
    frags: [4]i32 = @splat(0),
    score: i32 = 0,
};

pub const Level = extern struct {
    episode: i32 = 0,
    secret: i32 = 0,
    last: i32 = 0,
    next: i32 = 0,
    kills: i32 = 0,
    items: i32 = 0,
    secrets: i32 = 0,
    frags: i32 = 0,
    par: i32 = 0,
    local: i32 = 0,
    players: [4]Score = @splat(.{}),
};
const Event = extern struct { kind: i32, code: i32, key: i32, x: i32, y: i32 };
const Bytes = [*]u8;
const File = *anyopaque;
extern fn fopen(name: Text, mode: Text) ?File;
extern fn fclose(f: File) c_int;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn M_StringCopy(dst: Bytes, src: Text, n: usize) i32;
extern fn DoomFormatText(dst: Bytes, n: usize, fmt: Text, s: Text) void;
extern fn P_SaveGameFile(i: i32) Text;
extern fn I_GetTime() i32;
extern fn I_Quit() void;
extern fn strlen(s: Text) usize;
extern fn memcpy(dst: Bytes, src: Text, n: usize) Bytes;
extern fn memset(dst: *anyopaque, c: i32, n: usize) *anyopaque;
extern fn ftell(f: File) c_long;
extern fn DoomErrorInt(msg: Text, n: i32) noreturn;
extern var key_right: i32;
extern var key_left: i32;
extern var key_up: i32;
extern var key_down: i32;
extern var key_strafeleft: i32;
extern var key_straferight: i32;
extern var key_fire: i32;
extern var key_use: i32;
extern var key_strafe: i32;
extern fn DesktopPreference(i: i32, fallback: i32) i32;
extern var key_speed: i32;
extern var key_pause: i32;
extern var dclick_use: i32;
extern var mousebfire: i32;
extern var mousebstrafe: i32;
extern var mousebforward: i32;
extern var mousebstrafeleft: i32;
extern var mousebstraferight: i32;
extern var mousebbackward: i32;
extern var mousebuse: i32;
extern var mousebprevweapon: i32;
extern var mousebnextweapon: i32;
extern var joybfire: i32;
extern var joybstrafe: i32;
extern var joybuse: i32;
extern var joybspeed: i32;
extern var joybstrafeleft: i32;
extern var joybstraferight: i32;
extern var joybprevweapon: i32;
extern var joybnextweapon: i32;
extern var key_weapon1: i32;
extern var key_weapon2: i32;
extern var key_weapon3: i32;
extern var key_weapon4: i32;
extern var key_weapon5: i32;
extern var key_weapon6: i32;
extern var key_weapon7: i32;
extern var key_weapon8: i32;
extern var key_prevweapon: i32;
extern var key_nextweapon: i32;
extern var key_demo_quit: i32;
extern var key_spy: i32;

export var gameaction: i32 = 0;
export var gamestate: i32 = 0;
export var gameskill: i32 = 0;
export var respawnmonsters: i32 = 0;
export var gameepisode: i32 = 0;
export var gamemap: i32 = 0;
export var timelimit: i32 = 0;
export var paused: i32 = 0;
export var sendpause: i32 = 0;
export var sendsave: i32 = 0;
export var usergame: i32 = 0;
export var timingdemo: i32 = 0;
export var nodrawers: i32 = 0;
export var viewactive: i32 = 0;
export var deathmatch: i32 = 0;
export var netgame: i32 = 0;
export var playeringame: [4]i32 = @splat(0);
export var players: [4]Player = @splat(.{});
export var consoleplayer: i32 = 0;
export var displayplayer: i32 = 0;
export var levelstarttic: i32 = 0;
export var totalkills: i32 = 0;
export var totalitems: i32 = 0;
export var totalsecret: i32 = 0;
export var demorecording: i32 = 0;
export var longtics: i32 = 0;
export var lowres_turn: i32 = 0;
export var demoplayback: i32 = 0;
export var netdemo: i32 = 0;
export var demobuffer: Bytes = undefined;
export var demo_p: Bytes = undefined;
export var demoend: Bytes = undefined;
export var singledemo: i32 = 0;
export var precache: i32 = 1;
export var testcontrols: i32 = 0;
export var testcontrols_mousespeed: i32 = 0;
export var wminfo: Level = .{};
export var forwardmove: [2]i32 = .{ 25, 50 };
export var sidemove: [2]i32 = .{ 24, 40 };
export var angleturn: [3]i32 = .{ 640, 1280, 320 };
export var mousex: i32 = 0;
export var mousey: i32 = 0;
export var bodyqueslot: i32 = 0;
export var vanilla_savegame_limit: i32 = 1;
export var vanilla_demo_limit: i32 = 1;

extern var gamemode: i32;
extern var gamemission: i32;
extern var gameversion: i32;
extern var wipegamestate: i32;
extern var automapactive: i32;
extern var respawnparm: i32;
extern var fastparm: i32;
extern var nomonsters: i32;
extern var singletics: i32;
extern var leveltime: i32;
extern var gametic: i32;
extern var ticdup: i32;
extern var netcmds: [*]Command;
extern var mouseSensitivity: i32;
extern var skyflatnum: i32;
extern var skytexture: i32;
extern var setsizeneeded: i32;
extern var maxammo: [4]i32;
extern var rndindex: i32;
extern var finesine: [10240]i32;
extern var finetangent: [4096]i32;
extern var save_stream: ?File;
extern var savegame_error: i32;
extern var myargv: [*]Text;
extern var player_names: [4]Text;

extern fn P_SetupLevel(ep: i32, map: i32, mask: i32, skill: i32) void;
extern fn P_SpawnPlayer(start: *Point) void;
extern fn P_SpawnMobj(x: i32, y: i32, z: i32, kind: i32) *Actor;
extern fn P_RemoveMobj(m: *Actor) void;
extern fn P_CheckPosition(m: *Actor, x: i32, y: i32) i32;
extern fn R_PointInSubsector(x: i32, y: i32) **Sector;
extern fn P_Random() i32;
extern fn S_StartSound(m: *Actor, sound: i32) void;
extern fn M_ClearRandom() void;
extern fn R_FlatNumForName(s: Text) i32;
extern fn R_TextureNumForName(s: Text) i32;
extern fn R_ExecuteSetViewSize() void;
extern fn R_FillBackScreen() void;
extern fn S_PauseSound() void;
extern fn S_ResumeSound() void;
extern fn M_StartControlPanel() void;
extern fn HU_dequeueChatChar() u8;
extern fn HU_Responder(e: *Event) i32;
extern fn ST_Responder(e: *Event) i32;
extern fn AM_Responder(e: *Event) i32;
extern fn F_Responder(e: *Event) i32;
extern fn P_Ticker() void;
extern fn ST_Ticker() void;
extern fn AM_Ticker() void;
extern fn HU_Ticker() void;
extern fn WI_Ticker() void;
extern fn F_Ticker() void;
extern fn D_PageTicker() void;
extern fn D_AdvanceDemo() void;
extern fn AM_Stop() void;
extern fn F_StartFinale() void;
extern fn WI_Start(w: *Level) void;
extern fn WI_End() void;
extern fn StatCopy(w: *Level) void;
extern fn V_ScreenShot(pattern: Text) void;
extern fn Z_CheckHeap() void;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) Bytes;
extern fn Z_Free(p: Bytes) void;
extern fn W_CacheLumpName(name: Text, tag: i32) Bytes;
extern fn W_CheckNumForName(s: Text) i32;
extern fn W_LumpLength(i: i32) i32;
extern fn W_ReleaseLumpName(s: Text) void;
extern fn M_CheckParm(s: Text) i32;
extern fn M_CheckParmWithArgs(s: Text, n: i32) i32;
extern fn M_WriteFile(name: Text, p: Text, n: i32) i32;
extern fn DoomTempPath(path: Text) Text;
extern fn DoomSealFile(f: File) i32;
extern fn DoomCheckFile(f: File) i32;
extern fn M_LoadResult(success: i32) void;
extern fn D_StartTitle() void;
extern fn D_DoAdvanceDemo() void;
extern fn free(p: Text) void;
extern fn puts(s: Text) c_int;
extern fn remove(path: Text) i32;
extern fn DoomReplaceFile(old: Text, new: Text) i32;
extern fn atoi(p: Text) i32;
extern fn P_ReadSaveGameHeader() i32;
extern fn P_ReadSaveGameEOF() i32;
extern fn P_WriteSaveGameHeader(desc: Text) void;
extern fn P_WriteSaveGameEOF() void;
extern fn P_ArchivePlayers() void;
extern fn P_ArchiveWorld() void;
extern fn P_ArchiveThinkers() void;
extern fn P_ArchiveSpecials() void;
extern fn P_UnArchivePlayers() void;
extern fn P_UnArchiveWorld() void;
extern fn P_UnArchiveThinkers() void;
extern fn P_UnArchiveSpecials() void;
extern fn DoomErrorText(fmt: Text, s: Text) noreturn;
extern fn DoomErrorPair(fmt: Text, a: Text, b: Text) noreturn;
extern fn DoomErrorXYZ(fmt: Text, a: i32, b: i32, c: i32) noreturn;
extern fn DoomFormatPair(p: Bytes, n: usize, fmt: Text, a: i32, b: i32) void;
extern fn DoomDemoWarning(v: i32, expected: i32, desc: Text) void;
extern fn DoomReportTime(tics: i32, elapsed: i32, fps: f32) void;

var old_state: i32 = 0;
var turbo: [4]bool = @splat(false);
var notice: [80]u8 = undefined;
var consistency: [4][128]u8 = @splat(@splat(0));
var bodies: [32]*Actor = undefined;
var secret_exit = false;
var pending_skill: i32 = 0;
var pending_ep: i32 = 0;
var pending_map: i32 = 0;
var savename: [4096]u8 = @splat(0);
var description: [32]u8 = @splat(0);
var slot: i32 = 0;
var demo_name: Bytes = undefined;
var play_name: Text = undefined;
var start_time: i32 = 0;
var keys: [256]bool = @splat(false);
var mouse: i32 = 0;
var joy: i32 = 0;
var joy_x: i32 = 0;
var joy_y: i32 = 0;
var joy_side: i32 = 0;
var turn_held: i32 = 0;
var carry: i16 = 0;
var next_weapon: i32 = 0;

fn local() *Player {
    return &players[@intCast(consoleplayer)];
}
fn down(key: i32) bool {
    return key >= 0 and key < 256 and keys[@intCast(key)];
}
fn button(mask: i32, i: i32) bool {
    return i >= 0 and i < 32 and (mask & (@as(i32, 1) << @intCast(i))) != 0;
}
fn axis(value: i32) i32 {
    return @max(-1, @min(1, value));
}
fn flag(value: bool) i32 {
    return @intFromBool(value);
}
fn move(value: i32) i8 {
    const limit = forwardmove[1];
    return @truncate(@max(-limit, @min(limit, value)));
}
fn byte(value: i32) u8 {
    return @truncate(@as(u32, @bitCast(value)));
}

fn available(p: *const Player, w: usize) bool {
    if (w == 8 and (gamemission == 0 or gamemission == 4)) return false;
    if ((w == 5 or w == 6) and gamemission == 0 and gamemode == 0) return false;
    if (w == 0 and p.owned[7] != 0 and p.powers[1] == 0) return false;
    return p.owned[w] != 0;
}
fn weaponKey() i32 {
    if (gamestate == 0 and next_weapon != 0) {
        const order = [_]usize{ 0, 7, 1, 2, 8, 3, 4, 5, 6 };
        const p = local();
        const chosen = if (p.pending == 10) p.ready else p.pending;
        var i: usize = 0;
        while (i < 9 and order[i] != chosen) i += 1;
        for (0..9) |_| {
            i = (i + @as(usize, @intCast(9 + next_weapon))) % 9;
            if (available(p, order[i])) break;
        }
        return switch (order[i]) {
            7 => 0,
            8 => 2,
            else => @intCast(order[i]),
        };
    }
    const bindings = [_]i32{ key_weapon1, key_weapon2, key_weapon3, key_weapon4, key_weapon5, key_weapon6, key_weapon7, key_weapon8 };
    for (0..8) |i| {
        if (down(bindings[i])) return @intCast(i);
    }
    return -1;
}
const Click = struct {
    held: bool = false,
    age: i32 = 0,
    times: i32 = 0,
    fn double(self: *Click, pressed: bool) bool {
        if (pressed != self.held and self.age > 1) {
            self.held = pressed;
            if (pressed) self.times += 1;
            if (self.times == 2) {
                self.times = 0;
                return true;
            }
            self.age = 0;
        } else {
            self.age +%= ticdup;
            if (self.age > 20) {
                self.times = 0;
                self.held = false;
            }
        }
        return false;
    }
};
var move_click: Click = .{};
var strafe_click: Click = .{};

export fn G_CmdChecksum(cmd: *const Command) i32 {
    const words: [*]const i32 = @ptrCast(cmd);
    return words[0] +% words[1] +% words[2];
}
export fn G_BuildTiccmd(cmd: *Command, tic: i32) void {
    _ = memset(cmd, 0, @sizeOf(Command));
    cmd.check = consistency[@intCast(consoleplayer)][@intCast(@rem(tic, 128))];
    const held = button(mouse, mousebstrafe) or button(joy, joybstrafe);
    const strafe = down(key_strafe) or held;
    const fast = key_speed >= 256 or joybspeed >= 20 or down(key_speed) or button(joy, joybspeed);
    const speed: usize = @intFromBool(fast != (DesktopPreference(17, 0) != 0));
    turn_held = if (joy_x != 0 or down(key_right) or down(key_left)) turn_held +% ticdup else 0;
    const dx = axis(joy_x) + flag(down(key_right)) - flag(down(key_left));
    var side: i32 = if (strafe) dx * sidemove[speed] else 0;
    const rate: usize = if (turn_held < 6) 2 else speed;
    var turn: i32 = if (strafe) 0 else -dx * angleturn[rate];
    var forward = (flag(down(key_up)) - flag(down(key_down)) - axis(joy_y)) * forwardmove[speed];
    if (down(key_strafeleft) or button(joy, joybstrafeleft) or button(mouse, mousebstrafeleft) or joy_side < 0) side -= sidemove[speed];
    if (down(key_straferight) or button(joy, joybstraferight) or button(mouse, mousebstraferight) or joy_side > 0) side += sidemove[speed];
    cmd.chat = HU_dequeueChatChar();
    if (down(key_fire) or button(mouse, mousebfire) or button(joy, joybfire)) cmd.buttons |= 1;
    if (down(key_use) or button(mouse, mousebuse) or button(joy, joybuse)) {
        cmd.buttons |= 2;
        move_click.times = 0;
    }
    const weapon = weaponKey();
    if (weapon >= 0) cmd.buttons |= byte(4 | (weapon << 3));
    next_weapon = 0;
    const moving = button(mouse, mousebforward);
    if (moving) forward += forwardmove[speed];
    if (button(mouse, mousebbackward)) forward -= forwardmove[speed];
    if (dclick_use != 0) {
        if (move_click.double(moving)) cmd.buttons |= 2;
        if (strafe_click.double(held)) cmd.buttons |= 2;
    }
    forward +%= mousey;
    if (strafe) {
        side +%= 2 *% mousex;
    } else {
        turn -%= 8 *% mousex;
    }
    if (mousex == 0) testcontrols_mousespeed = 0;
    mousex = 0;
    mousey = 0;
    cmd.forward = move(forward);
    cmd.side = move(side);
    if (sendpause != 0) {
        sendpause = 0;
        cmd.buttons = 129;
    }
    if (sendsave != 0) {
        sendsave = 0;
        cmd.buttons = byte(130 | (slot << 2));
    }
    cmd.turn = @truncate(turn);
    if (lowres_turn != 0) {
        // Carry the discarded fraction of a turn into the next tic.
        const desired = cmd.turn +% carry;
        cmd.turn = (desired +% 128) & -256;
        carry = desired -% cmd.turn;
    }
}

fn buttons(previous: i32, current: i32, n: usize, back: i32, ahead: i32) void {
    const edge = current & ~previous;
    for (0..n) |i| {
        const index: i32 = @intCast(i);
        if (!button(edge, index)) continue;
        if (index == back) {
            next_weapon = -1;
        } else if (index == ahead) {
            next_weapon = 1;
        }
    }
}
export fn G_Responder(e: *Event) i32 {
    const code = e.code;
    if (gamestate == 0 and e.kind == 0 and code == key_spy and (singledemo != 0 or deathmatch == 0)) {
        while (true) {
            displayplayer = @rem(displayplayer + 1, 4);
            if (playeringame[@intCast(displayplayer)] != 0 or displayplayer == consoleplayer) break;
        }
        return 1;
    }
    if (gameaction == 0 and singledemo == 0 and (demoplayback != 0 or gamestate == 3)) {
        if (e.kind == 0 or ((e.kind == 2 or e.kind == 3) and code != 0)) {
            M_StartControlPanel();
            return 1;
        }
        return 0;
    }
    if (gamestate == 0 and (HU_Responder(e) != 0 or ST_Responder(e) != 0 or AM_Responder(e) != 0)) return 1;
    if (gamestate == 2 and F_Responder(e) != 0) return 1;
    switch (e.kind) {
        0 => {
            if (code == key_prevweapon) {
                next_weapon = -1;
            } else if (code == key_nextweapon) {
                next_weapon = 1;
            }
            if (code == key_pause) {
                sendpause = 1;
            } else if (code >= 0 and code < 256) {
                keys[@intCast(code)] = true;
            }
        },
        1 => {
            if (code >= 0 and code < 256) keys[@intCast(code)] = false;
            return 0;
        },
        2 => {
            if (testcontrols != 0) testcontrols_mousespeed = if (e.key < 0) -%e.key else e.key;
            buttons(mouse, code, 8, mousebprevweapon, mousebnextweapon);
            mouse = code & 255;
            mousex = @divTrunc(e.key *% (mouseSensitivity +% 5), 10);
            mousey = @divTrunc(e.x *% (mouseSensitivity +% 5), 10);
        },
        3 => {
            buttons(joy, code, 20, joybprevweapon, joybnextweapon);
            joy = code & 0xfffff;
            joy_x = e.key;
            joy_y = e.x;
            joy_side = e.y;
        },
        else => return 0,
    }
    return 1;
}

export fn G_PlayerReborn(index: i32) void {
    const p = &players[@intCast(index)];
    const counts = p.frags;
    const kills = p.kills;
    const items = p.items;
    const secrets = p.secrets;
    _ = memset(p, 0, @sizeOf(Player));
    p.frags = counts;
    p.kills = kills;
    p.items = items;
    p.secrets = secrets;
    p.used = 1;
    p.attack = 1;
    p.health = 100;
    p.ready = 1;
    p.pending = 1;
    p.owned[0] = 1;
    p.owned[1] = 1;
    p.ammo[0] = 50;
    p.limits = maxammo;
}
export fn G_InitPlayer(index: i32) void {
    G_PlayerReborn(index);
}

export fn G_CheckSpot(index: i32, start: *Point) i32 {
    const i: usize = @intCast(index);
    const x = @as(i32, start.x) * unit;
    const y = @as(i32, start.y) * unit;
    const body = players[i].body orelse {
        for (0..i) |j| {
            if (players[j].body) |m| {
                if (m.x == x and m.y == y) return 0;
            }
        }
        return 1;
    };
    if (P_CheckPosition(body, x, y) == 0) return 0;
    const n: usize = @intCast(@rem(bodyqueslot, 32));
    if (bodyqueslot >= 32) P_RemoveMobj(bodies[n]);
    bodies[n] = body;
    bodyqueslot += 1;
    const area = R_PointInSubsector(x, y).*;
    const angle = @divTrunc(@as(i32, start.angle), 45) * 1024;
    var dx: i32 = undefined;
    var dy: i32 = undefined;
    // Negative indices in vanilla reached the preceding tangent table.
    switch (angle) {
        0, 1024, 2048, 3072 => {
            dx = finesine[@intCast(angle + 2048)];
            dy = finesine[@intCast(angle)];
        },
        4096, 5120 => {
            dx = finetangent[@intCast(angle - 2048)];
            dy = finetangent[@intCast(angle - 4096)];
        },
        6144, 7168 => {
            dx = finesine[@intCast(angle - 6144)];
            dy = finetangent[@intCast(angle - 4096)];
        },
        else => DoomErrorInt("G_CheckSpot: unexpected angle %d\n", angle),
    }
    const fog = P_SpawnMobj(x +% 20 *% dx, y +% 20 *% dy, area.floor, 39);
    if (local().view[0] != 1) S_StartSound(fog, 35);
    return 1;
}

export fn G_DeathMatchSpawnPlayer(index: i32) void {
    const n: i32 = @intCast((@intFromPtr(deathmatch_p) - @intFromPtr(&deathmatchstarts[0])) / @sizeOf(Point));
    if (n < 4) DoomErrorInt("Only %i deathmatch spots, 4 required", n);
    for (0..20) |_| {
        const start = &deathmatchstarts[@intCast(@rem(P_Random(), n))];
        if (G_CheckSpot(index, start) != 0) {
            start.kind = @intCast(index + 1);
            P_SpawnPlayer(start);
            return;
        }
    }
    P_SpawnPlayer(&playerstarts[@intCast(index)]);
}
export fn G_DoReborn(index: i32) void {
    if (netgame == 0) {
        gameaction = 1;
        return;
    }
    const i: usize = @intCast(index);
    players[i].body.?.player = null;
    if (deathmatch != 0) return G_DeathMatchSpawnPlayer(index);
    if (G_CheckSpot(index, &playerstarts[i]) != 0) return P_SpawnPlayer(&playerstarts[i]);
    for (0..4) |j| {
        const start = &playerstarts[j];
        if (G_CheckSpot(index, start) != 0) {
            start.kind = @intCast(index + 1);
            P_SpawnPlayer(start);
            start.kind = @intCast(j + 1);
            return;
        }
    }
    P_SpawnPlayer(&playerstarts[i]);
}

fn sky() void {
    var n = gameepisode;
    if (gamemode == 2) n = if (gamemap < 12) 1 else if (gamemap < 21) 2 else 3;
    const name: Text = switch (n) {
        2 => "SKY2",
        3 => "SKY3",
        4 => "SKY4",
        else => "SKY1",
    };
    skytexture = R_TextureNumForName(name);
}

export fn G_DoLoadLevel() void {
    skyflatnum = R_FlatNumForName("F_SKY1");
    if (gamemode == 2 and (gameversion == 8 or gameversion == 9)) sky();
    levelstarttic = gametic;
    if (wipegamestate == 0) wipegamestate = -1;
    gamestate = 0;
    turbo = @splat(false);
    for (0..4) |i| {
        const p = &players[i];
        if (playeringame[i] != 0 and p.life == 1) p.life = 2;
        p.frags = @splat(0);
    }
    P_SetupLevel(gameepisode, gamemap, 0, gameskill);
    displayplayer = consoleplayer;
    gameaction = 0;
    Z_CheckHeap();
    keys = @splat(false);
    joy_x = 0;
    joy_y = 0;
    joy_side = 0;
    mousex = 0;
    mousey = 0;
    sendpause = 0;
    sendsave = 0;
    paused = 0;
    mouse = 0;
    joy = 0;
    if (testcontrols != 0) local().message = "Press escape to quit.";
}
export fn G_InitNew(difficulty: i32, episode: i32, level: i32) void {
    if (paused != 0) {
        paused = 0;
        S_ResumeSound();
    }
    const skill = @min(difficulty, 4);
    var ep = episode;
    if (gameversion >= 6) {
        if (ep == 0) ep = 4;
    } else {
        ep = @min(3, @max(1, ep));
    }
    if (gamemode == 0 and ep > 1) ep = 1;
    var map = @max(1, level);
    if (map > 9 and gamemode != 2) map = 9;
    M_ClearRandom();
    respawnmonsters = flag(skill == 4 or respawnparm != 0);
    const fast = fastparm != 0 or (skill == 4 and gameskill != 4);
    if (fast or (skill != 4 and gameskill == 4)) {
        for (477..490) |i| {
            const state = &states[i];
            state.tics = if (fast) state.tics >> 1 else state.tics << 1;
        }
        mobjinfo[16].speed = if (fast) 20 * unit else 15 * unit;
        mobjinfo[32].speed = if (fast) 20 * unit else 10 * unit;
        mobjinfo[31].speed = mobjinfo[32].speed;
    }
    for (&players) |*p| p.life = 2;
    usergame = 1;
    paused = 0;
    demoplayback = 0;
    automapactive = 0;
    viewactive = 1;
    gameepisode = ep;
    gamemap = map;
    gameskill = skill;
    sky();
    G_DoLoadLevel();
}

fn resetSession() void {
    demoplayback = 0;
    netdemo = 0;
    netgame = 0;
    deathmatch = 0;
    for (1..4) |i| playeringame[i] = 0;
    respawnparm = 0;
    fastparm = 0;
    nomonsters = 0;
    consoleplayer = 0;
}
export fn G_DeferedInitNew(skill: i32, episode: i32, map: i32) void {
    pending_skill = skill;
    pending_ep = episode;
    pending_map = map;
    gameaction = 2;
}
export fn G_DoNewGame() void {
    resetSession();
    G_InitNew(pending_skill, pending_ep, pending_map);
    gameaction = 0;
}
export fn G_ScreenShot() void {
    gameaction = 9;
}
export fn G_ExitLevel() void {
    secret_exit = false;
    gameaction = 6;
}
export fn G_SecretExitLevel() void {
    secret_exit = gamemode != 2 or W_CheckNumForName("map31") >= 0;
    gameaction = 6;
}
export fn G_PlayerFinishLevel(index: i32) void {
    const p = &players[@intCast(index)];
    p.powers = @splat(0);
    p.keys = @splat(0);
    p.body.?.flags &= ~@as(i32, 0x40000);
    p.extra = 0;
    p.color = 0;
    p.damage = 0;
    p.bonus_count = 0;
}

fn parTime() i32 {
    const episodes = [3][9]i32{
        .{ 30, 75, 120, 90, 165, 180, 180, 30, 165 },
        .{ 90, 90, 90, 120, 90, 360, 240, 30, 170 },
        .{ 90, 45, 90, 150, 90, 90, 165, 30, 135 },
    };
    const sequel = [32]i32{
        30,  90,  120, 120, 90,  150, 120, 120, 270, 90,  210, 150, 150, 150, 210, 150,
        420, 150, 210, 150, 240, 150, 180, 150, 150, 300, 330, 420, 300, 180, 120, 30,
    };
    if (gamemode == 2) return if (gamemap >= 1 and gamemap <= 32) sequel[@intCast(gamemap - 1)] * 35 else 0;
    if (gameepisode >= 4) return sequel[@intCast(gamemap)] * 35;
    return episodes[@intCast(gameepisode - 1)][@intCast(gamemap - 1)] * 35;
}

fn destination() i32 {
    if (gamemode == 2) {
        if (secret_exit) return switch (gamemap) {
            15 => 30,
            31 => 31,
            else => wminfo.next,
        };
        if (gamemap == 31 or gamemap == 32) return 15;
    } else {
        if (secret_exit) return 8;
        if (gamemap == 9) return switch (gameepisode) {
            1, 6 => 3,
            2 => 5,
            3, 5 => 6,
            4 => 2,
            else => 7,
        };
    }
    return gamemap;
}

export fn G_DoCompleted() void {
    gameaction = 0;
    for (0..4) |i| {
        if (playeringame[i] != 0) G_PlayerFinishLevel(@intCast(i));
    }
    if (automapactive != 0) AM_Stop();
    if (gamemode != 2) {
        if (gamemap == 8 or (gameversion == 9 and gamemap == 5)) {
            if (gameepisode > 4) {
                D_StartTitle();
                D_DoAdvanceDemo();
            } else gameaction = 7;
            return;
        }
        if (gamemap == 9) {
            for (&players) |*p| p.secret = 1;
        }
    }
    wminfo.secret = local().secret;
    wminfo.episode = gameepisode - 1;
    wminfo.last = gamemap - 1;
    wminfo.next = destination();
    wminfo.kills = totalkills;
    wminfo.items = totalitems;
    wminfo.secrets = totalsecret;
    wminfo.frags = 0;
    wminfo.par = parTime();
    wminfo.local = consoleplayer;
    for (0..4) |i| {
        const p = &players[i];
        const score = &wminfo.players[i];
        score.active = playeringame[i];
        score.kills = p.kills;
        score.items = p.items;
        score.secrets = p.secrets;
        score.time = leveltime;
        score.frags = p.frags;
    }
    gamestate = 1;
    viewactive = 0;
    automapactive = 0;
    StatCopy(&wminfo);
    WI_Start(&wminfo);
}
export fn G_WorldDone() void {
    gameaction = 8;
    if (secret_exit) local().secret = 1;
    if (gamemode != 2) return;
    switch (gamemap) {
        6, 11, 20, 30 => F_StartFinale(),
        15, 31 => if (secret_exit) F_StartFinale(),
        else => {},
    }
}
export fn G_DoWorldDone() void {
    gamestate = 0;
    gamemap = wminfo.next + 1;
    G_DoLoadLevel();
    gameaction = 0;
    viewactive = 1;
}

export fn G_LoadGame(path: Text) void {
    _ = M_StringCopy(&savename, path, savename.len);
    gameaction = 3;
}
fn rejectLoad() void {
    M_LoadResult(0);
    _ = puts("Save unavailable or incompatible.");
    if (usergame != 0) {
        local().message = "Save unavailable.";
    } else {
        D_StartTitle();
        D_DoAdvanceDemo();
    }
}

export fn G_DoLoadGame() void {
    gameaction = 0;
    save_stream = fopen(&savename, "rb");
    const f = save_stream orelse return rejectLoad();
    savegame_error = 0;
    if (DoomCheckFile(f) == 0 or P_ReadSaveGameHeader() == 0) {
        _ = fclose(f);
        save_stream = null;
        return rejectLoad();
    }
    const t = leveltime;
    G_InitNew(gameskill, gameepisode, gamemap);
    leveltime = t;
    P_UnArchivePlayers();
    P_UnArchiveWorld();
    P_UnArchiveThinkers();
    P_UnArchiveSpecials();
    if (P_ReadSaveGameEOF() == 0) I_Error("Bad savegame");
    _ = fclose(f);
    save_stream = null;
    if (setsizeneeded != 0) R_ExecuteSetViewSize();
    R_FillBackScreen();
    M_LoadResult(1);
}

export fn G_CanSave() i32 {
    const p = local();
    return @intFromBool(gamestate == 0 and (netgame != 0 or (p.life == 0 and p.health > 0)));
}

export fn G_SaveGame(i: i32, name: Text) void {
    slot = i;
    _ = M_StringCopy(&description, name, description.len);
    sendsave = 1;
}
export fn G_DoSaveGame() void {
    gameaction = 0;
    if (G_CanSave() == 0) return;
    const path = P_SaveGameFile(slot);
    const temp = DoomTempPath(path);
    defer free(temp);
    local().message = "Save failed.";
    save_stream = fopen(temp, "w+b");
    const f = save_stream orelse {
        _ = puts("Cannot create save file.");
        return;
    };
    savegame_error = 0;
    P_WriteSaveGameHeader(&description);
    P_ArchivePlayers();
    P_ArchiveWorld();
    P_ArchiveThinkers();
    P_ArchiveSpecials();
    P_WriteSaveGameEOF();
    const fits = vanilla_savegame_limit == 0 or ftell(f) <= 0x2c000;
    const complete = savegame_error == 0 and fits and DoomSealFile(f) != 0;
    const status = fclose(f);
    save_stream = null;
    if (!complete or status != 0 or DoomReplaceFile(temp, path) != 0) {
        _ = remove(temp);
        _ = puts("Save failed. Previous slot unchanged.");
        return;
    }
    description[0] = 0;
    local().message = "game saved.";
    R_FillBackScreen();
}

export fn G_VanillaVersionCode() i32 {
    return switch (gameversion) {
        0 => I_Error("Doom 1.2 does not have a version code!"),
        1, 2, 3 => 105 + gameversion,
        else => 109,
    };
}
fn warnVersion(n: i32) void {
    var buf: [16]u8 = undefined;
    const desc: Text = switch (n) {
        104 => "v1.4",
        105 => "v1.5",
        106 => "v1.6/v1.666",
        107 => "v1.7/v1.7a",
        108 => "v1.8",
        109 => "v1.9",
        else => blk: {
            if (n <= 4) break :blk "v1.0/v1.1/v1.2";
            DoomFormatPair(&buf, buf.len, "%i.%i (unknown)", @divTrunc(n, 100), @rem(n, 100));
            break :blk &buf;
        },
    };
    DoomDemoWarning(n, G_VanillaVersionCode(), desc);
}

export fn G_RecordDemo(name: Text) void {
    usergame = 0;
    const n = strlen(name) + 5;
    demo_name = Z_Malloc(@intCast(n), 1, null);
    DoomFormatText(demo_name, n, "%s.lmp", name);
    const i = M_CheckParmWithArgs("-maxdemo", 1);
    const bytes: i32 = if (i != 0) atoi(myargv[@intCast(i + 1)]) *% 1024 else 0x20000;
    if (bytes < 32) I_Error("Invalid demo buffer size");
    demobuffer = Z_Malloc(bytes, 1, null);
    demoend = demobuffer + @as(usize, @intCast(bytes));
    demorecording = 1;
}
export fn G_BeginRecording() void {
    longtics = flag(M_CheckParm("-longtics") != 0);
    lowres_turn = 1 - longtics;
    demobuffer[0] = if (longtics != 0) 111 else byte(G_VanillaVersionCode());
    demobuffer[1] = byte(gameskill);
    demobuffer[2] = byte(gameepisode);
    demobuffer[3] = byte(gamemap);
    demobuffer[4] = byte(deathmatch);
    demobuffer[5] = byte(respawnparm);
    demobuffer[6] = byte(fastparm);
    demobuffer[7] = byte(nomonsters);
    demobuffer[8] = byte(consoleplayer);
    for (0..4) |i| demobuffer[9 + i] = byte(playeringame[i]);
    demo_p = demobuffer + 13;
}

export fn G_DeferedPlayDemo(name: Text) void {
    play_name = name;
    gameaction = 5;
}
export fn G_TimeDemo(name: Text) void {
    nodrawers = M_CheckParm("-nodraw");
    timingdemo = 1;
    singletics = 1;
    G_DeferedPlayDemo(name);
}
export fn G_DoPlayDemo() void {
    gameaction = 0;
    demobuffer = W_CacheLumpName(play_name, 1);
    const n = W_LumpLength(W_CheckNumForName(play_name));
    if (n < 13) I_Error("Truncated demo header");
    demoend = demobuffer + @as(usize, @intCast(n));
    const v = demobuffer[0];
    if (v == G_VanillaVersionCode()) {
        longtics = 0;
    } else if (v == 111) {
        longtics = 1;
    } else {
        warnVersion(v);
    }
    deathmatch = demobuffer[4];
    respawnparm = demobuffer[5];
    fastparm = demobuffer[6];
    nomonsters = demobuffer[7];
    consoleplayer = demobuffer[8];
    if (consoleplayer >= 4) I_Error("Invalid demo player");
    for (0..4) |i| playeringame[i] = demobuffer[9 + i];
    demo_p = demobuffer + 13;
    if (playeringame[1] != 0 or M_CheckParm("-solo-net") > 0 or M_CheckParm("-netdemo") > 0) {
        netgame = 1;
        netdemo = 1;
    }
    precache = 0;
    G_InitNew(demobuffer[1], demobuffer[2], demobuffer[3]);
    precache = 1;
    start_time = I_GetTime();
    usergame = 0;
    demoplayback = 1;
}
export fn G_CheckDemoStatus() i32 {
    if (timingdemo != 0) {
        const elapsed = I_GetTime() -% start_time;
        timingdemo = 0;
        demoplayback = 0;
        const fps = @as(f32, @floatFromInt(gametic)) * 35.0 / @as(f32, @floatFromInt(elapsed));
        DoomReportTime(gametic, elapsed, fps);
    }
    if (demoplayback != 0) {
        W_ReleaseLumpName(play_name);
        resetSession();
        if (singledemo != 0) I_Quit() else D_AdvanceDemo();
        return 1;
    }
    if (demorecording != 0) {
        demo_p[0] = 128;
        demo_p += 1;
        _ = M_WriteFile(demo_name, demobuffer, @intCast(demo_p - demobuffer));
        Z_Free(demobuffer);
        demorecording = 0;
        DoomErrorText("Demo %s recorded", demo_name);
    }
    return 0;
}

export fn G_ReadDemoTiccmd(cmd: *Command) void {
    if (@intFromPtr(demo_p) >= @intFromPtr(demoend) or demo_p[0] == 128) {
        _ = G_CheckDemoStatus();
        return;
    }
    const n: usize = @intCast(4 + longtics);
    if (demoend - demo_p < n) I_Error("Truncated demo command");
    cmd.forward = @bitCast(demo_p[0]);
    cmd.side = @bitCast(demo_p[1]);
    cmd.turn = @as(i16, demo_p[n - 2]) << 8;
    if (longtics != 0) cmd.turn |= demo_p[2];
    cmd.buttons = demo_p[n - 1];
    demo_p += n;
}
export fn G_WriteDemoTiccmd(cmd: *Command) void {
    if (down(key_demo_quit)) _ = G_CheckDemoStatus();
    const n: usize = @intCast(4 + longtics);
    demo_p[0] = @bitCast(cmd.forward);
    demo_p[1] = @bitCast(cmd.side);
    if (longtics != 0) demo_p[2] = byte(cmd.turn);
    demo_p[n - 2] = byte(cmd.turn >> 8);
    demo_p[n - 1] = cmd.buttons;
    if (demoend - demo_p < 16) {
        if (vanilla_demo_limit != 0) {
            _ = G_CheckDemoStatus();
            return;
        }
        const capacity = demoend - demobuffer;
        const p = Z_Malloc(@intCast(2 * capacity), 1, null);
        _ = memcpy(p, demobuffer, capacity);
        demo_p = p + (demo_p - demobuffer);
        Z_Free(demobuffer);
        demobuffer = p;
        demoend = p + 2 * capacity;
    }
    // Feed back exactly what the next playback will read.
    G_ReadDemoTiccmd(cmd);
}

fn runActions() void {
    while (gameaction != 0) {
        switch (gameaction) {
            1 => G_DoLoadLevel(),
            2 => G_DoNewGame(),
            3 => G_DoLoadGame(),
            4 => G_DoSaveGame(),
            5 => G_DoPlayDemo(),
            6 => G_DoCompleted(),
            7 => F_StartFinale(),
            8 => G_DoWorldDone(),
            9 => {
                V_ScreenShot("DOOM%02i.%s");
                local().message = "screen shot";
                gameaction = 0;
            },
            else => I_Error("Invalid game action"),
        }
    }
}
fn runCommand(i: usize, index: usize) void {
    const p = &players[i];
    const cmd = &p.cmd;
    cmd.* = netcmds[i];
    if (demoplayback != 0) G_ReadDemoTiccmd(cmd);
    if (demorecording != 0) G_WriteDemoTiccmd(cmd);
    if (cmd.forward > 50) turbo[i] = true;
    if (gametic & 31 == 0 and @rem(gametic >> 5, 4) == i and turbo[i]) {
        DoomFormatText(&notice, notice.len, "%s is turbo!", player_names[i]);
        local().message = &notice;
        turbo[i] = false;
    }
    if (netgame != 0 and netdemo == 0 and @rem(gametic, ticdup) == 0) {
        const expected = consistency[i][index];
        if (gametic > 128 and cmd.check != expected) DoomErrorXYZ("consistency failure (%i should be %i)", cmd.check, expected, 0);
        consistency[i][index] = byte(if (p.body) |m| m.x else rndindex);
    }
}
export fn G_Ticker() void {
    for (0..4) |i| {
        if (playeringame[i] != 0 and players[i].life == 2) G_DoReborn(@intCast(i));
    }
    runActions();
    const index: usize = @intCast(@rem(@divTrunc(gametic, ticdup), 128));
    for (0..4) |i| {
        if (playeringame[i] != 0) runCommand(i, index);
    }
    for (0..4) |i| {
        const flags = players[i].cmd.buttons;
        if (playeringame[i] == 0 or flags & 128 == 0) continue;
        switch (flags & 3) {
            1 => {
                paused ^= 1;
                if (paused != 0) S_PauseSound() else S_ResumeSound();
            },
            2 => {
                if (description[0] == 0) _ = M_StringCopy(&description, "NET GAME", description.len);
                slot = (flags & 28) >> 2;
                gameaction = 4;
            },
            else => {},
        }
    }
    if (old_state == 1 and gamestate != 1) WI_End();
    old_state = gamestate;
    switch (gamestate) {
        0 => {
            P_Ticker();
            ST_Ticker();
            AM_Ticker();
            HU_Ticker();
        },
        1 => WI_Ticker(),
        2 => F_Ticker(),
        3 => D_PageTicker(),
        else => {},
    }
}
