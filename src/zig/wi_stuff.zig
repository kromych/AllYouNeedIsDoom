// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Patch = extern struct {
    width: i16,
    height: i16,
    left: i16,
    top: i16,
};
const Text = [*]const u8;
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: ?*anyopaque,
    life: i32,
    command: [16]u8,
    view: [4]i32,
    health: i32,
    armor: i32,
    protection: i32,
    powers: [6]i32,
    keys: [6]i32,
    backpack: i32,
    frags: [4]i32,
    ready: i32,
    pending: i32,
    owned: [9]i32,
    ammo: [4]i32,
    limits: [4]i32,
    attack: i32,
    used: i32,
    cheats: i32,
    refire: i32,
    kills: i32,
    items: i32,
    secrets: i32,
    message: ?Text,
    damage: i32,
    bonus_count: i32,
    attacker: ?*anyopaque,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
extern var players: [4]Player;
extern var gamemode: i32;
extern var netgame: i32;
extern var deathmatch: i32;
extern fn W_CacheLumpName(name: Text, tag: i32) *Patch;
extern fn W_ReleaseLumpName(name: Text) void;
extern fn V_DrawPatch(x: i32, y: i32, p: ?*Patch) void;
extern fn DoomFormatInt(p: [*]u8, n: usize, fmt: Text, i: i32) void;
extern fn M_Random() i32;
extern fn S_ChangeMusic(track: i32, loop: i32) void;
const Score = extern struct {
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
    players: [4]Score,
};

extern var playeringame: [4]i32;
extern fn W_CheckNumForName(name: Text) i32;
extern fn G_WorldDone() void;
extern fn S_StartSound(origin: ?*anyopaque, id: i32) void;

const Animation = struct {
    period: i32,
    frames: i32,
    frame: i32,
    next: i32,
    pics: [3]?*Patch,
};
const nodes = [27][2]i32{
    .{ 185, 164 }, .{ 148, 143 }, .{ 69, 122 }, .{ 209, 102 }, .{ 116, 89 }, .{ 166, 55 },  .{ 71, 56 },   .{ 135, 29 },  .{ 71, 24 },
    .{ 254, 25 },  .{ 97, 50 },   .{ 188, 64 }, .{ 128, 78 },  .{ 214, 92 }, .{ 133, 130 }, .{ 208, 136 }, .{ 148, 140 }, .{ 235, 158 },
    .{ 156, 168 }, .{ 48, 154 },  .{ 174, 95 }, .{ 265, 75 },  .{ 130, 48 }, .{ 279, 23 },  .{ 198, 48 },  .{ 140, 25 },  .{ 281, 136 },
};
const positions = [25][2]i32{
    .{ 224, 104 }, .{ 184, 160 }, .{ 112, 136 }, .{ 72, 112 },  .{ 88, 96 },   .{ 64, 48 },   .{ 192, 40 },  .{ 136, 16 },  .{ 80, 16 },   .{ 64, 24 },
    .{ 128, 136 }, .{ 128, 136 }, .{ 128, 136 }, .{ 128, 136 }, .{ 128, 136 }, .{ 128, 136 }, .{ 128, 136 }, .{ 192, 144 }, .{ 128, 136 }, .{ 104, 168 },
    .{ 40, 136 },  .{ 160, 96 },  .{ 104, 80 },  .{ 120, 32 },  .{ 40, 0 },
};
var animations: [10]Animation = undefined;
var count: usize = 0;
var offset: usize = 0;
var wb: *Level = undefined;
var local: usize = 0;
var phase: i32 = 0;
var clock: i32 = 0;
var stage: i32 = 0;
var delay: i32 = 0;
var pointer = false;
var show_frags: i32 = 0;
var values: [4][4]i32 = undefined;
var matrix: [4][4]i32 = undefined;
var totals: [4]i32 = undefined;
var elapsed: i32 = 0;
var par: i32 = 0;
var titles: [32]?*Patch = undefined;
var arrows: [2]?*Patch = undefined;
var digits: [10]?*Patch = undefined;
var badges: [4]?*Patch = undefined;
var labels: [4]?*Patch = undefined;
var background: ?*Patch = null;
var splat: ?*Patch = null;
var minus: ?*Patch = null;
var percent: ?*Patch = null;
var colon: ?*Patch = null;
var finished: ?*Patch = null;
var entering: ?*Patch = null;
var secret: ?*Patch = null;
var time_label: ?*Patch = null;
var par_label: ?*Patch = null;
var overtime: ?*Patch = null;
var killers: ?*Patch = null;
var victims: ?*Patch = null;
var total: ?*Patch = null;
var star: *Patch = undefined;
var dead: *Patch = undefined;

fn int(i: usize) i32 {
    return @intCast(i);
}
fn index(n: i32) usize {
    return @intCast(n);
}

