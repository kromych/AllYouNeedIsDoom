// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const story = 0;
const art = 1;
const cast = 2;
const cache = 8;
const level = 5;
const hero_attack = 154;

const Text = [*]const u8;
const State = extern struct {
    sprite: i32,
    frame: i32,
    tics: i32,
    action: usize,
    next: i32,
    misc: [2]i32,
};
const Actor = extern struct {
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
    traits: [8]i32,
};
const Frame = extern struct { rotate: i32, lumps: [8]i16, flips: [8]u8 };
const Sprite = extern struct { count: i32, frames: [*]Frame };
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: usize,
    life: i32,
    movement: [5]u8,
    buttons: u8,
    command: [10]u8,
    stats: [50]i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Patch = *align(1) const extern struct { width: i16, height: i16, left: i16, top: i16 };

extern const DoomFinaleText: [22]Text;
extern const DoomCastNames: [17]Text;
extern var states: [967]State;
extern var mobjinfo: [137]Actor;
extern var players: [4]Player;
extern var sprites: [*]Sprite;
extern var firstspritelump: i32;
extern var hu_font: [63]Patch;
extern var I_VideoBuffer: [*]u8;
extern var gamemode: i32;
extern var gamemission: i32;
extern var gameversion: i32;
extern var gameepisode: i32;
extern var gamemap: i32;
extern var gameaction: i32;
extern var gamestate: i32;
extern var wipegamestate: i32;
extern var viewactive: i32;
extern var automapactive: i32;
extern fn S_ChangeMusic(id: i32, looping: i32) void;
extern fn S_StartMusic(id: i32) void;
extern fn S_StartSound(from: ?*anyopaque, id: i32) void;
extern fn W_CacheLumpName(name: Text, tag: i32) Patch;
extern fn R_CacheFlat(name: Text) Text;
extern fn W_CacheLumpNum(number: i32, tag: i32) Patch;
extern fn V_MarkRect(x: i32, y: i32, width: i32, height: i32) void;
extern fn V_DrawPatch(x: i32, y: i32, patch: Patch) void;
extern fn V_DrawPatchFlipped(x: i32, y: i32, patch: Patch) void;
extern fn strlen(s: Text) usize;
extern fn toupper(ch: i32) i32;

export var finalestage: i32 = story;
export var finalecount: u32 = 0;
export var finaletext: Text = undefined;
export var finaleflat: Text = undefined;
export var castnum: i32 = 0;
export var casttics: i32 = 0;
export var caststate: *State = undefined;
export var castdeath: i32 = 0;
export var castframes: i32 = 0;
export var castonmelee: i32 = 0;
export var castattacking: i32 = 0;

const order = [17]usize{ 1, 2, 10, 11, 12, 18, 14, 17, 15, 20, 22, 5, 8, 3, 19, 21, 0 };

export fn F_StartFinale() void {
    gameaction = 0;
    gamestate = 2;
    viewactive = 0;
    automapactive = 0;
    const mission: i32 = switch (gamemission) {
        4 => 0,
        5 => 1,
        else => gamemission,
    };
    if (mission == 0) {
        S_ChangeMusic(31, 1);
        const flats = [4]Text{ "FLOOR4_8", "SFLR6_1", "MFLR8_4", "MFLR8_3" };
        const end: i32 = if (gameversion == 9) 5 else 8;
        if (gamemap == end and gameepisode >= 1 and gameepisode <= 4) {
            const i: usize = @intCast(gameepisode - 1);
            finaletext = DoomFinaleText[i];
            finaleflat = flats[i];
        }
    } else {
        S_ChangeMusic(65, 1);
        const maps = [6]i32{ 6, 11, 20, 30, 15, 31 };
        const flats = [6]Text{ "SLIME16", "RROCK14", "RROCK07", "RROCK17", "RROCK13", "RROCK19" };
        for (maps, 0..) |map, i| {
            if (mission < 1 or mission > 3 or gamemap != map) continue;
            const offset: usize = @intCast(4 + (mission - 1) * 6);
            finaletext = DoomFinaleText[offset + i];
            finaleflat = flats[i];
        }
    }
    finalestage = story;
    finalecount = 0;
}