fn graphic(name: Text, keep: bool) ?*Patch {
    if (keep) return W_CacheLumpName(name, 1);
    W_ReleaseLumpName(name);
    return null;
}

fn numbered(pattern: Text, n: i32, keep: bool) ?*Patch {
    var name: [9]u8 = undefined;
    DoomFormatInt(&name, 9, pattern, n);
    return graphic(&name, keep);
}

fn graphics(keep: bool) void {
    const ep = wb.episode;
    count = 0;
    if (gamemode == 2) {
        for (0..32) |i| titles[i] = numbered("CWILV%02d", int(i), keep);
    } else {
        for (0..9) |i| {
            var name: [9]u8 = undefined;
            DoomFormatInt(&name, 9, "WILV%02d", ep * 10 + int(i));
            titles[i] = if (W_CheckNumForName(&name) >= 0) graphic(&name, keep) else null;
        }
        arrows[0] = graphic("WIURH0", keep);
        arrows[1] = graphic("WIURH1", keep);
        splat = graphic("WISPLAT", keep);
        count = switch (ep) {
            0 => 10,
            1 => 9,
            2 => 6,
            else => 0,
        };
        offset = if (ep == 0) 0 else if (ep == 1) 10 else 19;
        for (0..count) |i| {
            const a = &animations[i];
            a.period = if (ep == 2 and i == 5) 8 else 11;
            a.frames = if (ep == 1 and i != 7) 1 else 3;
            for (0..index(a.frames)) |j| {
                a.pics[j] = if (ep == 1 and i == 8) animations[4].pics[j] else numbered("WIA%05d", ep * 10000 + int(i) * 100 + int(j), keep);
            }
        }
    }
    minus = graphic("WIMINUS", keep);
    for (0..10) |i| digits[i] = numbered("WINUM%d", int(i), keep);
    percent = graphic("WIPCNT", keep);
    finished = graphic("WIF", keep);
    entering = graphic("WIENTER", keep);
    labels[0] = graphic("WIOSTK", keep);
    labels[2] = graphic("WIOSTS", keep);
    secret = graphic("WISCRT2", keep);
    const alt = W_CheckNumForName("WIOBJ") >= 0 and netgame != 0 and deathmatch == 0;
    labels[1] = graphic(if (alt) "WIOBJ" else "WIOSTI", keep);
    labels[3] = graphic("WIFRGS", keep);
    colon = graphic("WICOLON", keep);
    time_label = graphic("WITIME", keep);
    overtime = graphic("WISUCKS", keep);
    par_label = graphic("WIPAR", keep);
    killers = graphic("WIKILRS", keep);
    victims = graphic("WIVCTMS", keep);
    total = graphic("WIMSTT", keep);
    for (0..4) |i| {
        badges[i] = numbered("STPB%d", int(i), keep);
        _ = numbered("WIBP%d", int(i) + 1, keep);
    }
    background = if (gamemode == 2 or ep >= 3) graphic("INTERPIC", keep) else numbered("WIMAP%d", ep, keep);
}

fn restart() void {
    for (0..count) |i| {
        const a = &animations[i];
        a.frame = -1;
        a.next = clock + 1;
        if (wb.episode != 1) a.next += @mod(M_Random(), a.period);
    }
}

fn animate() void {
    for (0..count) |i| {
        const a = &animations[i];
        if (a.next != clock) continue;
        if (wb.episode == 1) {
            if (phase == 0 and i == 7) continue;
            const level: i32 = if (i == 8) 8 else int(i) + 1;
            if (wb.next != level) continue;
            if (a.frame + 1 < a.frames) a.frame += 1;
        } else a.frame = @mod(a.frame + 1, a.frames);
        a.next += a.period;
    }
}

fn frags(i: usize) i32 {
    const p = &wb.players[i];
    var n = -p.frags[i];
    for (0..4) |j| {
        if (i != j and playeringame[j] != 0) n += p.frags[j];
    }
    return n;
}

export fn WI_Start(results: *Level) void {
    wb = results;
    local = index(wb.local);
    if (wb.kills == 0) wb.kills = 1;
    if (wb.items == 0) wb.items = 1;
    if (wb.secrets == 0) wb.secrets = 1;
    if (gamemode != 3 and wb.episode > 2) wb.episode -= 3;
    graphics(true);
    star = W_CacheLumpName("STFST01", 1);
    dead = W_CacheLumpName("STFDEAD0", 1);
    clock = 0;
    phase = 0;
    stage = 1;
    delay = 35;
    elapsed = -1;
    par = -1;
    for (0..4) |i| {
        totals[i] = 0;
        for (0..4) |j| {
            matrix[i][j] = 0;
            values[i][j] = if (netgame == 0) -1 else 0;
        }
        if (netgame != 0 and deathmatch == 0 and playeringame[i] != 0) show_frags += frags(i);
    }
    if (show_frags != 0) show_frags = 1;
    restart();
}

export fn WI_End() void {
    graphics(false);
}

fn pressed() bool {
    var skip = false;
    for (0..4) |i| {
        if (playeringame[i] == 0) continue;
        const p = &players[i];
        const fire = p.command[5] & 1;
        const use = (p.command[5] >> 1) & 1;
        if ((fire != 0 and p.attack == 0) or (use != 0 and p.used == 0)) skip = true;
        p.attack = fire;
        p.used = use;
    }
    return skip;
}

fn limit(n: i32) i32 {
    return if (n < -99) -99 else if (n > 99) 99 else n;
}

fn countMatrix(skip: bool) bool {
    var ready = true;
    for (0..4) |i| {
        if (playeringame[i] == 0) continue;
        for (0..4) |j| {
            if (playeringame[j] == 0) continue;
            const goal = wb.players[i].frags[j];
            const v = &matrix[i][j];
            if (skip) {
                v.* = goal;
            } else if (v.* != goal) {
                v.* = limit(if (goal < 0) v.* - 1 else v.* + 1);
                ready = false;
            }
        }
        totals[i] = if (skip) frags(i) else limit(frags(i));
    }
    return ready;
}

fn advance(v: *i32, goal: i32, step: i32, skip: bool) bool {
    v.* += step;
    if (!skip and v.* < goal) return false;
    v.* = goal;
    return true;
}

fn countColumn(j: usize, skip: bool) bool {
    var ready = true;
    for (0..4) |i| {
        if (netgame == 0 and i != local) continue;
        if (netgame != 0 and playeringame[i] == 0) continue;
        const p = &wb.players[i];
        if (j == 3 and netgame == 0) {
            if (!advance(&elapsed, @divTrunc(p.time, 35), 3, skip)) ready = false;
            if (!advance(&par, @divTrunc(wb.par, 35), 3, skip)) ready = false;
            continue;
        }
        const goal = switch (j) {
            0 => @divTrunc(p.kills * 100, wb.kills),
            1 => @divTrunc(p.items * 100, wb.items),
            2 => @divTrunc(p.secrets * 100, wb.secrets),
            else => frags(i),
        };
        if (!advance(&values[i][j], goal, if (j == 3) 1 else 2, skip)) ready = false;
    }
    return ready;
}

fn leave() void {
    phase = -1;
    delay = 10;
}

fn statistics(skip: bool) void {
    const last: i32 = if (deathmatch != 0) 4 else 10;
    if (stage == last) {
        if (!skip) return;
        S_StartSound(null, if (deathmatch != 0) 31 else 3);
        if (gamemode == 2) return leave();
        phase = 1;
        delay = 140;
        restart();
    } else if (skip) {
        if (deathmatch != 0) {
            _ = countMatrix(true);
        } else {
            for (0..4) |j| _ = countColumn(j, true);
        }
        stage = last;
        S_StartSound(null, 82);
    } else if (stage & 1 != 0) {
        delay -= 1;
        if (delay == 0) {
            stage += 1;
            delay = 35;
        }
    } else {
        if (clock & 3 == 0) S_StartSound(null, 1);
        const ready = if (deathmatch != 0) countMatrix(false) else countColumn(index(@divTrunc(stage, 2) - 1), false);
        if (!ready) return;
        S_StartSound(null, if (netgame != 0 and stage == 8) 57 else 82);
        if (stage == 6 and netgame != 0 and show_frags == 0) stage += 2;
        stage += 1;
    }
}

export fn WI_Ticker() void {
    clock += 1;
    if (clock == 1) S_ChangeMusic(if (gamemode == 2) 67 else 28, 1);
    const skip = pressed();
    animate();
    if (phase == 0) return statistics(skip);
    delay -= 1;
    if (phase == -1) {
        if (delay == 0) G_WorldDone();
    } else if (skip or delay == 0) {
        leave();
    } else pointer = (delay & 31) < 20;
}

fn number(right: i32, y: i32, value: i32, digits_wanted: i32) i32 {
    var x = right;
    var n = if (value < 0) -value else value;
    var width = digits_wanted;
    if (n == 1994) return 0;
    while (true) {
        x -= digits[0].?.width;
        V_DrawPatch(x, y, digits[index(@mod(n, 10))]);
        n = @divTrunc(n, 10);
        width -= 1;
        if (width == 0 or (width < 0 and n == 0)) break;
    }
    if (value < 0) {
        x -= 8;
        V_DrawPatch(x, y, minus);
    }
    return x;
}

fn percentage(x: i32, y: i32, n: i32) void {
    if (n < 0) return;
    V_DrawPatch(x, y, percent);
    _ = number(x, y, n, -1);
}