fn member() *const Actor {
    return &mobjinfo[order[@intCast(castnum)]];
}

fn effect(id: i32) void {
    if (id != 0) S_StartSound(null, id);
}

export fn F_StartCast() void {
    wipegamestate = -1;
    castnum = 0;
    caststate = &states[@intCast(member().see)];
    casttics = caststate.tics;
    castdeath = 0;
    finalestage = cast;
    castframes = 0;
    castonmelee = 0;
    castattacking = 0;
    S_ChangeMusic(63, 1);
}

fn attackSound(id: i32) i32 {
    return switch (id) {
        hero_attack => 4,
        185 => 1,
        218, 417, 418, 419, 616, 617 => 2,
        256 => 54,
        336 => 56,
        338 => 53,
        340 => 107,
        377, 380, 383, 505, 538, 567 => 16,
        454 => 55,
        486 => 52,
        590, 710 => 51,
        648 => 8,
        685, 687, 689 => 14,
        else => 0,
    };
}

fn endAttack() void {
    castattacking = 0;
    castframes = 0;
    caststate = &states[@intCast(member().see)];
}

export fn F_CastTicker() void {
    casttics -= 1;
    if (casttics > 0) return;
    if (caststate.tics == -1 or caststate.next == 0) {
        castnum = @mod(castnum + 1, @as(i32, order.len));
        castdeath = 0;
        effect(member().greeting);
        caststate = &states[@intCast(member().see)];
        castframes = 0;
    } else if (caststate == &states[hero_attack]) {
        endAttack();
    } else {
        const next = caststate.next;
        caststate = &states[@intCast(next)];
        castframes += 1;
        effect(attackSound(next));
    }
    const a = member();
    if (castframes == 12) {
        castattacking = 1;
        var attack = if (castonmelee != 0) a.melee else a.missile;
        castonmelee ^= 1;
        if (attack == 0) attack = if (castonmelee != 0) a.melee else a.missile;
        caststate = &states[@intCast(attack)];
    }
    if (castattacking != 0 and (castframes == 24 or caststate == &states[@intCast(a.see)])) endAttack();
    casttics = if (caststate.tics == -1) 15 else caststate.tics;
}

export fn F_CastResponder(kind: *const i32) i32 {
    if (kind.* != 0) return 0;
    if (castdeath != 0) return 1;
    castdeath = 1;
    const a = member();
    caststate = &states[@intCast(a.death)];
    casttics = caststate.tics;
    castframes = 0;
    castattacking = 0;
    effect(a.cry);
    return 1;
}

export fn F_Responder(kind: *const i32) i32 {
    return if (finalestage == cast) F_CastResponder(kind) else 0;
}

export fn F_Ticker() void {
    if (gamemode == 2 and finalecount > 50) {
        for (&players) |*player| {
            if (player.buttons == 0) continue;
            if (gamemap == 30) {
                F_StartCast();
            } else gameaction = 8;
            break;
        }
    }
    finalecount +%= 1;
    if (finalestage == cast) return F_CastTicker();
    if (gamemode != 2 and finalestage == story and finalecount > strlen(finaletext) * 3 + 250) {
        finalecount = 0;
        finalestage = art;
        wipegamestate = -1;
        if (gameepisode == 3) S_StartMusic(30);
    }
}

fn glyph(ch: u8) ?Patch {
    const i = toupper(ch) - '!';
    if (i < 0 or i >= hu_font.len) return null;
    return hu_font[@intCast(i)];
}

export fn F_TextWrite() void {
    const flat = R_CacheFlat(finaleflat);
    for (0..200) |y| {
        const row = flat[(y % 64) * 64 ..][0..64];
        for (0..5) |tile| {
            const offset = y * 320 + tile * 64;
            @memcpy(I_VideoBuffer[offset..][0..64], row);
        }
    }
    V_MarkRect(0, 0, 320, 200);
    var x: i32 = 10;
    var y: i32 = 10;
    if (finalecount <= 10) return;
    const count = (finalecount - 10) / 3;
    for (0..count) |i| {
        const ch = finaletext[i];
        if (ch == 0) break;
        if (ch == '\n') {
            x = 10;
            y += 11;
            continue;
        }
        const p = glyph(ch) orelse {
            x += 4;
            continue;
        };
        if (x + p.width > 320) break;
        V_DrawPatch(x, y, p);
        x += p.width;
    }
}