fn duration(right: i32, t: i32) void {
    if (t < 0) return;
    if (t > 3599) return V_DrawPatch(right - overtime.?.width, 168, overtime);
    const x = number(right, 168, @mod(t, 60), 2) - colon.?.width;
    V_DrawPatch(x, 168, colon);
    if (t >= 60) _ = number(x, 168, @divTrunc(t, 60), 2);
}

fn solo() void {
    const h = @divTrunc(3 * @as(i32, digits[0].?.height), 2);
    for (0..3) |i| {
        const y = 50 + h * int(i);
        V_DrawPatch(50, y, if (i == 2) secret else labels[i]);
        percentage(270, y, values[local][i]);
    }
    V_DrawPatch(16, 168, time_label);
    duration(144, elapsed);
    if (wb.episode < 3) {
        V_DrawPatch(176, 168, par_label);
        duration(304, par);
    }
}

fn cooperative() void {
    const origin = 32 + @divTrunc(@as(i32, star.width), 2) + 32 * (1 - show_frags);
    for (0..index(3 + show_frags)) |i| {
        V_DrawPatch(origin + 64 * (int(i) + 1) - labels[i].?.width, 50, labels[i]);
    }
    var y: i32 = 50 + @as(i32, labels[0].?.height);
    for (0..4) |i| {
        if (playeringame[i] == 0) continue;
        const left = origin - badges[i].?.width;
        V_DrawPatch(left, y, badges[i]);
        if (i == local) V_DrawPatch(left, y, star);
        for (0..3) |j| {
            percentage(origin + 64 * (int(j) + 1) - percent.?.width, y + 10, values[i][j]);
        }
        if (show_frags != 0) _ = number(origin + 256, y + 10, values[i][3], -1);
        y += 33;
    }
}

fn scores() void {
    V_DrawPatch(269 - @divTrunc(@as(i32, total.?.width), 2), 45, total);
    V_DrawPatch(10, 100, killers);
    V_DrawPatch(5, 50, victims);
    for (0..4) |i| {
        if (playeringame[i] == 0) continue;
        const left = 42 - @divTrunc(@as(i32, badges[i].?.width), 2);
        const x = left + 40 * (int(i) + 1);
        const y = 68 + 33 * int(i);
        V_DrawPatch(x, 35, badges[i]);
        V_DrawPatch(left, y, badges[i]);
        if (i == local) {
            V_DrawPatch(x, 35, dead);
            V_DrawPatch(left, y, star);
        }
    }
    const w: i32 = digits[0].?.width;
    for (0..4) |i| {
        if (playeringame[i] == 0) continue;
        const y = 78 + 33 * int(i);
        for (0..4) |j| {
            if (playeringame[j] != 0) _ = number(82 + 40 * int(j) + w, y, matrix[i][j], 2);
        }
        _ = number(269 + w, y, totals[i], 2);
    }
}

fn marker(n: i32, arrow: bool) void {
    if (n < 0 or n >= 9) return;
    const node = &nodes[index(wb.episode * 9 + n)];
    for (0..2) |i| {
        const p = if (arrow) arrows[i].? else splat.?;
        const l = node[0] - p.left;
        const t = node[1] - p.top;
        if (l >= 0 and t >= 0 and l + p.width < 320 and t + p.height < 200) {
            return V_DrawPatch(node[0], node[1], p);
        }
        if (!arrow) break;
    }
}

fn center(y: i32, p: *Patch) void {
    V_DrawPatch(@divTrunc(320 - @as(i32, p.width), 2), y, p);
}

export fn WI_Drawer() void {
    V_DrawPatch(0, 0, background);
    for (0..count) |i| {
        const a = &animations[i];
        const pos = &positions[offset + i];
        if (a.frame >= 0) V_DrawPatch(pos[0], pos[1], a.pics[index(a.frame)]);
    }
    const maps: i32 = if (gamemode == 2) 32 else 9;
    if (phase == 0) {
        if (wb.last >= 0 and wb.last < maps) {
            if (titles[index(wb.last)]) |title| {
                center(2, title);
                center(2 + @divTrunc(5 * @as(i32, title.height), 4), finished.?);
            }
        }
        if (deathmatch != 0) return scores();
        if (netgame != 0) return cooperative();
        return solo();
    }
    if (phase == -1) pointer = true;
    if (gamemode != 2 and wb.episode < 3) {
        const last = if (wb.last == 8) wb.next - 1 else wb.last;
        var i: i32 = 0;
        while (i <= last and i < 9) : (i += 1) marker(i, false);
        if (wb.secret != 0) marker(8, false);
        if (pointer) marker(wb.next, true);
    }
    if (gamemode == 2 and wb.next == 30) return;
    if (wb.next >= 0 and wb.next < maps) {
        const title = titles[index(wb.next)] orelse return;
        center(2, entering.?);
        center(2 + @divTrunc(5 * @as(i32, title.height), 4), title);
    }
}