export fn F_CastPrint(name: Text) void {
    var x: i32 = 0;
    for (0..2) |pass| {
        if (pass == 1) x = 160 - @divTrunc(x, 2);
        var i: usize = 0;
        while (name[i] != 0) : (i += 1) {
            if (glyph(name[i])) |p| {
                if (pass == 1) V_DrawPatch(x, 180, p);
                x += p.width;
            } else x += 4;
        }
    }
}

export fn F_CastDrawer() void {
    V_DrawPatch(0, 0, W_CacheLumpName("BOSSBACK", cache));
    F_CastPrint(DoomCastNames[@intCast(castnum)]);
    const sprite = &sprites[@intCast(caststate.sprite)];
    const index = caststate.frame & 0x7fff;
    if (index >= sprite.count) return;
    const frame = &sprite.frames[@intCast(index)];
    const p = W_CacheLumpNum(firstspritelump + frame.lumps[0], cache);
    if (frame.flips[0] != 0) V_DrawPatchFlipped(160, 170, p) else V_DrawPatch(160, 170, p);
}

export fn F_DrawPatchCol(x: i32, patch: Patch, col: i32) void {
    const bytes: Text = @ptrCast(patch);
    const offsets: [*]align(1) const u32 = @ptrCast(bytes + 8);
    var post = bytes + offsets[@intCast(col)];
    while (post[0] != 255) {
        const top: usize = post[0];
        const count: usize = post[1];
        for (0..count) |i| {
            if (top + i >= 200) break;
            I_VideoBuffer[@as(usize, @intCast(x)) + (top + i) * 320] = post[3 + i];
        }
        post += count + 4;
    }
}

// The two halves of the scroll can have different amounts of extra artwork.
fn pageStart(p: Patch) i32 {
    return @divTrunc(@max(0, @as(i32, p.width) - 320), 2);
}

var last_stage: u32 = 0;
export fn F_BunnyScroll() void {
    const left = W_CacheLumpName("PFUB2", level);
    const right = W_CacheLumpName("PFUB1", level);
    const left_start = pageStart(left);
    const right_start = pageStart(right);
    V_MarkRect(0, 0, 320, 200);
    const tic: i32 = @bitCast(finalecount);
    const shift = @min(320, @max(0, 320 - @divTrunc(tic -% 230, 2)));
    var x: i32 = 0;
    while (x < 320) : (x += 1) {
        const col = x + shift;
        if (col < 320) {
            F_DrawPatchCol(x, left, left_start + col);
        } else {
            F_DrawPatchCol(x, right, right_start + col - 320);
        }
    }
    if (finalecount < 1130) return;
    var stage: u32 = 0;
    if (finalecount < 1180) {
        last_stage = 0;
    } else {
        stage = @min(6, (finalecount - 1180) / 5);
        if (stage > last_stage) {
            effect(1);
            last_stage = stage;
        }
    }
    const name = [5]u8{ 'E', 'N', 'D', @intCast('0' + stage), 0 };
    V_DrawPatch(108, 68, W_CacheLumpName(&name, cache));
}

fn artwork() void {
    const name: Text = switch (gameepisode) {
        1 => if (gamemode == 3) "CREDIT" else "HELP2",
        2 => "VICTORY2",
        3 => return F_BunnyScroll(),
        4 => "ENDPIC",
        else => return,
    };
    V_DrawPatch(0, 0, W_CacheLumpName(name, cache));
}

export fn F_Drawer() void {
    switch (finalestage) {
        story => F_TextWrite(),
        art => artwork(),
        cast => F_CastDrawer(),
        else => {},
    }
}
